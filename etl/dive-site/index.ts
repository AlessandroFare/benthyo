/**
 * dive.site import — the sites our catalogue is still missing.
 *
 * dive.site has no bulk API (sitemap 404s, plain fetch is Cloudflare-blocked),
 * so `scripts/scrape-dive-site.md` documents the in-browser crawl that walks
 * the location tree, collects every site slug, then reads each site page for
 * its name, coordinates and destination. The crawl output is a JSON array of
 * { slug, name, lat, lng, region } written to etl/data/dive-site-records.json.
 *
 * Only facts are taken (name, coordinates, destination). Every row is checked
 * again against the live catalogue (same normalised name within 2 km) and
 * lands unverified with the 30 m fallback flagged (ADR-020).
 *
 * Usage:
 *   pnpm dive-site
 *   DIVE_SITE_DRY_RUN=1 pnpm dive-site
 */
import fs from 'node:fs';
import path from 'node:path';
import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import {
  geographyPoint,
  slugify,
  uniqueSlug,
  type DiveSiteRow,
} from '../shared/dive-site-utils';
import {
  decodeHtmlEntities,
  guessSiteType,
  isJunkName,
  loadExistingSiteIndex,
} from '../shared/site-dedupe';

const DATA_FILE =
  process.env.DIVE_SITE_DATA ??
  path.join(import.meta.dirname, '..', 'data', 'dive-site-records.json');
const LIMIT = Number(process.env.DIVE_SITE_LIMIT ?? Infinity);
const DRY_RUN = process.env.DIVE_SITE_DRY_RUN === '1';

export interface DiveSiteRecord {
  slug: string;
  name: string;
  lat: number;
  lng: number;
  region: string | null;
}

export async function runDiveSiteEtl(): Promise<void> {
  const startedAt = Date.now();
  const records = JSON.parse(fs.readFileSync(DATA_FILE, 'utf8')) as DiveSiteRecord[];
  logger.info(`Records: ${records.length} from ${DATA_FILE}`);

  const { index, slugs } = await loadExistingSiteIndex();
  logger.info(`Existing catalogue: ${index.size} names, ${slugs.size} slugs`);

  const place = await loadPlaceLookup();
  const seen = new Set(slugs);
  const rows: DiveSiteRow[] = [];
  let skippedExisting = 0;
  let skippedJunk = 0;
  let skippedNoCoords = 0;

  for (const record of records) {
    if (rows.length >= LIMIT) break;
    const name = decodeHtmlEntities(record.name ?? '').trim();
    if (!name || isJunkName(name)) { skippedJunk++; continue; }
    if (
      !Number.isFinite(record.lat) ||
      !Number.isFinite(record.lng) ||
      Math.abs(record.lat) > 90 ||
      Math.abs(record.lng) > 180
    ) { skippedNoCoords++; continue; }
    if (index.has(name, record.lat, record.lng)) { skippedExisting++; continue; }
    // Register immediately so a second identical name in the file is dropped.
    index.add(name, record.lat, record.lng);

    const admin = place(record.lat, record.lng);
    rows.push({
      name,
      slug: uniqueSlug(slugify(name), record.slug.slice(-4) || 'ds', seen),
      description: null,
      location: geographyPoint(record.lng, record.lat),
      country_code: admin.countryCode,
      region: admin.admin1,
      depth_min: 0,
      depth_max: 30,
      difficulty: 'intermediate',
      site_type: guessSiteType(name),
      access_type: 'shore',
      verified: false,
      metadata: {
        source: 'dive_site',
        dive_site_slug: record.slug,
        dive_site_url: `https://dive.site/explore/site/${record.slug}`,
        dive_site_region: record.region,
        coords_precision: 'catalog',
        depth_estimated: true,
        catalog_stub: true,
      },
    });
  }

  logger.info(
    `New sites: ${rows.length} (existing ${skippedExisting}, junk ${skippedJunk}, ` +
      `no coords ${skippedNoCoords})`,
  );

  if (DRY_RUN) {
    logger.info('Dry run: no rows written');
    logJobSummary('dive-site', {
      processed: records.length,
      upserted: 0,
      skipped: skippedExisting,
      errors: [],
    });
    return;
  }

  const result = await upsertBatch('dive_sites', rows as unknown as Record<string, unknown>[], 'slug');
  logJobSummary('dive-site', {
    processed: records.length,
    upserted: result.upserted,
    skipped: skippedExisting + skippedJunk + skippedNoCoords + result.skipped,
    errors: result.errors,
  });
  logger.info(`dive.site ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runDiveSiteEtl().catch((err) => {
    logger.error('dive.site ETL failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}