/**
 * GBIF Occurrence ETL — v3 (global scope + marine-only taxa).
 *
 * v3 changes:
 *  - Replaced Mediterranean-only polygon with 11 global marine regions
 *    (Caribbean, Red Sea, Indian Ocean, Southeast Asia, Pacific, etc.)
 *    controlled by GBIF_REGIONS env var (default: all regions).
 *  - Replaced Reptilia (225) → Testudines (793) to exclude lizards/snakes.
 *  - Split Mollusca (212) → Cephalopoda (760) + Bivalvia (137) to exclude
 *    terrestrial snails/gastropods that contaminated v2.
 *  - Added depth filter per region (max depth = region-specific).
 *  - Added GBIF_MAX_RECORDS_PER_REGION env var for per-region budgets.
 *  - Post-import: attempts iNaturalist taxon lookup to populate common_name
 *    for species that came from GBIF without a common name.
 */

import '../shared/env';
import type { ConservationStatus } from '@benthyo/types';
import { logger, logJobSummary } from '../shared/logger';
import { paginate, RateLimiter } from '../shared/rate-limiter';
import { getSupabase, selectInChunks, upsertBatch } from '../shared/supabase';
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
import { resolveRegions, type MarineRegion } from '../shared/marine-regions';
import { resolveGbifTaxa } from '../shared/marine-taxa';

const GBIF_API = 'https://api.gbif.org/v1';

/**
 * Which taxa are imported, and why the ids are resolved by name at run time,
 * live in shared/marine-taxa.ts. That file exists because this one used to
 * carry hardcoded GBIF keys that pointed at other clades entirely — Squamata,
 * Arcellinida, Gloeophyllales and Solifugae — and imported lizards, amoebae,
 * bracket fungi and camel spiders into the marine catalog.
 */
// Per-taxon record budget per region. Kept small on purpose: a full 11-region
// sweep is 27 taxa x 11 x this, and the free-tier Disk IO budget dies long
// before a bigger number pays for itself. Override with
// GBIF_MAX_RECORDS_PER_TAXON.
const DEFAULT_MAX_RECORDS_PER_TAXON = 200;

const MAX_COORD_UNCERTAINTY_M = 1000;
const MAX_DEPTH_M = 300;

/**
 * Occurrence records a taxon may fetch, given what the region has already
 * spent. A per-taxon cap alone is not enough when a per-region budget exists:
 * without this, one region with 26 taxa and a 5,000 budget fetched 130k rows.
 * Exported for the unit test.
 */
export function taxonRecordBudget(
  perRegionBudget: number | null,
  regionFetched: number,
  maxRecordsPerTaxon: number,
): number {
  const remaining =
    perRegionBudget == null ? maxRecordsPerTaxon : perRegionBudget - regionFetched;
  return Math.max(0, Math.min(maxRecordsPerTaxon, remaining));
}

interface GbifOccurrence {
  key: number;
  scientificName?: string;
  speciesKey?: number;
  decimalLatitude?: number;
  decimalLongitude?: number;
  eventDate?: string;
  individualCount?: number;
  depth?: number;
  coordinateUncertaintyInMeters?: number;
  basisOfRecord?: string;
  iucnRedListCategory?: string;
}

interface GbifSearchResponse {
  results: GbifOccurrence[];
  count: number;
  endOfRecords: boolean;
}

interface GbifSpeciesInfo {
  usageKey?: number;
  scientificName?: string;
  canonicalName?: string;
  kingdom?: string;
  phylum?: string;
  class?: string;
  order?: string;
  family?: string;
  genus?: string;
  iucnRedListCategory?: string;
}

function mapConservationStatus(iucn?: string): ConservationStatus | null {
  if (!iucn) return null;
  const map: Record<string, ConservationStatus> = {
    LC: 'LC', NT: 'NT', VU: 'VU', EN: 'EN', CR: 'CR', DD: 'DD', NE: 'NE',
  };
  return map[iucn.toUpperCase()] ?? null;
}

const limiter = new RateLimiter({ minIntervalMs: 200, maxRetries: 5, timeoutMs: 120_000 });

async function fetchOccurrencePage(
  region: MarineRegion,
  taxonKey: number,
  offset: number,
  limit: number,
): Promise<GbifOccurrence[]> {
  const params = new URLSearchParams();
  params.append('geometry', region.wkt);
  params.append('taxonKey', String(taxonKey));
  params.append('hasCoordinate', 'true');
  params.append('hasGeospatialIssue', 'false');
  params.append('coordinateUncertaintyInMeters', `0,${MAX_COORD_UNCERTAINTY_M}`);
  params.append('basisOfRecord', 'HUMAN_OBSERVATION');
  params.append('basisOfRecord', 'MACHINE_OBSERVATION');
  params.append('occurrenceStatus', 'PRESENT');
  params.append('limit', String(limit));
  params.append('offset', String(offset));

  const url = `${GBIF_API}/occurrence/search?${params}`;
  const data = await limiter.fetchJson<GbifSearchResponse>(url);
  return data.results ?? [];
}

