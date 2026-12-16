// Procedural audio generator for Midnight Fishing.
// Everything is synthesized from scratch and written as 16-bit PCM WAV files.
// Usage: node tools/gen_audio.js
const fs = require('fs');
const path = require('path');
const OUT = path.join(__dirname, '..', 'assets', 'audio');
if (!fs.existsSync(OUT)) fs.mkdirSync(OUT, { recursive: true });

let seed = 123456789;
function rand() {
  seed ^= seed << 13; seed ^= seed >>> 17; seed ^= seed << 5;
  return ((seed >>> 0) / 4294967296);
}
function rr(a, b) { return a + (b - a) * rand(); }
function clamp(x, a, b) { return Math.max(a, Math.min(b, x)); }
function lerp(a, b, t) { return a + (b - a) * t; }
function smoothstep(a, b, x) { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
function TAU() { return Math.PI * 2; }

function makeBuf(seconds, channels, sr) {
  const n = Math.ceil(seconds * sr);
  const ch = [];
  for (let c = 0; c < channels; c++) ch.push(new Float32Array(n));
  return { n, ch, sr, seconds };
}
function mixMono(buf, src, gain = 1, offset = 0, pan = 0) {
  const gl = gain * Math.cos((pan + 1) * Math.PI / 4);
  const gr = gain * Math.sin((pan + 1) * Math.PI / 4);
  const start = Math.floor(offset * buf.sr);
  for (let i = 0; i < src.length; i++) {
    const j = start + i;
    if (j < 0 || j >= buf.n) continue;
    if (buf.ch.length === 1) buf.ch[0][j] += src[i] * gain;
    else { buf.ch[0][j] += src[i] * gl; buf.ch[1][j] += src[i] * gr; }
  }
}
function normalize(buf, peak = 0.85) {
  let m = 0;
  for (const c of buf.ch) for (let i = 0; i < c.length; i++) m = Math.max(m, Math.abs(c[i]));
  if (m < 1e-8) return buf;
  const g = peak / m;
  for (const c of buf.ch) for (let i = 0; i < c.length; i++) c[i] *= g;
  return buf;
}
function fadeEdges(buf, ms = 8) {
  const k = Math.floor(buf.sr * ms / 1000);
  for (const c of buf.ch) {
    for (let i = 0; i < Math.min(k, c.length); i++) {
      c[i] *= i / k;
      c[c.length - 1 - i] *= i / k;
    }
  }
}
function makeLoop(buf, dur, fade = 1.5) {
  // buf may be longer than dur; crossfade trailing part into start.
  const sr = buf.sr, out = makeBuf(dur, buf.ch.length, sr);
  const fN = Math.floor(fade * sr), dN = out.n;
  for (let c = 0; c < out.ch.length; c++) {
    const src = buf.ch[c], dst = out.ch[c];
    for (let i = 0; i < dN; i++) {
      if (i < fN) {
        const t = i / fN;
        const tail = (i + dN < src.length) ? src[i + dN] : 0;
        dst[i] = src[i] * Math.sqrt(t) * 0.9 + tail * Math.sqrt(1 - t) * 0.9;
      } else {
        dst[i] = src[i];
      }
    }
  }
  return out;
}
function writeWav(name, buf) {
  const channels = buf.ch.length, sr = buf.sr, n = buf.n;
  const data = Buffer.alloc(44 + n * channels * 2);
  data.write('RIFF', 0); data.writeUInt32LE(36 + n * channels * 2, 4); data.write('WAVE', 8);
  data.write('fmt ', 12); data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(channels, 22);
  data.writeUInt32LE(sr, 24); data.writeUInt32LE(sr * channels * 2, 28); data.writeUInt16LE(channels * 2, 32); data.writeUInt16LE(16, 34);
  data.write('data', 36); data.writeUInt32LE(n * channels * 2, 40);
  let off = 44;
  for (let i = 0; i < n; i++) {
    for (let c = 0; c < channels; c++) {
      let s = clamp(buf.ch[c][i], -1, 1);
      data.writeInt16LE(Math.round(s * 32767), off);
      off += 2;
    }
  }
  fs.writeFileSync(path.join(OUT, name), data);
  console.log(`${name.padEnd(24)} ${(data.length / 1048576).toFixed(2)} MB  ${buf.seconds.toFixed(1)}s  ${channels}ch`);
}

// ---------- simple filters / oscillators ----------
function noise(seconds, sr) {
  const n = Math.ceil(seconds * sr), a = new Float32Array(n);
  for (let i = 0; i < n; i++) a[i] = rand() * 2 - 1;
  return a;
}
function onepoleLP(src, sr, cutoff) {
  const a = 1 - Math.exp(-TAU() * cutoff / sr), out = new Float32Array(src.length);
  let y = 0;
  for (let i = 0; i < src.length; i++) { y += a * (src[i] - y); out[i] = y; }
  return out;
}
function onepoleHP(src, sr, cutoff) {
  const lp = onepoleLP(src, sr, cutoff), out = new Float32Array(src.length);
  for (let i = 0; i < src.length; i++) out[i] = src[i] - lp[i];
  return out;
}
function envAD(i, n, attack, decay, sr) {
  const t = i / sr, dur = n / sr;
  const a = attack <= 0 ? 1 : smoothstep(0, attack, t);
  const d = decay <= 0 ? 1 : Math.exp(-t / decay);
  const tail = smoothstep(dur, dur - Math.min(0.05, dur * 0.3), t);
  return a * d * tail;
}
function addTone(buf, { freq = 440, dur = 1, gain = 0.2, type = 'sine', attack = 0.005, decay = dur * 0.4, offset = 0, pan = 0, freqEnd = null, vibrato = 0, curve = 'exp' }) {
  const sr = buf.sr, n = Math.ceil(dur * sr), mono = new Float32Array(n);
  let phase = 0;
  for (let i = 0; i < n; i++) {
    const t = i / sr, u = i / n;
    let f = freq;
    if (freqEnd !== null) f = curve === 'exp' ? freq * Math.pow(freqEnd / freq, u) : lerp(freq, freqEnd, u);
    if (vibrato) f *= 1 + 0.012 * Math.sin(TAU() * vibrato * t);
    phase += TAU() * f / sr;
    let s;
    if (type === 'sine') s = Math.sin(phase);
    else if (type === 'tri') s = (2 / Math.PI) * Math.asin(Math.sin(phase));
    else if (type === 'bell') s = Math.sin(phase) + 0.35 * Math.sin(phase * 2.01) + 0.16 * Math.sin(phase * 3.02) * Math.exp(-t * 3) + 0.08 * Math.sin(phase * 4.7);
    else if (type === 'soft') s = Math.sin(phase) + 0.22 * Math.sin(phase * 2) + 0.08 * Math.sin(phase * 3) + 0.03 * Math.sin(phase * 4);
    else if (type === 'saw') { let p = (phase / TAU()) % 1; s = 2 * p - 1; s = onepoleLP([s], sr, 1800)[0]; }
    else s = Math.sin(phase);
    const e = envAD(i, n, attack, decay, sr);
    mono[i] = s * e * gain;
  }
  mixMono(buf, mono, 1, offset, pan);
}
function addNoiseBurst(buf, { dur = 0.5, gain = 0.3, attack = 0.002, decay = 0.15, offset = 0, pan = 0, lp = null, hp = null, envFreq = null, curve = 'exp' }) {
  const sr = buf.sr, n = Math.ceil(dur * sr);
  let mono = noise(dur, sr);
  if (lp !== null || envFreq !== null) {
    // time-varying one-pole lowpass
    if (envFreq !== null) {
      const out = new Float32Array(n); let y = 0;
      for (let i = 0; i < n; i++) {
        const u = i / n; const fc = curve === 'exp' ? envFreq[0] * Math.pow(envFreq[1] / envFreq[0], u) : lerp(envFreq[0], envFreq[1], u);
        const a = 1 - Math.exp(-TAU() * fc / sr); y += a * (mono[i] - y); out[i] = y;
      }
      mono = out;
    } else if (lp !== null) mono = onepoleLP(mono, sr, lp);
  }
  if (hp !== null) mono = onepoleHP(mono, sr, hp);
  for (let i = 0; i < n; i++) mono[i] *= envAD(i, n, attack, decay, sr) * gain;
  mixMono(buf, mono, 1, offset, pan);
}
function addChordPad(buf, notes, start, dur, gain = 0.08, attack = 1.4, release = 1.6) {
  const sr = buf.sr;
  for (const [freq, g, pan] of notes) {
    for (const [det, pn] of [[0.0015, -0.35], [-0.0015, 0.35], [0, 0]]) {
      const n = Math.ceil((dur + release) * sr), mono = new Float32Array(n);
      let ph = rand() * TAU();
      for (let i = 0; i < n; i++) {
        const t = i / sr;
        let e = smoothstep(0, attack, t) * smoothstep(dur + release, dur, t);
        if (t > dur) e = smoothstep(dur + release, dur, t) * 0.8 + 0.2 * (1 - smoothstep(dur, dur + release, t));
        const f = freq * (1 + det);
        const s = Math.sin(ph) + 0.2 * Math.sin(2 * ph + 0.4) + 0.06 * Math.sin(3 * ph);
        ph += TAU() * f / sr;
        mono[i] = s * e * (0.55 + 0.1 * Math.sin(TAU() * 0.07 * t + freq));
      }
      mixMono(buf, mono, gain * g * (pn === 0 ? 0.8 : 0.55), start, pan * 0.4 + pn);
    }
  }
}
function addBellNote(buf, freq, start, gain = 0.12, decay = 1.8, pan = 0) {
  const sr = buf.sr, n = Math.ceil(decay * 4 * sr), mono = new Float32Array(n);
  let ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    const e = smoothstep(0, 0.006, t) * Math.exp(-t / decay);
    const f = freq * (1 + 0.0006 * Math.sin(TAU() * 4.5 * t));
    ph += TAU() * f / sr;
    // tom-like FM shimmer
    const idx = 0.6 * Math.exp(-t / 0.25);
    const s = Math.sin(ph + idx * Math.sin(ph * 3.0)) + 0.3 * Math.sin(ph * 2.0 + 0.3) * Math.exp(-t / (decay * 0.5)) + 0.1 * Math.sin(ph * 4.01) * Math.exp(-t / (decay * 0.25));
    mono[i] = s * e * gain;
  }
  mixMono(buf, mono, 1, start, pan);
  // echo taps
  mixMono(buf, mono, 0.28, start + 0.31, pan * -0.6);
  mixMono(buf, mono, 0.13, start + 0.62, pan * 0.7);
}
function reverbMono(buf, delaySec = 0.035, feedback = 0.3, mix = 0.25) {
  for (const c of buf.ch) {
    const d = Math.floor(delaySec * buf.sr), tmp = new Float32Array(c.length);
    for (let i = 0; i < c.length; i++) {
      const delayed = i >= d ? tmp[i - d] : 0;
      tmp[i] = c[i] + delayed * 0.65;
      c[i] = c[i] * (1 - mix) + delayed * feedback;
    }
  }
}
function midi(m) { return 440 * Math.pow(2, (m - 69) / 12); }

