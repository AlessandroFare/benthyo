/**
 * Scubaspot dive centres → `operators`.
 *
 * robots.txt allows `/api/map/`, and `/api/map/centers` returns every listed
 * centre in one request, as `[path, name, lng, lat, type, locality, verified,
 * country]`: 5,209 centres in 151 countries, against the 3,533 operators we
 * had from OSM, Google Maps and Wikivoyage.
 *
 * Only facts are taken: name, coordinates, type, locality, country, and on the
 * detail pass the website, phone and postcode address. No description and no
 * photo — that is Scubaspot's own writing and art.
 *
 * The centre route (`/pages/<slug>`) carries a schema.org LocalBusiness block,
 * so the contact fields come from structured data rather than page markup.
 *
 * Usage:
 *   pnpm scubaspot:centers                  # full import, details included
 *   SCUBASPOT_CENTERS_LIMIT=50 pnpm scubaspot:centers
 *   SCUBASPOT_CENTERS_ENRICH=0 pnpm scubaspot:centers
 *   SCUBASPOT_CENTERS_DRY_RUN=1 pnpm scubaspot:centers
 *   SCUBASPOT_CENTERS_TOPUP=1 pnpm scubaspot:centers   # finish a blocked detail pass
 */
import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { getSupabase, upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import { geographyPoint, slugify, uniqueSlug } from '../shared/dive-site-utils';
import { isJunkName, loadExistingOperatorIndex } from '../shared/site-dedupe';

const BASE_URL = process.env.SCUBASPOT_URL ?? 'https://scubaspot.co';
const USER_AGENT =
  process.env.SCUBASPOT_USER_AGENT ?? 'BenthyoBot/1.0 (+https://benthyo.com; contact@benthyo.com)';
const LIMIT = Number(process.env.SCUBASPOT_CENTERS_LIMIT ?? Infinity);
const DRY_RUN = process.env.SCUBASPOT_CENTERS_DRY_RUN === '1';
const ENRICH = process.env.SCUBASPOT_CENTERS_ENRICH !== '0';
const CONCURRENCY = Number(process.env.SCUBASPOT_CENTERS_CONCURRENCY ?? 5);

type OperatorType = 'dive_center' | 'liveaboard' | 'resort';

export interface ScubaspotCenter {
  path: string;
  name: string;
  lng: number;
  lat: number;
  type: string;
  locality: string | null;
  verified: boolean;
  country: string | null;
}

interface OperatorRow {
  name: string;
  slug: string;
  description: null;
  website: string | null;
  email: null;
  phone: string | null;
  address: string | null;
  location: string;
  country_code: string | null;
  operator_type: OperatorType;
  metadata: Record<string, unknown>;
}

const OPERATOR_TYPE: Record<string, OperatorType> = {
  'dive center': 'dive_center',
  'dive centre': 'dive_center',
  resort: 'resort',
  liveaboard: 'liveaboard',
};

/** The payload is positional; one bad row must not shift the rest. */
export function decodeScubaspotCenters(payload: unknown): ScubaspotCenter[] {
  const rows = (payload as { centers?: unknown[][] })?.centers;
  if (!Array.isArray(rows)) return [];
  const out: ScubaspotCenter[] = [];
  for (const row of rows) {
    if (!Array.isArray(row) || row.length < 8) continue;
    const [path, name, lng, lat, type, locality, verified, country] = row as [
      string,
      string,
      number,
      number,
      string,
      string | null,
      number | boolean | null,
      string | null,
    ];
    const clean = typeof name === 'string' ? name.trim() : '';
    if (!clean || typeof path !== 'string' || !path) continue;
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) continue;
    if (Math.abs(lat) > 90 || Math.abs(lng) > 180) continue;
    out.push({
      path,
      name: clean,
      lng,
      lat,
      type: typeof type === 'string' ? type : '',
      locality: locality?.trim() || null,
      verified: verified === 1 || verified === true,
      country: country?.trim() || null,
    });
  }
  return out;
}

