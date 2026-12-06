/**
 * iNaturalist Research-Grade Observations ETL — v2 (global scope).
 *
 * v2 changes:
 *  - Replaced Mediterranean-only bbox with 11 global marine regions.
 *  - Fixed Echinodermata taxon ID (was incorrectly sharing Mollusca's 47549).
 *  - Added iNat taxon IDs for marine gastropods (Nudibranchia, etc.) to
 *    recover mollusk groups dropped by the Cephalopoda/Bivalvia-only GBIF fix.
 *  - Controlled by INAT_OBS_REGIONS env var.
 */

import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { paginate, RateLimiter } from '../shared/rate-limiter';
import { getSupabase, upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import {
  assertSystemUserExists,
  filterNewSightings,
  matchSightingsToSites,
  normalizeCount,
  normalizeDepth,
  normalizeObservedAt,
  refreshSiteSpeciesStats,
} from '../shared/occurrence';
import { resolveRegions } from '../shared/marine-regions';
import { resolveInatTaxa } from '../shared/marine-taxa';

const INAT_API = process.env.INAT_API_BASE ?? 'https://api.inaturalist.org/v1';

/**
 * Which taxa are imported, and why the ids are resolved by name at run time,
 * live in shared/marine-taxa.ts. The ids that used to be hardcoded here were
 * wrong in a way that never raised an error: 47158 "Malacostraca" is Insecta,
 * 47119 "Mammalia" is Arachnida, 505527 "Elasmobranchii" is a single moth, and
 * the "Echinodermata 47549 -> 47548" fix moved it from the phylum to Echinoidea
 * (urchins only).
 */
// Per-taxon observation budget per region; deliberately small because the
// free-tier Disk IO budget is the real ceiling. Override with
// INAT_MAX_RECORDS_PER_TAXON.
const DEFAULT_MAX_RECORDS_PER_TAXON = 150;

const MAX_COORD_ACCURACY_M = 500;

interface InatTaxon {
  id: number;
  name: string;
  rank: string;
  preferred_common_name?: string;
  ancestry?: string;
  iconic_taxon_name?: string;
  wikipedia_url?: string;
}

export interface InatObservation {
  uuid: string;
  id: number;
  quality_grade: string;
  observed_on?: string;
  observed_time_zone?: string;
  /**
   * v1 has no top-level latitude/longitude: coordinates arrive as
   * `geojson.coordinates` ([lon, lat]) and as a "lat,lng" string in
   * `location`. Reading `obs.latitude` silently dropped every observation,
   * which is why this import wrote 0 rows.
   */
  geojson?: { type?: string; coordinates?: [number, number] };
  location?: string;
  positional_accuracy?: number | null;
  depth?: number | null;
  individual_count?: number | null;
  captive?: boolean;
  taxon?: InatTaxon;
  taxon_geoprivacy?: string;
  photos?: Array<{ url?: string }>;
}

/** Coordinates from either representation v1 uses, or null. */
export function inatCoords(
  obs: Pick<InatObservation, 'geojson' | 'location'>,
): { lat: number; lng: number } | null {
  const c = obs.geojson?.coordinates;
  if (c && c.length === 2 && Number.isFinite(c[0]) && Number.isFinite(c[1])) {
    return { lat: c[1], lng: c[0] };
  }
  const parts = (obs.location ?? '').split(',').map((p) => Number(p.trim()));
  if (parts.length === 2 && parts.every((n) => Number.isFinite(n))) {
    return { lat: parts[0], lng: parts[1] };
  }
  return null;
}

interface InatObsResponse {
  total_results: number;
  results: InatObservation[];
}

const limiter = new RateLimiter({ minIntervalMs: 1500, maxRetries: 5 });

async function fetchObsPage(
  taxonId: number,
  bbox: { swlat: number; swlng: number; nelat: number; nelng: number },
  page: number,
  perPage: number,
): Promise<InatObservation[]> {
  const params = new URLSearchParams({
    taxon_id: String(taxonId),
    quality_grade: 'research',
    captive: 'false',
    photos: 'true',
    swlat: String(bbox.swlat),
    swlng: String(bbox.swlng),
    nelat: String(bbox.nelat),
    nelng: String(bbox.nelng),
    per_page: String(perPage),
    page: String(page),
    order: 'desc',
    order_by: 'created_at',
  });

  const url = `${INAT_API}/observations?${params}`;
  const data = await limiter.fetchJson<InatObsResponse>(url);
  return data.results ?? [];
}

export async function runInatObservationsEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting iNaturalist research-grade observations ETL (v2 — global)');

  const supabase = getSupabase();
  const systemUserId = process.env.ETL_SYSTEM_USER_ID;
  if (!systemUserId) throw new Error('ETL_SYSTEM_USER_ID is required');
  await assertSystemUserExists(supabase, systemUserId);

  const regions = resolveRegions('INAT_OBS_REGIONS');
  logger.info(`iNat regions: ${regions.map((r) => r.name).join(', ')}`);

  const globalMaxOverride = process.env.INAT_OBS_MAX_RECORDS
    ? Number(process.env.INAT_OBS_MAX_RECORDS)
    : null;
  const maxRecordsPerTaxon = Number(
    process.env.INAT_MAX_RECORDS_PER_TAXON ?? DEFAULT_MAX_RECORDS_PER_TAXON,
  );

  // Resolve names -> verified iNaturalist ids once; a group that no longer
  // exists or has no observations is dropped instead of importing the wrong life.
  const taxa = await resolveInatTaxa();

  const PER_PAGE = 200;
  const byUuid = new Map<string, InatObservation>();
  let totalFetched = 0;

  // Phase 1: collect all observations across regions × taxon groups
  //
  // INAT_OBS_MAX_RECORDS is a budget for the whole run, not per taxon: read as
  // a per-taxon cap it meant 1200 × 26 taxa × 15 regions and the process died
  // with a 6 GB heap. Everything is still held in memory until Phase 2, so the
  // global budget is what keeps this bounded.
  let exhausted = false;
  for (const region of regions) {
    if (exhausted) break;
    for (const group of taxa) {
      const remaining =
        globalMaxOverride == null
          ? Number.POSITIVE_INFINITY
          : Math.max(0, globalMaxOverride - totalFetched);
      if (remaining === 0) {
        exhausted = true;
        break;
      }
      const maxRecords = Math.min(maxRecordsPerTaxon, remaining);
      const maxPages = Math.ceil(maxRecords / PER_PAGE);

      let pageNum = 1;
      const groupObs = await paginate(
        async (offset) => {
          const page = await fetchObsPage(group.id, region.bbox, pageNum, PER_PAGE);
          pageNum += 1;
          if (offset + page.length >= maxRecords) {
            return page.slice(0, Math.max(0, maxRecords - offset));
          }
          return page;
        },
        PER_PAGE,
        maxPages,
      );

      let skippedAccuracy = 0;
      for (const obs of groupObs) {
        if (!inatCoords(obs) || !obs.taxon) continue;
        if (obs.positional_accuracy != null && obs.positional_accuracy > MAX_COORD_ACCURACY_M) {
          skippedAccuracy++;
          continue;
        }
        if (!obs.uuid) continue;
        byUuid.set(obs.uuid, obs);
      }
      totalFetched += groupObs.length;
    }
  }

  const observations = [...byUuid.values()];
  logger.info(`iNat: ${observations.length} unique research-grade observations across ${regions.length} regions`);

  // Phase 2: build species rows
  const speciesRows: Record<string, unknown>[] = [];
  const obsById = new Map<string, InatObservation>();

  for (const obs of observations) {
    const taxon = obs.taxon!;
    obsById.set(obs.uuid, obs);

    speciesRows.push({
      scientific_name: taxon.name,
      inat_taxon_id: taxon.id,
      common_name: taxon.preferred_common_name ?? null,
      kingdom: 'Animalia',
      metadata: {
        source: 'inat',
        inat_taxon_id: taxon.id,
        iconic_taxon: taxon.iconic_taxon_name,
        wikipedia_url: taxon.wikipedia_url ?? null,
      },
    });
  }

  const speciesResult = await upsertBatch('species', speciesRows, 'scientific_name');

  // Build inat_taxon_id → DB species.id lookup
  const inatIds = [...new Set(speciesRows.map((r) => r.inat_taxon_id as number))];
  const { data: speciesLookup } = await supabase
    .from('species')
    .select('id, inat_taxon_id')
    .in('inat_taxon_id', inatIds);

  const idByInatId = new Map<number, string>(
    (speciesLookup ?? []).map((s) => [s.inat_taxon_id as number, s.id as string]),
  );

  // Phase 3: build sighting rows. Site linking is deferred to a single
  // set-based query (matchSightingsToSites) instead of one nearby_dive_sites
  // RPC per observation. Crucially, observations WITHOUT a nearby dive site
  // are no longer discarded — they keep their GPS-accurate location and are
  // linked in bulk (or clustered into open-water sites by reconciliation).
  const sightingRows: Record<string, unknown>[] = [];

  for (const obs of observations) {
    const speciesId = idByInatId.get(obs.taxon!.id);
    if (!speciesId) continue;

    const coords = inatCoords(obs);
    if (!coords) continue;

    const observedAt = normalizeObservedAt(obs.observed_on);
    if (!observedAt) continue;

    const photoUrl = obs.photos?.[0]?.url?.replace(/square\./, 'medium.') ?? null;

    sightingRows.push({
      user_id: systemUserId,
      dive_site_id: null,
      species_id: speciesId,
      observed_at: observedAt,
      depth_m: normalizeDepth(obs.depth),
      count: normalizeCount(obs.individual_count),
      confidence_level: 'likely',
      source: 'inat',
      external_id: obs.uuid,
      location: `SRID=4326;POINT(${coords.lng} ${coords.lat})`,
      notes: `Imported from iNaturalist observation ${obs.id}`,
      ...(photoUrl ? { photo_urls: [photoUrl] } : {}),
    });
  }

  // Only write what is new. Re-importing unchanged rows is what exhausted the
  // free-tier Disk IO budget.
  const freshSightings = await filterNewSightings(sightingRows);
  if (freshSightings.length < sightingRows.length) {
    logger.info(`iNat: ${sightingRows.length - freshSightings.length} sightings already imported — skipping their writes`);
  }

  const sightingResult = await upsertBatch('sightings', freshSightings, 'source,external_id');

  // Link all freshly-imported iNaturalist sightings to nearby dive sites.
  await matchSightingsToSites('inat', 15);
  // The per-row trigger skips ETL rows, so site species stats are rebuilt here.
  await refreshSiteSpeciesStats(supabase);

  logJobSummary('inat-observations', {
    processed: totalFetched,
    upserted: speciesResult.upserted + sightingResult.upserted,
    skipped: speciesResult.skipped + sightingResult.skipped,
    errors: [...speciesResult.errors, ...sightingResult.errors],
  });

  logger.info(`iNat observations ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runInatObservationsEtl().catch((err) => {
    logger.error('iNat observations ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