// ============================================================================
// AMBIENCE
// ============================================================================
function ambienceBase(buf, { water = 0.5, wind = 0.35, chirp = 0, rain = 0, drone = 0, creak = 0, thunder = 0, horn = 0 }) {
  const sr = buf.sr, n = buf.n;
  for (let c = 0; c < 2; c++) {
    // water lapping
    let wn = noise(buf.seconds, sr);
    wn = onepoleLP(wn, sr, 650); wn = onepoleHP(wn, sr, 120);
    for (let i = 0; i < n; i++) {
      const t = i / sr;
      const lap = 0.35 + 0.34 * Math.pow(0.5 + 0.5 * Math.sin(TAU() * 0.23 * t + c * 1.1 + 0.4), 2.2) + 0.18 * Math.sin(TAU() * 0.13 * t + c * 2.3);
      const small = 0.6 + 0.4 * Math.sin(TAU() * 0.047 * t + c * 0.9 + 1.7);
      buf.ch[c][i] += wn[i] * lap * small * water * 0.55;
    }
    // wind
    let windN = onepoleLP(noise(buf.seconds, sr), sr, 180);
    for (let i = 0; i < n; i++) {
      const t = i / sr;
      const sw = 0.45 + 0.3 * Math.sin(TAU() * 0.052 * t + c * 1.4 + 0.3) + 0.25 * Math.sin(TAU() * 0.089 * t + c * 0.5);
      buf.ch[c][i] += windN[i] * sw * wind * 0.9;
    }
    // low drone (cove)
    if (drone > 0) {
      let ph = 0;
      for (let i = 0; i < n; i++) {
        const t = i / sr;
        const f = 55 + 2.2 * Math.sin(TAU() * 0.05 * t + c * 1.2);
        ph += TAU() * f / sr;
        const sw = 0.55 + 0.45 * Math.sin(TAU() * 0.031 * t + c * 2.0 + 0.2);
        buf.ch[c][i] += (Math.sin(ph) + 0.35 * Math.sin(ph * 2.01)) * sw * drone * 0.12;
      }
    }
  }
  // Crickets: chirp trains placed across both channels
  if (chirp > 0) {
    const kinds = [4400, 4750, 3950, 5200];
    for (let v = 0; v < 6; v++) {
      const baseF = kinds[v % kinds.length] * rr(0.96, 1.04);
      const period = rr(0.36, 0.62); // time between chirps
      const pan = rr(-0.8, 0.8);
      let t = rr(0, period);
      while (t < buf.seconds - 0.2) {
        const pulses = Math.floor(rr(2, 5));
        const gain = rr(0.016, 0.034) * chirp * (v < 3 ? 1 : 0.55);
        for (let p = 0; p < pulses; p++) {
          const pd = rr(0.012, 0.02), pn = Math.ceil(pd * buf.sr), mono = new Float32Array(pn);
          for (let i = 0; i < pn; i++) {
            const u = i / pn, env = Math.sin(Math.PI * u) ** 1.2;
            const f = baseF * (1 - 0.04 * u) + 60 * Math.sin(TAU() * u * 2);
            mono[i] = (Math.sin(TAU() * f * i / buf.sr) + 0.25 * Math.sin(TAU() * f * 2 * i / buf.sr)) * env * gain;
          }
          mixMono(buf, mono, 1, t + p * 0.028, pan);
        }
        t += period * rr(0.85, 1.2);
      }
    }
  }
  // Rain layer
  if (rain > 0) {
    for (let c = 0; c < 2; c++) {
      let rn = onepoleHP(noise(buf.seconds, sr), sr, 1300);
      let body = onepoleLP(onepoleHP(noise(buf.seconds, sr), sr, 300), sr, 1800);
      for (let i = 0; i < n; i++) {
        const t = i / sr;
        const mod = 0.82 + 0.18 * Math.sin(TAU() * 0.11 * t + c * 1.7) * Math.sin(TAU() * 0.037 * t + c);
        buf.ch[c][i] += (rn[i] * 0.35 + body[i] * 0.5) * mod * rain * 0.5;
      }
    }
    // droplets
    let drops = 0;
    while (drops < 260 * rain) {
      const t = rr(0, buf.seconds - 0.1), f = rr(1400, 3400), d = rr(0.015, 0.04);
      addTone(buf, { freq: f, freqEnd: f * 0.55, dur: d, gain: rr(0.008, 0.02), attack: 0.001, decay: d * 0.35, offset: t, pan: rr(-0.9, 0.9), type: 'sine' });
      drops++;
    }
    // distant thunder
    if (thunder > 0) {
      const tt = 9.2, dur = 6.5, sr2 = buf.sr, nn = Math.ceil(dur * sr2);
      let th = onepoleLP(onepoleLP(noise(dur, sr2), sr2, 90), sr2, 70);
      for (let i = 0; i < nn; i++) {
        const t = i / sr2;
        const e = smoothstep(0, 0.9, t) * Math.exp(-t / 1.9) * (0.6 + 0.4 * Math.sin(t * 2.3) * Math.sin(t * 0.9 + 0.6));
        th[i] *= e * thunder * 1.3;
      }
      mixMono(buf, th, 1, tt, -0.2);
    }
  }
  // Occasional wooden creak / mooring knock
  if (creak > 0) {
    for (let k = 0; k < 2; k++) {
      const t0 = 4.2 + k * 8.3 + rr(-0.5, 0.5), dur = 0.5, sr2 = buf.sr, nn = Math.ceil(dur * sr2), mono = new Float32Array(nn);
      let ph = 0, bp = 0;
      for (let i = 0; i < nn; i++) {
        const t = i / sr2, u = i / nn;
        const f = 170 - 60 * u + 25 * Math.sin(TAU() * 7 * t);
        ph += TAU() * f / sr2;
        let sq = Math.sign(Math.sin(ph)) * 0.4 + Math.sin(ph * 2.03) * 0.2;
        sq = onepoleLP([sq], sr2, 750)[0];
        const e = smoothstep(0, 0.07, t) * smoothstep(dur, dur - 0.12, t) * (0.6 + 0.4 * Math.sin(TAU() * 22 * t) ** 2);
        mono[i] = sq * e;
      }
      mixMono(buf, mono, creak * 0.12, t0, rr(-0.6, 0.6));
    }
  }
  // Eerie distant cove horn
  if (horn > 0) {
    for (let k = 0; k < 2; k++) {
      const t0 = 5.2 + k * 10.4, dur = 4.2, sr2 = buf.sr, nn = Math.ceil(dur * sr2), mono = new Float32Array(nn);
      let ph = 0;
      for (let i = 0; i < nn; i++) {
        const t = i / sr2;
        const f = 98 * (1 - 0.02 * smoothstep(0, dur, t)) + 0.6 * Math.sin(TAU() * 4.6 * t);
        ph += TAU() * f / sr2;
        const e = Math.pow(Math.sin(Math.PI * clamp(t / dur, 0, 1)), 1.6);
        const s = Math.sin(ph) + 0.35 * Math.sin(ph * 2) + 0.12 * Math.sin(ph * 3.01);
        mono[i] = s * e;
      }
      mixMono(buf, oneloopLP(mono, sr2, 420), horn * 0.09, t0, -0.25);
      mixMono(buf, oneloopLP(mono, sr2, 300), horn * 0.035, t0 + 0.42, 0.4);
    }
  }
  // Distant owl (two soft hoots)
  function owl(t0, pan, gain) {
    addTone(buf, { freq: 330, freqEnd: 310, dur: 0.32, gain: gain, attack: 0.06, decay: 0.5, offset: t0, pan, type: 'soft' });
    addTone(buf, { freq: 305, freqEnd: 280, dur: 0.5, gain: gain * 0.9, attack: 0.09, decay: 0.6, offset: t0 + 0.6, pan, type: 'soft' });
  }
  if (creak >= 0 && drone < 0.1 && chirp > 0.5) owl(13.4, -0.65, 0.028);
  if (horn > 0) owl(2.2, 0.55, 0.022);
}
function oneloopLP(src, sr, cutoff) {
  const a = 1 - Math.exp(-TAU() * cutoff / sr), out = new Float32Array(src.length); let y = 0;
  for (let i = 0; i < src.length; i++) { y += a * (src[i] - y); out[i] = y; }
  return out;
}
function makeAmb(name, opts, dur = 20, fade = 1.6) {
  const raw = makeBuf(dur + fade + 0.1, 2, 32000);
  ambienceBase(raw, opts);
  reverbTail(raw);
  const loop = makeLoop(raw, dur, fade);
  normalize(loop, 0.62);
  writeWav(name, loop);
}
function reverbTail(buf) {
  // cheap stereo smear for depth
  const sr = buf.sr;
  for (let c = 0; c < 2; c++) {
    for (const [d, g] of [[0.083, 0.22], [0.127, 0.16], [0.211, 0.1]]) {
      const k = Math.floor(d * sr * (c === 0 ? 1 : 1.13)), src = Float32Array.from(buf.ch[c]), dst = buf.ch[c];
      for (let i = k; i < dst.length; i++) dst[i] += src[i - k] * g;
    }
  }
}

