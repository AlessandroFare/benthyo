// Build the small species slice the interactive app demo loads in the hero
// phone. The full catalogue is ~900 KB; the phone only needs enough rows for a
// believable grid, so this picks a deterministic spread of the species that
// already carry a photo and writes ~20 KB next to the other snapshot files.
//
//   node scripts/app-demo-data.mjs
//
// Re-run after `scripts/explore-data.mjs` changes species.json.
import fs from 'node:fs';
import path from 'node:path';

const here = path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1'));
const src = path.join(here, '..', 'assets', 'explore', 'species.json');
const out = path.join(here, '..', 'assets', 'explore', 'species-demo.json');

const rows = JSON.parse(fs.readFileSync(src, 'utf8'))
  .filter((r) => r[5] && r[2])
  .sort((a, b) => String(a[1]).localeCompare(String(b[1])));

const WANT = 72;
const step = Math.max(1, Math.floor(rows.length / WANT));
const pick = [];
for (let i = 0; i < rows.length && pick.length < WANT; i += step) pick.push(rows[i]);

const compact = pick.map((r) => ({
  id: r[0], sci: r[1], common: r[2], img: r[5], cons: r[6] || '',
  family: r[7] || '', d: [r[8], r[9]], len: r[10] || null,
  attr: r[12] || '', lic: r[13] || '',
}));

fs.writeFileSync(out, JSON.stringify(compact));
console.log(`species-demo.json: ${compact.length} rows, ${(fs.statSync(out).size / 1024).toFixed(1)} KB`);