async function fetchSpeciesInfo(speciesKey: number): Promise<GbifSpeciesInfo | null> {
  try {
    return await limiter.fetchJson<GbifSpeciesInfo>(`${GBIF_API}/species/${speciesKey}`);
  } catch {
    return null;
  }
}

// ── iNaturalist common-name lookup (post-import enrichment) ──

const INAT_API = process.env.INAT_API_BASE ?? 'https://api.inaturalist.org/v1';
const inatLimiter = new RateLimiter({ minIntervalMs: 800, maxRetries: 3, timeoutMs: 120_000 });

interface InatTaxonResult {
  id: number;
  name: string;
  preferred_common_name?: string;
}

async function lookupInatCommonName(
  scientificName: string,
): Promise<{ inat_taxon_id: number; common_name: string | null } | null> {
  const url = `${INAT_API}/taxa?q=${encodeURIComponent(scientificName)}&rank=species&is_active=true&per_page=3`;
  try {
    const data = await inatLimiter.fetchJson<{ results: InatTaxonResult[] }>(url);
    if (!data.results?.length) return null;
    // Exact name match (case-insensitive)
    const want = scientificName.toLowerCase().trim();
    const match = data.results.find((r) => r.name.toLowerCase().trim() === want);
    if (!match) return null;
    return {
      inat_taxon_id: match.id,
      common_name: match.preferred_common_name ?? null,
    };
  } catch {
    return null;
  }
}

// ── Main run ──

