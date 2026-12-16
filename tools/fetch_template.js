// Downloads just the Windows x86_64 release template out of the official Godot 4.8 template archive
// using HTTP Range requests (instead of pulling the whole 1.35 GB archive).
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const os = require('os');

async function fetchRange(url, start, end, tries = 5) {
  let lastErr;
  for (let t = 0; t < tries; t++) {
    try {
      const res = await fetch(url, { headers: { Range: `bytes=${start}-${end}` } });
      if (res.status !== 206 && res.status !== 200) throw new Error('HTTP ' + res.status);
      const buf = Buffer.from(await res.arrayBuffer());
      if (buf.length !== end - start + 1) throw new Error(`short read ${buf.length}/${end - start + 1}`);
      return buf;
    } catch (e) { lastErr = e; console.log('retry', t + 1, e.message); }
  }
  throw lastErr;
}

async function main() {
  const meta = JSON.parse(fs.readFileSync(path.join(__dirname, 'tpl_entries.json'), 'utf8'));
  const entry = meta.entries.find(e => e.name === 'templates/windows_release_x86_64.exe');
  if (!entry) throw new Error('template entry missing');
  const url = meta.finalUrl;
  // Local file header
  const lh = await fetchRange(url, entry.localOffset, entry.localOffset + 29);
  const nameLen = lh.readUInt16LE(26), extraLen = lh.readUInt16LE(28);
  const dataStart = entry.localOffset + 30 + nameLen + extraLen;
  const dataEnd = dataStart + entry.compSize - 1;
  console.log('compressed', (entry.compSize / 1048576).toFixed(1), 'MB, fetching in 6 parallel chunks...');
  const chunks = 6;
  const per = Math.ceil(entry.compSize / chunks);
  const t0 = Date.now();
  const parts = await Promise.all(Array.from({ length: chunks }, (_, i) => {
    const s = dataStart + i * per, e = Math.min(dataEnd, s + per - 1);
    return fetchRange(url, s, e).then(b => { console.log('chunk', i, 'done', (b.length / 1048576).toFixed(1), 'MB'); return b; });
  }));
  const comp = Buffer.concat(parts);
  console.log('downloaded in', ((Date.now() - t0) / 1000).toFixed(1), 's');
  const exe = zlib.inflateRawSync(comp);
  console.log('inflated', (exe.length / 1048576).toFixed(1), 'MB; expected', (entry.uncompSize / 1048576).toFixed(1));
  const dir = path.join(process.env.APPDATA, 'Godot', 'export_templates', '4.8.stable');
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, 'windows_release_x86_64.exe'), exe);
  fs.writeFileSync(path.join(dir, 'version.txt'), '4.8.stable\n');
  console.log('installed to', dir);
}
main().catch(e => { console.error(e); process.exit(1); });