// ============================================================================
// MUSIC
// ============================================================================
function makeMusic(name, variant = 'menu') {
  const sr = 32000, bpm = 56, beat = 60 / bpm, bars = 8, barLen = beat * 4, loopLen = barLen * bars;
  const tail = 4.5;
  const buf = makeBuf(loopLen + tail, 2, sr);
  // chord voicings: [bass, ...pad]
  const prog = [
    { bass: 38, pad: [50, 53, 57, 64] },        // Dm add9
    { bass: 34, pad: [46, 50, 53, 57] },        // Bbmaj7
    { bass: 41, pad: [48, 53, 57, 64] },        // Fmaj7
    { bass: 36, pad: [48, 52, 55, 62] },        // C add9
    { bass: 38, pad: [50, 53, 57, 60, 64] },    // Dm9
    { bass: 43, pad: [50, 55, 58, 62] },        // Gm7
    { bass: 34, pad: [46, 53, 57, 62] },        // Bbmaj7
    { bass: 45, pad: [52, 55, 57, 62] },        // A7sus4
  ];
  const melodies = {
    menu: [
      [[0.0, 69], [0.75, 74], [1.5, 77]], [[0.0, 76], [1.0, 74], [1.75, 70]],
      [[0.25, 72], [1.0, 76], [1.5, 81]], [[0.0, 79], [0.75, 76], [1.5, 74]],
      [[0.0, 81], [0.75, 77], [1.5, 74], [2.25, 76]], [[0.0, 74], [1.0, 70], [1.75, 67]],
      [[0.25, 69], [1.0, 74], [1.75, 77]], [[0.0, 76], [0.75, 74], [1.5, 71], [2.25, 69]],
    ],
    play: [
      [[0.0, 69], [1.5, 74]], [[0.5, 70]], [[1.0, 72], [2.0, 76]], [[0.5, 76]],
      [[0.25, 77], [1.75, 74]], [[0.75, 70]], [[0.5, 69], [1.75, 74]], [[0.75, 76], [2.0, 69]],
    ],
  };
  const mel = melodies[variant] || melodies.menu;
  for (let b = 0; b < bars; b++) {
    const ch = prog[b], t0 = b * barLen;
    // sub bass
    addChordPad(buf, [[midi(ch.bass), 1.45, 0.0]], t0, barLen * 0.94, 0.085, 0.9, 1.6);
    // pad chord
    const padNotes = ch.pad.map((m, i) => [midi(m), 1.0 - i * 0.08, (i % 2 ? 0.25 : -0.25)]);
    addChordPad(buf, padNotes, t0 + 0.02, barLen * 0.94, 0.052, 1.5, 1.9);
    // airy high fifth
    addChordPad(buf, [[midi(ch.pad[ch.pad.length - 1] + 12), 0.35, 0.1]], t0 + 0.5, barLen * 0.8, 0.03, 2.2, 2.2);
    // melody
    for (const [bt, m] of mel[b]) {
      const isMenu = variant === 'menu';
      addBellNote(buf, midi(m), t0 + bt * beat, isMenu ? 0.13 : 0.085, isMenu ? 1.9 : 2.3, (m % 3 - 1) * 0.35);
      if (isMenu && rand() < 0.35) addBellNote(buf, midi(m + 12), t0 + (bt + 0.5) * beat, 0.036, 1.4, (rand() * 2 - 1) * 0.5);
    }
    // low soft heartbeat on bar 1 and 3 of play variant
    if (variant === 'play' && b % 2 === 0) addTone(buf, { freq: 55, freqEnd: 42, dur: 1.4, gain: 0.11, attack: 0.02, decay: 0.7, offset: t0, type: 'sine' });
  }
  // loop wrap: fold the tail back over the start
  const out = makeBuf(loopLen, 2, sr);
  for (let c = 0; c < 2; c++) {
    const src = buf.ch[c], dst = out.ch[c];
    for (let i = 0; i < out.n; i++) dst[i] = src[i];
    for (let i = 0; i < buf.n - out.n; i++) dst[i] += src[out.n + i];
  }
  // gentle stereo widening delay & lowpass "air"
  for (let c = 0; c < 2; c++) {
    const k = Math.floor(0.021 * sr);
    const src = Float32Array.from(out.ch[c]);
    for (let i = k; i < out.n; i++) out.ch[c][i] += src[i - k] * (c === 0 ? 0.16 : -0.16);
  }
  normalize(out, variant === 'menu' ? 0.58 : 0.48);
  fadeEdges(out, 3);
  writeWav(name, out);
}

