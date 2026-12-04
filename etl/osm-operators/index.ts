import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import {
  buildOperatorQuery,
  firstValidEmail,
  geographyPoint,
  slugify,
  uniqueSlug,
  type OverpassElement,
  type OverpassRegion,
} from '../shared/dive-site-utils';
import { fetchOverpass, selectedScopes } from '../overpass/index';
import { upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup, type AdminPlace } from '../shared/geo-boundaries';

/**
 * Dive centres and dive shops from OpenStreetMap, into `operators`.
 *
 * This is the free half of the operator intake: OSM tags `amenity=dive_centre`
 * and `shop=scuba_diving` across the whole planet (a few thousand centres, with
 * addresses and websites), where the Apify Google Maps crawl only covers a
 * handful of city circles. Rows land unclaimed, like the Google Maps ones, so a
 * real owner can claim the listing rather than the app presenting an imported
 * shop as a Benthyo partner.
 */

interface OperatorRow {
  name: string;
  slug: string;
  description: string | null;
  website: string | null;
  email: string | null;
  phone: string | null;
  address: string | null;
  location: ReturnType<typeof geographyPoint>;
  country_code: string | null;
  operator_type: 'dive_center' | 'liveaboard' | 'resort';
  metadata: Record<string, unknown>;
}

/** OSM addr:* is a set of fields; the operator table wants one line. */
function addressFromTags(tags: Record<string, string>): string | null {
  if (tags['addr:full']) return tags['addr:full'];
  const parts = [
    [tags['addr:housenumber'], tags['addr:street']].filter(Boolean).join(' '),
    tags['addr:city'],
    tags['addr:postcode'],
    tags['addr:country'],
  ].filter((part) => part && part.length > 0);
  return parts.length > 0 ? parts.join(', ') : null;
}

/**
 * OSM email tags are free text; `operators.email` has an email-format check
 * constraint, so the value must be validated before it reaches the row (4 rows
 * were lost to that). See shared/dive-site-utils.ts.
 */
function emailFromTags(tags: Record<string, string>): string | null {
  return firstValidEmail(tags.email ?? tags['contact:email']);
}

function operatorTypeFromTags(tags: Record<string, string>): OperatorRow['operator_type'] {
  const hint = `${tags.name ?? ''} ${tags.description ?? ''} ${tags['operator:type'] ?? ''}`.toLowerCase();
  if (hint.includes('liveaboard') || hint.includes('live-aboard')) return 'liveaboard';
  if (hint.includes('resort') || hint.includes('hotel')) return 'resort';
  return 'dive_center';
}

/**
 * Country for an operator: the area scope's ISO when the query had one (the
 * ocean boxes carry none), else an element tag, else the point's country from
 * Natural Earth — the same offline lookup the dive-site importers use. Only a
 * real code is written; a point that lands in no country stays null.
 */
export function resolveCountryCode(
  regionIso: string | undefined,
  tagIso: string | undefined,
  lat: number,
  lon: number,
  lookup: (lat: number, lng: number) => AdminPlace,
): string | null {
  if (regionIso) return regionIso;
  if (tagIso && /^[A-Za-z]{2}$/.test(tagIso)) return tagIso.toUpperCase();
  const { countryCode } = lookup(lat, lon);
  return countryCode === 'XX' ? null : countryCode;
}

function mapOperator(
  el: OverpassElement,
  region: OverpassRegion,
  seenSlugs: Set<string>,
  lookup: (lat: number, lng: number) => AdminPlace,
): OperatorRow | null {
  const tags = el.tags ?? {};
  const name = (tags.name ?? tags['name:en'])?.trim();
  if (!name) return null;

  const lat = el.lat ?? el.center?.lat;
  const lon = el.lon ?? el.center?.lon;
  if (lat == null || lon == null) return null;

  const slug = uniqueSlug(`osm-${slugify(name)}`, String(el.id), seenSlugs);
  const website = tags.website ?? tags['contact:website'] ?? tags.url ?? null;
  // Only a real ISO code; normalizing an unknown here would write 'XX'.
  const iso = tags['ISO3166-1:alpha2'] ?? tags['addr:country'];

  return {
    name,
    slug,
    description: tags.description ?? tags['description:en'] ?? null,
    website: website && /^https?:\/\//i.test(website) ? website : null,
    email: emailFromTags(tags),
    phone: tags.phone ?? tags['contact:phone'] ?? null,
    address: addressFromTags(tags),
    location: geographyPoint(lon, lat),
    country_code: resolveCountryCode(region.iso, iso, lat, lon, lookup),
    operator_type: operatorTypeFromTags(tags),
    metadata: {
      source: 'openstreetmap',
      license: 'ODbL-1.0',
      attribution: '© OpenStreetMap contributors',
      unclaimed: true,
      region: region.name,
      osm_type: el.type,
      osm_id: el.id,
    },
  };
}

export async function runOsmOperatorsEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting OpenStreetMap dive operator ETL');

  const regions = selectedScopes();
  const placeLookup = await loadPlaceLookup();

  const seenSlugs = new Set<string>();
  // Overlapping boxes/areas deliver the same element more than once.
  const seenElements = new Set<string>();
  const rows: OperatorRow[] = [];
  let processed = 0;
  const errors: string[] = [];

  for (const region of regions) {
    try {
      // A dive centre is a rare point, unlike a dive site: a 60° tile is still a
      // handful of nodes, and fewer, bigger tiles mean far fewer Overpass calls
      // against a mirror that is often at capacity.
      const elements = await fetchOverpass(region, buildOperatorQuery(region), { tileSpanDeg: 60 });
      processed += elements.length;
      for (const el of elements) {
        const key = `${el.type}/${el.id}`;
        if (seenElements.has(key)) continue;
        seenElements.add(key);
        const row = mapOperator(el, region, seenSlugs, placeLookup);
        if (row) rows.push(row);
      }
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      errors.push(`${region.name}: ${message}`);
      logger.warn(`OSM operators region failed: ${region.name}`, { error: message });
    }
  }

  const result = await upsertBatch('operators', rows as unknown as Record<string, unknown>[], 'slug');

  logJobSummary('osm:operators', {
    processed,
    upserted: result.upserted,
    skipped: result.skipped,
    errors: [...errors, ...result.errors],
  });

  logger.info(`OpenStreetMap operator ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runOsmOperatorsEtl().catch((err) => {
    logger.error('OpenStreetMap operator ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
