import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { RateLimiter } from '../shared/rate-limiter';
import {
  buildOverpassQuery,
  countryRegions,
  geographyPoint,
  normalizeAccessType,
  normalizeCountryCode,
  normalizeDifficulty,
  normalizeSiteType,
  OVERPASS_REGIONS,
  slugify,
  uniqueSlug,
  WORLD_COUNTRY_CODES,
  isBusinessName,
  type DiveSiteRow,
  type OverpassElement,
  type OverpassRegion,
  type OverpassResponse,
} from '../shared/dive-site-utils';
import { upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

/**
 * Overpass API endpoints. All are free public instances. A descriptive
 * User-Agent is REQUIRED (see OVERPASS_UA) — mirrors return 429/406 without it.
 */
const OVERPASS_MIRRORS = Array.from(
  new Set([
    process.env.OVERPASS_API_URL ?? 'https://overpass-api.de/api/interpreter',
    'https://overpass-api.de/api/interpreter',
    // These two accept the query but can hang for minutes: keep last, and let
    // the 90s client timeout fail them over.
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
    // Removed: overpass.osm.ch. It answers 200 in ~0.1s with `elements: []`
    // for queries that other mirrors answer with real data (verified: 0 vs 3
    // nodes on a Valletta city block), and an XML error page for others. Its
    // empty answers merged silently, so tiles it "served" lost their data with
    // nothing logged. Do not re-add a mirror without checking it returns the
    // same elements as overpass-api.de on a known-populated box.
  ]),
);

/**
 * Overpass regions span huge bounding boxes (e.g. indian_ocean is 60°×35°)
 * that make public mirrors time out (HTTP 504) or reject (HTTP 406). Tile every
 * region into small sub-boxes that are queried independently and merged.
 */
const MAX_TILE_SPAN = Number(process.env.OVERPASS_TILE_SPAN_DEG ?? 20);

function tileRegion(region: OverpassRegion, maxSpan = MAX_TILE_SPAN): OverpassRegion[] {
  // A country area is precomputed geometry, not a box: one query, never tiled.
  if (region.iso) return [region];

  // A wrapping box (east < west, e.g. pacific) becomes two non-wrapping boxes.
  const boxes = region.east < region.west
    ? [{ ...region, east: 180 }, { ...region, west: -180 }]
    : [region];

  const out: OverpassRegion[] = [];
  for (const b of boxes) {
    const latSteps = Math.max(1, Math.ceil((b.north - b.south) / maxSpan));
    const lonSteps = Math.max(1, Math.ceil((b.east - b.west) / maxSpan));
    for (let i = 0; i < latSteps; i++) {
      for (let j = 0; j < lonSteps; j++) {
        out.push({
          name: `${region.name}_${i}${j}`,
          south: b.south + ((b.north - b.south) * i) / latSteps,
          north: b.south + ((b.north - b.south) * (i + 1)) / latSteps,
          west: b.west + ((b.east - b.west) * j) / lonSteps,
          east: b.west + ((b.east - b.west) * (j + 1)) / lonSteps,
        });
      }
    }
  }
  return out;
}

function countryFromTags(tags: Record<string, string>): string {
  const iso = tags['ISO3166-1:alpha2'] ?? tags['addr:country'];
  return normalizeCountryCode(iso);
}

function inferSiteTypeFromTags(tags: Record<string, string>): string {
  // Check structured OSM tags first (more reliable than name/description heuristics)
  const seamarkType = tags['seamark:type'] ?? '';
  if (seamarkType === 'wreck' || tags.historic === 'wreck') return 'wreck';
  if (seamarkType === 'rock' || seamarkType === 'underwater_rock') return 'pinnacle';

  const sport = tags.sport ?? '';
  if (sport === 'freediving') return 'other'; // open water / blue water

  const hint = `${tags.name ?? ''} ${tags.description ?? ''} ${tags['description:en'] ?? ''}`.toLowerCase();
  if (hint.includes('wreck') || hint.includes('relitto') || hint.includes('epave')) return 'wreck';
  if (hint.includes('wall') || hint.includes('drop-off') || hint.includes('paroi')) return 'wall';
  if (hint.includes('cave') || hint.includes('grotta') || hint.includes('caverne')) return 'cave';
  if (hint.includes('pinnacle') || hint.includes('seamount') || hint.includes('pinnacolo')) return 'pinnacle';
  if (hint.includes('muck') || hint.includes('sand') || hint.includes('sabbia')) return 'muck';
  return 'reef';
}

/**
 * First useful number in an OSM depth value. The tags are free text: "30",
 * "30 m", "5-30" (a range — the deeper end is the site's max depth), "-12" for
 * a charted depth below datum.
 */
function parseMeters(raw: string | undefined): number | null {
  if (!raw) return null;
  const numbers = raw.match(/\d+(?:\.\d+)?/g);
  if (!numbers) return null;
  const value = Math.max(...numbers.map(Number));
  return Number.isFinite(value) && value > 0 ? value : null;
}

/**
 * OSM POIs that are businesses, not dive sites. The site query matches
 * `sport=scuba_diving` / `sport:scuba_diving=yes`, which dive centres and shops
 * tag themselves with too; imported as sites they duplicated the `operators`
 * table (396 rows on prod). The operator ETL already reads the same objects.
 */
export function isBusinessPoi(tags: Record<string, string>): boolean {
  const amenity = tags.amenity ?? '';
  if (amenity === 'dive_centre' || amenity === 'dive_center' || amenity === 'dive_school') {
    return true;
  }
  if (tags.shop === 'scuba_diving') return true;
  if (tags.office?.includes('dive')) return true;
  if (tags.tourism === 'hotel' || tags.tourism === 'resort') return true;
  // A pool / gym where people train is not a site you travel to dive.
  if (tags.leisure === 'sports_centre') return true;
  return false;
}

function mapElement(
  el: OverpassElement,
  region: OverpassRegion,
  seenSlugs: Set<string>,
): DiveSiteRow | null {
  const tags = el.tags ?? {};
  if (isBusinessPoi(tags)) return null;
  const name = tags.name ?? tags['name:en'];
  if (!name) return null;
  // The tag check above misses a node tagged as a dive site whose name is a
  // business ("Dive Shop"); the name check catches it.
  if (isBusinessName(name)) return null;

  const lat = el.lat ?? el.center?.lat;
  const lon = el.lon ?? el.center?.lon;
  if (lat == null || lon == null) return null;

  const baseSlug = slugify(name);
  const slug = uniqueSlug(baseSlug, String(el.id), seenSlugs);
  const hint = `${tags.description ?? ''} ${tags['description:en'] ?? ''}`;
  // The dive community's own tags carry a real depth and beat the GMRT seabed
  // estimate for the same pin (ADR-020). `scuba_diving:maxdepth` is the deepest
  // point, `scuba_diving:depth` the site depth; then the charted seamark depth.
  const rawDepth =
    tags['scuba_diving:maxdepth'] ??
    tags['scuba_diving:depth'] ??
    tags['seamark:depth'] ??
    tags.depth ??
    tags.max_depth;
  const depthValue = parseMeters(rawDepth);
  const hasSourceDepth = depthValue != null;
  const depthMax = hasSourceDepth ? depthValue : 30;
  const depthMin = parseMeters(tags.min_depth ?? tags['seamark:depth:minimum']) ?? 0;

  return {
    name,
    slug,
    description: tags.description ?? tags['description:en'] ?? null,
    location: geographyPoint(lon, lat),
    // A country area scope knows its ISO even when the element carries no tag.
    country_code: region.iso ?? countryFromTags(tags),
    region: tags['addr:state'] ?? tags['addr:region'] ?? tags['addr:city'] ?? region.iso ?? region.name,
    depth_min: depthMin,
    depth_max: depthMax,
    difficulty: normalizeDifficulty(undefined, hint),
    site_type: normalizeSiteType(inferSiteTypeFromTags(tags)),
    access_type: normalizeAccessType(tags['scuba_diving:entry'], hint),
    verified: false,
    metadata: {
      source: 'overpass',
      license: 'ODbL-1.0',
      attribution: '© OpenStreetMap contributors',
      region: region.name,
      osm_type: el.type,
      osm_id: el.id,
      // The 30 m fallback is not a measurement; the app must not state it as one.
      depth_estimated: !hasSourceDepth,
      tags,
    },
  };
}

/** Overpass asks for a descriptive User-Agent; some mirrors reject without one. */
const OVERPASS_UA = 'BenthyoETL/1.0 (https://benthyo.com; dive-site ETL)';

/**
 * Full passes over every mirror before a tile is given up as failed. Public
 * mirrors rate-limit per IP, so retrying the whole set with a pause recovers
 * most transient 429/503/504s.
 */
const OVERPASS_PASSES = Number(process.env.OVERPASS_PASSES ?? 4);

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Overpass pacing: 3s between requests, 90s client timeout (slow mirrors hang
 * for minutes instead of failing). Retry/backoff and mirror failover are
 * handled in fetchWithRetry; the limiter only paces (no internal retries).
 */
const limiter = new RateLimiter({ minIntervalMs: 3000, maxRetries: 0, baseBackoffMs: 0, timeoutMs: 90_000 });

export async function fetchOverpass(
  region: OverpassRegion,
  query: string,
  opts: { tileSpanDeg?: number } = {},
): Promise<OverpassElement[]> {
  const subRegions = tileRegion(region, opts.tileSpanDeg);
  const allElements: OverpassElement[] = [];

  for (const sub of subRegions) {
    const label = subRegions.length > 1 ? `${region.name} (${sub.name})` : region.name;
    const elements = await fetchWithRetry(sub, label, query);
    allElements.push(...elements);
  }

  if (subRegions.length > 1) {
    logger.info(`Overpass ${region.name}: ${allElements.length} total elements (${subRegions.length} sub-queries)`);
  }
  return allElements;
}

function fetchRegion(region: OverpassRegion): Promise<OverpassElement[]> {
  return fetchOverpass(region, buildOverpassQuery(region));
}

/**
 * Fetch a single tile: every mirror, then every pass, with a pause between
 * passes. Public Overpass mirrors rate-limit per IP, so a single sweep drops
 * regions that a second sweep would have served.
 */
async function fetchWithRetry(
  region: OverpassRegion,
  label: string,
  query: string,
): Promise<OverpassElement[]> {
  logger.info(`Overpass query: ${label}`);

  let lastError: Error | null = null;

  const totalAttempts = OVERPASS_MIRRORS.length * OVERPASS_PASSES;
  for (let attempt = 0; attempt < totalAttempts; attempt++) {
    const endpoint = OVERPASS_MIRRORS[attempt % OVERPASS_MIRRORS.length];
    try {
      const response = await limiter.fetch(endpoint, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'User-Agent': OVERPASS_UA,
        },
        body: `data=${encodeURIComponent(query)}`,
      });

      if (response.status === 504 || response.status === 429) {
        logger.warn(`Overpass ${label}: HTTP ${response.status} on ${endpoint}, trying next mirror…`);
        lastError = new Error(`Overpass API error (${label}): HTTP ${response.status}`);
        continue;
      }

      if (!response.ok) {
        lastError = new Error(`Overpass API error (${label}): HTTP ${response.status}`);
        continue; // next mirror
      }

      const data = (await response.json()) as OverpassResponse;
      logger.info(`Overpass ${label}: ${data.elements.length} elements`);
      return data.elements;
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      logger.warn(`Overpass ${label}: failed on ${endpoint}: ${message}, trying next mirror…`);
      lastError = err instanceof Error ? err : new Error(message);
      // Continue to next mirror
    }
    if (attempt % OVERPASS_MIRRORS.length === OVERPASS_MIRRORS.length - 1 && attempt < totalAttempts - 1) {
      await sleep(4000 * (Math.floor(attempt / OVERPASS_MIRRORS.length) + 1));
    }
  }

  throw lastError ?? new Error(`Overpass ${label}: all mirrors failed`);
}