// ============================================================================
// SFX
// ============================================================================
function makeSfx(name, seconds, fn, peak = 0.86) {
  const buf = makeBuf(seconds, 1, 44100);
  fn(buf);
  fadeEdges(buf, 5);
  normalize(buf, peak);
  writeWav(name, buf);
}
function sfxCast(buf) {
  addNoiseBurst(buf, { dur: 0.72, gain: 0.55, attack: 0.09, decay: 0.55, lp: 1800, envFreq: [260, 2600] });
  addNoiseBurst(buf, { dur: 0.2, gain: 0.22, attack: 0.002, decay: 0.05, offset: 0.68, hp: 2200, lp: 5200 });
  addNoiseBurst(buf, { dur: 0.35, gain: 0.2, attack: 0.005, decay: 0.1, offset: 0.42, hp: 1800 });
  for (let i = 0; i < 6; i++) {
    addNoiseBurst(buf, { dur: 0.015, gain: 0.14, attack: 0.001, decay: 0.006, offset: 0.4 + i * 0.045, hp: 3000 });
  }
}
function sfxSplash(buf, big = false) {
  const d = big ? 1.5 : 0.95;
  addNoiseBurst(buf, { dur: d, gain: 0.8, attack: 0.004, decay: big ? 0.36 : 0.22, lp: big ? 1400 : 2200, envFreq: [big ? 5000 : 4000, big ? 800 : 1500] });
  addTone(buf, { freq: big ? 88 : 120, freqEnd: big ? 48 : 70, dur: 0.3, gain: 0.5, attack: 0.004, decay: 0.09, type: 'sine' });
  // bubbly droplets
  const count = big ? 10 : 5;
  for (let i = 0; i < count; i++) {
    const f = rr(320, 900), t0 = rr(0.04, d * 0.55), dd = rr(0.035, 0.07);
    addTone(buf, { freq: f, freqEnd: f * rr(1.3, 1.9), dur: dd, gain: rr(0.05, 0.13), attack: 0.003, decay: dd * 0.5, offset: t0, type: 'sine' });
  }
  addNoiseBurst(buf, { dur: 0.16, gain: 0.2, attack: 0.004, decay: 0.07, offset: 0.05, hp: 2800, lp: 6500 });
}
function sfxBite(buf) {
  // plop
  addTone(buf, { freq: 190, freqEnd: 70, dur: 0.22, gain: 0.5, attack: 0.004, decay: 0.07, type: 'sine' });
  addNoiseBurst(buf, { dur: 0.25, gain: 0.35, attack: 0.003, decay: 0.08, lp: 1800 });
  // alert chime
  addTone(buf, { freq: 1318.5, dur: 0.5, gain: 0.23, attack: 0.004, decay: 0.16, offset: 0.1, type: 'bell' });
  addTone(buf, { freq: 1760, dur: 0.55, gain: 0.2, attack: 0.004, decay: 0.19, offset: 0.22, type: 'bell' });
}
function sfxStrike(buf) {
  addNoiseBurst(buf, { dur: 0.22, gain: 0.45, attack: 0.004, decay: 0.07, envFreq: [1800, 500] });
  addTone(buf, { freq: 120, freqEnd: 55, dur: 0.3, gain: 0.6, attack: 0.003, decay: 0.09, type: 'sine' });
  addTone(buf, { freq: 320, freqEnd: 170, dur: 0.22, gain: 0.16, attack: 0.004, decay: 0.08, offset: 0.03, type: 'tri' });
  addNoiseBurst(buf, { dur: 0.25, gain: 0.2, attack: 0.002, decay: 0.05, offset: 0.08, hp: 2400 });
}
function sfxReelTick(buf) {
  addNoiseBurst(buf, { dur: 0.04, gain: 0.5, attack: 0.0008, decay: 0.009, hp: 2600, lp: 7500 });
  addTone(buf, { freq: 2350, freqEnd: 1900, dur: 0.035, gain: 0.18, attack: 0.001, decay: 0.009, type: 'sine' });
}
function sfxReelDrag(buf) {
  for (let i = 0; i < 2; i++) {
    addNoiseBurst(buf, { dur: 0.055, gain: 0.55, attack: 0.001, decay: 0.018, offset: i * 0.075, hp: 1500, lp: 4800 });
    addTone(buf, { freq: 820 - i * 40, freqEnd: 640, dur: 0.06, gain: 0.3, attack: 0.002, decay: 0.02, offset: i * 0.075, type: 'tri' });
  }
}
function sfxSnap(buf) {
  addNoiseBurst(buf, { dur: 0.09, gain: 0.85, attack: 0.0005, decay: 0.02, hp: 1200, lp: 9000 });
  addTone(buf, { freq: 780, freqEnd: 150, dur: 0.42, gain: 0.3, attack: 0.003, decay: 0.13, type: 'tri' });
  addTone(buf, { freq: 110, freqEnd: 48, dur: 0.35, gain: 0.45, attack: 0.004, decay: 0.1, type: 'sine' });
  addNoiseBurst(buf, { dur: 0.4, gain: 0.14, attack: 0.02, decay: 0.12, offset: 0.05, hp: 2500 });
}
function sfxCatch(buf) {
  const notes = [74, 77, 81, 86, 89, 93];
  notes.forEach((m, i) => {
    addBellNote(buf, midi(m), 0.08 + i * 0.105, 0.22 - i * 0.015, 1.5, (i % 2 ? 0.3 : -0.3));
    addTone(buf, { freq: midi(m + 12), dur: 0.8, gain: 0.045, attack: 0.02, decay: 0.3, offset: 0.1 + i * 0.105, type: 'bell' });
  });
  // warm swell
  addChordPad(buf, [[midi(50), 1.0, -0.2], [midi(57), 0.8, 0.2], [midi(62), 0.7, 0.0], [midi(66), 0.5, 0.1]], 0.25, 1.2, 0.075, 0.35, 1.3);
  // sparkle dust
  for (let i = 0; i < 14; i++) {
    addTone(buf, { freq: rr(2600, 5200), dur: 0.25, gain: rr(0.02, 0.045), attack: 0.002, decay: 0.07, offset: rr(0.2, 1.5), type: 'sine' });
  }
  reverbMono(buf, 0.027, 0.25, 0.2);
}
function sfxQuest(buf) {
  [74, 81, 86, 90].forEach((m, i) => addBellNote(buf, midi(m), 0.02 + i * 0.11, 0.26, 1.0, (i % 2 ? 0.25 : -0.25)));
  addChordPad(buf, [[midi(62), 0.8, 0], [midi(69), 0.6, -0.2], [midi(74), 0.5, 0.2]], 0.05, 0.5, 0.08, 0.08, 0.9);
}
function sfxCoin(buf) {
  addTone(buf, { freq: 1568, dur: 0.18, gain: 0.3, attack: 0.002, decay: 0.06, type: 'bell' });
  addTone(buf, { freq: 2093, dur: 0.3, gain: 0.28, attack: 0.002, decay: 0.1, offset: 0.075, type: 'bell' });
}
function sfxUi(buf) {
  addTone(buf, { freq: 720, freqEnd: 560, dur: 0.06, gain: 0.35, attack: 0.002, decay: 0.018, type: 'sine' });
  addNoiseBurst(buf, { dur: 0.03, gain: 0.15, attack: 0.001, decay: 0.006, hp: 2000 });
}
function sfxFail(buf) {
  addTone(buf, { freq: 220, freqEnd: 196, dur: 0.45, gain: 0.32, attack: 0.02, decay: 0.22, type: 'soft' });
  addTone(buf, { freq: 174.6, freqEnd: 146.8, dur: 0.65, gain: 0.3, attack: 0.03, decay: 0.3, offset: 0.28, type: 'soft' });
}
function sfxJump(buf) {
  addNoiseBurst(buf, { dur: 0.7, gain: 0.55, attack: 0.01, decay: 0.2, envFreq: [900, 3200] });
  addNoiseBurst(buf, { dur: 0.65, gain: 0.7, attack: 0.005, decay: 0.26, offset: 0.22, envFreq: [4200, 900] });
  addTone(buf, { freq: 95, freqEnd: 52, dur: 0.3, gain: 0.45, attack: 0.005, decay: 0.09, offset: 0.22, type: 'sine' });
  for (let i = 0; i < 6; i++) { const f = rr(350, 900), t0 = 0.26 + rr(0, 0.35); addTone(buf, { freq: f, freqEnd: f * 1.5, dur: 0.06, gain: 0.08, attack: 0.003, decay: 0.025, offset: t0, type: 'sine' }); }
}
function sfxRipple(buf) {
  addTone(buf, { freq: 420, freqEnd: 160, dur: 0.16, gain: 0.35, attack: 0.003, decay: 0.05, type: 'sine' });
  addNoiseBurst(buf, { dur: 0.25, gain: 0.16, attack: 0.005, decay: 0.08, lp: 1500 });
}
function sfxLevelUp(buf) {
  [62, 69, 74, 77, 81, 86].forEach((m, i) => addBellNote(buf, midi(m), i * 0.09, 0.22, 1.5, (i % 2 ? 0.3 : -0.3)));
  addChordPad(buf, [[midi(50), 1, 0], [midi(62), 0.7, -0.25], [midi(66), 0.6, 0.25], [midi(69), 0.6, 0]], 0.1, 1.2, 0.07, 0.3, 1.5);
  reverbMono(buf, 0.031, 0.25, 0.18);
}

