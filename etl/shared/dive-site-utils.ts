/** Shared helpers for normalizing dive site rows across ETL sources. */

export interface DiveSiteRow {
  name: string;
  slug: string;
  description: string | null;
  location: string;
  country_code: string;
  region: string | null;
  depth_min: number;
  depth_max: number;
  difficulty: string;
  site_type: string;
  access_type: string;
  verified: boolean;
  /** Wreck registries import as 'wreck_registry'; everything else stays a dive site. */
  site_status?: 'dive_site' | 'wreck_registry';
  metadata: Record<string, unknown>;
}

export function slugify(name: string): string {
  return name
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')   // rimuovi diacritici
    .replace(/[^\x00-\x7F]/g, '-')     // tutti i non-ASCII → -
    .replace(/[^a-z0-9-]/g, '-')       // qualsiasi altro carattere non valido → -
    .replace(/-{2,}/g, '-')            // collassa -- multipli in uno solo
    .replace(/^-|-$/g, '')             // rimuovi - iniziali/finali
    .slice(0, 80)
    || 'site';                          // fallback se il risultato è vuoto
}

export function uniqueSlug(base: string, suffix: string, seen: Set<string>): string {
  if (!seen.has(base)) {
    seen.add(base);
    return base;
  }
  // Keep going until the candidate is free: two rows that share a name (and so
  // the same `base-suffix`) used to overwrite each other in the same upsert.
  for (let i = 1; ; i++) {
    const tail = i === 1 ? `-${suffix}` : `-${suffix}${i}`;
    const candidate = `${base.slice(0, 80 - tail.length)}${tail}`;
    if (!seen.has(candidate)) {
      seen.add(candidate);
      return candidate;
    }
  }
}

const ENTITIES: Record<string, string> = {
  '&nbsp;': ' ',
  '&amp;': '&',
  '&quot;': '"',
  '&#39;': "'",
};

/**
 * The readable name of a site scraped out of wiki text or a provider that
 * escapes its own JSON. Some wikivoyage listings carry an unclosed `[[` and a
 * page path (`[[Diving the Cape Peninsula and False Bay/Windmill Beach`), so
 * the page part is dropped and a `#anchor` becomes a sub-site name. Markup-free
 * names come back unchanged.
 */