export async function runGbifEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting GBIF global occurrence ETL (v3 — global + marine-only taxa)');

  const supabase = getSupabase();
  const systemUserId = process.env.ETL_SYSTEM_USER_ID;
  if (!systemUserId) throw new Error('ETL_SYSTEM_USER_ID is required');
  await assertSystemUserExists(supabase, systemUserId);

  const regions = resolveRegions('GBIF_REGIONS');
  logger.info(`GBIF regions: ${regions.map((r) => r.name).join(', ')}`);

  // A cap on the whole region, shared across taxa. It used to be read as a
  // per-taxon cap (`perRegionOverride ?? maxRecordsPerTaxon`), so
  // GBIF_MAX_RECORDS_PER_REGION=5000 meant 26 x 5000 = 130k rows for one
  // region instead of 5,000 — the Mediterranean run imported 73k rows and
  // 110 MB, a fifth of the free tier, in one go.
  const perRegionBudget = process.env.GBIF_MAX_RECORDS_PER_REGION
    ? Number(process.env.GBIF_MAX_RECORDS_PER_REGION)
    : null;
  const maxRecordsPerTaxon = Number(
    process.env.GBIF_MAX_RECORDS_PER_TAXON ?? DEFAULT_MAX_RECORDS_PER_TAXON,
  );

  // Resolve names -> verified GBIF keys once; a group that no longer exists or
  // has no occurrences is dropped instead of silently importing the wrong life.
  const taxa = await resolveGbifTaxa();

  const speciesCache = new Map<number, GbifSpeciesInfo>();
  const speciesRows: Record<string, unknown>[] = [];
  const pendingSightings: Array<{ occ: GbifOccurrence; speciesKey: number; region: MarineRegion }> = [];
  const errors: string[] = [];

  let totalFetched = 0;

  for (const region of regions) {
    logger.info(`GBIF: region ${region.name}`);
    // Records already fetched for this region; the region budget is shared,
    // taxa are visited in order until it runs out.
    let regionFetched = 0;
    for (const taxonGroup of taxa) {
      const maxRecords = taxonRecordBudget(perRegionBudget, regionFetched, maxRecordsPerTaxon);
      if (maxRecords <= 0) break;
      const pageSize = 300;

      const occurrences = await paginate(
        async (offset, limit) => {
          const page = await fetchOccurrencePage(
            region,
            taxonGroup.id,
            offset,
            Math.min(limit, pageSize),
          );
          if (offset + page.length >= maxRecords) {
            return page.slice(0, Math.max(0, maxRecords - offset));
          }
          return page;
        },
        pageSize,
        Math.ceil(maxRecords / pageSize),
      );

      totalFetched += occurrences.length;
      regionFetched += occurrences.length;

      for (const occ of occurrences) {
        if (!occ.scientificName || occ.decimalLatitude == null || occ.decimalLongitude == null) {
          continue;
        }
        if (occ.depth != null && occ.depth > MAX_DEPTH_M) continue;

        const key = occ.speciesKey;
        if (!key) continue;

        if (!speciesCache.has(key)) {
          const info = await fetchSpeciesInfo(key);
          if (info) speciesCache.set(key, info);
        }

        const info = speciesCache.get(key);
        if (!info) continue;

        speciesRows.push({
          scientific_name: info.canonicalName ?? info.scientificName ?? occ.scientificName,
          gbif_taxon_key: key,
          kingdom: info.kingdom ?? 'Animalia',
          phylum: info.phylum,
          class_name: info.class,
          order_name: info.order,
          family: info.family,
          genus: info.genus,
          conservation_status: mapConservationStatus(info.iucnRedListCategory ?? occ.iucnRedListCategory),
          metadata: {
            source: 'gbif',
            gbif_occurrence_key: occ.key,
            taxon_group: taxonGroup.name,
            region: region.name,
          },
        });

        pendingSightings.push({ occ, speciesKey: key, region });
      }
    }
    logger.info(`GBIF: region ${region.name} — ${regionFetched} occurrences fetched`);
  }

  // One species row per occurrence means the same scientific_name repeats
  // hundreds of times; ON CONFLICT DO UPDATE cannot touch a row twice in one
  // statement, and 188k rows cost hours of requests for ~3k species.
  const uniqueSpecies = [...new Map(speciesRows.map((r) => [r.scientific_name, r])).values()];

  logger.info(
    `GBIF: ${totalFetched} total occurrences, ${uniqueSpecies.length} species candidates`,
  );

  // Upsert species
  const speciesResult = await upsertBatch('species', uniqueSpecies, 'scientific_name');

  // Build scientific_name → DB id map
  const scientificNames = [...new Set(speciesRows.map((r) => r.scientific_name as string))];
  const speciesLookup = await selectInChunks<{
    id: string;
    scientific_name: string;
    gbif_taxon_key: number | null;
  }>('species', 'id, scientific_name, gbif_taxon_key', 'scientific_name', scientificNames);

  const idByGbifKey = new Map<number, string>();
  const idByName = new Map<string, string>();
  for (const sp of speciesLookup) {
    idByName.set(sp.scientific_name, sp.id);
    if (sp.gbif_taxon_key) idByGbifKey.set(sp.gbif_taxon_key, sp.id);
  }

  // ── Sightings ──
  const sightingRows: Record<string, unknown>[] = [];

  for (const { occ, speciesKey } of pendingSightings) {
    const info = speciesCache.get(speciesKey);
    const name = info?.canonicalName ?? info?.scientificName ?? occ.scientificName ?? '';
    const speciesId = idByGbifKey.get(speciesKey) ?? idByName.get(name);
    if (!speciesId) continue;

    const observedAt = normalizeObservedAt(occ.eventDate);
    if (!observedAt) continue;

    // Site linking is deferred: we always store the raw location and set
    // dive_site_id = null. A single set-based query (matchSightingsToSites)
    // links every row to its nearest dive site after the bulk insert,
    // instead of one nearby_dive_sites RPC per occurrence.
    sightingRows.push({
      user_id: systemUserId,
      dive_site_id: null,
      species_id: speciesId,
      observed_at: observedAt,
      depth_m: normalizeDepth(occ.depth),
      count: normalizeCount(occ.individualCount),
      confidence_level: 'likely',
      source: 'gbif',
      external_id: String(occ.key),
      location: `SRID=4326;POINT(${occ.decimalLongitude!} ${occ.decimalLatitude!})`,
      notes: `Imported from GBIF occurrence ${occ.key}`,
    });
  }

  // Only write what is new. Re-importing unchanged rows is what exhausted the
  // free-tier Disk IO budget.
  const freshSightings = await filterNewSightings(sightingRows);
  if (freshSightings.length < sightingRows.length) {
    logger.info(`GBIF: ${sightingRows.length - freshSightings.length} sightings already imported — skipping their writes`);
  }

  const sightingResult = await upsertBatch('sightings', freshSightings, 'source,external_id');

  // Link all freshly-imported GBIF sightings to nearby dive sites in one
  // indexed query (replaces per-occurrence RPC calls).
  await matchSightingsToSites('gbif', 20);
  // The per-row trigger skips ETL rows, so site species stats are rebuilt here.
  await refreshSiteSpeciesStats(supabase);

  // ── Post-import: iNaturalist common-name enrichment ──
  // Species imported from GBIF have no common_name. We look each one up on
  // iNaturalist (free API, same as inat-taxon-lookup ETL) to get both
  // inat_taxon_id and preferred_common_name.
  const { data: namelessSpecies } = await supabase
    .from('species')
    .select('id, scientific_name')
    .is('common_name', null)
    .not('scientific_name', 'is', null)
    .limit(200);

  let enriched = 0;
  if (namelessSpecies && namelessSpecies.length > 0) {
    logger.info(`GBIF: enriching common names for ${namelessSpecies.length} species via iNaturalist`);
    for (const sp of namelessSpecies) {
      try {
        const match = await lookupInatCommonName(sp.scientific_name as string);
        if (!match) continue;
        const update: Record<string, unknown> = { inat_taxon_id: match.inat_taxon_id };
        if (match.common_name) update.common_name = match.common_name;
        await supabase.from('species').update(update).eq('id', sp.id);
        enriched += 1;
      } catch {
        // non-fatal
      }
    }
    logger.info(`GBIF: enriched ${enriched} species with common names`);
  }

  logJobSummary('gbif', {
    processed: totalFetched,
    upserted: speciesResult.upserted + sightingResult.upserted,
    skipped: speciesResult.skipped + sightingResult.skipped,
    errors: [...speciesResult.errors, ...sightingResult.errors, ...errors],
  });
  logger.info(`GBIF ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runGbifEtl().catch((err) => {
    logger.error('GBIF ETL failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}
