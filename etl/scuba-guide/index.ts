/**
 * scuba.guide import — the editorial dive atlas at scuba.guide.
 *
 * Free read-only JSON API, no key: `https://scuba.guide/api/v1/{countries,
 * destinations,sites,species,operators,liveaboards}`. The site asks for
 * attribution ("Data: Scuba Guide") and a commercial licence; we take facts
 * only, tag every row with `metadata.source = 'scuba_guide'` + the source URL,
 * and never copy the editorial prose (summaries, season notes).
 *
 * Four entity types:
 *   sites       -> dive_sites  (2,000-row cap; name+coords+depth+difficulty+access)
 *   species     -> species     (only scientific names we lack)
 *   operators   -> operators   (unclaimed; placed at their destination centroid)
 *   liveaboards -> operators   (unclaimed liveaboard listings)
 * Wrecks carry no coordinates, so they are skipped (we already hold 21k registry
 * wrecks). Parks and chambers have no table.
 *
 * 1,139 of the 2,000 sites carry no coordinates. `SCUBA_GUIDE_COORDS` points at
 * a JSON file of researched coordinates (array of `{slug,lat,lng,source_url}`)
 * so those sites can still be placed; each row records `metadata.coords_source`.
 *
 * Usage:
 *   pnpm scuba-guide
 *   SCUBA_GUIDE_DRY_RUN=1 pnpm scuba-guide
 *   SCUBA_GUIDE_ONLY=sites,species pnpm scuba-guide
 *   SCUBA_GUIDE_COORDS=sg-coords.json pnpm scuba-guide
 */
import fs from 'node:fs';
import path from 'node:path';
import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { upsertBatch, getSupabase } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import {
  geographyPoint,
  normalizeAccessType,
  normalizeDifficulty,
  normalizeSiteType,
  slugify,
  uniqueSlug,
  type DiveSiteRow,
} from '../shared/dive-site-utils';
import { isJunkName, loadExistingSiteIndex, normalizeSiteName } from '../shared/site-dedupe';

const BASE = process.env.SCUBA_GUIDE_API_URL ?? 'https://scuba.guide/api/v1';
const DATA_DIR = process.env.SCUBA_GUIDE_DATA;
const COORDS_FILE = process.env.SCUBA_GUIDE_COORDS;
const DRY_RUN = process.env.SCUBA_GUIDE_DRY_RUN === '1';
const ONLY = process.env.SCUBA_GUIDE_ONLY?.split(',').map((s) => s.trim()).filter(Boolean);
const SOURCE_URL = 'https://scuba.guide';
const FALLBACK_DEPTH = 30;
const SITES_LIMIT = 2000; // the API's hard cap; the whole catalogue

export interface SgCountry {
  slug: string;
  name: string;
  iso2?: string;
  region?: string;
}
export interface SgDestination {
  slug: string;
  name: string;
  country?: string;
  region?: string;
  lat?: number | null;
  lon?: number | null;
}
export interface SgSite {
  slug: string;
  name: string;
  destination?: string;
  country?: string;
  site_type?: string;
  depth_min_m?: number | null;
  depth_max_m?: number | null;
  difficulty?: string;
  access?: string;
  current?: string | null;
  vis_lo_m?: number | null;
  vis_hi_m?: number | null;
  water_lo_c?: number | null;
  water_hi_c?: number | null;
  best_months?: number[] | null;
  lat?: number | null;
  lon?: number | null;
  confidence?: string;
}
export interface SgSpecies {
  slug: string;
  common_name?: string;
  sci_name: string;
  grp?: string;
  iucn_status?: string | null;
  size_typical_m?: number | null;
  depth_lo_m?: number | null;
  depth_hi_m?: number | null;
  danger?: string;
  confidence?: string;
}
export interface SgOperator {
  slug: string;
  name: string;
  kind?: string;
  destination?: string;
  region?: string;
  destinations?: string[];
  operator?: string;
  website?: string | null;
  agencies?: string | null;
  trip_length?: string;
  price_band?: string;
  season_note?: string;
  confidence?: string;
}

/** scuba.guide writes types with hyphens ('artificial-reef'); we compare with spaces. */
export function mapSiteType(raw: string | undefined): string {
  const v = (raw ?? '').toLowerCase().replace(/-/g, ' ').trim();
  if (v === 'cenote' || v === 'freshwater cenote') return 'cave';
  return normalizeSiteType(v);
}

