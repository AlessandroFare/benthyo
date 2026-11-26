/**
 * Replace the FABRICATED depth_max on dive sites that never had a source depth.
 *
 * Four mappers fall back to a hardcoded 30 when the source carries no depth and
 * none of them sets metadata.depth_estimated, so the app stated
 * "MAX DEPTH 30 m" as fact on 3,097 curated sites (overpass 1,656,
 * wikivoyage 1,205, the retired Google Maps importer 236). See
 * supabase/migrations/096_flag_estimated_depths.sql for the honesty half of
 * this fix; this script is the other half, replacing the made-up number with
 * the measured seabed.
 *
 * The measurement comes from GMRT PointServer (free, key-less, no GDAL):
 *   GET https://www.gmrt.org/services/PointServer?latitude=..&longitude=..&format=json
 *   {"elevation":"-8"}   // signed metres: negative below sea level
 *
 * IMPORTANT: this is the SEABED, not the dive. A pinnacle rising from 40 m to
 * 8 m reads ~40 m here. So every row keeps depth_estimated = true and the app
 * renders "~40 m / MAX DEPTH (EST.)" — an estimate, never the diveable range.
 * A reading deeper than MAX_PLAUSIBLE_DEPTH_M (a real dive site is not 200 m
 * down; the coordinates are usually wrong) is kept only in metadata, so the
 * app cannot show a nonsense depth while a moderator can still see it.
 *
 *   node scripts/backfill-depth.mjs --dry     # report only, no writes
 *   node scripts/backfill-depth.mjs           # write
 *
 * Bands: a reading below 5 m means the pin is on the shore and one above 60 m
 * means the coordinate is wrong; both are kept in metadata.seabed_depth_m only,
 * so the app never shows a nonsense depth. The reading is the seabed at the pin,
 * so shoreline pins are not rescued by sampling neighbouring water points —
 * shortcut: one point per site, upgrade if the shallow/land share stays high
 * after the coordinates are cleaned.
 *
 * Run alone, in a quiet window: ~3.1k GMRT lookups, then one UPDATE per batch.
 */
import { connect } from './pg-connect.mjs';

const ARGS = process.argv.slice(2);
const DRY = ARGS.includes('--dry');
const CONCURRENCY = Number(process.env.BACKFILL_CONCURRENCY ?? 3);
const GMRT_POINT = 'https://www.gmrt.org/services/PointServer';

// A dive site deeper than this is a coordinate error, not a site; keep the
// reading out of depth_max (see the header).
const MAX_PLAUSIBLE_DEPTH_M = 60;

// A seabed shallower than this means the pin sits on the beach or in a lagoon,
// not on the site — GMRT answered, but not about the dive site.
const MIN_PLAUSIBLE_DEPTH_M = 5;

/** The set the mappers fabricated: no source depth, so depth_max is the 30 fallback. */
const TARGET = `
  site_status = 'dive_site'
  AND deleted_at IS NULL
  AND depth_min = 0
  AND depth_max = 30
  AND metadata->>'source' IN ('overpass', 'wikivoyage', 'apify_google_maps')
`;

/** Signed elevation (m) to depth below sea level (m, positive), or null. */
export function elevationToDepth(elevation) {
  const metres = Number(elevation);
  if (!Number.isFinite(metres) || metres >= 0) return null; // land, sea level, junk
  return Math.round(-metres * 10) / 10;
}

/** Self-check for the one rule that must never write a bad number. */
function selfCheck() {
  const cases = [
    ['-8', 8],
    ['-1200.44', 1200.4],
    ['12', null], // dry land
    ['0', null], // coastline
    [null, null],
    ['n/a', null],
    ['', null],
  ];
  for (const [input, want] of cases) {
    const got = elevationToDepth(input);
    if (got !== want) throw new Error(`elevationToDepth(${JSON.stringify(input)}) = ${got}, want ${want}`);
  }
}

/** { depth, elevation }: elevation is kept so the report can tell land from no data. */
async function seabedReading(lat, lon) {
  const url = `${GMRT_POINT}?latitude=${lat}&longitude=${lon}&format=json`;
  try {
    const response = await fetch(url, {
      headers: { 'User-Agent': 'BenthyoETL/1.0 (https://benthyo.com; depth backfill)' },
      signal: AbortSignal.timeout(25000),
    });
    if (!response.ok) return { depth: null, elevation: null };
    const { elevation } = await response.json();
    return { depth: elevationToDepth(elevation), elevation: Number(elevation) };
  } catch {
    return { depth: null, elevation: null };
  }
}

/** Run `worker` over `items`, at most `size` at a time. */
async function mapPool(items, size, worker) {
  const out = new Array(items.length);
  let next = 0;
  await Promise.all(
    Array.from({ length: Math.min(size, items.length) }, async () => {
      while (next < items.length) {
        const i = next;
        next += 1;
        out[i] = await worker(items[i], i);
      }
    }),
  );
  return out;
}

