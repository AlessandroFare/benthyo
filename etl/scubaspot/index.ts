/**
 * Scubaspot catalogue import — 21,504 dive sites in one request.
 *
 * scubaspot.co publishes a compact map payload at `/api/map/sites`, and its
 * robots.txt explicitly allows `/api/map/`. The payload is columnar:
 *   i = ids, n = names, x/y = lng/lat steps × 1e4 (delta-encoded), r = rating,
 *   c = category (0 for ordinary sites).
 * Only facts are taken (name, coordinates, rating); no text or photos.
 *
 * Coordinates arrive without a country, so Natural Earth polygons resolve
 * country + admin-1 offline (shared/geo-boundaries.ts). Rows that already exist
 * in our catalogue (same normalised name within 2 km) are skipped, as are
 * duplicates inside the payload. Everything lands unverified with the 30 m
 * fallback flagged (ADR-020).
 *
 * Usage:
 *   pnpm scubaspot                 # full import
 *   SCUBASPOT_LIMIT=50 pnpm scubaspot
 *   SCUBASPOT_DRY_RUN=1 pnpm scubaspot
 */
import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import {
  geographyPoint,
  isBusinessName,
  slugify,
  uniqueSlug,
  type DiveSiteRow,
} from '../shared/dive-site-utils';
import {
  guessSiteType,
  isJunkName,
  loadExistingSiteIndex,
} from '../shared/site-dedupe';

const MAP_URL = process.env.SCUBASPOT_MAP_URL ?? 'https://scubaspot.co/api/map/sites';
const USER_AGENT =
  process.env.SCUBASPOT_USER_AGENT ?? 'BenthyoBot/1.0 (+https://benthyo.com; contact@benthyo.com)';
const LIMIT = Number(process.env.SCUBASPOT_LIMIT ?? Infinity);
const DRY_RUN = process.env.SCUBASPOT_DRY_RUN === '1';

export interface ScubaspotPayload {
  v: number;
  i: string[];
  n: string[];
  x: number[];
  y: number[];
  r: Array<number | null>;
  c: number[];
}

export interface ScubaspotSite {
  id: string;
  name: string;
  lng: number;
  lat: number;
  rating: number | null;
  category: number;
}

/** Undo the delta encoding; invalid rows are dropped after the accumulation. */
export function decodeScubaspotSites(payload: ScubaspotPayload): ScubaspotSite[] {
  const out: ScubaspotSite[] = [];
  let lng = 0;
  let lat = 0;
  for (let k = 0; k < payload.n.length; k++) {
    lng += payload.x[k] / 1e4;
    lat += payload.y[k] / 1e4;
    const name = (payload.n[k] ?? '').trim();
    if (!name) continue;
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) continue;
    if (Math.abs(lat) > 90 || Math.abs(lng) > 180) continue;
    out.push({
      id: String(payload.i[k] ?? ''),
      name,
      lng,
      lat,
      rating: payload.r[k] ?? null,
      category: payload.c[k] ?? 0,
    });
  }
  return out;
}

export async function runScubaspotEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info(`Fetching ${MAP_URL}`);

  const res = await fetch(MAP_URL, { headers: { 'User-Agent': USER_AGENT } });
  if (!res.ok) throw new Error(`Scubaspot map: HTTP ${res.status}`);
  const payload = (await res.json()) as ScubaspotPayload;
  const sites = decodeScubaspotSites(payload);
  logger.info(`Payload: ${payload.n.length} rows, ${sites.length} with valid coordinates`);

  const { index, slugs } = await loadExistingSiteIndex();
  logger.info(`Existing catalogue: ${index.size} names, ${slugs.size} slugs`);

  const place = await loadPlaceLookup();
  const seen = new Set(slugs);
  const rows: DiveSiteRow[] = [];
  let skippedExisting = 0;
  let skippedJunk = 0;

  for (const site of sites) {
    if (rows.length >= LIMIT) break;
    if (isJunkName(site.name) || isBusinessName(site.name)) { skippedJunk++; continue; }
    if (index.has(site.name, site.lat, site.lng)) { skippedExisting++; continue; }
    // Register immediately so a second identical name in the payload is dropped.
    index.add(site.name, site.lat, site.lng);

    const admin = place(site.lat, site.lng);
    rows.push({
      name: site.name,
      slug: uniqueSlug(slugify(site.name), site.id, seen),
      description: null,
      location: geographyPoint(site.lng, site.lat),
      country_code: admin.countryCode,
      region: admin.admin1,
      depth_min: 0,
      // No depth in the payload: the 30 m fallback is flagged, never stated.
      depth_max: 30,
      difficulty: 'intermediate',
      site_type: guessSiteType(site.name),
      access_type: 'shore',
      verified: false,
      metadata: {
        source: 'scubaspot',
        scubaspot_id: site.id,
        category: site.category,
        rating: site.rating,
        coords_precision: 'catalog',
        depth_estimated: true,
        catalog_stub: true,
      },
    });
  }

  logger.info(
    `New sites: ${rows.length} (existing ${skippedExisting}, junk ${skippedJunk})`,
  );

    if (DRY_RUN) {
    logger.info('Dry run: no rows written');
    logJobSummary('scubaspot', {
      processed: sites.length,
      upserted: 0,
      skipped: skippedExisting,
      errors: [],
    });
    return;
  }

  const result = await upsertBatch('dive_sites', rows as unknown as Record<string, unknown>[], 'slug');
  logJobSummary('scubaspot', {
    processed: sites.length,
    upserted: result.upserted,
    skipped: skippedExisting + skippedJunk + result.skipped,
    errors: result.errors,
  });
  logger.info(`Scubaspot ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runScubaspotEtl().catch((err) => {
    logger.error('Scubaspot ETL failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}
