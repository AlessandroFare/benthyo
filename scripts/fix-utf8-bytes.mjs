// Repair stray single-byte (Windows-1252) dashes in a mostly-UTF-8 markdown file.
// Anything that is not part of a valid UTF-8 sequence becomes an ASCII hyphen.
import fs from 'node:fs';

const p = process.argv[2];
const buf = fs.readFileSync(p);
const out = [];
let fixed = 0;
let i = 0;
const cont = (b) => b >= 0x80 && b <= 0xbf;
while (i < buf.length) {
  const b = buf[i];
  if (b < 0x80) { out.push(b); i++; continue; }
  let len = 0;
  if (b >= 0xc2 && b <= 0xdf) len = 2;
  else if (b >= 0xe0 && b <= 0xef) len = 3;
  else if (b >= 0xf0 && b <= 0xf4) len = 4;
  if (len && i + len <= buf.length) {
    let ok = true;
    for (let k = 1; k < len; k++) if (!cont(buf[i + k])) { ok = false; break; }
    if (ok) { for (let k = 0; k < len; k++) out.push(buf[i + k]); i += len; continue; }
  }
  out.push(0x2d);
  fixed++;
  i++;
}
const res = Buffer.from(out);
try { new TextDecoder('utf-8', { fatal: true }).decode(res); } catch (e) { console.error('still invalid:', e.message); process.exit(1); }
if (fixed) fs.writeFileSync(p, res);
console.log(`fixed=${fixed} bytes, valid-utf8=yes, size=${res.length}`);