/**
 * The scopes a run sweeps: the ocean boxes always, plus one area query per
 * country when `OVERPASS_COUNTRIES` is set (`all`, or a comma list of ISO
 * codes). Countries are opt-in because 249 area queries is well past the
 * free overpass-api.de budget ("regular use ÷ 100" = <100 queries/day) — a
 * global sweep belongs on a mirror (kumi.systems, private.coffee) or a
 * self-hosted instance, not on the FOSSGIS box.
 *
 * The boxes are kept alongside the countries because areas only exist for
 * relations that carry a name/postal tag: a stray island or a mid-ocean
 * seamark with no country relation is reachable only by box.
 */
export function selectedScopes(): OverpassRegion[] {
  const boxFilter = process.env.OVERPASS_REGIONS?.split(',').map((r) => r.trim()).filter(Boolean);
  const boxes = boxFilter?.length
    ? OVERPASS_REGIONS.filter((r) => boxFilter.includes(r.name))
    : OVERPASS_REGIONS;

  const countries = (process.env.OVERPASS_COUNTRIES ?? '').trim();
  if (!countries) return boxes;

  const codes = countries.toLowerCase() === 'all'
    ? WORLD_COUNTRY_CODES
    : countries.split(',').map((c) => c.trim().toUpperCase()).filter((c) => c.length === 2);
  logger.info(`Overpass country sweep: ${codes.length} countries`);
  return [...boxes, ...countryRegions(codes)];
}

