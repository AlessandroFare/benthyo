import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { RateLimiter } from '../shared/rate-limiter';
import { getSupabase, upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

const WORMS_API = 'https://www.marinespecies.org/rest';

interface WormsAphiaRecord {
  AphiaID: number;
  scientificname: string;
  valid_AphiaID?: number;
  valid_name?: string;
  kingdom?: string;
  phylum?: string;
  class?: string;
  order?: string;
  family?: string;
  genus?: string;
  status?: string;
}

interface WormsVernacular {
  vernacular: string;
  language_code?: string;
}

const limiter = new RateLimiter({ minIntervalMs: 150 });

async function searchByScientificName(name: string): Promise<WormsAphiaRecord | null> {
  const params = new URLSearchParams({ scientificname: name });
  const url = `${WORMS_API}/AphiaRecordsByName/${encodeURIComponent(name)}?${params}`;
  try {
    const results = await limiter.fetchJson<WormsAphiaRecord[]>(url);
    if (results.length === 0) return null;
    const accepted = results.find((r) => r.status === 'accepted');
    return accepted ?? results[0];
  } catch {
    return null;
  }
}

async function fetchVernaculars(aphiaId: number): Promise<WormsVernacular[]> {
  const url = `${WORMS_API}/AphiaRecordByAphiaID/${aphiaId}/vernaculars`;
  try {
    return await limiter.fetchJson<WormsVernacular[]>(url);
  } catch {
    return [];
  }
}

function pickVernacular(vernaculars: WormsVernacular[], lang: string): string | undefined {
  return vernaculars.find((v) => v.language_code?.toLowerCase() === lang)?.vernacular;
}

export interface WormsCurrent {
  scientific_name: string;
  kingdom: string | null;
  phylum: string | null;
  class_name: string | null;
  order_name: string | null;
  family: string | null;
  genus: string | null;
  common_name: string | null;
  common_name_it: string | null;
  common_name_es: string | null;
  metadata: Record<string, unknown> | null;
}

/**
 * One WoRMS update. The taxonomy is canonical (WoRMS wins where it has a
 * value) but an empty WoRMS field never blanks what we already have. Common
 * names are fill-when-empty: WoRMS has no English vernacular for most
 * invertebrates and the old unconditional write erased names that FishBase or
 * Wikipedia had already filled. Metadata is merged, not replaced, so every
 * other source's provenance survives.
 */
export function buildWormsRow(
  sp: WormsCurrent,
  record: WormsAphiaRecord,
  vernaculars: WormsVernacular[],
): Record<string, unknown> {
  const name = (langs: string[]) =>
    langs.map((l) => pickVernacular(vernaculars, l)).find(Boolean) ?? null;
  return {
    scientific_name: sp.scientific_name,
    worms_id: record.AphiaID,
    kingdom: record.kingdom || sp.kingdom || null,
    phylum: record.phylum || sp.phylum || null,
    class_name: record.class || sp.class_name || null,
    order_name: record.order || sp.order_name || null,
    family: record.family || sp.family || null,
    genus: record.genus || sp.genus || null,
    common_name: sp.common_name || name(['eng', 'en']),
    common_name_it: sp.common_name_it || name(['ita', 'it']),
    common_name_es: sp.common_name_es || name(['spa', 'es']),
    metadata: {
      ...(sp.metadata ?? {}),
      worms: {
        aphia_id: record.AphiaID,
        valid_aphia_id: record.valid_AphiaID ?? null,
        valid_name: record.valid_name ?? null,
      },
    },
  };
}

export async function runWormsEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting WoRMS species taxonomy ETL');

  const supabase = getSupabase();

  // Cap and batch size are configurable. WoRMS is polite-rate-limited, so the
  // default cap keeps a single nightly run bounded while still covering the
  // whole freshly-imported catalog over a couple of runs.
  const maxSpecies = Number(process.env.WORMS_MAX ?? 4000);
  const batchSize = Number(process.env.WORMS_BATCH_SIZE ?? 500);

  const errors: string[] = [];
  let processed = 0;
  let upserted = 0;
  let notFound = 0;

  // Cursor pagination by id. We advance past every row we look at (found or
  // not) so "not found on WoRMS" rows — which keep worms_id NULL — never cause
  // an infinite loop, unlike a fixed `.limit()` that would re-select them.
  let cursor = '00000000-0000-0000-0000-000000000000';

  while (processed < maxSpecies) {
    const remaining = Math.min(batchSize, maxSpecies - processed);
    const { data: species, error } = await supabase
      .from('species')
      .select(
        'id, scientific_name, worms_id, kingdom, phylum, class_name, order_name, family, genus, common_name, common_name_it, common_name_es, metadata',
      )
      .is('worms_id', null)
      .gt('id', cursor)
      .order('id', { ascending: true })
      .limit(remaining);

    if (error) throw new Error(`Failed to load species: ${error.message}`);
    if (!species || species.length === 0) break;

    const speciesRows: Record<string, unknown>[] = [];

    for (const sp of species) {
      cursor = sp.id as string;
      processed += 1;

      const record = await searchByScientificName(sp.scientific_name);
      if (!record) {
        notFound += 1;
        errors.push(`${sp.scientific_name}: not found on WoRMS`);
        continue;
      }

      let vernaculars: WormsVernacular[] = [];
      try {
        vernaculars = await fetchVernaculars(record.AphiaID);
      } catch {
        // non-fatal
      }

      speciesRows.push(buildWormsRow(sp as unknown as WormsCurrent, record, vernaculars));
    }

    if (speciesRows.length > 0) {
      const result = await upsertBatch('species', speciesRows, 'scientific_name');
      upserted += result.upserted;
      errors.push(...result.errors);
    }

    logger.info(`WoRMS progress: ${processed} processed, ${upserted} enriched, ${notFound} not-found`);

    if (species.length < remaining) break; // reached the end of the null set
  }

  if (processed === 0) {
    logger.info('No species missing worms_id — nothing to do');
  }

  logJobSummary('worms', {
    processed,
    upserted,
    skipped: notFound,
    errors,
  });

  logger.info(`WoRMS ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runWormsEtl().catch((err) => {
    logger.error('WoRMS ETL failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}
