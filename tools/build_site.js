// Builds the Midnight Fishing website.
//
//   tests/site_data.json  ->  site-data.js              (dev copy, project root)
//   site_src/{style.css, body.html, app.js} + site_src/index.template.html
//                         ->  index.html                 (dev copy, project root)
//                         ->  docs/                      (production copy for GitHub Pages + Google)
//
// docs/ additionally gets: .nojekyll, robots.txt, sitemap.xml, 404.html, canonical/OG/Twitter tags,
// JSON-LD (VideoGame, WebSite, FAQPage), web-optimized screenshots, fonts, audio and icon.
//
// Run from anywhere:  node tools/build_site.js
"use strict";
const fs = require("fs");
const path = require("path");

const root = path.resolve(__dirname, "..");
const src = path.join(root, "site_src");
const docs = path.join(root, "docs");
const read = (p) => fs.readFileSync(p, "utf8");
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));

const config = JSON.parse(read(path.join(src, "config.json")));
const siteUrl = config.siteUrl.replace(/\/+$/, "") + "/";
const today = new Date().toISOString().slice(0, 10);

const data = JSON.parse(read(path.join(root, "tests", "site_data.json")));
const tpl = read(path.join(src, "index.template.html"));
const cssRaw = read(path.join(src, "style.css"));
const bodyRaw = read(path.join(src, "body.html"));
const jsRaw = read(path.join(src, "app.js"));

const WEB_SHOTS = ["world_pinewood", "ru_menu", "ru_journal", "ru_travel", "ru_shop", "world_mistcove", "world_emberpier", "fish_koi"];

// ---------- helpers ----------
function stripTags(html) {
  return html.replace(/<[^>]+>/g, "").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/&laquo;/g, "«").replace(/&raquo;/g, "»").replace(/&mdash;/g, "—").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/\s+/g, " ").trim();
}
function webImages(html) {
  return html.replace(/tests\/shots\/([a-z0-9_]+)\.png/gi, (m, name) => WEB_SHOTS.includes(name) ? "assets/shots/" + name + ".jpg" : m);
}
function jsonLd(obj) {
  return '<script type="application/ld+json">' + JSON.stringify(obj).replace(/</g, "\\u003c") + "</script>";
}

// ---------- production head (canonical, OG, Twitter, JSON-LD) ----------
const dots = "Midnight Fishing — уютная ночная 3D-рыбалка у озера Ноктюрн: 66 видов рыб, 10 локаций, 25 удочек, 22 наживки, журнал, магазин, садок и совместная игра по LAN.";
const faqs = [];
{
  const re = /<details class="faq-item[^"]*"[^>]*>\s*<summary>([\s\S]*?)<\/summary>\s*<p>([\s\S]*?)<\/p>\s*<\/details>/g;
  let m;
  while ((m = re.exec(bodyRaw))) faqs.push({ q: stripTags(m[1]), a: stripTags(m[2]) });
}
const screenshots = ["assets/shots/ru_menu.jpg", "assets/shots/ru_journal.jpg", "assets/shots/ru_travel.jpg", "assets/shots/ru_shop.jpg", "assets/shots/world_mistcove.jpg", "assets/shots/world_emberpier.jpg", "assets/shots/fish_koi.jpg"].map((s) => siteUrl + s);