async function main() {
  selfCheck();
  const client = await connect();
  try {
    if (DRY) console.log('DRY RUN — no writes\n');

    const { rows: sites } = await client.query(
      `select id, name, ST_Y(location::geometry) as lat, ST_X(location::geometry) as lon
       from dive_sites where ${TARGET} order by name`,
    );
    console.log(`${sites.length} sites carry a fabricated depth_max`);

    const startedAt = Date.now();
    let done = 0;
    const readings = await mapPool(sites, CONCURRENCY, async (site) => {
      const reading = await seabedReading(site.lat, site.lon);
      done += 1;
      if (done % 250 === 0) {
        const rate = done / ((Date.now() - startedAt) / 1000);
        console.log(`  ${done}/${sites.length} (${rate.toFixed(1)}/s)`);
      }
      return { id: site.id, name: site.name, ...reading };
    });

    const found = readings.filter((r) => r.depth !== null);
    const land = readings.filter((r) => r.elevation !== null && r.elevation >= 0);
    const noData = readings.filter((r) => r.elevation === null);
    const plausible = found.filter(
      (r) => r.depth >= MIN_PLAUSIBLE_DEPTH_M && r.depth <= MAX_PLAUSIBLE_DEPTH_M,
    );
    const shallow = found.filter((r) => r.depth < MIN_PLAUSIBLE_DEPTH_M);
    const tooDeep = found.filter((r) => r.depth > MAX_PLAUSIBLE_DEPTH_M);
    const values = plausible.map((r) => r.depth).sort((a, b) => a - b);
    const median = values.length ? values[Math.floor(values.length / 2)] : null;

    // Where the plausible readings actually fall: a pile at one bucket would
    // mean the coordinate set, not the bathymetry, is what we measured.
    const buckets = [0, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60];
    const histogram = buckets.slice(0, -1).map((low, i) => {
      const high = buckets[i + 1];
      const n = values.filter((d) => d >= low && d < high).length;
      return `${low}-${high}m ${n}`;
    });

    console.log(
      `\nGMRT: ${found.length} below sea level, ${land.length} on land, ${noData.length} no data` +
        `\n  depth_max will be set on ${plausible.length} (${MIN_PLAUSIBLE_DEPTH_M}-${MAX_PLAUSIBLE_DEPTH_M} m)` +
        `\n  ${shallow.length} shallower than ${MIN_PLAUSIBLE_DEPTH_M} m (pin on the shore) — metadata only` +
        `\n  ${tooDeep.length} deeper than ${MAX_PLAUSIBLE_DEPTH_M} m (bad coordinate) — metadata only` +
        `\n  median ${median} m, buckets: ${histogram.join(' | ')}`,
    );
    console.log('\nsample:');
    for (const r of readings.slice(0, 8)) {
      console.log(`  ${String(r.name).slice(0, 40).padEnd(42)} ${r.depth ?? '—'} m`);
    }

    if (DRY) return;

    // One UPDATE per batch: the value and its provenance travel together, and
    // the write volume stays around the batch count instead of the row count.
    const BATCH = 500;
    let touched = 0;
    for (let i = 0; i < found.length; i += BATCH) {
      const batch = found.slice(i, i + BATCH);
      const ids = batch.map((r) => r.id);
      const depths = batch.map((r) => r.depth);
      const { rowCount } = await client.query(
        `update dive_sites ds set
           depth_max = case
             when v.d between ${MIN_PLAUSIBLE_DEPTH_M} and ${MAX_PLAUSIBLE_DEPTH_M} then v.d
             else ds.depth_max
           end,
           metadata = ds.metadata || jsonb_build_object(
             'depth_estimated', true,
             'seabed_depth_m', v.d,
             'depth_source', 'gmrt'
           )
         from unnest($1::uuid[], $2::numeric[]) as v(id, d)
         where ds.id = v.id`,
        [ids, depths],
      );
      touched += rowCount;
    }

    // Anything GMRT could not resolve (land, no data) must stop claiming its
    // fabricated 30 m as fact.
    const flagged = await client.query(
      `update dive_sites set metadata = metadata || '{"depth_estimated": true}'::jsonb
       where ${TARGET} and not (metadata ? 'depth_estimated')`,
    );

    console.log(
      `\nwrote the measured depth_max on ${plausible.length} sites` +
        ` (${touched} rows also got metadata.seabed_depth_m),` +
        `\nflagged ${flagged.rowCount} still at the 30 m fallback as estimated`,
    );

    const { rows: after } = await client.query(
      `select
         count(*) filter (where metadata->>'depth_source' = 'gmrt') as from_gmrt,
         count(*) filter (where metadata->>'depth_estimated' = 'true') as flagged,
         count(*) filter (where depth_max = 30) as still_30
       from dive_sites
       where site_status = 'dive_site' and deleted_at is null
         and metadata->>'source' in ('overpass', 'wikivoyage', 'apify_google_maps')`,
    );
    console.log('after:', JSON.stringify(after[0]));
  } finally {
    await client.end();
  }
}

await main();
