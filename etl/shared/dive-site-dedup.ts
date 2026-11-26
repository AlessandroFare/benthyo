/**
 * Cross-source dive-site matching.
 *
 * Every ETL source slugs its own rows, so one physical site can exist several
 * times. The rules here are deliberately conservative: a wrong merge deletes a
 * row and moves other users' sightings onto the wrong site, which is worse than
 * leaving a duplicate.
 */

export interface SiteCandidate {
  id: string;
  name: string;
  slug: string;
  country_code: string;
  region: string | null;
  verified: boolean;
  user_created: boolean;
  source: string;
  created_at: string;
  sighting_count: number;
  lat: number;
  lng: number;
}

/** Tokens that carry no site identity: "Dive Site Blue Hole" === "Blue Hole". */
const NOISE_TOKENS = new Set([
  'the', 'a', 'an',
  'dive', 'diving', 'scuba', 'site', 'sites', 'spot', 'area',
  'wreck', 'wrecks', 'ss', 'mv', 'hms', 'uss', 'rms',
]);

/**
 * Lowercase, strip diacritics, parentheticals ("(Dahab)", "[1]") and noise
 * tokens. Returns '' when nothing identifying is left; callers must treat that
 * as "never match".
 */
export function normalizeSiteName(name: string): string {
  return name
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/\([^)]*\)|\[[^\]]*\]/g, ' ')
    .replace(/&/g, ' and ')
    .replace(/[^a-z0-9]+/g, ' ')
    .split(' ')
    .filter((token) => token.length > 0 && !NOISE_TOKENS.has(token))
    .join(' ');
}

export function haversineMeters(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number,
): number {
  const earthRadius = 6_371_000;
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 2 * earthRadius * Math.asin(Math.sqrt(a));
}

export interface MatchOptions {
  /** Beyond this distance two rows are never the same site. Default 200 m. */
  radiusMeters?: number;
  /** Beyond this distance the names must match exactly. Default 120 m. */
  strictRadiusMeters?: number;
}

function countryCompatible(a: string, b: string): boolean {
  const normalize = (code: string) => code.trim().toUpperCase();
  const ca = normalize(a);
  const cb = normalize(b);
  if (!ca || !cb) return true;
  if (ca === 'XX' || cb === 'XX') return true;
  return ca === cb;
}

/** True when `short` is a whole-word prefix/suffix/infix of `long`. */
function isWordContained(short: string, long: string): boolean {
  return (
    long === short ||
    long.startsWith(`${short} `) ||
    long.endsWith(` ${short}`) ||
    long.includes(` ${short} `)
  );
}

export function isSameSite(
  a: SiteCandidate,
  b: SiteCandidate,
  opts: MatchOptions = {},
): boolean {
  if (a.id === b.id) return false;
  // Two curated user sites are a product decision, never an automatic merge.
  if (a.user_created && b.user_created) return false;
  if (!countryCompatible(a.country_code, b.country_code)) return false;

  // The same feed producing two nearby rows means two distinct sites.
  const sourceA = a.source.trim().toLowerCase();
  const sourceB = b.source.trim().toLowerCase();
  if (sourceA && sourceA === sourceB) return false;

  const nameA = normalizeSiteName(a.name);
  const nameB = normalizeSiteName(b.name);
  if (!nameA || !nameB) return false;

  const distance = haversineMeters(a.lat, a.lng, b.lat, b.lng);
  if (distance > (opts.radiusMeters ?? 200)) return false;
  if (nameA === nameB) return true;
  if (distance > (opts.strictRadiusMeters ?? 120)) return false;

  const [short, long] = nameA.length <= nameB.length ? [nameA, nameB] : [nameB, nameA];
  // A single-token name is too generic to contain-match ("Coral" vs "Coral Garden").
  if (short.split(' ').length < 2) return false;
  return isWordContained(short, long);
}

/** Lower is better. User-created > verified > curated source > traffic > older. */
const SOURCE_RANK: Record<string, number> = {
  wikivoyage: 1,
  wikidata: 2,
  opendivemap: 3,
  overpass: 4,
  dive_site_discovery: 5,
  dive_map_vision: 6,
  apify_google_maps: 7,
  divenumber: 8,
};

export function compareCanonical(a: SiteCandidate, b: SiteCandidate): number {
  if (a.user_created !== b.user_created) return a.user_created ? -1 : 1;
  if (a.verified !== b.verified) return a.verified ? -1 : 1;
  const rankA = SOURCE_RANK[a.source.trim().toLowerCase()] ?? 9;
  const rankB = SOURCE_RANK[b.source.trim().toLowerCase()] ?? 9;
  if (rankA !== rankB) return rankA - rankB;
  if (a.sighting_count !== b.sighting_count) return b.sighting_count - a.sighting_count;
  return a.created_at.localeCompare(b.created_at);
}

const BUCKET_DEGREES = 0.01; // ~1.1 km; a match radius is always smaller

/** The 3x3 grid of cells around a site, as integer lat/lng bucket indices. */
function neighborCells(site: SiteCandidate): Array<[number, number]> {
  const lat = Math.floor(site.lat / BUCKET_DEGREES);
  const lng = Math.floor(site.lng / BUCKET_DEGREES);
  const cells: Array<[number, number]> = [];
  for (let dLat = -1; dLat <= 1; dLat++) {
    for (let dLng = -1; dLng <= 1; dLng++) cells.push([lat + dLat, lng + dLng]);
  }
  return cells;
}

/**
 * Group sites into duplicate clusters, canonical first. Clusters are
 * transitive: A matches B and B matches C puts all three together.
 */
export function clusterDuplicateSites(
  sites: SiteCandidate[],
  opts: MatchOptions = {},
): SiteCandidate[][] {
  const parent = sites.map((_, i) => i);
  const find = (i: number): number => {
    let root = i;
    while (parent[root] !== root) root = parent[root];
    while (parent[i] !== root) {
      const next = parent[i];
      parent[i] = root;
      i = next;
    }
    return root;
  };
  const union = (i: number, j: number) => {
    const rootI = find(i);
    const rootJ = find(j);
    if (rootI !== rootJ) parent[rootJ] = rootI;
  };

  // Bucket by rounded degrees so the pairwise scan stays local; the country
  // filter lives in isSameSite, which runs on every candidate pair anyway.
  const buckets = new Map<string, number[]>();
  sites.forEach((site, i) => {
    for (const [lat, lng] of neighborCells(site)) {
      const key = `${lat}:${lng}`;
      const bucket = buckets.get(key);
      if (bucket) bucket.push(i);
      else buckets.set(key, [i]);
    }
  });

  const compared = new Set<number>();
  for (const bucket of buckets.values()) {
    for (let x = 0; x < bucket.length; x++) {
      for (let y = x + 1; y < bucket.length; y++) {
        const i = bucket[x];
        const j = bucket[y];
        const pairKey = i * sites.length + j;
        if (compared.has(pairKey)) continue;
        compared.add(pairKey);
        if (isSameSite(sites[i], sites[j], opts)) union(i, j);
      }
    }
  }

  const groups = new Map<number, SiteCandidate[]>();
  sites.forEach((site, i) => {
    const root = find(i);
    const group = groups.get(root);
    if (group) group.push(site);
    else groups.set(root, [site]);
  });

  return [...groups.values()]
    .filter((group) => group.length > 1)
    .map((group) => group.sort(compareCanonical));
}