const ldGame = {
  "@context": "https://schema.org",
  "@type": "VideoGame",
  "@id": siteUrl + "#game",
  "name": "Midnight Fishing",
  "alternateName": ["Полночная рыбалка", "Midnight Fishing — Полночная рыбалка у озера Ноктюрн"],
  "url": siteUrl,
  "description": dots,
  "inLanguage": "ru",
  "genre": ["Рыбалка", "Симулятор", "Инди", "Атмосферная игра"],
  "gamePlatform": ["Windows", "PC"],
  "operatingSystem": "Windows 10/11 (x64)",
  "applicationCategory": "Game",
  "applicationSubCategory": "Fishing game",
  "softwareVersion": "1.0.0",
  "datePublished": today,
  "fileSize": "105MB",
  "image": siteUrl + "assets/og-image.jpg",
  "screenshot": screenshots,
  "offers": { "@type": "Offer", "price": "0", "priceCurrency": "RUB", "availability": "https://schema.org/InStock", "url": config.downloadUrl },
  "publisher": { "@type": "Organization", "name": "Midnight Fishing", "url": siteUrl, "logo": siteUrl + "icon.svg" },
  "author": { "@type": "Organization", "name": "Midnight Fishing", "url": siteUrl }
};
const ldSite = {
  "@context": "https://schema.org",
  "@type": "WebSite",
  "@id": siteUrl + "#website",
  "name": "Midnight Fishing",
  "url": siteUrl,
  "inLanguage": "ru",
  "description": dots,
  "about": { "@id": siteUrl + "#game" }
};
const ldFaq = faqs.length ? {
  "@context": "https://schema.org",
  "@type": "FAQPage",
  "mainEntity": faqs.map((f) => ({ "@type": "Question", "name": f.q, "acceptedAnswer": { "@type": "Answer", "text": f.a } }))
} : null;

const headExtra = [
  '<link rel="canonical" href="' + siteUrl + '">',
  '<meta name="robots" content="index, follow, max-image-preview:large, max-snippet:-1">',
  '<meta property="og:url" content="' + siteUrl + '">',
  '<meta property="og:image" content="' + siteUrl + 'assets/og-image.jpg">',
  '<meta property="og:image:width" content="1200">',
  '<meta property="og:image:height" content="630">',
  '<meta property="og:image:alt" content="Midnight Fishing — ночная 3D-рыбалка у озера Ноктюрн">',
  '<meta name="twitter:card" content="summary_large_image">',
  '<meta name="twitter:title" content="Midnight Fishing — Полночная рыбалка у озера Ноктюрн">',
  '<meta name="twitter:description" content="' + esc(dots) + '">',
  '<meta name="twitter:image" content="' + siteUrl + 'assets/og-image.jpg">',
  config.googleVerification ? '<meta name="google-site-verification" content="' + esc(config.googleVerification) + '">' : "",
  config.yandexVerification ? '<meta name="yandex-verification" content="' + esc(config.yandexVerification) + '">' : "",
  jsonLd(ldGame),
  jsonLd(ldSite),
  ldFaq ? jsonLd(ldFaq) : ""
].filter(Boolean).join("\n");

// ---------- 1. dev build (project root) ----------
const dataJs = "/* Сгенерировано из content_*.gd скриптами tests/site_dump.gd + tools/build_site.js */\nwindow.MF_DATA = " + JSON.stringify(data) + ";\n";
fs.writeFileSync(path.join(root, "site-data.js"), dataJs, "utf8");

function render(css, body, extra) {
  return tpl
    .replace("<!--__HEAD_EXTRA__-->", () => extra)
    .replace("/*__CSS__*/", () => css)
    .replace("<!--__BODY__-->", () => body)
    .replace("/*__JS__*/", () => jsRaw);
}
const devHtml = render(cssRaw, bodyRaw, "");
fs.writeFileSync(path.join(root, "index.html"), devHtml, "utf8");

// ---------- 2. production build (docs/) ----------
fs.rmSync(docs, { recursive: true, force: true });
fs.mkdirSync(docs, { recursive: true });

const prodCss = webImages(cssRaw);
const prodBody = webImages(bodyRaw).replace(/build\/MidnightFishing\.exe/g, config.downloadUrl);
const prodHtml = render(prodCss, prodBody, headExtra);
fs.writeFileSync(path.join(docs, "index.html"), prodHtml, "utf8");
fs.writeFileSync(path.join(docs, "site-data.js"), dataJs, "utf8");
fs.writeFileSync(path.join(docs, ".nojekyll"), "", "utf8");

