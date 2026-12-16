// Peek into a remote ZIP using HTTP Range requests.
const URL_ = 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz';
const fs = require('fs');
const path = require('path');

async function getRange(url, start, end) {
  const res = await fetch(url, { headers: { Range: `bytes=${start}-${end}` }, redirect: 'follow' });
  if (res.status !== 206 && res.status !== 200) throw new Error('HTTP ' + res.status);
  return Buffer.from(await res.arrayBuffer());
}

async function main() {
  const head = await fetch(URL_, { method: 'HEAD', redirect: 'follow' });
  const finalUrl = head.url;
  const total = parseInt(head.headers.get('content-length'), 10);
  console.log('size', total, 'final', finalUrl.slice(0, 80));
  const tailLen = 70000;
  const tail = await getRange(finalUrl, total - tailLen, total - 1);
  let eocd = -1;
  for (let i = tail.length - 22; i >= 0; i--) {
    if (tail.readUInt32LE(i) === 0x06054b50) { eocd = i; break; }
  }
  if (eocd < 0) throw new Error('EOCD not found');
  const cdCount = tail.readUInt16LE(eocd + 10);
  const cdSize = tail.readUInt32LE(eocd + 12);
  const cdOffset = tail.readUInt32LE(eocd + 16);
  console.log({ cdCount, cdSize, cdOffset });
  let cd = tail.slice(eocd - cdSize, eocd);
  if (cdSize > eocd) cd = await getRange(finalUrl, cdOffset, cdOffset + cdSize - 1);
  let p = 0;
  const entries = [];
  for (let i = 0; i < cdCount; i++) {
    if (cd.readUInt32LE(p) !== 0x02014b50) throw new Error('bad central header at ' + p);
    const method = cd.readUInt16LE(p + 10);
    const compSize = cd.readUInt32LE(p + 20);
    const uncompSize = cd.readUInt32LE(p + 24);
    const nameLen = cd.readUInt16LE(p + 28);
    const extraLen = cd.readUInt16LE(p + 30);
    const commentLen = cd.readUInt16LE(p + 32);
    const localOffset = cd.readUInt32LE(p + 42);
    const name = cd.toString('utf8', p + 46, p + 46 + nameLen);
    entries.push({ name, method, compSize, uncompSize, localOffset });
    p += 46 + nameLen + extraLen + commentLen;
  }
  for (const e of entries) {
    if (/windows|version|linux_release|web|macos/.test(e.name)) console.log(e.name, 'comp', (e.compSize / 1048576).toFixed(1) + 'MB', 'raw', (e.uncompSize / 1048576).toFixed(1) + 'MB', 'method', e.method, 'off', e.localOffset);
  }
  fs.writeFileSync(path.join(__dirname, 'tpl_entries.json'), JSON.stringify({ finalUrl, total, entries }));
}
main().catch(e => { console.error(e); process.exit(1); });
