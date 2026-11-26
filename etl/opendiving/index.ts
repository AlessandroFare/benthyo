/**
 * OpenDiving Commons import — the open dive-site pool at opendiving.app.
 *
 * OpenDiving (github.com/opendiving/opendiving) is a logbook, but its sibling
 * project Commons (github.com/opendiving/opendiving-commons) publishes a global
 * pool of dive sites as GeoJSON at
 * `GET https://opendiving.app/api/v1/commons/dive-sites` — one Feature per site
 * with a Point, a name, an optional depth range, optional alternate names, and
 * the upstream registry id (`external_ids`). The pool is seeded from
 * OpenStreetMap (ODbL 1.0) plus public-domain sources (Wikidata CC0, FWC
 * artificial reefs, NOAA Florida Keys / Thunder Bay moorings), so each row
 * carries its own licence and attribution.
 *
 * Only facts are taken (name, coordinates, stated depth range, alternate names,
 * water type, upstream ids). No prose is copied. Every row records its licence
 * and attribution and stays a catalogue stub until someone verifies it.
 *
 * Licence note: the OpenStreetMap-derived subset is ODbL 1.0 (share-alike). The
 * Wikidata/CC0 and NOAA/FWC public-domain subsets carry no such condition. The
 * whole pool is imported with provenance so the two can be told apart later
 * (`metadata.opendiving_source`, `metadata.licence`).
 *
 * Rows already in our catalogue (same normalised name within 2 km) are skipped.
 * Dive centres and shops are businesses, not sites: names that are an
 * organisation or a service object are rejected by `isBusinessName`.
 *
 * Usage:
 *   pnpm opendiving
 *   OPENDIVING_DRY_RUN=1 pnpm opendiving
 *   OPENDIVING_DATA=etl/data/opendiving-commons.json pnpm opendiving   # offline
 */
import fs from 'node:fs';
import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import { isBusinessName } from '../shared/dive-site-utils';
export { isBusinessName };
import {
  geographyPoint,
  normalizeDifficulty,
  slugify,
  uniqueSlug,
  type DiveSiteRow,
} from '../shared/dive-site-utils';
import {
  guessSiteType,
  isJunkName,
  loadExistingSiteIndex,
} from '../shared/site-dedupe';

const API_URL =
  process.env.OPENDIVING_API_URL ?? 'https://opendiving.app/api/v1/commons/dive-sites';
const DATA_FILE = process.env.OPENDIVING_DATA;
const LIMIT = Number(process.env.OPENDIVING_LIMIT ?? Infinity);
const DRY_RUN = process.env.OPENDIVING_DRY_RUN === '1';
const FALLBACK_DEPTH = 30;

export interface OpendivingFeature {
  geometry?: { type: string; coordinates?: [number, number] };
  properties?: {
    uuid?: string;
    name?: string;
    location?: { name?: string };
    other_names?: string[];
    water_type?: string;
    depth_from?: number | null;
    depth_to?: number | null;
    external_ids?: Array<{ registry: string; identifier: string }>;
    extensions?: {
      opendivingcommons?: { source?: string; license?: string; retrieved?: string };
    };
  };
}

export interface OpendivingPayload {
  licence?: string;
  licence_url?: string;
  notice?: string;
  features: OpendivingFeature[];
}

/**
 * A dive centre, shop, school, resort or service boat is a business, not a dive
 * site (the OpenStreetMap subset still carries a few). The rules live in
 * `shared/dive-site-utils` because every site importer needs them.
 */

/** A stated depth range is kept; else the 30 m fallback is flagged (ADR-020). */
export function mapDepth(
  from: number | null | undefined,
  to: number | null | undefined,
): { depth_min: number; depth_max: number; depth_estimated: boolean } {
  const ok = (v: unknown): v is number => typeof v === 'number' && Number.isFinite(v) && v > 0 && v <= 300;
  if (ok(to)) return { depth_min: ok(from) ? Math.round(from) : 0, depth_max: Math.round(to), depth_estimated: false };
  return { depth_min: 0, depth_max: FALLBACK_DEPTH, depth_estimated: true };
}

async function fetchPayload(): Promise<OpendivingPayload> {
  if (DATA_FILE) {
    return JSON.parse(fs.readFileSync(DATA_FILE, 'utf8')) as OpendivingPayload;
  }
  const res = await fetch(API_URL, { headers: { accept: 'application/json' } });
  if (!res.ok) throw new Error(`opendiving API ${res.status}`);
  return (await res.json()) as OpendivingPayload;
}

