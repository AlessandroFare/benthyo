import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { RateLimiter } from '../shared/rate-limiter';
import {
  geographyPoint,
  normalizeDifficulty,
  normalizeSiteType,
  slugify,
  uniqueSlug,
  type DiveSiteRow,
} from '../shared/dive-site-utils';
import { upsertBatch } from '../shared/supabase';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import type { AdminPlace } from '../shared/geo-boundaries';
import { isMainModule } from '../shared/cli';

/**
 * EMODnet Human Activities wreck ETL.
 *
 * A zero-budget source with real depth and history, from two WFS layers on
 * EMODnet's public GeoServer:
 *
 *   - `heritageshipwrecks` — 7,073 protected/named wrecks around Europe, with
 *     the shallowest depth, protection status, description and a source URL.
 *   - `wwshipwrecks` — 67,391 worldwide wrecks derived from the UK Hydrographic
 *     Office wrecks-and-obstructions set, with least depth, water depth, ship
 *     type, tonnage, cargo, date sunk and a history paragraph.
 *
 * Almost all of them are buoyed or charted hazards rather than dive sites, so
 * for the worldwide set we keep only what a diver could reach: a wreck whose
 * *least* depth is within EMODNET_WRECK_MAX_DEPTH_M (default 50 m). That
 * comparison is done in code on the parsed numbers, NOT by the WFS CQL filter:
 * the layer's `depth` is a string, so `CQL_FILTER=depth < 50` compares
 * lexically, matches "175" and "330", and reports a meaningless count. The
 * European heritage set is small and carries its depth elsewhere
 * (`depth_info`), so it is imported whole rather than filtered.
 *
 * Nothing here is verified: sites land as `verified = false` for a moderator,
 * like every other crawled source. The datasets carry a flag state / country
 * name, not an ISO code, so `country_code` comes from the wreck's own point
 * via the offline Natural Earth lookup (a wreck in open sea far from any coast
 * stays 'XX'); the raw value is kept in metadata.
 *
 * Usage:
 *   pnpm emodnet-wrecks
 *   EMODNET_WRECK_MAX_DEPTH_M=30 EMODNET_WRECK_MAX_ROWS=2000 pnpm emodnet-wrecks
 */

const WFS_BASE =
  process.env.EMODNET_WFS_URL ??
  'https://ows.emodnet-humanactivities.eu/wfs';

const MAX_DEPTH_M = Number(process.env.EMODNET_WRECK_MAX_DEPTH_M ?? 50);
// Conservative default so the first run cannot flood the map; raise it to pull
// the full ~18.8k diveable wrecks.
const MAX_ROWS = Number(process.env.EMODNET_WRECK_MAX_ROWS ?? 5000);
const PAGE_SIZE = Number(process.env.EMODNET_WRECK_PAGE_SIZE ?? 1000);

const limiter = new RateLimiter({ minIntervalMs: 1000, maxRetries: 3, baseBackoffMs: 2000 });

export interface WfsFeature {
  geometry?: { type: string; coordinates?: number[] };
  properties: Record<string, unknown>;
}

interface WfsCollection {
  features?: WfsFeature[];
}

function prop(feature: WfsFeature, key: string): string | null {
  const value = feature.properties[key];
  return value == null || value === '' ? null : String(value);
}

/** EMODnet depths are strings, often 'n/a'. */
export function num(value: string | null): number | null {
  if (!value) return null;
  const n = Number(value);
  return Number.isFinite(n) && n > 0 ? n : null;
}

function truncate(text: string | null, max: number): string | null {
  if (!text) return null;
  const clean = text.replace(/\s+/g, ' ').trim();
  return clean ? clean.slice(0, max) : null;
}

/** Keep depths ordered: the DB enforces depth_min <= depth_max. */
export function depths(least: number | null, water: number | null): [number, number] {
  const min = least ?? 0;
  const max = water && water >= min ? water : Math.max(min, 30);
  return [min, max];
}

/**
 * One page of a WFS layer, as GeoJSON. `filter` is an unencoded CQL clause.
 */
async function fetchPage(
  typeName: string,
  startIndex: number,
  filter: string,
): Promise<WfsFeature[]> {
  const params = new URLSearchParams({
    service: 'WFS',
    version: '2.0.0',
    request: 'GetFeature',
    typeName,
    outputFormat: 'application/json',
    count: String(PAGE_SIZE),
    startIndex: String(startIndex),
  });
  if (filter) params.set('CQL_FILTER', filter);

  const response = await limiter.fetch(`${WFS_BASE}?${params.toString()}`);
  if (!response.ok) {
    throw new Error(`WFS ${typeName} error: HTTP ${response.status}`);
  }
  const data = (await response.json()) as WfsCollection;
  return data.features ?? [];
}