/** A stated max depth is kept and marked sourced; else the 30 m fallback. */
export function mapDepths(
  min: number | null | undefined,
  max: number | null | undefined,
): { depth_min: number; depth_max: number; depth_estimated: boolean } {
  const stated = typeof max === 'number' && Number.isFinite(max) && max > 0 && max <= 300;
  const depth_max = stated ? Math.round(max as number) : FALLBACK_DEPTH;
  let depth_min = typeof min === 'number' && Number.isFinite(min) && min >= 0 ? Math.round(min) : 0;
  if (depth_min > depth_max) depth_min = 0;
  return { depth_min, depth_max, depth_estimated: !stated };
}

/** IUCN code as our enum, or null when the source left it out / we don't know it. */
export function mapConservation(status: string | null | undefined): string | null {
  const v = (status ?? '').toUpperCase();
  return ['LC', 'NT', 'VU', 'EN', 'CR', 'DD', 'NE'].includes(v) ? v : null;
}

export function operatorTypeFromKind(kind: string | undefined): 'dive_center' | 'liveaboard' | 'resort' {
  const v = (kind ?? '').toLowerCase();
  if (v.includes('liveaboard')) return 'liveaboard';
  if (v.includes('resort') || v.includes('hotel')) return 'resort';
  return 'dive_center';
}

async function fetchCollection<T>(name: string, query = ''): Promise<T[]> {
  if (DATA_DIR) {
    const file = path.join(DATA_DIR, `${name}.json`);
    return JSON.parse(fs.readFileSync(file, 'utf8')) as T[];
  }
  const res = await fetch(`${BASE}/${name}${query}`, { headers: { accept: 'application/json' } });
  if (!res.ok) throw new Error(`scuba.guide ${name}: HTTP ${res.status}`);
  const body = (await res.json()) as { data?: T[] } | T[];
  return Array.isArray(body) ? body : (body.data ?? []);
}

function wanted(entity: string): boolean {
  return !ONLY || ONLY.includes(entity);
}

/** Country slug -> ISO 3166-1 alpha-2, from scuba.guide's own country list. */
function iso2Map(countries: SgCountry[]): Map<string, string> {
  const m = new Map<string, string>();
  for (const c of countries) if (c.iso2) m.set(c.slug, c.iso2.toUpperCase());
  return m;
}

export interface SgResearchedCoord {
  slug: string;
  lat: number | null;
  lng: number | null;
  source_url?: string | null;
}

/** Researched coordinates by site slug; entries without a real coordinate are ignored. */
export function loadResearchedCoords(file: string | undefined): Map<string, { lat: number; lng: number; source_url: string | null }> {
  const m = new Map<string, { lat: number; lng: number; source_url: string | null }>();
  if (!file) return m;
  const raw = JSON.parse(fs.readFileSync(file, 'utf8')) as SgResearchedCoord[];
  for (const c of raw) {
    const { lat, lng } = c;
    if (typeof lat !== 'number' || typeof lng !== 'number' || Math.abs(lat) > 90 || Math.abs(lng) > 180) continue;
    m.set(c.slug, { lat, lng, source_url: c.source_url ?? null });
  }
  return m;
}

