import crypto from 'node:crypto';

import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { RateLimiter } from '../shared/rate-limiter';
import {
  geographyPoint,
  normalizeCountryCode,
  slugify,
  uniqueSlug,
} from '../shared/dive-site-utils';
import { getSupabase, selectInChunks, upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

const APIFY_TOKEN = process.env.APIFY_TOKEN;
const ACTOR_ID = process.env.APIFY_GOOGLE_MAPS_ACTOR ?? 'compass~crawler-google-places';
const APIFY_BASE = 'https://api.apify.com/v2';

const SB = process.env.SUPABASE_URL;
const KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
const MEDIA_BUCKET = 'operator-media';
const UA = 'BenthyoETL/1.0 (https://benthyo.com; contact@benthyo.com)';

/** Regional Google Maps search queries for dive centres and liveaboards. */
const DEFAULT_SEARCHES = [
  'dive center Norway',
  'dive center Sweden',
  'dive center Mediterranean',
  'dive center Red Sea',
  'dive center Caribbean',
  'dive center Indonesia',
  'dive center Philippines',
  'dive center Australia',
  'dive center Hawaii',
  'dive center Mexico',
];

type GeoCircle = { type: 'Point'; coordinates: [number, number]; radiusKm: number };

interface RegionConfig {
  customGeolocation: GeoCircle;
  searches: string[];
}

const REGION_CONFIGS: Record<string, RegionConfig> = {
  europe: {
    customGeolocation: { type: 'Point', coordinates: [7.2684, 43.7009], radiusKm: 150 },
    searches: ['scuba diving center', 'PADI dive shop', 'diving school', 'dive shop'],
  },
  asia: {
    customGeolocation: { type: 'Point', coordinates: [115.092, -8.3405], radiusKm: 150 },
    searches: ['scuba diving center', 'PADI dive shop', 'diving school', 'dive shop'],
  },
  americas: {
    customGeolocation: { type: 'Point', coordinates: [-86.8515, 21.1619], radiusKm: 150 },
    searches: ['scuba diving center', 'PADI dive shop', 'diving school', 'dive shop'],
  },
  africa: {
    customGeolocation: { type: 'Point', coordinates: [33.8116, 27.2579], radiusKm: 150 },
    searches: ['scuba diving center', 'PADI dive shop', 'diving school', 'dive shop'],
  },
  oceania: {
    customGeolocation: { type: 'Point', coordinates: [145.771, -16.9203], radiusKm: 150 },
    searches: ['scuba diving center', 'PADI dive shop', 'diving school', 'dive shop'],
  },
};

interface ApifyPlace {
  title?: string;
  categoryName?: string;
  address?: string;
  location?: { lat?: number; lng?: number };
  description?: string;
  url?: string;
  website?: string;
  countryCode?: string;
  /** Stable across runs; used to keep the operator slug and media unique. */
  placeId?: string;
  fid?: string;
  phone?: string;
  openingHours?: unknown;
  totalScore?: number;
  reviewsCount?: number;
  /** Compass actor returns image URLs when maxImages > 0. */
  images?: string[];
  imageUrls?: string[];
}

const limiter = new RateLimiter({ minIntervalMs: 1000 });

function parseSearchList(): string[] {
  const raw = process.env.APIFY_GOOGLE_SEARCHES;
  if (!raw) return DEFAULT_SEARCHES;
  return raw.split('|').map((s) => s.trim()).filter(Boolean);
}

interface ActorInput {
  searchStringsArray: string[];
  maxCrawledPlacesPerSearch: number;
  language: string;
  skipClosedPlaces: boolean;
  locationQuery?: string;
  customGeolocation?: GeoCircle;
  scrapePlaceDetailPage: boolean;
  includeWebResults: boolean;
  scrapeDirectories: boolean;
  maxReviews: number;
  maxImages: number;
  scrapeContacts: boolean;
  scrapeReviewsPersonalData: boolean;
  scrapeSocialMediaProfiles: Record<string, boolean>;
}

async function startActorRun(
  searches: string[],
  geo: { customGeolocation: GeoCircle } | { locationQuery: string },
): Promise<string> {
  const maxPlaces = Number(process.env.APIFY_MAX_PLACES_PER_SEARCH ?? 20);
  const maxCostUsd = process.env.APIFY_MAX_COST_PER_REGION_USD ?? '0.9';
  const url = `${APIFY_BASE}/acts/${ACTOR_ID}/runs?token=${APIFY_TOKEN}&maxTotalChargeUsd=${maxCostUsd}`;

  const input: ActorInput = {
    searchStringsArray: searches,
    maxCrawledPlacesPerSearch: maxPlaces,
    language: 'en',
    skipClosedPlaces: true,
    ...geo,
    // The detail page carries the phone/hours/rating and the photos. Photos
    // land in operator_media (RLS: members only), never in the public
    // catalogue, so the Google licence is not published by this app.
    scrapePlaceDetailPage: true,
    includeWebResults: false,
    scrapeDirectories: false,
    maxReviews: 0,
    maxImages: Number(process.env.APIFY_MAX_IMAGES ?? 6),
    scrapeContacts: true,
    scrapeReviewsPersonalData: false,
    scrapeSocialMediaProfiles: {
      facebooks: false,
      instagrams: false,
      youtubes: false,
      tiktoks: false,
      twitters: false,
    },
  };

  const response = await limiter.fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(input),
  });

  if (!response.ok) {
    const body = await response.text();
    throw new Error(`Apify run start failed: HTTP ${response.status} ${body.slice(0, 200)}`);
  }

  const data = (await response.json()) as { data: { id: string } };
  return data.data.id;
}