/** schema.org `sameAs`/address/phone from the centre page. Facts only. */
export function parseCenterFacts(html: string): {
  website: string | null;
  phone: string | null;
  address: string | null;
} {
  const block = html.match(/<script type="application\/ld\+json"[^>]*>([\s\S]*?)<\/script>/);
  if (!block) return { website: null, phone: null, address: null };
  let data: Record<string, unknown>;
  try {
    data = JSON.parse(block[1]) as Record<string, unknown>;
  } catch {
    return { website: null, phone: null, address: null };
  }
  // Only `sameAs`: the `url` field is Scubaspot's own listing of the centre.
  const sameAs = Array.isArray(data['sameAs']) ? (data['sameAs'] as unknown[]) : [];
  const website = sameAs.find((v) => typeof v === 'string' && /^https?:\/\//i.test(v));
  const phone = typeof data['telephone'] === 'string' ? data['telephone'].trim() : '';
  const address = typeof data['address'] === 'string' ? data['address'].trim() : '';
  return {
    website: typeof website === 'string' ? website : null,
    phone: phone || null,
    address: address || null,
  };
}

async function fetchText(url: string): Promise<string | null> {
  try {
    const res = await fetch(url, {
      headers: { 'User-Agent': USER_AGENT },
      signal: AbortSignal.timeout(30_000),
    });
    // Scubaspot answers 403 to the whole IP once a run has pulled a couple of
    // thousand pages. That is a stop signal, not a missing page: pushing on
    // burns the remaining pages against a closed door.
    if (res.status === 403 || res.status === 429) throw new Blocked(`HTTP ${res.status}`);
    if (!res.ok) return null;
    return await res.text();
  } catch (err) {
    if (err instanceof Blocked) throw err;
    return null;
  }
}

class Blocked extends Error {}

export interface CenterFacts {
  website: string | null;
  phone: string | null;
  address: string | null;
}

export interface EnrichTarget {
  path: string;
  apply: (facts: CenterFacts) => void;
}

/**
 * Bounded parallel detail pass. Stops every worker on the first block and
 * reports it, so the caller can keep the rows it already has and a later
 * `SCUBASPOT_CENTERS_TOPUP=1` run can pick up the rest.
 */
async function enrich(
  targets: EnrichTarget[],
  label: string,
): Promise<{ done: number; filled: number; blocked: string | null }> {
  let done = 0;
  let filled = 0;
  let cursor = 0;
  let blocked: string | null = null;
  const worker = async () => {
    for (;;) {
      if (blocked) return;
      const i = cursor++;
      if (i >= targets.length) return;
      const target = targets[i];
      let html: string | null = null;
      try {
        html = await fetchText(BASE_URL + target.path);
      } catch (err) {
        blocked = err instanceof Error ? err.message : String(err);
        return;
      }
      if (html) {
        const facts = parseCenterFacts(html);
        target.apply(facts);
        if (facts.website || facts.phone || facts.address) filled += 1;
      }
      done += 1;
      if (done % 250 === 0) logger.info(`${label}: ${done}/${targets.length} (${filled} with contact)`);
    }
  };
  await Promise.all(Array.from({ length: Math.max(1, CONCURRENCY) }, worker));
  return { done, filled, blocked };
}

interface ExistingSpRow {
  slug: string;
  name: string;
  location: string | null;
  metadata: Record<string, unknown> | null;
}

/**
 * Give the centres already imported their website, phone and address.
 *
 * A full run is one 4,888-page sweep; the source blocks the IP part way
 * through, so the run that did the import leaves a few thousand rows with only
 * the locality address. This re-reads just those pages.
 */
async function topUpContactDetails(): Promise<void> {
  const supabase = getSupabase();
  const rows: ExistingSpRow[] = [];
  const PAGE = 1000;
  for (let from = 0; ; from += PAGE) {
    const { data, error } = await supabase
      .from('operators')
      .select('slug,name,location,metadata,website')
      .is('website', null)
      .is('deleted_at', null)
      .eq('metadata->>source', 'scubaspot')
      .order('slug')
      .range(from, from + PAGE - 1);
    if (error) throw error;
    if (!data?.length) break;
    rows.push(...(data as unknown as ExistingSpRow[]));
    if (data.length < PAGE) break;
  }

  const targets: EnrichTarget[] = [];
  for (const row of rows) {
    const path = row.metadata?.['scubaspot_path'];
    if (typeof path !== 'string' || !path) continue;
    targets.push({
      path,
      apply: async (facts) => {
        const patch: Record<string, unknown> = {};
        if (facts.website) patch['website'] = facts.website;
        if (facts.phone) patch['phone'] = facts.phone;
        if (facts.address) patch['address'] = facts.address;
        if (Object.keys(patch).length === 0) return;
        await supabase.from('operators').update(patch).eq('slug', row.slug);
      },
    });
  }

  logger.info(`Top-up: ${targets.length} scubaspot operators without a website`);
  const result = await enrich(targets, 'top-up');
  logger.info(
    `Top-up: ${result.filled}/${result.done} filled` +
      (result.blocked ? ` (stopped: ${result.blocked})` : ''),
  );
}

export async function runScubaspotCentersEtl(): Promise<void> {
  if (process.env.SCUBASPOT_CENTERS_TOPUP === '1' || process.argv.includes('--topup')) {
    await topUpContactDetails();
    return;
  }
  const startedAt = Date.now();
  const url = `${BASE_URL}/api/map/centers`;
  logger.info(`Fetching ${url}`);

  const res = await fetch(url, { headers: { 'User-Agent': USER_AGENT } });
  if (!res.ok) throw new Error(`Scubaspot centers: HTTP ${res.status}`);
  const centers = decodeScubaspotCenters(await res.json());
  logger.info(`Payload: ${centers.length} centres with valid coordinates`);

  const { index, slugs } = await loadExistingOperatorIndex();
  logger.info(`Existing operators: ${index.size} names, ${slugs.size} slugs`);

  const place = await loadPlaceLookup();
  const seen = new Set(slugs);
  const pending: Array<{ row: OperatorRow; center: ScubaspotCenter }> = [];
  let skippedExisting = 0;
  let skippedJunk = 0;

  for (const center of centers) {
    if (pending.length >= LIMIT) break;
    if (isJunkName(center.name)) {
      skippedJunk++;
      continue;
    }
    // Same business, whichever source found it: never a second listing.
    if (index.has(center.name, center.lat, center.lng)) {
      skippedExisting++;
      continue;
    }
    index.add(center.name, center.lat, center.lng);

    const { countryCode } = place(center.lat, center.lng);
    const loc = [center.locality, center.country].filter(Boolean).join(', ');
    pending.push({
      center,
      row: {
        name: center.name,
        slug: uniqueSlug(`sp-${slugify(center.name)}`, slugify(center.path), seen),
        description: null,
        website: null,
        email: null,
        phone: null,
        address: loc || null,
        location: geographyPoint(center.lng, center.lat),
        country_code: countryCode === 'XX' ? null : countryCode,
        operator_type: OPERATOR_TYPE[center.type.toLowerCase()] ?? 'dive_center',
        metadata: {
          source: 'scubaspot',
          unclaimed: true,
          scubaspot_path: center.path,
          scubaspot_type: center.type || null,
          scubaspot_verified: center.verified,
          locality: center.locality,
          country_name: center.country,
        },
      },
    });
  }

  logger.info(
    `New centres: ${pending.length} (existing ${skippedExisting}, junk ${skippedJunk})`,
  );

  if (DRY_RUN) {
    for (const { row } of pending.slice(0, 5)) logger.info(`  ${row.slug} ${row.operator_type}`);
    logger.info('Dry run: no rows written');
    logJobSummary('scubaspot:centers', {
      processed: centers.length,
      upserted: 0,
      skipped: skippedExisting,
      errors: [],
    });
    return;
  }

  const enriched = ENRICH
    ? await enrich(
        pending.map(({ row, center }) => ({
          path: center.path,
          apply: (facts) => {
            if (facts.website) row.website = facts.website;
            if (facts.phone) row.phone = facts.phone;
            if (facts.address) row.address = facts.address;
          },
        })),
        'details',
      )
    : { done: 0, filled: 0, blocked: null };
  logger.info(
    `Enriched ${enriched.filled}/${pending.length} with website, phone or address` +
      (enriched.blocked ? ` (stopped: ${enriched.blocked})` : ''),
  );

  const result = await upsertBatch(
    'operators',
    pending.map((p) => p.row) as unknown as Record<string, unknown>[],
    'slug',
  );
  logJobSummary('scubaspot:centers', {
    processed: centers.length,
    upserted: result.upserted,
    skipped: skippedExisting + skippedJunk + result.skipped,
    errors: result.errors,
  });
  logger.info(`Scubaspot centers ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runScubaspotCentersEtl().catch((err) => {
    logger.error('Scubaspot centers ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}