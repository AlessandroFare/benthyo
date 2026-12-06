// Monthly sea-surface temperature per dive site, from the public NOAA/JPL MUR
// climatology on CoastWatch ERDDAP. No key, no account, 0.01 deg.
//
// Why this model: the site page had no seasonal water temperature at all, and
// dive logs only carry 19 rows. This fills the "how warm is it here in March?"
// gap with an average labelled as a model, never as a measurement. Visibility
// stays out (no ground truth, see docs/apis.md, CMEMS k490 probe).
//
// usage:
//   node etl/site-climate/index.mjs --dry --limit 5
//   node etl/site-climate/index.mjs --limit 500 --concurrency 4
//   node etl/site-climate/index.mjs                  # every site still missing
//   node etl/site-climate/index.mjs --recheck --limit 50
//   node etl/site-climate/index.mjs --ids ids.json   # fixed site ids
//
// Writes one row per (site, month) into public.site_climate. A site whose
// window has fewer than --min-months months of water is skipped, not guessed.

import fs from 'node:fs';
import path from 'node:path';

import { isUsable, parseCsv, pickMonthly, queryUrl } from './lib.mjs';

// ---- args ------------------------------------------------------------------
const argv = process.argv.slice(2);
const opt = (name, fallback = '') => {
  const i = argv.indexOf(`--${name}`);
  return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : fallback;
};
const flag = (name) => argv.includes(`--${name}`);

const DRY = flag('dry');
const RECHECK = flag('recheck');
const LIMIT = Number(opt('limit', 0));
const CONCURRENCY = Math.max(1, Number(opt('concurrency', 4)));
const MIN_MONTHS = Math.max(1, Number(opt('min-months', 10)));
const DELAY_MS = Math.max(0, Number(opt('delay', 150)));
// A 3x3 window is ~2.5x faster and is enough for open-water sites; a coastal
// site often lands on land cells, so retry wider before skipping it.
const RADIUS = Number(opt('radius', 0.01));
const FALLBACK_RADIUS = Number(opt('fallback-radius', 0.03));
const IDS = opt('ids') ? JSON.parse(fs.readFileSync(opt('ids'), 'utf8')) : null;

// ---- env -------------------------------------------------------------------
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

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function rest(pathname, init = {}, attempt = 0) {
  const r = await fetch(`${SB}/rest/v1/${pathname}`, {
    ...init,
    headers: { ...REST, ...(init.headers || {}) },
  });
  if ((r.status === 429 || r.status >= 500) && attempt < 3) {
    await sleep(1000 * (attempt + 1));
    return rest(pathname, init, attempt + 1);
  }
  if (!r.ok) throw new Error(`${pathname}: ${r.status} ${await r.text()}`);
  return r;
}

// ---- sites -----------------------------------------------------------------
// The chart RPC already returns every live dive site with its coordinates as
// [lat, lng, id, type, depth, name, region]; one call beats paging the table
// through a WKB geography column.
async function loadSites() {
  const r = await rest('rpc/dive_site_map_points_all', { method: 'POST', body: '{}' });
  const body = await r.json();
  const points = Array.isArray(body?.points) ? body.points : [];
  return points.map((p) => ({ lat: Number(p[0]), lon: Number(p[1]), id: p[2], name: p[5] }));
}

async function loadExisting() {
  if (RECHECK) return new Set();
  const seen = new Set();
  for (let from = 0; ; from += 1000) {
    const r = await rest(
      `site_climate?select=dive_site_id&order=dive_site_id&limit=1000&offset=${from}`,
    );
    const rows = await r.json();
    for (const row of rows) seen.add(row.dive_site_id);
    if (rows.length < 1000) break;
  }
  return seen;
}

// ---- write -----------------------------------------------------------------
const buffer = [];
let written = 0;

async function flush() {
  if (buffer.length === 0) return;
  const rows = buffer.splice(0, buffer.length);
  if (DRY) return;
  await rest('site_climate?on_conflict=dive_site_id,month', {
    method: 'POST',
    headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
    body: JSON.stringify(rows),
  });
  written += rows.length;
}

async function fetchMonths(site, radius) {
  let r;
  for (let attempt = 0; attempt < 4; attempt += 1) {
    r = await fetch(queryUrl(site.lat, site.lon, radius), {
      headers: { 'User-Agent': 'BenthyoETL/1.0 (https://benthyo.com; contact@benthyo.com)' },
    });
    if (r.ok || (r.status !== 429 && r.status < 500)) break;
    await sleep(1500 * (attempt + 1));
  }
  if (!r.ok) throw new Error(`ERDDAP ${r.status}`);
  return pickMonthly(parseCsv(await r.text()), site.lat, site.lon);
}

async function oneSite(site) {
  let months = await fetchMonths(site, RADIUS);
  if (!isUsable(months, MIN_MONTHS) && FALLBACK_RADIUS > RADIUS) {
    months = await fetchMonths(site, FALLBACK_RADIUS);
  }
  if (!isUsable(months, MIN_MONTHS)) return { site, months, skip: true };
  if (!DRY) {
    for (const m of months) {
      buffer.push({
        dive_site_id: site.id,
        month: m.month,
        mean_sst_c: m.meanSstC,
        source: 'jpl_mursst_clim_2003_2014',
        updated_at: new Date().toISOString(),
      });
    }
    if (buffer.length >= 240) await flush();
  }
  return { site, months, skip: false };
}

// ---- run -------------------------------------------------------------------
const sites = await loadSites();
let queue = sites;
if (IDS) {
  const wanted = new Set(IDS);
  queue = queue.filter((s) => wanted.has(s.id));
}
if (!RECHECK) {
  const existing = await loadExisting();
  queue = queue.filter((s) => !existing.has(s.id));
}
if (LIMIT > 0) queue = queue.slice(0, LIMIT);

console.log(
  `site-climate: ${queue.length} site(s) to fill of ${sites.length}` +
    `${DRY ? ' (dry)' : ''}${RECHECK ? ' (recheck)' : ''}`,
);

let done = 0;
let skipped = 0;
let failed = 0;

async function worker() {
  for (;;) {
    const site = queue.shift();
    if (!site) return;
    try {
      const result = await oneSite(site);
      if (result.skip) {
        skipped += 1;
        console.log(`  - ${site.name}: only ${result.months.length} month(s), skipped`);
      } else {
        const warm = result.months.reduce((a, b) => (b.meanSstC > a.meanSstC ? b : a));
        console.log(
          `${String(++done).padStart(4)} ${site.name.slice(0, 40).padEnd(40)} warm ${warm.meanSstC} C (month ${warm.month})`,
        );
      }
    } catch (e) {
      failed += 1;
      console.log(`  ! ${site.name}: ${e.message}`);
    }
    await sleep(DELAY_MS);
  }
}

await Promise.all(Array.from({ length: CONCURRENCY }, worker));
await flush();

console.log(
  `\nsites ${done}, skipped ${skipped}, failed ${failed}, months ${written}` +
    `${DRY ? ' (nothing written)' : ''}`,
);
if (failed > 0) process.exitCode = 1;
