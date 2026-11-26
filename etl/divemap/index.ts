/**
 * divemap import — the open-source dive-site catalogue at divemap.blue.
 *
 * divemap (github.com/kargig/divemap, Apache-2.0) serves its dive sites from a
 * public FastAPI endpoint, `GET /api/v1/dive-sites/?page=N&page_size=100`
 * (docs: docs/development/api.md). Its robots.txt allows the list route and
 * rate-limits at 150 req/min anonymously, so a few paged requests suffice.
 *
 * Only facts are taken (name, coordinates, country, region, stated max depth,
 * stated difficulty). The user-contributed prose (description, marine_life,
 * safety_information) is deliberately NOT copied. Names carry a trailing
 * " - <Country>" that is stripped when it matches the record's country.
 *
 * Rows already in our catalogue (same normalised name within 2 km) are skipped.
 * A stated max depth is kept and marked as sourced; when the source gives none,
 * the 30 m fallback is flagged (ADR-020).
 *
 * Usage:
 *   pnpm divemap
 *   DIVEMAP_DRY_RUN=1 pnpm divemap
 *   DIVEMAP_DATA=etl/data/divemap-records.json pnpm divemap   # offline file
 */
import fs from 'node:fs';
import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup } from '../shared/geo-boundaries';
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

const API_URL = process.env.DIVEMAP_API_URL ?? 'https://divemap.blue/api/v1/dive-sites/';
const DATA_FILE = process.env.DIVEMAP_DATA;
const LIMIT = Number(process.env.DIVEMAP_LIMIT ?? Infinity);
const DRY_RUN = process.env.DIVEMAP_DRY_RUN === '1';
const FALLBACK_DEPTH = 30;

export interface DivemapRecord {
  id?: number;
  name: string;
  latitude?: number;
  longitude?: number;
  country?: string;
  region?: string;
  max_depth?: number | null;
  difficulty_code?: string | null;
}

/** divemap names are "Site - Country"; drop the suffix when it is the country. */
export function stripCountrySuffix(name: string, country: string | undefined): string {
  const m = name.match(/^(.*?)\s+-\s+(.+)$/);
  if (m && country) {
    const n = (s: string) =>
      s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();
    if (n(m[2]) === n(country)) return m[1].trim();
  }
  return name.trim();
}

/** A depth the source stated is kept and marked as sourced; else the fallback. */
export function mapDepth(
  stated: number | null | undefined,
): { depth_max: number; depth_estimated: boolean } {
  if (typeof stated === 'number' && Number.isFinite(stated) && stated > 0 && stated <= 300) {
    return { depth_max: Math.round(stated), depth_estimated: false };
  }
  return { depth_max: FALLBACK_DEPTH, depth_estimated: true };
}

async function fetchRecords(): Promise<DivemapRecord[]> {
  if (DATA_FILE) {
    return JSON.parse(fs.readFileSync(DATA_FILE, 'utf8')) as DivemapRecord[];
  }
  const out: DivemapRecord[] = [];
  for (let page = 1; page <= 100; page++) {
    const res = await fetch(`${API_URL}?page=${page}&page_size=100`, {
      headers: { accept: 'application/json' },
    });
    if (!res.ok) throw new Error(`divemap API ${res.status} on page ${page}`);
    const body = (await res.json()) as { items?: DivemapRecord[] } | DivemapRecord[];
    const items = Array.isArray(body) ? body : (body.items ?? []);
    out.push(...items);
    if (items.length < 100) break;
  }
  return out;
}

export async function runDivemapEtl(): Promise<void> {
  const startedAt = Date.now();
  const records = await fetchRecords();
  logger.info(`Records: ${records.length}`);

  const { index, slugs } = await loadExistingSiteIndex();
  logger.info(`Existing catalogue: ${index.size} names, ${slugs.size} slugs`);

  const place = await loadPlaceLookup();
  const seen = new Set(slugs);
  const rows: DiveSiteRow[] = [];
  let skippedExisting = 0;
  let skippedJunk = 0;
  let skippedNoCoords = 0;
  let sourcedDepth = 0;

  for (const record of records) {
    if (rows.length >= LIMIT) break;
    const name = stripCountrySuffix(record.name ?? '', record.country);
    if (!name || isJunkName(name)) { skippedJunk++; continue; }
    const lat = record.latitude;
    const lng = record.longitude;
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
    const depth = mapDepth(record.max_depth);
    if (!depth.depth_estimated) sourcedDepth++;
    rows.push({
      name,
      slug: uniqueSlug(slugify(name), 'dm', seen),
      description: null,
      location: geographyPoint(lng, lat),
      country_code: admin.countryCode,
      region: admin.admin1,
      depth_min: 0,
      depth_max: depth.depth_max,
      difficulty: normalizeDifficulty(record.difficulty_code ?? undefined, record.name ?? ''),
      site_type: guessSiteType(name),
      access_type: 'boat',
      verified: false,
      metadata: {
        source: 'divemap',
        divemap_id: record.id ?? null,
        divemap_url: record.id ? `https://divemap.blue/dive-sites/${record.id}` : null,
        divemap_country: record.country ?? null,
        divemap_region: record.region ?? null,
        coords_precision: 'catalog',
        depth_estimated: depth.depth_estimated,
        catalog_stub: true,
      },
    });
  }

  logger.info(
    `New sites: ${rows.length} (existing ${skippedExisting}, junk ${skippedJunk}, ` +
      `no coords ${skippedNoCoords}, sourced depth ${sourcedDepth})`,
  );

  if (DRY_RUN) {
    logger.info('Dry run: no rows written');
    logJobSummary('divemap', {
      processed: records.length,
      upserted: 0,
      skipped: skippedExisting,
      errors: [],
    });
    return;
  }

  const result = await upsertBatch('dive_sites', rows as unknown as Record<string, unknown>[], 'slug');
  logJobSummary('divemap', {
    processed: records.length,
    upserted: result.upserted,
    skipped: skippedExisting + skippedJunk + skippedNoCoords + result.skipped,
    errors: result.errors,
  });
  logger.info(`divemap ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runDivemapEtl().catch((err) => {
    logger.error('divemap ETL failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}