export async function runOpendivingEtl(): Promise<void> {
  const startedAt = Date.now();
  const payload = await fetchPayload();
  const records = payload.features ?? [];
  logger.info(`Records: ${records.length} (licence ${payload.licence ?? '?'})`);

  const { index, slugs } = await loadExistingSiteIndex();
  logger.info(`Existing catalogue: ${index.size} names, ${slugs.size} slugs`);

  const place = await loadPlaceLookup();
  const seen = new Set(slugs);
  const rows: DiveSiteRow[] = [];
  let skippedExisting = 0;
  let skippedJunk = 0;
  let skippedBusiness = 0;
  let skippedNoCoords = 0;
  let sourcedDepth = 0;
  const bySource: Record<string, number> = {};

  for (const feature of records) {
    if (rows.length >= LIMIT) break;
    const p = feature.properties;
    const name = (p?.name ?? '').trim();
    const coords = feature.geometry?.coordinates;
    const lng = coords?.[0];
    const lat = coords?.[1];
    if (!name || isJunkName(name)) { skippedJunk++; continue; }
    if (isBusinessName(name)) { skippedBusiness++; continue; }
    if (
      typeof lat !== 'number' ||
      typeof lng !== 'number' ||
      Math.abs(lat) > 90 ||
      Math.abs(lng) > 180
    ) { skippedNoCoords++; continue; }
    if (index.has(name, lat, lng)) { skippedExisting++; continue; }
    // Register immediately so a second identical name in the file is dropped.
    index.add(name, lat, lng);

    const admin = place(lat, lng);
    const depth = mapDepth(p?.depth_from, p?.depth_to);
    if (!depth.depth_estimated) sourcedDepth++;
    const ext = p?.extensions?.opendivingcommons ?? {};
    const source = ext.source ?? 'unknown';
    bySource[source] = (bySource[source] ?? 0) + 1;
    rows.push({
      name,
      slug: uniqueSlug(slugify(name), 'od', seen),
      description: null,
      location: geographyPoint(lng, lat),
      country_code: admin.countryCode,
      region: admin.admin1,
      depth_min: depth.depth_min,
      depth_max: depth.depth_max,
      difficulty: normalizeDifficulty(undefined, name),
      site_type: guessSiteType(name),
      access_type: 'boat',
      verified: false,
      metadata: {
        source: 'opendiving',
        opendiving_uuid: p?.uuid ?? null,
        opendiving_source: source,
        licence: ext.license ?? payload.licence ?? null,
        licence_url: payload.licence_url ?? null,
        external_ids: p?.external_ids ?? [],
        source_location: p?.location?.name ?? null,
        water_type: p?.water_type ?? null,
        other_names: p?.other_names ?? [],
        retrieved: ext.retrieved ?? null,
        attribution:
          'Data: OpenDiving Commons contributors, https://github.com/opendiving/opendiving-commons; © OpenStreetMap contributors, https://osm.org/copyright',
        coords_precision: 'catalog',
        depth_estimated: depth.depth_estimated,
        catalog_stub: true,
      },
    });
  }

  logger.info(
    `New sites: ${rows.length} (existing ${skippedExisting}, junk ${skippedJunk}, ` +
      `business ${skippedBusiness}, no coords ${skippedNoCoords}, sourced depth ${sourcedDepth})`,
  );
  logger.info(`By upstream source: ${JSON.stringify(bySource)}`);

  if (DRY_RUN) {
    logger.info('Dry run: no rows written');
    logJobSummary('opendiving', {
      processed: records.length,
      upserted: 0,
      skipped: skippedExisting + skippedJunk + skippedBusiness + skippedNoCoords,
      errors: [],
    });
    return;
  }

  const result = await upsertBatch('dive_sites', rows as unknown as Record<string, unknown>[], 'slug');
  logJobSummary('opendiving', {
    processed: records.length,
    upserted: result.upserted,
    skipped: skippedExisting + skippedJunk + skippedBusiness + skippedNoCoords + result.skipped,
    errors: result.errors,
  });
  logger.info(`opendiving ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runOpendivingEtl().catch((err) => {
    logger.error('opendiving ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