// ---------- run ----------
console.log('Generating audio into', OUT);
makeAmb('amb_pinewood.wav', { water: 0.55, wind: 0.32, chirp: 1.0, rain: 0.0, drone: 0.0, creak: 0.3, thunder: 0, horn: 0 });
makeAmb('amb_mistcove.wav', { water: 0.45, wind: 0.42, chirp: 0.35, rain: 0.0, drone: 0.75, creak: 0.0, thunder: 0, horn: 1.0 });
makeAmb('amb_emberpier.wav', { water: 0.5, wind: 0.4, chirp: 0.07, rain: 1.0, drone: 0.1, creak: 0.8, thunder: 0.85, horn: 0 });
makeMusic('music_menu.wav', 'menu');
makeMusic('music_play.wav', 'play');
makeSfx('sfx_cast.wav', 0.95, sfxCast, 0.8);
makeSfx('sfx_splash.wav', 1.0, (b) => sfxSplash(b, false), 0.85);
makeSfx('sfx_splash_big.wav', 1.6, (b) => sfxSplash(b, true), 0.9);
makeSfx('sfx_bite.wav', 0.95, sfxBite, 0.85);
makeSfx('sfx_strike.wav', 0.55, sfxStrike, 0.85);
makeSfx('sfx_reel_tick.wav', 0.055, sfxReelTick, 0.8);
makeSfx('sfx_reel_drag.wav', 0.2, sfxReelDrag, 0.85);
makeSfx('sfx_line_snap.wav', 0.7, sfxSnap, 0.9);
makeSfx('sfx_catch.wav', 3.2, sfxCatch, 0.78);
makeSfx('sfx_quest.wav', 1.5, sfxQuest, 0.8);
makeSfx('sfx_coin.wav', 0.45, sfxCoin, 0.75);
makeSfx('sfx_ui.wav', 0.09, sfxUi, 0.6);
makeSfx('sfx_fail.wav', 1.15, sfxFail, 0.75);
makeSfx('sfx_jump.wav', 1.15, sfxJump, 0.85);
makeSfx('sfx_ripple.wav', 0.55, sfxRipple, 0.65);
makeSfx('sfx_levelup.wav', 2.1, sfxLevelUp, 0.8);
console.log('done');