// static files
function copy(srcPath, relDst) {
  const dst = path.join(docs, relDst);
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(srcPath, dst);
}
copy(path.join(root, "icon.svg"), "icon.svg");
for (const f of fs.readdirSync(path.join(root, "assets", "fonts"))) {
  if (f.toLowerCase().endsWith(".ttf")) copy(path.join(root, "assets", "fonts", f), "assets/fonts/" + f);
}
copy(path.join(root, "assets", "audio", "music_menu.wav"), "assets/audio/music_menu.wav");

// web-optimized images (made by tools/prepare_images.ps1)
const webDir = path.join(root, "assets", "web");
let missing = [];
for (const name of WEB_SHOTS) {
  const p = path.join(webDir, "shots", name + ".jpg");
  if (fs.existsSync(p)) copy(p, "assets/shots/" + name + ".jpg"); else missing.push(name + ".jpg");
}
if (fs.existsSync(path.join(webDir, "og-image.jpg"))) copy(path.join(webDir, "og-image.jpg"), "assets/og-image.jpg"); else missing.push("og-image.jpg");

// Google Search Console HTML-file verification (optional)
if (config.googleVerification) {
  const token = String(config.googleVerification).trim();
  if (/^google[0-9a-z]+\.html$/i.test(token)) {
    fs.writeFileSync(path.join(docs, token), "google-site-verification: " + token + "\n", "utf8");
  }
}

// robots.txt
fs.writeFileSync(path.join(docs, "robots.txt"),
  "User-agent: *\nAllow: /\n\nSitemap: " + siteUrl + "sitemap.xml\n", "utf8");

// sitemap.xml
const sitemapImgs = ["assets/og-image.jpg", ...screenshots.map((s) => s.replace(siteUrl, ""))];
fs.writeFileSync(path.join(docs, "sitemap.xml"),
  '<?xml version="1.0" encoding="UTF-8"?>\n' +
  '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">\n' +
  "  <url>\n" +
  "    <loc>" + siteUrl + "</loc>\n" +
  "    <lastmod>" + today + "</lastmod>\n" +
  "    <changefreq>weekly</changefreq>\n" +
  "    <priority>1.0</priority>\n" +
  sitemapImgs.map((s) => "    <image:image><image:loc>" + siteUrl + s + "</image:loc></image:image>\n").join("") +
  "  </url>\n</urlset>\n", "utf8");

// 404.html
fs.writeFileSync(path.join(docs, "404.html"),
  '<!DOCTYPE html><html lang="ru"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">' +
  '<meta name="robots" content="noindex"><meta http-equiv="refresh" content="2; url=' + siteUrl + '">' +
  '<title>Страница не найдена — Midnight Fishing</title><style>body{margin:0;min-height:100vh;display:grid;place-items:center;background:#03070F;color:#EEF4FA;font-family:system-ui,sans-serif;text-align:center;padding:24px}' +
  'h1{font-size:64px;margin:0;color:#FFE0A0}p{color:#94A8BC}a{color:#FFE0A0}</style></head>' +
  '<body><div><h1>404</h1><p>Эта заводь пуста. Возвращаемся на причал…</p><p><a href="' + siteUrl + '">Midnight Fishing → на главную</a></p></div></body></html>\n', "utf8");

console.log("dev  index.html (" + Math.round(devHtml.length / 1024) + " KB) + site-data.js (" + Math.round(Buffer.byteLength(dataJs) / 1024) + " KB)");
console.log("docs built: " + fs.readdirSync(docs).join(", "));
if (missing.length) console.log("WARNING: run tools/prepare_images.ps1 first — missing web images: " + missing.join(", "));
console.log("content: fish=" + data.fish.length + " rods=" + data.rods.length + " baits=" + data.baits.length + " locations=" + data.locations.length + " gear=" + data.gear.length + " upgrades=" + data.upgrades.length + " quests=" + data.quests.length + " faq=" + faqs.length);
console.log("site: " + siteUrl + " | download: " + config.downloadUrl);