async function waitForRun(runId: string): Promise<string | null> {
  const maxWaitMs = Number(process.env.APIFY_RUN_TIMEOUT_MS ?? 600_000);
  const started = Date.now();

  while (Date.now() - started < maxWaitMs) {
    const url = `${APIFY_BASE}/actor-runs/${runId}?token=${APIFY_TOKEN}`;
    const data = await limiter.fetchJson<{
      data: { status: string; defaultDatasetId: string; statusMessage?: string };
    }>(url);
    const { status, defaultDatasetId, statusMessage } = data.data;
    if (status === 'SUCCEEDED') return defaultDatasetId;
    if (status === 'ABORTED') {
      logger.warn(`Apify run ${runId} aborted (likely cost cap)`, { statusMessage });
      return defaultDatasetId;
    }
    if (status === 'FAILED' || status === 'TIMED-OUT') {
      throw new Error(`Apify run ${runId} ended with status ${status}`);
    }
    await sleep(5000);
  }

  throw new Error(`Apify run ${runId} timed out after ${maxWaitMs}ms`);
}

async function fetchDatasetItems(datasetId: string): Promise<ApifyPlace[]> {
  const url = `${APIFY_BASE}/datasets/${datasetId}/items?token=${APIFY_TOKEN}&clean=true&format=json`;
  return limiter.fetchJson<ApifyPlace[]>(url);
}

function isDiveRelated(categoryName?: string): boolean {
  if (!categoryName) return false;
  const lower = categoryName.toLowerCase();
  return lower.includes('dive') || lower.includes('scuba');
}

/**
 * A Google Maps dive centre is a business, not a dive site: it belongs in
 * `operators`, next to the dashboard and membership tables that already model
 * it. Rows land unclaimed, so a real owner can claim the listing later.
 */
interface OperatorRow {
  name: string;
  slug: string;
  description: string | null;
  website: string | null;
  address: string | null;
  location: ReturnType<typeof geographyPoint>;
  country_code: string | null;
  operator_type: 'dive_center' | 'liveaboard' | 'resort';
  metadata: Record<string, unknown>;
}

function operatorType(place: ApifyPlace): OperatorRow['operator_type'] {
  const hint = `${place.categoryName ?? ''} ${place.title ?? ''}`.toLowerCase();
  if (hint.includes('liveaboard') || hint.includes('live-aboard')) return 'liveaboard';
  if (hint.includes('resort') || hint.includes('hotel')) return 'resort';
  return 'dive_center';
}

