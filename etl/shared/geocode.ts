/**
 * Nominatim (OpenStreetMap) geocoder — free, zero-budget.
 *
 * Used by dive-site-discovery and dive-map-vision to resolve coordinates for
 * LLM-extracted dive sites. Nominatim's usage policy requires:
 *   - a descriptive User-Agent / contact
 *   - at most 1 request per second
 *   - result caching (we cache per-process to avoid duplicate lookups)
 *
 * Dive-site names are usually not in Nominatim's place index (it indexes
 * addresses, towns and POIs, not every named reef), so misses fall back to
 * Photon (komoot), which covers OSM POIs such as reefs and wrecks. Photon
 * always returns *something*, so its result is accepted only when it is
 * plausibly the same site: within 100 km of the destination and either a
 * matching name or an OSM type that is actually a dive site.
 *
 * Set NOMINATIM_URL / PHOTON_URL to point at self-hosted instances if you
 * need higher throughput; the defaults are the public endpoints.
 */

import { RateLimiter } from './rate-limiter';
import { logger } from './logger';

const NOMINATIM_URL = process.env.NOMINATIM_URL ?? 'https://nominatim.openstreetmap.org/search';
const PHOTON_URL = process.env.PHOTON_URL ?? 'https://photon.komoot.io/api/';
const USER_AGENT =
  process.env.NOMINATIM_USER_AGENT ??
  'Benthyo/1.0 (https://benthyo.com; contact@benthyo.com)';

// 1 request / 1.1s to stay within the public usage policy.
const limiter = new RateLimiter({ minIntervalMs: 1100, maxRetries: 3 });
const photonLimiter = new RateLimiter({ minIntervalMs: 600, maxRetries: 2 });

/** A site further than this from its destination is a different place. */
const MAX_SITE_DISTANCE_KM = 100;

const cache = new Map<string, GeocodeResult | null>();

export interface GeocodeResult {
  lat: number;
  lng: number;
  displayName: string;
  countryCode: string | null;
  importance: number;
}

interface NominatimRow {
  lat: string;
  lon: string;
  display_name: string;
  importance?: number;
  address?: { country_code?: string };
}

interface PhotonFeature {
  geometry: { coordinates: [number, number] };
  properties: { name?: string; countrycode?: string; osm_value?: string };
}

/** OSM feature types that are actually dive sites. */
const DIVE_OSM_VALUES = new Set(['reef', 'wreck', 'dive_site', 'scuba_diving']);

function normalizeName(value: string): string {
  return value
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9\s]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function nameMatches(query: string, found: string): boolean {
  const q = normalizeName(query);
  const f = normalizeName(found);
  if (!q || !f) return false;
  if (f.includes(q) || q.includes(f)) return true;
  const tokens = q.split(' ').filter((t) => t.length >= 4);
  return tokens.length > 0 && tokens.every((t) => f.split(' ').includes(t));
}

function distanceKm(aLat: number, aLng: number, bLat: number, bLng: number): number {
  const R = 6371;
  const dLat = ((bLat - aLat) * Math.PI) / 180;
  const dLng = ((bLng - aLng) * Math.PI) / 180;
  const s =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((aLat * Math.PI) / 180) * Math.cos((bLat * Math.PI) / 180) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(s));
}

type Viewbox = { swlat: number; swlng: number; nelat: number; nelng: number };

async function queryNominatim(
  query: string,
  viewbox: Viewbox | undefined,
  bounded: boolean,
): Promise<GeocodeResult | null> {
  const params = new URLSearchParams({
    q: query,
    format: 'jsonv2',
    limit: '1',
    addressdetails: '1',
  });
  if (viewbox) {
    // Nominatim viewbox order: left(lng),top(lat),right(lng),bottom(lat)
    params.set('viewbox', `${viewbox.swlng},${viewbox.nelat},${viewbox.nelng},${viewbox.swlat}`);
    if (bounded) params.set('bounded', '1');
  }

  const rows = await limiter.fetchJson<NominatimRow[]>(`${NOMINATIM_URL}?${params}`, {
    headers: { 'User-Agent': USER_AGENT, Accept: 'application/json' },
  });
  const row = rows[0];
  if (!row) return null;
  const result: GeocodeResult = {
    lat: Number(row.lat),
    lng: Number(row.lon),
    displayName: row.display_name,
    countryCode: row.address?.country_code?.toUpperCase() ?? null,
    importance: row.importance ?? 0,
  };
  if (!Number.isFinite(result.lat) || !Number.isFinite(result.lng)) return null;
  return result;
}