async function importSites(countries: SgCountry[]): Promise<void> {
  const sites = await fetchCollection<SgSite>('sites', `?limit=${SITES_LIMIT}`);
  logger.info(`scuba.guide sites: ${sites.length}`);

  const iso = iso2Map(countries);
  const dests = new Map((await fetchCollection<SgDestination>('destinations')).map((d) => [d.slug, d]));
  const researched = loadResearchedCoords(COORDS_FILE);
  const { index, slugs } = await loadExistingSiteIndex();
  const place = await loadPlaceLookup();
  const seen = new Set(slugs);
  const rows: DiveSiteRow[] = [];
  let skippedExisting = 0;
  let skippedJunk = 0;
  let skippedNoCoords = 0;
  let sourcedDepth = 0;
  let researchedUsed = 0;

  for (const s of sites) {
    const name = (s.name ?? '').trim();
    if (!name || isJunkName(name)) { skippedJunk++; continue; }
    let lat = s.lat;
    let lng = s.lon;
    let coordsSource: string | null = null;
    if (typeof lat !== 'number' || typeof lng !== 'number' || Math.abs(lat) > 90 || Math.abs(lng) > 180) {
      const found = researched.get(s.slug);
      if (!found) { skippedNoCoords++; continue; }
      lat = found.lat;
      lng = found.lng;
      coordsSource = found.source_url;
      researchedUsed++;
    }
    if (index.has(name, lat, lng)) { skippedExisting++; continue; }
    index.add(name, lat, lng);

    const admin = place(lat, lng);
    const countryCode = iso.get(s.country ?? '') ?? admin.countryCode;
    const depth = mapDepths(s.depth_min_m, s.depth_max_m);
    if (!depth.depth_estimated) sourcedDepth++;

    rows.push({
      name,
      slug: uniqueSlug(slugify(name), 'sg', seen),
      description: null,
      location: geographyPoint(lng, lat),
      country_code: countryCode,
      region: admin.admin1,
      depth_min: depth.depth_min,
      depth_max: depth.depth_max,
      difficulty: normalizeDifficulty(s.difficulty, name),
      site_type: mapSiteType(s.site_type),
      access_type: normalizeAccessType(s.access, name),
      verified: false,
      metadata: {
        source: 'scuba_guide',
        scuba_guide_slug: s.slug,
        scuba_guide_url: `${SOURCE_URL}/sites/${s.slug}`,
        attribution: 'Data: Scuba Guide',
        destination: s.destination ?? null,
        source_country: s.country ?? null,
        source_region: dests.get(s.destination ?? '')?.region ?? null,
        source_site_type: s.site_type ?? null,
        current: s.current ?? null,
        vis_lo_m: s.vis_lo_m ?? null,
        vis_hi_m: s.vis_hi_m ?? null,
        water_lo_c: s.water_lo_c ?? null,
        water_hi_c: s.water_hi_c ?? null,
        best_months: s.best_months ?? null,
        confidence: s.confidence ?? null,
        depth_estimated: depth.depth_estimated,
        coords_precision: coordsSource ? 'researched' : 'catalog',
        coords_source: coordsSource,
        catalog_stub: true,
      },
    });
  }

  logger.info(
    `scuba.guide sites new: ${rows.length} (existing ${skippedExisting}, junk ${skippedJunk}, ` +
      `no coords ${skippedNoCoords}, researched ${researchedUsed}, sourced depth ${sourcedDepth})`,
  );
  if (DRY_RUN || rows.length === 0) return;
  const result = await upsertBatch('dive_sites', rows as unknown as Record<string, unknown>[], 'slug');
  logJobSummary('scuba-guide sites', {
    processed: sites.length,
    upserted: result.upserted,
    skipped: skippedExisting + skippedJunk + skippedNoCoords + result.skipped,
    errors: result.errors,
  });
}

/** Every scientific name we already hold (deleted rows keep the unique key too). */
async function loadExistingSpeciesNames(): Promise<Set<string>> {
  const supabase = getSupabase();
  const names = new Set<string>();
  const PAGE = 1000;
  for (let from = 0; ; from += PAGE) {
    const { data, error } = await supabase
      .from('species')
      .select('scientific_name')
      .range(from, from + PAGE - 1);
    if (error) throw error;
    if (!data?.length) break;
    for (const row of data as Array<{ scientific_name: string }>) {
      names.add(row.scientific_name.trim().toLowerCase());
    }
    if (data.length < PAGE) break;
  }
  return names;
}

async function importSpecies(): Promise<void> {
  const species = await fetchCollection<SgSpecies>('species');
  const existing = await loadExistingSpeciesNames();
  logger.info(`scuba.guide species: ${species.length} (we hold ${existing.size} names)`);

  const rows: Record<string, unknown>[] = [];
  for (const s of species) {
    const sci = (s.sci_name ?? '').trim();
    if (!sci || existing.has(sci.toLowerCase())) continue;
    existing.add(sci.toLowerCase());
    rows.push({
      scientific_name: sci,
      common_name: s.common_name ?? null,
      genus: sci.split(/\s+/)[0] ?? null,
      conservation_status: mapConservation(s.iucn_status),
      min_depth_m: typeof s.depth_lo_m === 'number' ? s.depth_lo_m : null,
      max_depth_m: typeof s.depth_hi_m === 'number' ? s.depth_hi_m : null,
      typical_length_cm: typeof s.size_typical_m === 'number' ? Math.round(s.size_typical_m * 100) : null,
      metadata: {
        source: 'scuba_guide',
        scuba_guide_slug: s.slug,
        scuba_guide_url: `${SOURCE_URL}/species/${s.slug}`,
        attribution: 'Data: Scuba Guide',
        group: s.grp ?? null,
        danger: s.danger ?? null,
        confidence: s.confidence ?? null,
      },
    });
  }
  logger.info(`scuba.guide species new: ${rows.length}`);
  if (DRY_RUN || rows.length === 0) return;
  const result = await upsertBatch('species', rows, 'scientific_name');
  logJobSummary('scuba-guide species', {
    processed: species.length,
    upserted: result.upserted,
    skipped: species.length - rows.length + result.skipped,
    errors: result.errors,
  });
}