interface MappedPlace {
  row: OperatorRow;
  slug: string;
  photos: string[];
}

function photoUrls(place: ApifyPlace): string[] {
  const max = Number(process.env.APIFY_MAX_IMAGES ?? 6);
  const urls = place.images ?? place.imageUrls ?? [];
  return urls
    .filter((url) => typeof url === 'string' && /^https?:\/\//.test(url))
    .slice(0, max);
}

function mapPlace(
  place: ApifyPlace,
  index: number,
  seenSlugs: Set<string>,
  existing: Map<string, { slug: string; unclaimed: boolean }>,
): MappedPlace | null {
  const name = place.title?.trim();
  const lat = place.location?.lat;
  const lng = place.location?.lng;
  if (!name || lat == null || lng == null) return null;
  if (!isDiveRelated(place.categoryName)) return null;

  // Reuse the slug of an unclaimed Google Maps operator with the same name, so
  // a weekly run refreshes it instead of adding a duplicate. A claimed row is
  // never overwritten by a scrape.
  const previous = existing.get(name.toLowerCase());
  if (previous && !previous.unclaimed) return null;

  const baseSlug = slugify(name);
  // slugify keeps the operators_slug_format constraint happy: the raw place id
  // is mixed case and used to fail `^[a-z0-9-]+$`.
  const placeKey =
    (slugify(String(place.placeId ?? place.fid ?? `${lat.toFixed(4)}-${lng.toFixed(4)}`)) || 'place')
      .slice(-12);
  const base = `gmaps-${baseSlug}-${placeKey}`;
  const slug =
    previous?.slug ?? (seenSlugs.has(base) ? uniqueSlug(base, String(index), seenSlugs) : base);
  seenSlugs.add(slug);

  const photos = photoUrls(place);

  return {
    slug,
    photos,
    row: {
      name,
      slug,
      description: place.description ?? null,
      // `place.url` is the Google Maps listing, kept in metadata: writing it as
      // the operator's website pointed every row at Maps itself.
      website: place.website ?? null,
      address: place.address ?? null,
      location: geographyPoint(lng, lat),
      country_code: normalizeCountryCode(place.countryCode) ?? null,
      operator_type: operatorType(place),
      metadata: {
        source: 'apify_google_maps',
        unclaimed: true,
        google_maps_url: place.url,
        google_place_id: place.placeId ?? place.fid ?? null,
        category: place.categoryName,
        address: place.address,
        phone: place.phone ?? null,
        opening_hours: place.openingHours ?? null,
        rating: place.totalScore ?? null,
        reviews_count: place.reviewsCount ?? null,
        photos_count: photos.length,
      },
    },
  };
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Slug and claim state of the Google Maps operators already stored, so a
 * re-run updates them (same slug) instead of inserting a duplicate. A claimed
 * row is left alone: a scrape must never overwrite the owner's own profile.
 */
async function loadExistingGmaps(): Promise<Map<string, { slug: string; unclaimed: boolean }>> {
  const out = new Map<string, { slug: string; unclaimed: boolean }>();
  const supabase = getSupabase();
  for (let from = 0; ; from += 1000) {
    const { data, error } = await supabase
      .from('operators')
      .select('slug,name,metadata')
      .eq('metadata->>source', 'apify_google_maps')
      .order('slug')
      .range(from, from + 999);
    if (error) {
      logger.warn(`Could not read existing Google Maps operators: ${error.message}`);
      break;
    }
    for (const row of (data ?? []) as Array<{
      slug: string;
      name: string;
      metadata?: { unclaimed?: boolean };
    }>) {
      out.set(row.name.toLowerCase(), {
        slug: row.slug,
        unclaimed: row.metadata?.unclaimed !== false,
      });
    }
    if ((data ?? []).length < 1000) break;
  }
  return out;
}

let bucketReady = false;

/** Private bucket: the files are only served through signed URLs in the claim flow. */
async function ensureBucket(): Promise<void> {
  if (bucketReady || !SB || !KEY) return;
  const r = await fetch(`${SB}/storage/v1/bucket`, {
    method: 'POST',
    headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, 'content-type': 'application/json' },
    body: JSON.stringify({
      id: MEDIA_BUCKET,
      name: MEDIA_BUCKET,
      public: false,
      file_size_limit: 8388608,
      allowed_mime_types: ['image/jpeg', 'image/png', 'image/webp'],
    }),
  });
  if (!r.ok && r.status !== 400) {
    logger.warn(`Could not create ${MEDIA_BUCKET} bucket: ${r.status}`);
  }
  bucketReady = true;
}

/**
 * Google CDN links expire and are not ours to hotlink: download the file and
 * put it in the private bucket. Returns the object path, or null when the
 * mirror failed (the row keeps the source url for a retry).
 */
async function mirrorPhoto(
  operatorId: string,
  url: string,
  position: number,
): Promise<string | null> {
  if (!SB || !KEY) return null;
  try {
    const img = await fetch(url, { headers: { 'User-Agent': UA } });
    if (!img.ok) throw new Error(`download ${img.status}`);
    const got = (img.headers.get('content-type') || '').split(';')[0];
    const served = /^image\/(jpeg|png|webp)$/.test(got) ? got : 'image/jpeg';
    const bytes = Buffer.from(await img.arrayBuffer());
    if (bytes.length < 5000) throw new Error(`tiny ${bytes.length}b`);
    const ext = served === 'image/png' ? 'png' : served === 'image/webp' ? 'webp' : 'jpg';
    const tag = crypto.createHash('md5').update(url).digest('hex').slice(0, 8);
    const objectPath = `${operatorId}/${String(position).padStart(2, '0')}-${tag}.${ext}`;
    const up = await fetch(`${SB}/storage/v1/object/${MEDIA_BUCKET}/${objectPath}`, {
      method: 'POST',
      headers: {
        apikey: KEY,
        Authorization: `Bearer ${KEY}`,
        'content-type': served,
        'cache-control': '31536000',
        'x-upsert': 'true',
      },
      body: bytes,
    });
    if (!up.ok) throw new Error(`upload ${up.status}`);
    return objectPath;
  } catch (e) {
    logger.warn(
      `Photo mirror failed (${operatorId}): ${e instanceof Error ? e.message : String(e)}`,
    );
    return null;
  }
}

/** Photos go to operator_media (members-only via RLS), never to metadata. */
async function storeMedia(photosBySlug: Map<string, string[]>): Promise<number> {
  await ensureBucket();
  if (photosBySlug.size === 0) return 0;
  const rows = await selectInChunks<{ id: string; slug: string }>(
    'operators',
    'id,slug',
    'slug',
    [...photosBySlug.keys()],
    100,
  );
  const idBySlug = new Map(rows.map((row) => [row.slug, row.id]));
  const media: Array<Record<string, unknown>> = [];
  for (const [slug, urls] of photosBySlug) {
    const operatorId = idBySlug.get(slug);
    if (!operatorId) continue;
    for (let position = 0; position < urls.length; position += 1) {
      const url = urls[position];
      media.push({
        operator_id: operatorId,
        url,
        path: await mirrorPhoto(operatorId, url, position),
        source: 'apify_google_maps',
        licence: 'google_maps',
        position,
      });
    }
  }
  if (media.length === 0) return 0;
  const result = await upsertBatch('operator_media', media, 'operator_id,url');
  if (result.errors.length > 0) {
    logger.warn(`operator_media: ${result.errors.length} row(s) skipped`, {
      first: result.errors[0],
    });
  }
  return result.upserted;
}

async function runSingleRegion(
  label: string,
  geo: { customGeolocation: GeoCircle } | { locationQuery: string },
  searches: string[],
): Promise<{ processed: number; upserted: number; skipped: number; errors: string[] }> {
  logger.info(`Apify run for region: ${label}`, { ...geo, searches: searches.length });
  const runId = await startActorRun(searches, geo);
  logger.info(`Apify run started: ${runId}`);
  const datasetId = await waitForRun(runId);
  if (!datasetId) { logger.warn(`Region "${label}" aborted before producing data`); return { processed: 0, upserted: 0, skipped: 0, errors: [] }; }
  const places = await fetchDatasetItems(datasetId);
  logger.info(`Region "${label}" returned ${places.length} places`);

  const existing = await loadExistingGmaps();
  const seenSlugs = new Set<string>();
  const operatorRows: OperatorRow[] = [];
  const photosBySlug = new Map<string, string[]>();
  let rejected = 0;
  let claimed = 0;
  places.forEach((place, index) => {
    if (!isDiveRelated(place.categoryName)) { rejected++; return; }
    const mapped = mapPlace(place, index, seenSlugs, existing);
    if (!mapped) { claimed++; return; }
    operatorRows.push(mapped.row);
    if (mapped.photos.length > 0) photosBySlug.set(mapped.slug, mapped.photos);
  });
  if (rejected > 0) logger.info(`Region "${label}": ${rejected} places filtered out (not dive-related)`);
  if (claimed > 0) logger.info(`Region "${label}": ${claimed} claimed operator(s) left untouched`);

  const result = await upsertBatch(
    'operators',
    operatorRows as unknown as Record<string, unknown>[],
    'slug',
  );
  const media = await storeMedia(photosBySlug);
  logger.info(
    `Region "${label}": ${result.upserted} upserted, ${result.skipped} skipped, ${media} photo(s) stored`,
  );
  return { processed: places.length, upserted: result.upserted, skipped: result.skipped, errors: result.errors };
}

export async function runApifyGoogleMapsEtl(): Promise<void> {
  const startedAt = Date.now();
  if (!APIFY_TOKEN) {
    logger.warn(
      'APIFY_TOKEN not set — skipping Google Maps ETL. Get a free token at https://apify.com',
    );
    return;
  }

  const regionRaw = process.env.APIFY_SEARCH_REGION;
  if (regionRaw) {
    const regions = regionRaw.split('|').map((s) => s.trim().toLowerCase()).filter(Boolean);
    if (regions.length === 0) {
      logger.warn('APIFY_SEARCH_REGION is set but empty — skipping');
      return;
    }
    const invalid = regions.filter((r) => !REGION_CONFIGS[r]);
    if (invalid.length > 0) {
      logger.warn(`Unknown region(s) in APIFY_SEARCH_REGION: ${invalid.join(', ')}`, {
        known: Object.keys(REGION_CONFIGS),
      });
      return;
    }
    let totalProcessed = 0;
    let totalUpserted = 0;
    let totalSkipped = 0;
    const totalErrors: string[] = [];
    for (const region of regions) {
      const config = REGION_CONFIGS[region];
      const result = await runSingleRegion(region, { customGeolocation: config.customGeolocation }, config.searches);
      totalProcessed += result.processed;
      totalUpserted += result.upserted;
      totalSkipped += result.skipped;
      totalErrors.push(...result.errors);
    }
    logJobSummary('apify-google-maps', {
      processed: totalProcessed,
      upserted: totalUpserted,
      skipped: totalSkipped,
      errors: totalErrors,
    });
    logger.info(`Apify Google Maps ETL finished in ${Date.now() - startedAt}ms`);
    return;
  }

  const searches = parseSearchList();
  const locationQuery = process.env.APIFY_SEARCH_LOCATION ?? '';
  logger.info('Starting Apify Google Maps dive operator ETL (legacy)', { searches: searches.length, locationQuery });
  const result = await runSingleRegion('default', { locationQuery }, searches);
  logJobSummary('apify-google-maps', result);
  logger.info(`Apify Google Maps ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runApifyGoogleMapsEtl().catch((err) => {
    logger.error('Apify Google Maps ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