export function cleanSiteName(raw: string): string {
  let s = raw.replace(/&(nbsp|amp|quot|#39);/gi, (m) => ENTITIES[m.toLowerCase()] ?? ' ');
  s = s.replace(/\[\[|\]\]/g, ' ').replace(/_/g, ' ');
  s = s.replace(/\s+/g, ' ').trim();

  const slash = s.lastIndexOf('/');
  if (slash >= 0) {
    s = s.slice(slash + 1).trim();
  } else if (/^diving\b/i.test(s) && /#\S/.test(s)) {
    // "Diving in Durban#Blood Reef": the page is a city, the anchor is the site.
    s = s.slice(s.indexOf('#') + 1).trim();
  }

  const hash = s.indexOf('#');
  if (hash >= 0) {
    const page = s.slice(0, hash).trim();
    const anchor = s.slice(hash + 1).replace(/#/g, ' ').trim();
    s = !anchor || !page
      ? page || anchor
      : anchor.toLowerCase().startsWith(page.toLowerCase())
        ? anchor
        : `${page} – ${anchor}`;
  }
  return s.replace(/\s+/g, ' ').trim();
}

/**
 * A dive centre, shop, school or charter is a business, not a dive site — some
 * sources (and an early scubaspot/overpass/wikivoyage import) carry them
 * anyway. Read the name: the tags are not always there. Deliberately narrow:
 * a marina, hotel or resort is a normal shore-dive name ("Brighton Marina",
 * "Shark Hotel"), so only an unambiguous dive-business phrase is rejected. A
 * name that also carries a site noun ("Hausriff ... Dive Resort") is kept,
 * because the reef itself is the site.
 */
const BUSINESS_RULES: RegExp[] = [
  /\b(dive|diving|scuba)\s*(centre|center|club|school|shop|store|resort|academy|safari|charter)\b/i,
  /\b(centre|center|club|school)\b[^,]{0,24}\b(plong[ée]e|diving|dive)\b/i,
  /\bplong[ée]e\b/i,
  /\btauchschule\b|\bduik(school|centrum|club)\b/i,
  /\bseerettungsdienst\b/i,
  /^diving\s*(spot|site|center|centre)?\s*\d*$/i,
];
const SITE_NOUN =
  /\b(sites?|spots?|housereef|house reef|hausriff|riff|reefs?|wrecks?|epaves?|pinnacles?|caves?|caverns?|walls?|grottos?|grotte|relittos?|fosses?|tunnels?|arches?|bridges?|rocks?|islands?|shoals?|banks?|points?|heads?|ridges?|gullies|jettys?|piers?|moorings?|drifts?|gardens?|sinks?|sinkholes?|springs?|zones?|platz|platzes?|entry|entries|bucht|see|lake|plage|beach|strand|pool|patch|baia|bay|cala|cove)\b/i;

export function isBusinessName(name: string): boolean {
  if (SITE_NOUN.test(name)) return false;
  return BUSINESS_RULES.some((re) => re.test(name));
}

export function geographyPoint(lon: number, lat: number): string {
  return `SRID=4326;POINT(${lon} ${lat})`;
}

const SITE_TYPES = new Set(['reef', 'wall', 'wreck', 'cave', 'pinnacle', 'muck', 'other']);
const DIFFICULTIES = new Set(['beginner', 'intermediate', 'advanced', 'technical']);
const ACCESS_TYPES = new Set(['shore', 'boat', 'liveaboard']);

export function normalizeSiteType(value: string | undefined): string {
  const lower = (value ?? 'other').toLowerCase().replace(/_/g, ' ');
  if (SITE_TYPES.has(lower)) return lower;
  // OpenDiveMap v1 topology values not in SITE_TYPES
  if (lower === 'artificial reef' || lower === 'artificial_reef') return 'reef';
  if (lower === 'blue hole'       || lower === 'blue_hole')       return 'cave';
  if (lower === 'cavern')                                         return 'cave';
  if (lower === 'kelp forest'     || lower === 'kelp_forest')     return 'reef';
  if (lower === 'channel')                                        return 'other';
  if (lower === 'open water'      || lower === 'open_water')      return 'other';
  // LLM-generated values not in SITE_TYPES
  if (lower === 'drift')                                          return 'reef';
  if (lower === 'arch')                                           return 'other';
  if (lower === 'swim-through'    || lower === 'swimthrough')     return 'other';
  if (lower === 'sandy'           || lower === 'sand')            return 'muck';
  if (lower === 'sloping reef'    || lower === 'slope')           return 'reef';
  if (lower === 'garden')                                         return 'reef';
  // Generic keyword matching
  if (lower.includes('wreck'))                                    return 'wreck';
  if (lower.includes('wall') || lower.includes('drop'))          return 'wall';
  if (lower.includes('cave') || lower.includes('cavern'))        return 'cave';
  if (lower.includes('pinnacle') || lower.includes('seamount'))  return 'pinnacle';
  if (lower.includes('muck'))                                     return 'muck';
  if (lower.includes('reef') || lower.includes('kelp'))          return 'reef';
  return 'other';
}

export function inferDifficultyFromText(text: string): string {
  const hint = text.toLowerCase();
  if (hint.includes('technical') || hint.includes('trimix')) return 'technical';
  if (hint.includes('advanced')) return 'advanced';
  if (hint.includes('beginner') || hint.includes('easy') || hint.includes('novice')) {
    return 'beginner';
  }
  return 'intermediate';
}

export function normalizeDifficulty(value: string | undefined, fallbackText = ''): string {
  const lower = (value ?? '').toLowerCase();
  if (DIFFICULTIES.has(lower)) return lower;
  return inferDifficultyFromText(fallbackText);
}

export function normalizeAccessType(value: string | undefined, fallbackText = ''): string {
  const lower = (value ?? '').toLowerCase();
  // 'both' means shore+boat — normalise to 'boat' (more specific than 'shore')
  if (lower === 'both') return 'boat';
  if (ACCESS_TYPES.has(lower)) return lower;
  const hint = fallbackText.toLowerCase();
  if (hint.includes('liveaboard')) return 'liveaboard';
  if (hint.includes('boat')) return 'boat';
  if (lower === 'other') return 'shore';
  return 'shore';
}

export function normalizeCountryCode(value: string | undefined): string {
  if (value && value.length === 2) return value.toUpperCase();
  return 'XX';
}

/**
 * First substring of a free-text email tag that is actually an address, else
 * null. OSM values are free text ("info [at] shop.com", two addresses in one
 * value, a bare domain), and `operators.email` carries an email-format check
 * constraint, so an unvalidated value fails the whole row (4 OSM rows were lost
 * that way). The pattern is the database's own constraint, so anything returned
 * here is guaranteed to insert:
 *   `^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$`
 */
export function firstValidEmail(raw: string | undefined | null): string | null {
  if (!raw) return null;
  const candidate = raw
    .split(/[;,\s]+/)
    .map((part) => part.trim())
    .find((part) => /^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(part));
  return candidate ?? null;
}

export interface OverpassRegion {
  name: string;
  south: number;
  west: number;
  north: number;
  east: number;
  /**
   * ISO 3166-1 alpha-2. When set, the query filters by the country's OSM area
   * (`area["ISO3166-1"="IT"][admin_level=2]`) and the bounding box is ignored:
   * the area covers the land too (lakes, quarries, caves) and it is what tells
   * us the country. See `countryRegions`.
   */
  iso?: string;
}

/** Regional bounding boxes for global Overpass dive-site queries. */
export const OVERPASS_REGIONS: OverpassRegion[] = [
  { name: 'mediterranean', south: 30, west: -6, north: 46, east: 36 },
  { name: 'nordic', south: 55, west: -25, north: 72, east: 35 },
  { name: 'north_atlantic', south: 25, west: -85, north: 55, east: -10 },
  { name: 'caribbean', south: 10, west: -90, north: 28, east: -60 },
  { name: 'red_sea', south: 12, west: 32, north: 30, east: 44 },
  { name: 'indian_ocean', south: -10, west: 40, north: 25, east: 100 },
  { name: 'southeast_asia', south: -10, west: 90, north: 20, east: 140 },
  { name: 'pacific', south: -30, west: 140, north: 30, east: -120 },
  { name: 'australia_nz', south: -45, west: 110, north: -10, east: 180 },
];

/**
 * ISO 3166-1 alpha-2 codes, for the country sweep.
 *
 * The bounding boxes above cover the water but not the land: nothing inland
 * (lakes, quarries, caves — Austria and the Netherlands are full of dive sites)
 * and nothing on the coasts that fall between two boxes (South America's
 * Atlantic side, southern Africa, Japan/Korea/China, the US west coast). An
 * Overpass *area* query covers a country whole and returns the country with the
 * data, which is also how `country_code` stops being 'XX'.
 *
 * Kept as a space-separated string: reviewing a list of 249 codes is easier than
 * reviewing a list of 249 object literals, and it is data, not logic.
 * `OVERPASS_COUNTRIES=all` expands to it; a comma list selects a few.
 */
export const WORLD_COUNTRY_CODES: string[] =
  ('AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ ' +
    'CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR ' +
    'GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO JP ' +
    'KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT ' +
    'MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW ' +
    'SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG ' +
    'UM US UY UZ VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW').split(' ');

/** One OverpassRegion per ISO country, for the per-country area sweep. */
export function countryRegions(codes: string[]): OverpassRegion[] {
  // The box fields are unused with `iso` set; the runner skips tiling for them.
  return codes.map((iso) => ({ name: `country_${iso}`, iso, south: 0, west: 0, north: 0, east: 0 }));
}

/**
 * The Overpass element filter for a scope: `(s,w,n,e)` for a box, `(area.scope)`
 * for a country. The area form needs a preamble statement to define the set, so
 * both are returned together.
 */
function scopeFilter(region: OverpassRegion): { preamble: string; filter: string } {
  if (region.iso) {
    return {
      preamble: `area["ISO3166-1"="${region.iso}"][admin_level=2]->.scope;`,
      filter: '(area.scope)',
    };
  }
  return { preamble: '', filter: `(${region.south},${region.west},${region.north},${region.east})` };
}

export interface OverpassElement {
  type: 'node' | 'way' | 'relation';
  id: number;
  lat?: number;
  lon?: number;
  center?: { lat: number; lon: number };
  tags?: Record<string, string>;
}

export interface OverpassResponse {
  elements: OverpassElement[];
}

export function buildOverpassQuery(region: OverpassRegion): string {
  const { preamble, filter } = scopeFilter(region);
  // Dive centres are businesses, not sites: they come from buildOperatorQuery
  // and land in `operators`. They used to be queried here too, which put 364
  // shops on the dive-site map and gave 10k occurrences a shop as their
  // nearest "site".
  return `
[out:json][timeout:240];
${preamble}
(
  node["sport"="scuba_diving"]${filter};
  node["sport"="freediving"]${filter};
  node["sport:scuba_diving"="yes"]${filter};
  node["leisure"="diving"]${filter};
  node["tourism"="attraction"]["scuba_diving"]${filter};
  node["seamark:type"="wreck"]["depth"]${filter};
  node["historic"="wreck"]["seamark:type"]${filter};
  way["sport"="scuba_diving"]${filter};
  way["sport"="freediving"]${filter};
  way["sport:scuba_diving"="yes"]${filter};
  way["seamark:type"="wreck"]${filter};
  relation["sport"="scuba_diving"]${filter};
);
out center tags;
`;
}

/** Dive centres and dive shops for the `operators` table. */
export function buildOperatorQuery(region: OverpassRegion): string {
  const { preamble, filter } = scopeFilter(region);
  return `
[out:json][timeout:240];
${preamble}
(
  node["amenity"="dive_centre"]${filter};
  way["amenity"="dive_centre"]${filter};
  node["shop"="scuba_diving"]${filter};
  way["shop"="scuba_diving"]${filter};
);
out center tags;
`;
}