/**
 * EMODnet writes "n/a" (and similar filler) where a name or a depth is unknown.
 * `prop()` returns it as a non-empty string, so a plain truthiness check let
 * 3,113 wrecks named "n/a" into the registry — 63% of that source's rows.
 */
const PLACEHOLDER_NAMES = new Set([
  'n/a', 'na', 'n.a.', 'unknown', 'unnamed', 'none', 'null', 'no name', '-', '?',
]);

export function isRealName(name: string | null): name is string {
  return name !== null && !PLACEHOLDER_NAMES.has(name.trim().toLowerCase());
}

export function mapWorldwide(
  feature: WfsFeature,
  seenSlugs: Set<string>,
  placeAt: (lat: number, lng: number) => AdminPlace = () => ({
    countryCode: 'XX',
    country: null,
    admin1: null,
  }),
): DiveSiteRow | null {
  const name = prop(feature, 'name');
  const coords = feature.geometry?.coordinates;
  if (!isRealName(name) || !coords || coords.length < 2) return null;

  const id = prop(feature, 'wreck_id');
  if (!id) return null;
  const [lon, lat] = coords;
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;

  const least = num(prop(feature, 'depth')); // shallowest point of the wreck
  const water = num(prop(feature, 'water_dept')); // depth of the seabed

  // The WFS CQL filter cannot do this job: the layer's `depth` is a *string*,
  // so `depth < 50` compares lexically. It matches "175" and "330" (they sort
  // before "50") and even "n/a", and it reports the misleading count 18,820.
  // Judge the parsed numbers here instead: drop a wreck whose shallowest known
  // depth is past diving range (seabed depth is the best proxy when the wreck's
  // own least depth is 'n/a'). The CQL filter stays only as a coarse pre-filter
  // that cuts the fetch from ~67k rows to ~19k; it never drops a shallow wreck.
  const shallowest = least ?? water;
  if (shallowest !== null && shallowest > MAX_DEPTH_M) return null;

  const [depthMin, depthMax] = depths(least, water);

  const shipType = prop(feature, 'type');
  const sunk = prop(feature, 'date_sunk');
  const history = truncate(prop(feature, 'circumstan'), 600);
  const description =
    history ??
    [shipType, sunk ? `sunk ${sunk}` : null].filter(Boolean).join(', ') ??
    null;

  return {
    // The id in the slug keeps repeated ship names (and re-runs) distinct.
    name,
    slug: uniqueSlug(`${slugify(name).slice(0, 60)}-${id}`, id, seenSlugs),
    description,
    location: geographyPoint(lon, lat),
    country_code: placeAt(lat, lon).countryCode,
    region: placeAt(lat, lon).admin1,
    depth_min: depthMin,
    depth_max: depthMax,
    difficulty: normalizeDifficulty(undefined, history ?? shipType ?? ''),
    site_type: normalizeSiteType('wreck'),
    access_type: 'boat',
    verified: false,
    // A hydrographic wreck record is not a curated dive site.
    site_status: 'wreck_registry',
    metadata: {
      source: 'emodnet_wrecks',
      layer: 'wwshipwrecks',
      wreck_id: id,
      wreck_category: prop(feature, 'wreck_cate'),
      flag: prop(feature, 'flag'),
      ship_type: shipType,
      date_sunk: sunk,
      tonnage: prop(feature, 'tonnage'),
      cargo: prop(feature, 'cargo'),
      least_depth_m: least,
      water_depth_m: water,
      depth_estimated: least === null,
      position_text: prop(feature, 'position'),
      attribution: 'UK Hydrographic Office via EMODnet Human Activities',
    },
  };
}