async function loadExistingOperators(): Promise<{ slugs: Set<string>; names: Set<string> }> {
  const supabase = getSupabase();
  const slugs = new Set<string>();
  const names = new Set<string>();
  const PAGE = 1000;
  for (let from = 0; ; from += PAGE) {
    const { data, error } = await supabase.from('operators').select('name,slug').range(from, from + PAGE - 1);
    if (error) throw error;
    if (!data?.length) break;
    for (const row of data as Array<{ name: string; slug: string }>) {
      slugs.add(row.slug);
      names.add(normalizeSiteName(row.name));
    }
    if (data.length < PAGE) break;
  }
  return { slugs, names };
}

async function importOperators(countries: SgCountry[], destinations: SgDestination[]): Promise<void> {
  const iso = iso2Map(countries);
  const dests = new Map(destinations.map((d) => [d.slug, d]));
  const { slugs, names } = await loadExistingOperators();

  const operators = await fetchCollection<SgOperator>('operators');
  const liveaboards = await fetchCollection<SgOperator>('liveaboards');
  logger.info(`scuba.guide operators: ${operators.length}, liveaboards: ${liveaboards.length}`);

  const rows: Record<string, unknown>[] = [];
  let skipped = 0;

  const add = (
    o: SgOperator,
    type: 'dive_center' | 'liveaboard' | 'resort',
    destSlug: string | undefined,
  ) => {
    const name = (o.name ?? '').trim();
    if (!name) { skipped++; return; }
    const norm = normalizeSiteName(name);
    if (names.has(norm)) { skipped++; return; }
    names.add(norm);
    const d = destSlug ? dests.get(destSlug) : undefined;
    rows.push({
      name,
      slug: uniqueSlug(slugify(name), 'sg', slugs),
      website: o.website ?? null,
      location: typeof d?.lat === 'number' && typeof d?.lon === 'number' ? geographyPoint(d.lon, d.lat) : null,
      country_code: d ? iso.get(d.country ?? '') ?? null : null,
      operator_type: type,
      metadata: {
        source: 'scuba_guide',
        unclaimed: true,
        scuba_guide_slug: o.slug,
        scuba_guide_url: `${SOURCE_URL}/operators/${o.slug}`,
        attribution: 'Data: Scuba Guide',
        kind: o.kind ?? null,
        destination: destSlug ?? null,
        region: o.region ?? null,
        agencies: o.agencies ?? null,
        trip_length: o.trip_length ?? null,
        price_band: o.price_band ?? null,
        confidence: o.confidence ?? null,
      },
    });
  };

  for (const o of operators) add(o, operatorTypeFromKind(o.kind), o.destination);
  // A liveaboard is a business too; its first destination places it on the map.
  for (const l of liveaboards) add(l, 'liveaboard', l.destinations?.[0]);

  logger.info(`scuba.guide operators new: ${rows.length} (skipped ${skipped})`);
  if (DRY_RUN || rows.length === 0) return;
  const result = await upsertBatch('operators', rows, 'slug');
  logJobSummary('scuba-guide operators', {
    processed: operators.length + liveaboards.length,
    upserted: result.upserted,
    skipped: skipped + result.skipped,
    errors: result.errors,
  });
}

export async function runScubaGuideEtl(): Promise<void> {
  const startedAt = Date.now();
  const countries = await fetchCollection<SgCountry>('countries');
  const destinations = await fetchCollection<SgDestination>('destinations');
  logger.info(`scuba.guide countries: ${countries.length}, destinations: ${destinations.length}`);

  if (wanted('sites')) await importSites(countries);
  if (wanted('species')) await importSpecies();
  if (wanted('operators')) await importOperators(countries, destinations);

  if (DRY_RUN) logger.info('Dry run: no rows written');
  logger.info(`scuba.guide ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runScubaGuideEtl().catch((err) => {
    logger.error('scuba.guide ETL failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}
