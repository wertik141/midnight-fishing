// Writes the small line-icon set used by the UI. All icons use currentColor-like white strokes
// so Godot can tint them with modulate.
const fs = require('fs');
const path = require('path');
const DIR = path.join(__dirname, '..', 'assets', 'icons');
fs.mkdirSync(DIR, { recursive: true });
const head = `<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48" fill="none" stroke="#FFFFFF" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round">`;
const icons = {
  coin: `<circle cx="24" cy="24" r="17"/><circle cx="24" cy="24" r="11.5" stroke-width="2" opacity="0.55"/><path d="M24 16.5l2.3 4.9 5.2.6-3.9 3.6 1.1 5.3L24 28.2l-4.7 2.7 1.1-5.3-3.9-3.6 5.2-.6z" fill="#FFFFFF" stroke="none"/>`,
  fish: `<path d="M5 24c5-9 18-12 27-5l8-6-1.5 11L40 35l-8-6c-9 7-22 4-27-5z"/><circle cx="15" cy="22" r="1.8" fill="#FFFFFF" stroke="none"/><path d="M23 15c2 5 2 12 0 17" stroke-width="2" opacity="0.6"/>`,
  rod: `<path d="M8 41C17 28 28 16 40 7"/><circle cx="20.5" cy="31.5" r="4.5"/><path d="M40 7c3 8 1 18-6 26-3 3-5 6-2 8 2 1 5-1 4-4" stroke-width="2.8"/>`,
  journal: `<path d="M24 14C18 9 10 9 7 11v26c3-2 11-2 17 3 6-5 14-5 17-3V11c-3-2-11-2-17 3z"/><path d="M24 14v26"/><path d="M12 18c3-1 6-.5 8 .5M12 24c3-1 6-.5 8 .5M28 18.5c2-1 5-1.5 8-.5M28 24.5c2-1 5-1.5 8-.5" stroke-width="2" opacity="0.65"/>`,
  shop: `<rect x="7" y="16" width="34" height="25" rx="4"/><path d="M17 16v-4a7 7 0 0 1 14 0v4"/><path d="M7 26h34"/><path d="M20 26v4M28 26v4" stroke-width="2.5"/>`,
  map: `<path d="M6 12l12-4 12 4 12-4v28l-12 4-12-4-12 4z"/><path d="M18 8v28M30 12v28" stroke-width="2.4" opacity="0.7"/><circle cx="24" cy="23" r="3.2" fill="#FFFFFF" stroke="none" opacity="0.9"/>`,
  settings: `<circle cx="24" cy="24" r="6"/><path d="M24 7v5M24 36v5M7 24h5M36 24h5M12 12l3.5 3.5M32.5 32.5L36 36M36 12l-3.5 3.5M15.5 32.5L12 36"/><circle cx="24" cy="24" r="13" stroke-width="2" opacity="0.45"/>`,
  close: `<path d="M12 12l24 24M36 12L12 36"/>`,
  moon: `<path d="M31 6a18.5 18.5 0 1 0 11 27.5A15.5 15.5 0 0 1 31 6z"/>`,
  clock: `<circle cx="24" cy="24" r="17"/><path d="M24 13v11l7.5 4.5"/>`,
  weight: `<path d="M24 6v8"/><circle cx="24" cy="15" r="4"/><path d="M9 19h30l5 21H4z"/><path d="M16 28a8 8 0 0 1 16 0" stroke-width="2.4"/>`,
  ruler: `<rect x="5" y="17" width="38" height="14" rx="2.5"/><path d="M12 17v5M19 17v7M26 17v5M33 17v7M40 17v5" stroke-width="2.4"/>`,
  star: `<path d="M24 5l5.9 12.1 13.1 1.8-9.6 9.3 2.4 13.2L24 35.1 12.2 41.4l2.4-13.2L5 18.9l13.1-1.8z" fill="#FFFFFF" stroke="none"/>`,
  trophy: `<path d="M15 8h18v10a9 9 0 0 1-18 0z"/><path d="M15 11H8v4a7 7 0 0 0 7 7M33 11h7v4a7 7 0 0 1-7 7"/><path d="M24 27v8M15 40h18M18 35h12"/>`,
  weather_clear: `<path d="M29 7a13 13 0 1 0 10 20A11 11 0 0 1 29 7z"/><path d="M11 13l.01 0M16 25l.01 0M38 34l.01 0" stroke-width="5"/>`,
  weather_mist: `<path d="M7 15h34M12 23h28M6 31h30M16 39h23" stroke-width="3.4" opacity="0.9"/>`,
  weather_rain: `<path d="M14 28a7 7 0 0 1 1-14 10 10 0 0 1 19 2 7 7 0 0 1 1 12z"/><path d="M16 34l-2 6M25 34l-2 6M34 34l-2 6"/>`,
  arrow_right: `<path d="M9 24h29M27 12l12 12-12 12"/>`,
  arrow_left: `<path d="M39 24H10M21 12L9 24l12 12"/>`,
  sound: `<path d="M7 19h8l10-8v26l-10-8H7z"/><path d="M31 17a10 10 0 0 1 0 14M36 11a18 18 0 0 1 0 26" stroke-width="2.6" opacity="0.8"/>`,
  home: `<path d="M6 23L24 8l18 15"/><path d="M11 20v19h26V20"/><path d="M20 39V28h8v11"/>`,
  check: `<path d="M9 25l10 10L40 12"/>`,
  mouse: `<rect x="13" y="6" width="22" height="36" rx="11"/><path d="M13 22h22M24 6v9"/>`,
  book: `<path d="M9 9h13a5 5 0 0 1 5 5v25a5 5 0 0 0-5-5H9z"/><path d="M39 9H30a5 5 0 0 0-5 5v25a5 5 0 0 1 5-5h9z" opacity="0.65"/>`,
  sparkle: `<path d="M24 5c1.6 9.5 5.5 13.4 15 15-9.5 1.6-13.4 5.5-15 15-1.6-9.5-5.5-13.4-15-15 9.5-1.6 13.4-5.5 15-15z" fill="#FFFFFF" stroke="none"/><path d="M39 32c.8 4.2 2.5 5.9 6.5 6.5-4 .7-5.7 2.4-6.5 6.5-.8-4.1-2.5-5.8-6.5-6.5 4-.6 5.7-2.3 6.5-6.5z" fill="#FFFFFF" stroke="none" opacity="0.75"/>`,
  anchor: `<circle cx="24" cy="9" r="4"/><path d="M24 13v28M12 20h24M9 28c1 8 7 13 15 13s14-5 15-13"/><path d="M6 29l3-4 3 4M36 29l3-4 3 4" stroke-width="2.4"/>`,
};
for (const [name, body] of Object.entries(icons)) {
  fs.writeFileSync(path.join(DIR, name + '.svg'), `${head}${body}</svg>\n`);
}
console.log('wrote', Object.keys(icons).length, 'icons');
