(function(){
  "use strict";

  const DATA = window.MF_DATA;
  if (!DATA){ console.error("MF_DATA не загружен"); return; }

  const $ = (s, r) => (r || document).querySelector(s);
  const $$ = (s, r) => Array.from((r || document).querySelectorAll(s));
  const reduced = !!(window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches);

  const RAR = DATA.rarities;
  const RORDER = DATA.rarity_order;
  const FISH = DATA.fish;
  const FISH_BY_ID = new Map(FISH.map(f => [f.id, f]));
  const LOC_BY_ID = new Map(DATA.locations.map(l => [l.id, l]));
  const BAIT_BY_ID = new Map(DATA.baits.map(b => [b.id, b]));
  const esc = (s) => String(s == null ? "" : s).replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;","\"":"&quot;","'":"&#39;"}[c]));
  const fmtNum = (v) => { const n = Math.round(v * 100) / 100; return String(n).replace(".", ","); };
  const fmtPrice = (v) => Math.round(v).toLocaleString("ru-RU");
  const pad2 = (n) => String(n).padStart(2, "0");
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

  /* ============================================================
     Night sky: stars, shooting stars, fireflies
  ============================================================ */
  (function sky(){
    const canvas = $("#sky");
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    let W = 0, H = 0, stars = [], flies = [], shooting = null, lastShot = 0, dpr = 1;

    function resize(){
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      W = window.innerWidth; H = window.innerHeight;
      canvas.width = Math.floor(W * dpr); canvas.height = Math.floor(H * dpr);
      canvas.style.width = W + "px"; canvas.style.height = H + "px";
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const count = Math.min(170, Math.floor(W * H / 9000));
      stars = Array.from({length: count}, () => ({
        x: Math.random() * W, y: Math.random() * H * 0.92,
        r: Math.random() * 1.4 + 0.3, a: Math.random() * 0.75 + 0.15,
        sp: Math.random() * 0.02 + 0.004, ph: Math.random() * Math.PI * 2
      }));
      flies = Array.from({length: Math.min(26, Math.floor(W / 60))}, () => ({
        x: Math.random() * W, y: H * (0.45 + Math.random() * 0.5),
        r: Math.random() * 2.1 + 1, vx: (Math.random() - 0.5) * 0.22,
        vy: -(Math.random() * 0.18 + 0.04), ph: Math.random() * Math.PI * 2,
        hue: Math.random() > 0.3 ? "244,197,106" : "127,224,180"
      }));
    }

    function drawStatic(){
      ctx.clearRect(0, 0, W, H);
      for (const s of stars){
        ctx.globalAlpha = s.a * 0.8; ctx.fillStyle = "#dfe9ff";
        ctx.beginPath(); ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2); ctx.fill();
      }
      ctx.globalAlpha = 1;
    }

    function draw(t){
      ctx.clearRect(0, 0, W, H);
      for (const s of stars){
        const tw = s.a * (0.62 + 0.38 * Math.sin(t * s.sp + s.ph));
        ctx.globalAlpha = tw; ctx.fillStyle = "#dfe9ff";
        ctx.beginPath(); ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2); ctx.fill();
      }
      for (const f of flies){
        f.x += f.vx + Math.sin(t * 0.0007 + f.ph) * 0.12;
        f.y += f.vy; f.ph += 0.015;
        if (f.y < H * 0.35){ f.y = H * 1.02; f.x = Math.random() * W; }
        if (f.x < -20) f.x = W + 20;
        if (f.x > W + 20) f.x = -20;
        const glow = 0.35 + 0.35 * Math.sin(f.ph);
        const g = ctx.createRadialGradient(f.x, f.y, 0, f.x, f.y, f.r * 7);
        g.addColorStop(0, "rgba(" + f.hue + "," + (glow * 0.95) + ")");
        g.addColorStop(1, "rgba(" + f.hue + ",0)");
        ctx.globalAlpha = 1; ctx.fillStyle = g;
        ctx.beginPath(); ctx.arc(f.x, f.y, f.r * 7, 0, Math.PI * 2); ctx.fill();
      }
      if (!shooting && t - lastShot > 6500 && Math.random() < 0.012){
        shooting = {x: Math.random() * W * 0.7 + W * 0.2, y: Math.random() * H * 0.25 + 20, len: 130 + Math.random() * 90, life: 0, speed: 9 + Math.random() * 5};
        lastShot = t;
      }
      if (shooting){
        shooting.life += 1; shooting.x -= shooting.speed * 1.5; shooting.y += shooting.speed * 0.72;
        const alpha = Math.max(0, 1 - shooting.life / (shooting.len / shooting.speed));
        const grad = ctx.createLinearGradient(shooting.x, shooting.y, shooting.x + shooting.len * 0.8, shooting.y - shooting.len * 0.38);
        grad.addColorStop(0, "rgba(255,240,205," + alpha + ")");
        grad.addColorStop(1, "rgba(255,240,205,0)");
        ctx.globalAlpha = 1; ctx.strokeStyle = grad; ctx.lineWidth = 1.7; ctx.lineCap = "round";
        ctx.beginPath(); ctx.moveTo(shooting.x, shooting.y); ctx.lineTo(shooting.x + shooting.len * 0.8, shooting.y - shooting.len * 0.38); ctx.stroke();
        if (alpha <= 0) shooting = null;
      }
      ctx.globalAlpha = 1;
      requestAnimationFrame(draw);
    }

    resize();
    addEventListener("resize", () => { resize(); if (reduced) drawStatic(); });
    if (reduced) drawStatic(); else requestAnimationFrame(draw);
  })();

  /* ============================================================
     Navigation, scroll progress, back-to-top, active link
  ============================================================ */
  (function navigation(){
    const nav = $("#nav"), bar = $("#scrollbar"), toTop = $("#toTop"), burger = $("#burger");
    const links = $$("#navLinks a");
    const sectionIds = links.map(a => a.getAttribute("href").slice(1));
    let ticking = false;

    function update(){
      ticking = false;
      const y = window.scrollY || window.pageYOffset;
      const max = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
      if (bar) bar.style.transform = "scaleX(" + clamp(y / max, 0, 1).toFixed(4) + ")";
      if (nav) nav.classList.toggle("scrolled", y > 30);
      if (toTop) toTop.classList.toggle("show", y > 700);
      let current = "";
      for (const id of sectionIds){
        const el = document.getElementById(id);
        if (el && el.getBoundingClientRect().top <= 180) current = id;
      }
      links.forEach(a => a.classList.toggle("active", a.getAttribute("href") === "#" + current));
    }
    function onScroll(){ if (!ticking){ ticking = true; requestAnimationFrame(update); } }
    addEventListener("scroll", onScroll, {passive:true});
    addEventListener("resize", onScroll);
    update();

    if (toTop) toTop.addEventListener("click", () => window.scrollTo({top: 0, behavior: reduced ? "auto" : "smooth"}));

    function closeMenu(){
      if (!nav) return;
      nav.classList.remove("open");
      if (burger) { burger.setAttribute("aria-expanded", "false"); burger.setAttribute("aria-label", "Открыть меню"); }
    }
    if (burger && nav){
      burger.addEventListener("click", (e) => {
        e.stopPropagation();
        const open = nav.classList.toggle("open");
        burger.setAttribute("aria-expanded", open ? "true" : "false");
        burger.setAttribute("aria-label", open ? "Закрыть меню" : "Открыть меню");
      });
      links.forEach(a => a.addEventListener("click", closeMenu));
      document.addEventListener("click", (e) => { if (nav.classList.contains("open") && !nav.contains(e.target)) closeMenu(); });
    }
    return {closeMenu};
  })();

  /* ============================================================
     Hero parallax
  ============================================================ */
  (function parallax(){
    const heroBg = $("#heroBg");
    if (!heroBg || reduced) return;
    let px = 0, py = 0, tx = 0, ty = 0;
    addEventListener("pointermove", (e) => {
      if (e.pointerType === "touch") return;
      tx = (e.clientX / window.innerWidth - 0.5) * -14;
      ty = (e.clientY / window.innerHeight - 0.5) * -10;
    }, {passive:true});
    (function loop(){
      px += (tx - px) * 0.06; py += (ty - py) * 0.06;
      heroBg.style.setProperty("--px", px.toFixed(2) + "px");
      heroBg.style.setProperty("--py", py.toFixed(2) + "px");
      requestAnimationFrame(loop);
    })();
  })();

  /* ============================================================
     Reveal on scroll + count-up stats
  ============================================================ */
  (function reveal(){
    const els = $$(".reveal");
    if (!("IntersectionObserver" in window) || reduced){
      els.forEach(el => el.classList.add("in"));
      return;
    }
    const io = new IntersectionObserver((entries) => {
      for (const en of entries){
        if (en.isIntersecting){ en.target.classList.add("in"); io.unobserve(en.target); }
      }
    }, {threshold: 0.1, rootMargin: "0px 0px -6% 0px"});
    els.forEach(el => { if (!el.classList.contains("in")) io.observe(el); });

    const counters = $$("[data-count]");
    const cio = new IntersectionObserver((entries) => {
      for (const en of entries){
        if (!en.isIntersecting) continue;
        const el = en.target; cio.unobserve(el);
        const target = parseInt(el.dataset.count, 10);
        const start = performance.now(), dur = 1300;
        (function tick(now){
          const p = Math.min(1, (now - start) / dur);
          const eased = 1 - Math.pow(1 - p, 3);
          el.textContent = Math.round(target * eased);
          if (p < 1) requestAnimationFrame(tick);
        })(start);
      }
    }, {threshold: 0.5});
    counters.forEach(c => cio.observe(c));
  })();

  /* ============================================================
     Ticker
  ============================================================ */
  (function ticker(){
    const track = $("#tickerTrack");
    if (track) track.innerHTML += track.innerHTML;
  })();

  /* ============================================================
     Hero toasts (max 2 visible, 3 seconds each)
  ============================================================ */
  (function toasts(){
    const zone = $("#toastZone");
    if (!zone) return;
    const data = [
      {t:"С возвращением на причал", s:"Озеро хранило ваше место тёплым.", gold:false, icon:"i-moon"},
      {t:"Клюёт! Не зевайте", s:"Поплавок ушёл под воду — подсекайте.", gold:true, icon:"i-fish"},
      {t:"Новая запись: Речной окунь", s:"670 г · 35 см · +27 XP", gold:true, icon:"i-star"},
      {t:"Тихая ночь · ясно", s:"Отличное время для первого заброса.", gold:false, icon:"i-moon"},
      {t:"Заказ выполнен: Первая рябь", s:"+70 монет · +45 XP", gold:true, icon:"i-book"}
    ];
    let step = 0;
    function spawn(i){
      const d = data[i % data.length];
      while (zone.children.length >= 2){
        const old = zone.firstElementChild;
        old.classList.add("out");
        setTimeout(() => old.remove(), 420);
        break;
      }
      const el = document.createElement("div");
      el.className = "toast" + (d.gold ? " gold" : "");
      el.innerHTML = '<span class="ticon"><svg><use href="#' + d.icon + '"/></svg></span><div><b>' + d.t + '</b><span>' + d.s + '</span></div>';
      zone.appendChild(el);
      setTimeout(() => {
        if (!el.isConnected) return;
        el.classList.add("out");
        setTimeout(() => el.remove(), 420);
      }, 3000);
    }
    spawn(0);
    if (!reduced) setInterval(() => { step++; spawn(step); }, 3300);
    const btn = $("#demoInvBtn");
    if (btn) btn.addEventListener("click", () => {
      while (zone.children.length >= 2){ const old = zone.firstElementChild; old.classList.add("out"); old.remove(); }
      const el = document.createElement("div");
      el.className = "toast gold";
      el.innerHTML = '<span class="ticon"><svg><use href="#i-rod"/></svg></span><div><b>Инвентарь [I]</b><span>Удочки · Наживки · Снаряжение · Садок</span></div>';
      zone.appendChild(el);
      setTimeout(() => { if (!el.isConnected) return; el.classList.add("out"); setTimeout(() => el.remove(), 420); }, 3000);
    });
  })();

  /* ============================================================
     Fishing simulator (4 steps)
  ============================================================ */
  (function simulator(){
    const sim = $("#sim");
    if (!sim) return;
    const steps = $$("#simSteps .step");
    const phase = $("#simPhase"), title = $("#simTitle"), text = $("#simText"), tag = $("#simTag");
    const data = [
      {n:"Шаг 01", t:"Заброс", tag:"Зажмите ЛКМ", d:"Прицельтесь мышью, зажмите ЛКМ и отпустите в нужный момент — дальность зависит от силы и удочки."},
      {n:"Шаг 02", t:"Ожидание", tag:"Поплавок на воде", d:"Светящийся поплавок покачивается на воде. Меняйте наживку колесом мыши, клавишей Q или цифрами 1–0."},
      {n:"Шаг 03", t:"Подсечка", tag:"КЛЮЁТ!", d:"Поплавок уходит под воду — не зевайте! Нажмите ЛКМ или пробел, чтобы подсечь рыбу."},
      {n:"Шаг 04", t:"Вываживание", tag:"Вываживайте!", d:"Подматывайте, когда рыба устала, и отпускайте катушку, когда леска звенит на красной зоне или рыба уходит в рывок."}
    ];
    let cur = 0, auto = !reduced, visible = false, timer = null;
    function setStep(i){
      cur = (i + 4) % 4;
      sim.dataset.step = String(cur + 1);
      const d = data[cur];
      phase.textContent = d.n; title.textContent = d.t; text.textContent = d.d; tag.textContent = d.tag;
      steps.forEach((b, k) => b.classList.toggle("active", k === cur));
    }
    steps.forEach((b, k) => b.addEventListener("click", () => { auto = false; setStep(k); }));
    if ("IntersectionObserver" in window){
      const io = new IntersectionObserver((en) => { visible = en[0].isIntersecting; }, {threshold: 0.3});
      io.observe(sim);
    } else visible = true;
    timer = setInterval(() => { if (auto && visible && !document.hidden) setStep(cur + 1); }, 3800);
    setStep(0);
  })();

  /* ============================================================
     Locations explorer
  ============================================================ */
  const MOON_X = {pinewood:"64%", mistcove:"72%", emberpier:"40%", sunken:"38%", swamp:"56%", fjord:"30%", lighthouse:"68%", caves:"58%", frozen:"70%", abyss:"22%"};
  let openFishExternal = null;
  (function locations(){
    const scene = $("#locScene"), tabs = $("#locTabs"), panel = $("#locPanel"), chips = $("#locFish");
    if (!scene || !tabs) return;
    const L = DATA.locations;
    let idx = 0, paused = false, visible = false;

    function fmtHour(h){
      h = ((h % 24) + 24) % 24;
      const hh = Math.floor(h), mm = Math.round((h - hh) * 60);
      return pad2(mm === 60 ? hh + 1 : hh) + ":" + pad2(mm === 60 ? 0 : mm);
    }
    function apply(i){
      idx = (i + L.length) % L.length;
      const l = L[idx];
      const st = scene.style;
      st.setProperty("--sky-top", l.sky_top); st.setProperty("--sky-horizon", l.sky_horizon); st.setProperty("--sky-glow", l.sky_glow);
      st.setProperty("--water-deep", l.water_deep); st.setProperty("--water-shallow", l.water_shallow); st.setProperty("--water-sky", l.water_sky);
      st.setProperty("--accent", l.accent); st.setProperty("--aurora-a", l.aurora_a); st.setProperty("--aurora-b", l.aurora_b);
      st.setProperty("--aurora-op", String(l.aurora)); st.setProperty("--moon-x", MOON_X[l.id] || "60%");
      scene.className = "scene " + (l.rain >= 0.6 ? "fx-rain" : l.id === "frozen" ? "fx-snow" : "fx-sparks");
      scene.setAttribute("aria-label", "Пейзаж локации " + l.name);
      if (panel) panel.style.setProperty("--loc-accent", l.accent);
      $("#locSceneName").textContent = l.name;
      $("#locSceneWeather").textContent = l.weather + " · " + l.temp;
      $("#locWeather").textContent = l.weather;
      $("#locName").textContent = l.name;
      $("#locTagline").textContent = "«" + l.tagline + "»";
      $("#locDesc").textContent = l.desc;
      $("#locTemp").textContent = l.temp;
      $("#locHour").textContent = fmtHour(l.start_hour);
      $("#locCount").textContent = String(l.native.length);
      chips.innerHTML = l.native.map(id => {
        const f = FISH_BY_ID.get(id); if (!f) return "";
        const r = RAR[f.rarity];
        return '<button class="fish-chip" type="button" data-fish="' + esc(id) + '" style="--rc:' + r.color + '" title="' + esc(f.name) + ' — открыть карточку"><i></i>' + esc(f.name) + '</button>';
      }).join("");
      $$(".loc-tab", tabs).forEach((b, k) => {
        const on = k === idx;
        b.classList.toggle("active", on);
        b.setAttribute("aria-selected", on ? "true" : "false");
        b.tabIndex = on ? 0 : -1;
      });
    }
    L.forEach((l, i) => {
      const b = document.createElement("button");
      b.type = "button"; b.className = "loc-tab"; b.setAttribute("role", "tab");
      b.style.setProperty("--sw", l.accent);
      b.setAttribute("aria-selected", "false");
      b.innerHTML = '<span class="swatch"></span><span>' + esc(l.name) + '</span><span class="idx">' + pad2(i + 1) + '</span>';
      b.addEventListener("click", () => { paused = true; apply(i); });
      tabs.appendChild(b);
    });
    tabs.addEventListener("keydown", (e) => {
      if (e.key !== "ArrowRight" && e.key !== "ArrowLeft") return;
      e.preventDefault();
      paused = true;
      apply(idx + (e.key === "ArrowRight" ? 1 : -1));
      const active = tabs.querySelectorAll(".loc-tab")[idx]; if (active) active.focus();
    });
    chips.addEventListener("click", (e) => {
      const b = e.target.closest(".fish-chip"); if (!b || !openFishExternal) return;
      openFishExternal(b.dataset.fish, L[idx].native, b);
    });
    apply(0);
    if (!("IntersectionObserver" in window)) visible = true;
    else new IntersectionObserver((en) => { visible = en[0].isIntersecting; }, {threshold: 0.15}).observe(scene);
    const layout = $(".loc-layout");
    if (layout){
      layout.addEventListener("pointerenter", () => paused = true);
      layout.addEventListener("pointerleave", () => paused = false);
      layout.addEventListener("focusin", () => paused = true);
      layout.addEventListener("focusout", () => paused = false);
    }
    if (!reduced) setInterval(() => { if (!paused && visible && !document.hidden) apply(idx + 1); }, 6000);
  })();

  /* ============================================================
     Fish encyclopedia
  ============================================================ */
  (function fishBook(){
    const grid = $("#fishGrid"), countEl = $("#fishCount"), moreBtn = $("#fishMore");
    const search = $("#fishSearch"), locSel = $("#locFilter"), sortSel = $("#fishSort"), chipsEl = $("#rarityChips");
    if (!grid) return;
    const MAXES = {fight:0, speed:0, stamina:0, jump:0};
    FISH.forEach(f => { for (const k in MAXES) MAXES[k] = Math.max(MAXES[k], f[k]); });

    const state = {rarity:"all", loc:"all", q:"", sort:"rarity", limit:12, list:[]};

    // Location filter options
    DATA.locations.forEach(l => {
      const o = document.createElement("option"); o.value = l.id;
      o.textContent = l.name + " (" + l.native.length + ")";
      locSel.appendChild(o);
    });

    // Rarity chips
    function buildChips(){
      const items = [{id:"all", name:"Все", color:"#F4C56A", n:FISH.length}].concat(RORDER.map(r => ({id:r, name:RAR[r].name, color:RAR[r].color, n:FISH.filter(f => f.rarity === r).length})));
      chipsEl.innerHTML = items.map(it => '<button class="fchip' + (it.id === state.rarity ? " active" : "") + '" type="button" data-rarity="' + it.id + '" style="--rc:' + it.color + '" aria-pressed="' + (it.id === state.rarity) + '"><i></i>' + esc(it.name) + ' <small>' + it.n + '</small></button>').join("");
    }
    chipsEl.addEventListener("click", (e) => {
      const b = e.target.closest(".fchip"); if (!b) return;
      state.rarity = b.dataset.rarity; state.limit = 12;
      $$(".fchip", chipsEl).forEach(c => { const on = c === b; c.classList.toggle("active", on); c.setAttribute("aria-pressed", on ? "true" : "false"); });
      render(true);
    });

    function iconFor(f){ return "fish-" + (f.shape || "stream"); }
    function filtered(){
      const q = state.q.trim().toLowerCase();
      let arr = FISH.filter(f => {
        if (state.rarity !== "all" && f.rarity !== state.rarity) return false;
        if (state.loc !== "all" && f.locations.indexOf(state.loc) < 0) return false;
        if (q && !(f.name.toLowerCase().includes(q) || f.latin.toLowerCase().includes(q) || f.name_en.toLowerCase().includes(q))) return false;
        return true;
      });
      const tier = (f) => RAR[f.rarity].tier;
      if (state.sort === "rarity") arr.sort((a, b) => tier(b) - tier(a) || b.max_kg - a.max_kg);
      else if (state.sort === "rarityAsc") arr.sort((a, b) => tier(a) - tier(b) || a.max_kg - b.max_kg);
      else if (state.sort === "weight") arr.sort((a, b) => b.max_kg - a.max_kg);
      else if (state.sort === "value") arr.sort((a, b) => b.value - a.value);
      else if (state.sort === "name") arr.sort((a, b) => a.name.localeCompare(b.name, "ru"));
      return arr;
    }

    function cardHtml(f){
      const r = RAR[f.rarity];
      return '<article class="fish-card" style="--rc:' + r.color + '" tabindex="0" role="button" data-fish="' + esc(f.id) + '" aria-label="' + esc(f.name) + ', ' + esc(r.name) + ' — открыть подробную карточку">' +
        '<div class="fc-art"><svg class="fish-svg" viewBox="0 0 240 100" aria-hidden="true"><use href="#' + iconFor(f) + '"/></svg></div>' +
        '<span class="fc-rarity"><i></i>' + esc(r.name) + '</span>' +
        '<h3>' + esc(f.name) + '</h3>' +
        '<p class="fc-latin">' + esc(f.latin) + '</p>' +
        '<div class="fc-meta"><span><b>' + fmtNum(f.min_kg) + '–' + fmtNum(f.max_kg) + '</b> кг</span><span><b>' + fmtPrice(f.value) + '</b> монет</span></div>' +
        '<div class="fc-foot"><span>' + f.locations.length + ' лок. · ' + f.baits.length + ' нажив.</span><span class="more">Подробнее</span></div>' +
      '</article>';
    }

    function render(reset){
      const arr = filtered();
      state.list = arr;
      const shown = arr.slice(0, state.limit);
      if (reset) grid.innerHTML = shown.map(cardHtml).join("");
      else grid.insertAdjacentHTML("beforeend", shown.slice(grid.children.length).map(cardHtml).join(""));
      const total = FISH.length;
      let active = [];
      if (state.rarity !== "all") active.push(RAR[state.rarity].name.toLowerCase());
      if (state.loc !== "all") active.push("локация «" + LOC_BY_ID.get(state.loc).name + "»");
      if (state.q.trim()) active.push("поиск «" + esc(state.q.trim()) + "»");
      countEl.innerHTML = arr.length
        ? 'Найдено: <b>' + arr.length + '</b> из ' + total + ' видов' + (active.length ? ' · фильтр: ' + active.join(", ") : "")
        : 'По запросу ничего не нашлось. Попробуйте изменить фильтры.';
      if (!arr.length){
        grid.innerHTML = '<div class="empty" style="grid-column:1/-1">Такая рыба ещё не попадалась на глаза. Сбросьте фильтры или поищите другое название.</div>';
      }
      // staggered entrance
      Array.from(grid.children).forEach((el, k) => {
        if (el.classList.contains("in")) return;
        const delay = reduced ? 0 : Math.min(k, state.limit) * 28 + (reset ? 0 : 60);
        setTimeout(() => el.classList.add("in"), delay + 20);
      });
      moreBtn.style.display = arr.length > state.limit ? "" : "none";
      moreBtn.textContent = "Показать ещё " + Math.max(0, Math.min(12, arr.length - state.limit)) + " из " + Math.max(0, arr.length - state.limit);
    }

    grid.addEventListener("click", (e) => {
      const c = e.target.closest(".fish-card"); if (!c) return;
      if (openFishExternal) openFishExternal(c.dataset.fish, state.list, c);
    });
    grid.addEventListener("keydown", (e) => {
      if (e.key !== "Enter" && e.key !== " ") return;
      const c = e.target.closest(".fish-card"); if (!c) return;
      e.preventDefault();
      if (openFishExternal) openFishExternal(c.dataset.fish, state.list, c);
    });
    moreBtn.addEventListener("click", () => { state.limit += 12; render(false); });
    let deb = null;
    search.addEventListener("input", () => {
      clearTimeout(deb);
      deb = setTimeout(() => { state.q = search.value; state.limit = 12; render(true); }, 110);
    });
    locSel.addEventListener("change", () => { state.loc = locSel.value; state.limit = 12; render(true); });
    sortSel.addEventListener("change", () => { state.sort = sortSel.value; state.limit = 12; render(true); });

    buildChips();
    render(true);
  })();

  /* ============================================================
     Fish modal
  ============================================================ */
  (function fishModal(){
    const modal = $("#fishModal");
    if (!modal || !$("#fishGrid")) return;
    const art = $("#fmArt"), use = $("#fmUse");
    const MAXES = {fight:0, speed:0, stamina:0, jump:0};
    FISH.forEach(f => { for (const k in MAXES) MAXES[k] = Math.max(MAXES[k], f[k]); });
    let list = [], index = 0, lastFocus = null;

    function populate(id){
      const f = FISH_BY_ID.get(id); if (!f) return;
      const r = RAR[f.rarity];
      art.style.setProperty("--rc", r.color);
      const card = art.closest(".modal-card");
      if (card) card.style.setProperty("--rc", r.color);
      use.setAttribute("href", "#fish-" + (f.shape || "stream"));
      $("#fmRarity").style.setProperty("--rc", r.color);
      $("#fmRarity").querySelector("span").textContent = r.name;
      $("#fmLatin").textContent = f.latin;
      $("#fmName").textContent = f.name;
      $("#fmEn").textContent = f.name_en;
      $("#fmDesc").textContent = f.desc;
      $("#fmWeight").textContent = fmtNum(f.min_kg) + "–" + fmtNum(f.max_kg) + " кг";
      $("#fmLength").textContent = fmtNum(f.min_cm) + "–" + fmtNum(f.max_cm) + " см";
      $("#fmValue").textContent = fmtPrice(f.value);
      $("#fmLocs").textContent = String(f.locations.length);
      const stats = [["Fight", f.fight], ["Speed", f.speed], ["Stamina", f.stamina], ["Jump", f.jump]];
      stats.forEach(([k, v]) => {
        const pct = v / MAXES[k.toLowerCase()] * 100;
        $("#fm" + k + "Bar").style.width = clamp(pct, 5, 100).toFixed(1) + "%";
        $("#fm" + k).textContent = fmtNum(v);
      });
      $("#fmLocations").innerHTML = f.locations.map(lid => {
        const l = LOC_BY_ID.get(lid); if (!l) return "";
        return '<span class="fm-chip" style="--cc:' + l.accent + '"><i></i>' + esc(l.name) + '</span>';
      }).join("");
      $("#fmBaits").innerHTML = f.baits.map(bid => {
        const b = BAIT_BY_ID.get(bid); if (!b) return "";
        return '<span class="fm-chip" style="--cc:' + b.color + '"><i></i>' + esc(b.name) + (b.infinite ? ' <small>∞</small>' : '') + '</span>';
      }).join("");
      $("#fmHint").textContent = f.hint;
      const pos = $("#fmPos");
      if (list.length > 1) pos.textContent = "Рыба " + (index + 1) + " из " + list.length + " в текущей подборке";
      else pos.textContent = "В журнале озера Ноктюрн";
      const single = list.length < 2;
      $("#fmPrev").style.display = single ? "none" : "";
      $("#fmNext").style.display = single ? "none" : "";
      $("#fmPrev").textContent = "← Предыдущая";
      $("#fmNext").textContent = "Следующая →";
    }
    function open(id, ids, focusEl){
      if (!FISH_BY_ID.has(id)) return;
      list = (ids && ids.length && ids.indexOf(id) >= 0) ? ids.slice() : [id];
      index = list.indexOf(id);
      lastFocus = focusEl || document.activeElement;
      populate(id);
      modal.classList.add("open");
      modal.setAttribute("aria-hidden", "false");
      document.body.classList.add("modal-open");
      const closeBtn = modal.querySelector(".modal-close");
      if (closeBtn) setTimeout(() => closeBtn.focus({preventScroll:true}), 60);
    }
    function close(){
      modal.classList.remove("open");
      modal.setAttribute("aria-hidden", "true");
      if (!document.querySelector(".lightbox.open")) document.body.classList.remove("modal-open");
      if (lastFocus && lastFocus.focus) { try { lastFocus.focus({preventScroll:true}); } catch (e){} }
    }
    function step(d){
      if (list.length < 2) return;
      index = (index + d + list.length) % list.length;
      populate(list[index]);
    }
    modal.addEventListener("click", (e) => {
      if (e.target.closest("[data-close]")) close();
    });
    $("#fmPrev").addEventListener("click", () => step(-1));
    $("#fmNext").addEventListener("click", () => step(1));
    openFishExternal = open;

    document.addEventListener("keydown", (e) => {
      if (modal.classList.contains("open")){
        if (e.key === "Escape"){ e.preventDefault(); close(); }
        else if (e.key === "ArrowLeft"){ e.preventDefault(); step(-1); }
        else if (e.key === "ArrowRight"){ e.preventDefault(); step(1); }
      }
    });
    window.__mfModalOpen = () => modal.classList.contains("open");
  })();

  /* ============================================================
     Gear tabs + renderers
  ============================================================ */
  (function gear(){
    // Tabs
    const tablist = $("#gearTabs");
    if (tablist){
      const tabs = $$(".tab", tablist);
      function select(tab, focus){
        tabs.forEach(t => {
          const on = t === tab;
          t.classList.toggle("active", on);
          t.setAttribute("aria-selected", on ? "true" : "false");
          t.tabIndex = on ? 0 : -1;
          const panel = document.getElementById(t.getAttribute("aria-controls"));
          if (panel){ panel.classList.toggle("active", on); panel.hidden = !on; }
        });
        if (focus) tab.focus();
      }
      tabs.forEach(t => t.addEventListener("click", () => select(t)));
      tablist.addEventListener("keydown", (e) => {
        if (e.key !== "ArrowRight" && e.key !== "ArrowLeft") return;
        e.preventDefault();
        const i = tabs.indexOf(document.activeElement);
        select(tabs[(i + (e.key === "ArrowRight" ? 1 : -1) + tabs.length) % tabs.length], true);
      });
    }

    // Counts
    const set = (id, v) => { const el = document.getElementById(id); if (el) el.textContent = String(v); };
    set("countRods", DATA.rods.length); set("countBaits", DATA.baits.length);
    set("countGear", DATA.gear.length); set("countUpgrades", DATA.upgrades.length);

    const money = (v) => v <= 0 ? '0 <small>монет</small>' : fmtPrice(v) + ' <small>монет</small>';

    // ---- Rods ----
    const rodGrid = $("#rodGrid");
    if (rodGrid){
      const rods = DATA.rods.slice().sort((a, b) => a.price - b.price || a.power - b.power);
      const mx = {power:0, reel:0, cast:0, line:0, luck:0};
      rods.forEach(r => { for (const k in mx) mx[k] = Math.max(mx[k], r[k]); });
      rodGrid.innerHTML = rods.map(r => {
        const rows = [["PWR", "power"], ["REEL", "reel"], ["CAST", "cast"], ["LINE", "line"], ["LUCK", "luck"]].map(([label, k]) =>
          '<div class="rc-stat"><span>' + label + '</span><div class="bar"><i style="width:' + (clamp(r[k] / mx[k] * 100, 4, 100)).toFixed(1) + '%"></i></div><b>×' + r[k].toFixed(2) + '</b></div>'
        ).join("");
        return '<article class="rod-card" style="--rd:' + r.accent + ';--rd-accent:' + r.accent + ';--blank:' + r.blank + ';--grip:' + r.grip + ';--wrap:' + r.wrap + '">' +
          '<div class="rc-top"><span class="rc-tag">' + esc(r.tag) + '</span><span class="rc-price">' + money(r.price) + '</span></div>' +
          '<h3>' + esc(r.name) + '</h3>' +
          '<p class="rc-desc">' + esc(r.desc) + '</p>' +
          '<div class="rod-visual" aria-hidden="true"><span class="rv-grip"></span><span class="rv-wrap"></span><span class="rv-blank"></span><span class="rv-line"></span><span class="rv-tip"></span></div>' +
          '<div class="rc-stats">' + rows + '</div>' +
        '</article>';
      }).join("");
    }

    // ---- Baits ----
    const baitGrid = $("#baitGrid");
    if (baitGrid){
      baitGrid.innerHTML = DATA.baits.map(b => {
        const price = b.infinite
          ? fmtPrice(b.price) + ' <small>монет · ∞ всегда с собой</small>'
          : fmtPrice(b.price) + ' <small>монет за шт.</small>';
        return '<article class="bait-card" style="--bc:' + b.color + '">' +
          '<div class="bc-head"><span class="bc-icon"><svg aria-hidden="true"><use href="#g-' + esc(b.glyph) + '"/></svg></span><div><h3 class="bc-name">' + esc(b.name) + '</h3><span class="bc-price">' + price + '</span></div></div>' +
          '<p class="bc-desc">' + esc(b.desc) + '</p>' +
          '<p class="bc-tip"><svg aria-hidden="true"><use href="#i-bulb"/></svg><span>' + esc(b.tip) + '</span></p>' +
        '</article>';
      }).join("");
    }

    // ---- Gear ----
    const gearGroups = $("#gearGroups");
    if (gearGroups){
      gearGroups.innerHTML = DATA.gear_slots.map(slot => {
        const items = DATA.gear.filter(g => g.slot === slot.id);
        if (!items.length) return "";
        const cards = items.map(g => {
          const price = g.price <= 0 ? 'В стартовом наборе' : fmtPrice(g.price) + ' <small>монет</small>';
          return '<article class="gear-card" style="--gc:' + g.color + '">' +
            '<div class="gc-top"><span class="gc-tag"><i></i>' + esc(g.tag) + '</span><span class="gc-price">' + price + '</span></div>' +
            '<h4>' + esc(g.name) + '</h4>' +
            '<p class="gc-desc">' + esc(g.desc) + '</p>' +
            '<div class="gc-effect"><svg aria-hidden="true"><use href="#i-spark"/></svg><span>' + esc(g.effect) + '</span></div>' +
            (g.starter ? '<span class="gc-starter"><svg width="13" height="13" aria-hidden="true"><use href="#i-check"/></svg>Есть на старте</span>' : '') +
          '</article>';
        }).join("");
        return '<section class="gear-group"><h3 class="gear-group-head" style="--sc:' + slot.color + '"><i></i>' + esc(slot.name) + ' <small>' + items.length + ' предм.</small></h3><div class="gear-grid">' + cards + '</div></section>';
      }).join("");
    }

    // ---- Upgrades ----
    const upGrid = $("#upGrid");
    if (upGrid){
      upGrid.innerHTML = DATA.upgrades.map(u => {
        let total = 0;
        const steps = u.costs.map((c, k) => {
          total += c;
          return '<div class="uc-step" style="--k:' + k + '"><span><i></i>Уровень ' + (k + 1) + '</span><b>' + fmtPrice(c) + ' монет</b></div>';
        }).join("");
        return '<article class="up-card" style="--uc:' + u.color + '">' +
          '<span class="uc-tag"><i></i>' + esc(u.tag) + '</span>' +
          '<h3>' + esc(u.name) + '</h3>' +
          '<p class="uc-desc">' + esc(u.desc) + '</p>' +
          '<p class="uc-effect">' + esc(u.effect) + '</p>' +
          '<div class="uc-ladder">' + steps + '</div>' +
          '<div class="uc-total"><span>Все ' + u.max_level + ' уровня</span><b>' + fmtPrice(total) + ' монет</b></div>' +
        '</article>';
      }).join("");
    }
  })();

  /* ============================================================
     Quests + level ladder
  ============================================================ */
  (function progress(){
    const qGrid = $("#questsGrid");
    if (qGrid){
      qGrid.innerHTML = DATA.quests.map((q, i) =>
        '<article class="quest-card reveal">' +
          '<div class="q-num">' + pad2(i + 1) + '</div>' +
          '<div><h3 class="q-title">' + esc(q.title) + '</h3><p class="q-desc">' + esc(q.desc) + '</p>' +
          '<div class="q-meta"><span class="q-reward"><svg width="13" height="13" aria-hidden="true"><use href="#i-coin"/></svg>+' + fmtPrice(q.reward) + ' монет</span><span class="q-xp"><svg width="13" height="13" aria-hidden="true"><use href="#i-spark"/></svg>+' + q.xp + ' XP</span><span class="q-goal">Цель: ' + q.goal + '</span></div></div>' +
        '</article>'
      ).join("");
    }
    const lv = $("#levelList");
    if (lv){
      const titles = DATA.level_titles;
      lv.innerHTML = titles.map((t, i) =>
        '<div class="level-row' + (i === titles.length - 1 ? " hi" : "") + '"><span class="lvl-num">' + (i + 1) + '</span><span>' + esc(t.ru) + '</span></div>'
      ).join("");
    }
    // reveal quest cards (inserted after the initial reveal observer ran)
    const cards = $$(".quest-card");
    if (reduced || !("IntersectionObserver" in window)){ cards.forEach(c => c.classList.add("in")); return; }
    const io = new IntersectionObserver((en) => {
      en.forEach((e, k) => { if (e.isIntersecting){ setTimeout(() => e.target.classList.add("in"), (k % 2) * 70); io.unobserve(e.target); } });
    }, {threshold: 0.08});
    cards.forEach(c => io.observe(c));
  })();

  /* ============================================================
     Gallery lightbox
  ============================================================ */
  (function lightbox(){
    const lb = $("#lightbox"), img = $("#lbImg"), title = $("#lbTitle"), text = $("#lbText");
    const btns = $$(".b-img[data-lb]");
    if (!lb || !btns.length) return;
    const items = btns.map((b, i) => {
      const im = b.querySelector("img"), card = b.closest(".b-card");
      return {src: im.getAttribute("src"), alt: im.getAttribute("alt") || "", title: card ? card.querySelector("h3").textContent : "", text: card ? card.querySelector(".b-body p").textContent : ""};
    });
    let idx = 0, lastFocus = null;
    function show(i){
      idx = (i + items.length) % items.length;
      const it = items[idx];
      img.src = it.src; img.alt = it.alt; title.textContent = it.title; text.textContent = it.text;
    }
    function open(i, btn){
      lastFocus = btn || document.activeElement; show(i);
      lb.classList.add("open"); lb.setAttribute("aria-hidden", "false");
      document.body.classList.add("modal-open");
      setTimeout(() => { const c = lb.querySelector(".lb-close"); if (c) c.focus({preventScroll:true}); }, 60);
    }
    function close(){
      lb.classList.remove("open"); lb.setAttribute("aria-hidden", "true");
      if (!document.querySelector(".modal.open")) document.body.classList.remove("modal-open");
      if (lastFocus && lastFocus.focus){ try { lastFocus.focus({preventScroll:true}); } catch (e){} }
    }
    btns.forEach((b, i) => b.addEventListener("click", () => open(i, b)));
    $("#lbPrev").addEventListener("click", () => show(idx - 1));
    $("#lbNext").addEventListener("click", () => show(idx + 1));
    lb.addEventListener("click", (e) => { if (e.target.closest("[data-lb-close]")) close(); });
    document.addEventListener("keydown", (e) => {
      if (!lb.classList.contains("open")) return;
      if (e.key === "Escape"){ e.preventDefault(); close(); }
      else if (e.key === "ArrowLeft"){ e.preventDefault(); show(idx - 1); }
      else if (e.key === "ArrowRight"){ e.preventDefault(); show(idx + 1); }
    });
  })();

  /* ============================================================
     Ambient audio toggle
  ============================================================ */
  (function audioToggle(){
    const audio = $("#ambientAudio"), btn = $("#soundBtn");
    if (!audio || !btn) return;
    btn.addEventListener("click", async () => {
      try {
        if (audio.paused){
          audio.volume = 0.55;
          await audio.play();
          btn.classList.add("on"); btn.setAttribute("aria-pressed", "true"); btn.title = "Выключить ночную музыку";
        } else {
          audio.pause();
          btn.classList.remove("on"); btn.setAttribute("aria-pressed", "false"); btn.title = "Включить ночную музыку";
        }
      } catch (err){
        btn.title = "Не удалось воспроизвести аудио";
      }
    });
  })();

  /* ============================================================
     Close mobile menu on Escape
  ============================================================ */
  document.addEventListener("keydown", (e) => {
    if (e.key !== "Escape") return;
    const nav = $("#nav"), burger = $("#burger");
    if (nav && nav.classList.contains("open")){
      nav.classList.remove("open");
      if (burger){ burger.setAttribute("aria-expanded", "false"); burger.setAttribute("aria-label", "Открыть меню"); burger.focus(); }
    }
  });
})();