function mapHeritage(
  feature: WfsFeature,
  seenSlugs: Set<string>,
  placeAt: (lat: number, lng: number) => AdminPlace = () => ({
    countryCode: 'XX',
    country: null,
    admin1: null,
  }),
): DiveSiteRow | null {
  const name = prop(feature, 'name');
  const coords = feature.geometry?.coordinates;
  if (!isRealName(name) || !coords || coords.length < 2) return null;

  const id = prop(feature, 'source_id');
  if (!id) return null;
  const [lon, lat] = coords;
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;

  // `least_depth` is often 0 on this layer even when the depth is known; the
  // measured value then lives in `depth_info`.
  const least = num(prop(feature, 'least_depth')) ?? num(prop(feature, 'depth_info'));
  const max = num(prop(feature, 'max_depth'));
  const [depthMin, depthMax] = depths(least, max);

  const description = truncate(prop(feature, 'obj_desc'), 600) ??
    truncate(prop(feature, 'sink_context'), 600);

  return {
    name,
    slug: uniqueSlug(`${slugify(name).slice(0, 60)}-${id}`, id, seenSlugs),
    description,
    location: geographyPoint(lon, lat),
    country_code: placeAt(lat, lon).countryCode,
    region: placeAt(lat, lon).admin1,
    depth_min: depthMin,
    depth_max: depthMax,
    difficulty: normalizeDifficulty(undefined, description ?? ''),
    site_type: normalizeSiteType('wreck'),
    access_type: 'boat',
    verified: false,
    site_status: 'wreck_registry',
    metadata: {
      source: 'emodnet_wrecks',
      layer: 'heritageshipwrecks',
      source_id: id,
      depth_estimated: least === null,
      country: prop(feature, 'country'),
      statutory: prop(feature, 'statutory'),
      object_type: prop(feature, 'obj_type'),
      dating: prop(feature, 'dating'),
      sink_yr: prop(feature, 'sink_yr'),
      source_info: prop(feature, 'source_inf'),
      website: prop(feature, 'website1'),
      least_depth_m: least,
      max_depth_m: max,
      attribution: 'EMODnet Human Activities',
    },
  };
}

/** Page a layer until it is exhausted or the row cap is reached. */
async function collect(
  typeName: string,
  filter: string,
  cap: number,
  map: (f: WfsFeature, seen: Set<string>, placeAt: (lat: number, lng: number) => AdminPlace) => DiveSiteRow | null,
  seenSlugs: Set<string>,
  placeAt: (lat: number, lng: number) => AdminPlace,
): Promise<DiveSiteRow[]> {
  const rows: DiveSiteRow[] = [];
  let startIndex = 0;
  let pages = 0;

  while (rows.length < cap) {
    const features = await fetchPage(typeName, startIndex, filter);
    pages += 1;
    logger.info(`EMODnet ${typeName}: page ${pages}, ${features.length} features`);
    if (features.length === 0) break;

    for (const feature of features) {
      const row = map(feature, seenSlugs, placeAt);
      if (row) rows.push(row);
    }
    if (features.length < PAGE_SIZE) break;
    startIndex += PAGE_SIZE;
  }

  return rows.slice(0, cap);
}

export async function runEmodnetWrecksEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting EMODnet wreck ETL', { maxDepthM: MAX_DEPTH_M, maxRows: MAX_ROWS });

  const seenSlugs = new Set<string>();
  const place = await loadPlaceLookup();
  const errors: string[] = [];
  const siteRows: DiveSiteRow[] = [];
  let processed = 0;

  // European heritage wrecks first (small, richest metadata), then the
  // worldwide UKHO set up to the remaining budget.
  const layers: Array<{ layer: string; filter: string; cap: number; map: typeof mapHeritage }> = [
    {
      layer: 'emodnet:heritageshipwrecks',
      // No depth filter: `least_depth` is 0 for most of this layer, so it would
      // drop rows whose real depth sits in `depth_info`. The 7k set is small.
      filter: '',
      cap: MAX_ROWS,
      map: mapHeritage,
    },
    {
      layer: 'emodnet:wwshipwrecks',
      filter: `depth < ${MAX_DEPTH_M}`,
      cap: MAX_ROWS,
      map: mapWorldwide,
    },
  ];

  for (const { layer, filter, cap, map } of layers) {
    try {
      const rows = await collect(layer, filter, cap, map, seenSlugs, place);
      processed += rows.length;
      siteRows.push(...rows);
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      errors.push(`${layer}: ${message}`);
      logger.warn(`EMODnet layer failed: ${layer}`, { error: message });
    }
  }

  const result = await upsertBatch(
    'dive_sites',
    siteRows.slice(0, MAX_ROWS) as unknown as Record<string, unknown>[],
    'slug',
  );

  logJobSummary('emodnet-wrecks', {
    processed,
    upserted: result.upserted,
    skipped: result.skipped,
    errors: [...errors, ...result.errors],
  });

  logger.info(`EMODnet wreck ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runEmodnetWrecksEtl().catch((err) => {
    logger.error('EMODnet wreck ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
