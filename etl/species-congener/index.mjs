// Same-genus photo fallback for species without a photograph of their own.
//
// Measured 2026-12-10: 5,198 of 9,978 species have no image_url, and 56.7% of
// those have a photographed congener (same genus) in the catalogue. The
// congener's photo is stored in metadata.congener_image_url with its name and
// licence; the app shows it only where the species' own photo is missing and
// captions it as a genus lookalike — never as the species itself.
//
// usage:
//   node etl/species-congener/index.mjs --dry --limit 20
//   node etl/species-congener/index.mjs            # fill metadata for the rest

import fs from 'node:fs';
import path from 'node:path';

const argv = process.argv.slice(2);
const flag = (name) => argv.includes(`--${name}`);
const opt = (name, fallback = '') => {
  const i = argv.indexOf(`--${name}`);
  return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : fallback;
};
const DRY = flag('dry');
const LIMIT = Number(opt('limit', 0));

const env = { ...process.env };
const ENV_FILE = path.join(process.cwd(), '.env');
if (fs.existsSync(ENV_FILE)) {
  for (const line of fs.readFileSync(ENV_FILE, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^([A-Z0-9_]+)=(.*)$/);
    if (m && env[m[1]] === undefined) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
}
const SB = env.SUPABASE_URL;
const KEY = env.SUPABASE_SERVICE_ROLE_KEY;
if (!SB || !KEY) throw new Error('SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required');
const REST = { apikey: KEY, Authorization: `Bearer ${KEY}`, 'content-type': 'application/json' };

async function restPage(pathname) {
  const r = await fetch(`${SB}/rest/v1/${pathname}`, { headers: REST });
  if (!r.ok) throw new Error(`${pathname}: ${r.status} ${(await r.text()).slice(0, 160)}`);
  return r.json();
}
async function restAll(table, filter, select) {
  const out = [];
  for (let from = 0; ; from += 1000) {
    const page = await restPage(`${table}?${filter}&select=${select}&limit=1000&offset=${from}`);
    out.push(...page);
    if (page.length < 1000) break;
  }
  return out;
}

const genusOf = (s) =>
  String(s.genus ?? '').trim().toLowerCase() ||
  String(s.scientific_name ?? '').trim().split(/\s+/)[0]?.toLowerCase() ||
  '';

const all = await restAll('species', 'order=id', 'id,scientific_name,genus,image_url,image_license,image_attribution,metadata');

// Sighting totals per species, so the congener pick prefers the common one.
const totals = new Map();
for (let from = 0; ; from += 1000) {
  const page = await restPage(
    `species_dive_site_stats?select=species_id,sighting_count&order=species_id&limit=1000&offset=${from}`,
  );
  for (const row of page) {
    totals.set(row.species_id, (totals.get(row.species_id) ?? 0) + Number(row.sighting_count ?? 0));
  }
  if (page.length < 1000) break;
}

const byGenus = new Map();
for (const s of all) {
  if (!s.image_url) continue;
  const g = genusOf(s);
  if (!g) continue;
  const list = byGenus.get(g) ?? [];
  list.push(s);
  byGenus.set(g, list);
}
for (const list of byGenus.values()) {
  list.sort((a, b) => (totals.get(b.id) ?? 0) - (totals.get(a.id) ?? 0));
}

let missing = all.filter((s) => !s.image_url && !s.metadata?.congener_image_url);
if (LIMIT > 0) missing = missing.slice(0, LIMIT);
let filled = 0;
let skipped = 0;

for (const sp of missing) {
  const candidates = byGenus.get(genusOf(sp)) ?? [];
  const congener = candidates.find((c) => c.id !== sp.id);
  if (!congener) {
    skipped++;
    continue;
  }
  filled++;
  const metadata = {
    ...(sp.metadata ?? {}),
    congener_image_url: congener.image_url,
    congener_name: congener.scientific_name,
    congener_id: congener.id,
    congener_license: congener.image_license ?? null,
    congener_attribution: congener.image_attribution ?? null,
  };
  if (DRY) {
    if (filled <= 10) console.log(`${sp.scientific_name} -> ${congener.scientific_name}`);
    continue;
  }
  const r = await fetch(`${SB}/rest/v1/species?id=eq.${sp.id}`, {
    method: 'PATCH',
    headers: { ...REST, Prefer: 'return=minimal' },
    body: JSON.stringify({ metadata }),
  });
  if (!r.ok) throw new Error(`patch ${sp.scientific_name}: ${r.status} ${(await r.text()).slice(0, 120)}`);
}

console.log(
  `species-congener: ${all.length} species, ${filled} with congener photo${DRY ? ' (dry)' : ''}, ${skipped} without`,
);
