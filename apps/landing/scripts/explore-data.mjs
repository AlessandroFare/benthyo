// Build-time snapshot for the public explore page (apps/landing/explore.html).
//
// PostgREST caps every response at 1000 rows, so the browser cannot pull the
// 50k-site catalogue with a single query. This script pages the REST API once
// and writes compact JSON next to the page: Cloudflare Pages then serves it
// gzipped, the browser loads it in one request, and the map has every site.
//
//   node scripts/explore-data.mjs        (from apps/landing)
//   pnpm explore:data                    (from the repo root)
//
// The snapshot is a point-in-time copy of public, already-published rows. It
// keeps `source` per row so the UI can show provenance; it is regenerated when
// the ETL imports change.

import fs from 'node:fs';
import path from 'node:path';

const here = path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1'));
const outDir = path.join(here, '..', 'assets', 'explore');
const envPath = path.join(here, '..', '..', '..', '.env');

// process.env wins so the same script runs from a GitHub Action (no .env there);
// a local .env fills the rest. The snapshot is already-public rows, so any key
// works: anon, publishable, or the service role in CI.
const fileEnv = {};
if (fs.existsSync(envPath)) {
  for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^([A-Z0-9_]+)=(.*)$/);
    if (m) fileEnv[m[1]] = m[2].trim().replace(/^["']|["']$/g, '');
  }
}
const url = process.env.SUPABASE_URL ?? fileEnv.SUPABASE_URL;
const key =
  process.env.SUPABASE_ANON_KEY ??
  process.env.SUPABASE_PUBLISHABLE_KEY ??
  process.env.SUPABASE_SERVICE_ROLE_KEY ??
  fileEnv.SUPABASE_ANON_KEY;
if (!url || !key) {
  console.error('explore-data: SUPABASE_URL and a key are required');
  process.exit(1);
}
const headers = { apikey: key, Authorization: `Bearer ${key}` };

const PAGE = 1000;

/** Page a PostgREST table/select until exhausted. `order` keeps paging stable. */
async function fetchAll(select, table, order = 'id') {
  const rows = [];
  for (let from = 0; ; from += PAGE) {
    const res = await fetch(
      `${url}/rest/v1/${table}?select=${encodeURIComponent(select)}&deleted_at=is.null&order=${order}.asc`,
      { headers: { ...headers, Range: `${from}-${from + PAGE - 1}`, 'Range-Unit': 'items' } },
    );
    if (!res.ok) throw new Error(`${table}: HTTP ${res.status} ${await res.text()}`);
    const batch = await res.json();
    rows.push(...batch);
    if (batch.length < PAGE) return rows;
  }
}

/** PostGIS geography comes back as EWKB hex; read the point's x (lng) / y (lat). */
function point(hex) {
  if (!hex) return null;
  const buf = Buffer.from(hex, 'hex');
  const le = buf[0] === 1;
  // Skip byte order (1) + type (4) + optional SRID (4) to the two doubles.
  const sridFlag = buf.readUInt32LE(1) & 0x20000000;
  const o = sridFlag ? 9 : 5;
  const x = le ? buf.readDoubleLE(o) : buf.readDoubleBE(o);
  const y = le ? buf.readDoubleLE(o + 8) : buf.readDoubleBE(o + 8);
  return [y, x];
}

const round = (n) => (typeof n === 'number' ? Math.round(n * 1e5) / 1e5 : null);

