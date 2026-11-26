import fs from 'node:fs';
import path from 'node:path';

const env = fs.readFileSync(path.join(import.meta.dirname, '..', '.env'), 'utf8');
const url = env.match(/^SUPABASE_URL=(.*)$/m)[1].trim();
const key = env.match(/^SUPABASE_SERVICE_ROLE_KEY=(.*)$/m)[1].trim();
const H = { apikey: key, Authorization: `Bearer ${key}` };

const norm = (s) =>
  s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();

const slugToName = (slug) => {
  const parts = slug.split('-');
  if (parts.length > 1 && /^[A-Za-z0-9]{4}$/.test(parts[parts.length - 1])) parts.pop();
  return norm(parts.join(' '));
};

const payload = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const slugs = payload.slugs;
const known = new Set();
const PAGE = 1000;
for (let from = 0; ; from += PAGE) {
  const r = await fetch(
    `${url}/rest/v1/dive_sites?select=name&deleted_at=is.null&limit=${PAGE}&offset=${from}`,
    { headers: H },
  );
  const rows = await r.json();
  if (!Array.isArray(rows)) { console.error(rows); process.exit(1); }
  for (const row of rows) known.add(norm(row.name));
  if (rows.length < PAGE) break;
}

const seen = new Set();
let newCount = 0;
let dupWithin = 0;
const examples = [];
const newSlugs = [];
for (const slug of slugs) {
  const n = slugToName(slug);
  if (!n) continue;
  if (seen.has(n)) { dupWithin++; continue; }
  seen.add(n);
  if (!known.has(n)) { newCount++; newSlugs.push(slug); if (examples.length < 15) examples.push(n); }
}

fs.writeFileSync(path.join(import.meta.dirname, '_dive-site-new.json'), JSON.stringify(newSlugs));

console.log(JSON.stringify({
  slugs: slugs.length,
  distinctNames: seen.size,
  duplicatesWithinSite: dupWithin,
  knownNames: known.size,
  newByName: newCount,
  examples,
}, null, 1));