/**
 * Photon (komoot) covers OSM POIs that Nominatim's place index misses.
 * It always answers with the nearest fuzzy match, so accept only a plausible
 * dive site: same name, or a dive-relevant OSM type, within 100 km.
 */
async function queryPhoton(
  query: string,
  near: { lat: number; lng: number } | undefined,
): Promise<GeocodeResult | null> {
  const params = new URLSearchParams({ q: query, limit: '5' });
  if (near) {
    params.set('lat', String(near.lat));
    params.set('lon', String(near.lng));
  }
  const json = await photonLimiter.fetchJson<{ features?: PhotonFeature[] }>(
    `${PHOTON_URL}?${params}`,
    { headers: { 'User-Agent': USER_AGENT, Accept: 'application/json' } },
  );

  // Compare names without the ", Country" suffix the callers append.
  const siteName = query.split(',')[0].trim();
  for (const feature of json.features ?? []) {
    const [lng, lat] = feature.geometry.coordinates;
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) continue;
    if (near && distanceKm(near.lat, near.lng, lat, lng) > MAX_SITE_DISTANCE_KM) continue;
    const props = feature.properties;
    const plausible =
      nameMatches(siteName, props.name ?? '') ||
      DIVE_OSM_VALUES.has(props.osm_value ?? '');
    if (!plausible) continue;
    return {
      lat,
      lng,
      displayName: props.name ?? query,
      countryCode: props.countrycode?.toUpperCase() ?? null,
      importance: 0,
    };
  }
  return null;
}

/**
 * Geocode a free-text place query. Returns the best match, or null when
 * nothing plausible is found. Results are cached per-process.
 *
 * `viewbox` (optional) biases results to a region's bounding box so that,
 * e.g., "Blue Hole" resolves inside the Red Sea rather than in Belize.
 * Without a viewbox (destination anchors) one Nominatim call is enough.
 * With one (dive sites) the order is: bounded Nominatim → Photon → biased
 * Nominatim, because a named reef is usually missing from Nominatim's index
 * but present in OSM as a `reef`/`wreck` POI.
 */
export async function geocode(
  query: string,
  viewbox?: Viewbox,
): Promise<GeocodeResult | null> {
  const key = `${query}|${viewbox ? `${viewbox.swlat},${viewbox.swlng},${viewbox.nelat},${viewbox.nelng}` : ''}`;
  if (cache.has(key)) return cache.get(key) ?? null;

  try {
    if (!viewbox) {
      const result = await queryNominatim(query, undefined, false);
      cache.set(key, result);
      return result;
    }

    const near = {
      lat: (viewbox.swlat + viewbox.nelat) / 2,
      lng: (viewbox.swlng + viewbox.nelng) / 2,
    };
    let result = await queryNominatim(query, viewbox, true);
    if (!result) {
      try {
        result = await queryPhoton(query, near);
      } catch (photonErr) {
        logger.warn(
          `Photon geocode failed for "${query}": ${photonErr instanceof Error ? photonErr.message : String(photonErr)}`,
        );
      }
    }
    if (!result) result = await queryNominatim(query, viewbox, false);

    cache.set(key, result);
    return result;
  } catch (err) {
    logger.warn(
      `Geocode failed for "${query}": ${err instanceof Error ? err.message : String(err)}`,
    );
    cache.set(key, null);
    return null;
  }
}