/** English country name for an ISO code, and the URL slug derived from it. */
function countryName(code) {
  if (!code || code === 'XX') return 'International waters';
  try {
    return new Intl.DisplayNames(['en'], { type: 'region' }).of(code) || code;
  } catch (e) {
    return code;
  }
}
function slugify(s) {
  return s
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

async function main() {
  fs.mkdirSync(outDir, { recursive: true });
  const started = Date.now();

  const sites = await fetchAll(
    'id,name,slug,country_code,region,site_type,depth_min,depth_max,site_status,verified,location,src:metadata->>source,kind:metadata->>registry_kind,dup:metadata->>duplicate_of',
    'dive_sites',
  );
  const siteRows = sites
    .filter((s) => {
      // Placeholder names from an open import ("a", "inland") are not places;
      // they would put a dot in the Sahara and a one-letter site in Albania.
      const name = String(s.name || '').trim();
      if (name.length <= 1 || name.toLowerCase() === 'inland') return false;
      // The registry mixes shipwrecks with reefs, cenotes and seamounts, and
      // some wrecks duplicate a curated site. The chart shows dive sites plus
      // real, non-duplicate wrecks only.
      if (s.site_status === 'wreck_registry' && (s.kind !== 'wreck' || s.dup)) {
        return false;
      }
      return true;
    })
    .map((s) => {
      const p = point(s.location);
      if (!p) return null;
      return [
        round(p[0]),
        round(p[1]),
        s.name,
        s.slug,
        s.country_code ?? '',
        s.region ?? '',
        s.site_type ?? 'other',
        s.depth_min ?? null,
        s.depth_max ?? null,
        s.site_status ?? 'dive_site',
        s.verified ? 1 : 0,
        s.src ?? '',
        // A short, stable key for the detail URL (/dive-sites/<cc>/<uid>-<slug>).
        // Slugs repeat inside a country, so the id is what the URL carries; 12
        // hex characters keep collisions below 1 in 10,000.
        (s.id || '').replace(/-/g, '').slice(0, 12),
      ];
    })
    .filter(Boolean);

  const operators = await fetchAll(
    'id,name,slug,country_code,operator_type,location,email,phone,website,address,src:metadata->>source,unclaimed:metadata->>unclaimed',
    'operators',
  );
  const opRows = operators
    .map((o) => {
      const p = point(o.location);
      if (!p) return null;
      return [
        round(p[0]),
        round(p[1]),
        o.name,
        o.slug,
        o.country_code ?? '',
        o.operator_type ?? '',
        o.src ?? '',
        o.unclaimed === 'true' ? 1 : 0,
        (o.id || '').replace(/-/g, '').slice(0, 12),
        o.email ?? '',
        o.phone ?? '',
        o.website ?? '',
        o.address ?? '',
      ];
    })
    .filter(Boolean);

  const species = await fetchAll(
    'id,scientific_name,common_name,common_name_it,common_name_es,image_url,image_source,image_attribution,image_license,conservation_status,family,min_depth_m,max_depth_m,typical_length_cm',
    'species',
  );
  const spRows = species.map((s) => [
    s.id,
    s.scientific_name,
    s.common_name ?? '',
    s.common_name_it ?? '',
    s.common_name_es ?? '',
    s.image_url ?? '',
    s.conservation_status ?? '',
    s.family ?? '',
    s.min_depth_m ?? null,
    s.max_depth_m ?? null,
    s.typical_length_cm ?? null,
    s.image_source ?? '',
    s.image_attribution ?? '',
    s.image_license ?? '',
  ]);

  const write = (name, data) => {
    const file = path.join(outDir, name);
    fs.writeFileSync(file, JSON.stringify(data));
    const kb = (fs.statSync(file).size / 1024).toFixed(0);
    console.log(`${name}: ${data.length} rows, ${kb} KB`);
  };

  write('sites.json', siteRows);
  write('operators.json', opRows);
  write('species.json', spRows);

  // ---------------------------------------------------------------- countries
  //
  // The site detail and country pages must not download all 5 MB. So the
  // catalogue is also split by country: `countries.json` is the index (name,
  // slug, counts, bounding box) and `countries/<slug>.json` is that country's
  // rows. The detail page loads the index only to find a site's country, then
  // its own slice (40 KB–400 KB) — never the whole catalogue.
  const byCountry = new Map();
  const bucket = (code) => {
    if (!byCountry.has(code)) {
      byCountry.set(code, { code, sites: [], operators: 0, minLat: 90, maxLat: -90, minLng: 180, maxLng: -180 });
    }
    return byCountry.get(code);
  };
  for (const row of siteRows) {
    const c = bucket(row[4] || 'XX');
    c.sites.push(row);
    if (row[0] < c.minLat) c.minLat = row[0];
    if (row[0] > c.maxLat) c.maxLat = row[0];
    if (row[1] < c.minLng) c.minLng = row[1];
    if (row[1] > c.maxLng) c.maxLng = row[1];
  }
  for (const row of opRows) bucket(row[4] || 'XX').operators++;

  const countryDir = path.join(outDir, 'countries');
  fs.rmSync(countryDir, { recursive: true, force: true });
  fs.mkdirSync(countryDir, { recursive: true });

  const index = [];
  const seen = new Set();
  for (const c of byCountry.values()) {
    const name = countryName(c.code);
    let slug = slugify(name);
    // Two ISO codes can share a name; keep the index usable rather than unique.
    if (seen.has(slug)) slug = `${slug}-${c.code.toLowerCase()}`;
    seen.add(slug);
    const dive_site = c.sites.filter((s) => s[9] === 'dive_site').length;
    index.push([
      c.code,
      slug,
      name,
      dive_site,
      c.sites.length - dive_site,
      c.sites.length,
      c.operators,
      c.minLat,
      c.maxLat,
      c.minLng,
      c.maxLng,
    ]);
    fs.writeFileSync(path.join(countryDir, `${slug}.json`), JSON.stringify(c.sites));
  }
  index.sort((a, b) => b[5] - a[5]);
  write('countries.json', index);
  console.log(`countries/: ${index.length} country files`);

  fs.writeFileSync(
    path.join(outDir, 'meta.json'),
    JSON.stringify({
      generated_at: new Date().toISOString(),
      sites: { total: siteRows.length, dive_site: siteRows.filter((s) => s[9] === 'dive_site').length, wreck_registry: siteRows.filter((s) => s[9] === 'wreck_registry').length },
      operators: opRows.length,
      species: spRows.length,
    }),
  );

  console.log(`done in ${((Date.now() - started) / 1000).toFixed(1)}s`);
}

main().catch((err) => {
  console.error(err.message);
  process.exit(1);
});