export async function runOverpassEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting Overpass dive site ETL (global regions)');

  const regions = selectedScopes();

  const seenSlugs = new Set<string>();
  // Adjacent boxes overlap (caribbean/north_atlantic, southeast_asia/
  // indian_ocean), and boxes overlap the country areas, so the same element
  // arrives more than once. Mapping it twice would mint two slugs and two rows.
  const seenElements = new Set<string>();
  const siteRows: DiveSiteRow[] = [];
  let processed = 0;
  const errors: string[] = [];

  for (const region of regions) {
    try {
      const elements = await fetchRegion(region);
      processed += elements.length;
      for (const el of elements) {
        const key = `${el.type}/${el.id}`;
        if (seenElements.has(key)) continue;
        seenElements.add(key);
        const row = mapElement(el, region, seenSlugs);
        if (row) siteRows.push(row);
      }
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      errors.push(`${region.name}: ${message}`);
      logger.warn(`Overpass region failed: ${region.name}`, { error: message });
    }
  }

  const result = await upsertBatch(
    'dive_sites',
    siteRows as unknown as Record<string, unknown>[],
    'slug',
  );

  logJobSummary('overpass', {
    processed,
    upserted: result.upserted,
    skipped: result.skipped,
    errors: [...errors, ...result.errors],
  });

  logger.info(`Overpass ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runOverpassEtl().catch((err) => {
    logger.error('Overpass ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
