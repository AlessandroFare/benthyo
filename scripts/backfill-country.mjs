/**
 * Fill `country_code` (and the admin hierarchy) from coordinates for sites the
 * sources could not place. 1,288 curated sites carried 'XX', which hides them
 * from every country filter and from any destination page.
 *
 * Reverse geocoding: Nominatim, 1 request/second per their usage policy. Each
 * row is written on its own, so the script is resumable: a re-run only picks
 * rows still at 'XX'. The admin fields land in `metadata.geo` for now; promote
 * them to columns when the destination pages are built.
 *
 * Usage:
 *   node scripts/backfill-country.mjs            # all XX rows
 *   MAX=5 node scripts/backfill-country.mjs      # smoke test
 */
import { readFileSync } from 'fs';

const env = readFileSync(new URL('../.env', import.meta.url), 'utf8');
const BASE = env.match(/^SUPABASE_URL=(.*)$/m)[1].trim();
const KEY = env.match(/^SUPABASE_SERVICE_ROLE_KEY=(.*)$/m)[1].trim();
const H = { apikey: KEY, Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json' };
const UA = 'BenthyoETL/1.0 (https://benthyo.com; dive-site ETL)';
const MAX = Number(process.env.MAX ?? Infinity);
const DELAY_MS = 1100;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** PostgREST returns geography as EWKB hex; read the point's X/Y. */
function ewkbPoint(hex) {
  const b = Buffer.from(hex, 'hex');
  // 1 byte order + 4 type + 4 SRID + 8 X + 8 Y. Little-endian only in practice.
  if (b[0] !== 1) return null;
  return { lng: b.readDoubleLE(9), lat: b.readDoubleLE(17) };
}

const BOX_REGIONS = new Set([
  'red_sea', 'north_atlantic', 'caribbean', 'indian_ocean', 'pacific',
  'australia_nz', 'mediterranean', 'south_atlantic', 'southeast_asia',
]);

async function reverse(lat, lng) {
  const q = new URLSearchParams({
    format: 'jsonv2', lat: String(lat), lon: String(lng), zoom: '10',
    addressdetails: '1', 'accept-language': 'en',
  });
  for (let attempt = 0; attempt < 3; attempt++) {
    const r = await fetch(`https://nominatim.openstreetmap.org/reverse?${q}`, {
      headers: { 'User-Agent': UA },
    });
    if (r.ok) return r.json();
    if (r.status === 429 || r.status >= 500) { await sleep(5000 * (attempt + 1)); continue; }
    throw new Error(`HTTP ${r.status}`);
  }
  throw new Error('rate limited');
}

async function page(offset) {
  const r = await fetch(
    `${BASE}/rest/v1/dive_sites?select=id,name,region,country_code,location,metadata` +
      `&site_status=eq.dive_site&deleted_at=is.null&country_code=eq.XX&order=id&limit=500&offset=${offset}`,
    { headers: H },
  );
  if (!r.ok) throw new Error(`list HTTP ${r.status}`);
  return r.json();
}

let done = 0, failed = 0, skipped = 0;
for (;;) {
  // Always read from offset 0: placed rows leave the XX set, so offset paging
  // over a shrinking result would skip half of them.
  const rows = await page(0);
  if (rows.length === 0) break;
  const before = done;
  for (const row of rows) {
    if (done + failed + skipped >= MAX) break;
    const pt = ewkbPoint(row.location);
    if (!pt || !Number.isFinite(pt.lat) || !Number.isFinite(pt.lng)) { skipped++; continue; }
    try {
      const j = await reverse(pt.lat, pt.lng);
      const a = j.address ?? {};
      const country = (a.country_code ?? '').toUpperCase();
      if (!/^[A-Z]{2}$/.test(country)) { skipped++; await sleep(DELAY_MS); continue; }
      const admin1 = a.state ?? a.province ?? a.region ?? null;
      const admin2 = a.county ?? a.municipality ?? null;
      const locality = a.city ?? a.town ?? a.village ?? a.hamlet ?? null;
      const region =
        !row.region || BOX_REGIONS.has(row.region) || row.region === a.country
          ? (admin2 ?? admin1 ?? locality ?? row.region)
          : row.region;
      const body = {
        country_code: country,
        region,
        metadata: {
          ...(row.metadata ?? {}),
          geo: { country: a.country ?? null, admin1, admin2, locality, source: 'nominatim', at: new Date().toISOString() },
        },
      };
      const w = await fetch(`${BASE}/rest/v1/dive_sites?id=eq.${row.id}`, {
        method: 'PATCH', headers: { ...H, Prefer: 'return=minimal' }, body: JSON.stringify(body),
      });
      if (!w.ok) throw new Error(`patch HTTP ${w.status}`);
      done++;
      if (done % 25 === 0) console.log(`${done} done, ${failed} failed, ${skipped} skipped`);
    } catch (err) {
      failed++;
      console.log(`fail ${row.name}: ${err instanceof Error ? err.message : String(err)}`);
    }
    await sleep(DELAY_MS);
  }
  if (done + failed + skipped >= MAX) break;
  if (done === before) {
    console.log(`no progress in a full page (${failed} failed, ${skipped} skipped) — stopping`);
    break;
  }
}
console.log(`finished: ${done} placed, ${failed} failed, ${skipped} skipped`);
