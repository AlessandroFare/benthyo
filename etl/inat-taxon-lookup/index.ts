import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { RateLimiter } from '../shared/rate-limiter';
import { getSupabase, upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

const INAT_API = process.env.INAT_API_BASE ?? 'https://api.inaturalist.org/v1';
const BATCH_SIZE = Number(process.env.INAT_TAXON_BATCH_SIZE ?? 100);
const MAX_SPECIES = Number(process.env.INAT_TAXON_MAX_SPECIES ?? 5000);

const limiter = new RateLimiter({ minIntervalMs: 1500 });

interface InatTaxon {
  id: number;
  name: string;
  rank: string;
  is_active: boolean;
  matched_term: string;
  preferred_common_name?: string;
}

interface InatTaxaResponse {
  total_results?: number;
  results: InatTaxon[];
}

interface Match {
  inat_taxon_id: number;
  scientific_name: string;
  common_name: string | null;
}

/** "Pterois volitans (Linnaeus, 1758)" and "Pterois volitans" are one binomial. */
function binomial(name: string): string {
  return name.toLowerCase().trim().split(/\s+/).slice(0, 2).join(' ');
}

async function lookupTaxa(scientificName: string): Promise<Match | null> {
  // Search the binomial only: iNat indexes no authorship, and a name carrying
  // "(Linnaeus, 1758)" returned nothing at all.
  const url = `${INAT_API}/taxa?q=${encodeURIComponent(binomial(scientificName))}&rank=species&is_active=true&per_page=5`;
  const data = await limiter.fetchJson<InatTaxaResponse>(url);
  if (!data.results?.length) return null;
  // Compare the binomial only: iNat's canonical name carries no authorship,
  // while the catalogue sometimes does, and a strict string match buried
  // thousands of rows as "not found".
  const want = binomial(scientificName);
  const hit = data.results.find((r) => binomial(r.name) === want);
  if (!hit) return null;
  return {
    inat_taxon_id: hit.id,
    scientific_name: hit.name,
    common_name: hit.preferred_common_name ?? null,
  };
}

export async function runInatTaxonLookupEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting iNaturalist taxon lookup (resolve inat_taxon_id)');

  const supabase = getSupabase();
  // Ordered and tombstoned: without either, every run re-read the first 1000
  // untried rows, missed the same species and never advanced.
  const { data: species, error } = await supabase
    .from('species')
    .select('id, scientific_name, common_name, inat_taxon_id, metadata')
    .is('inat_taxon_id', null)
    .not('scientific_name', 'is', null)
    .filter('metadata->inat_taxon_miss', 'is', null)
    .order('id')
    .limit(MAX_SPECIES);

  if (error) throw new Error(`Failed to load species: ${error.message}`);

  let updated = 0;
  let skipped = 0;
  const errors: string[] = [];

  for (const row of species ?? []) {
    const scientificName = row.scientific_name as string;
    try {
      const match = await lookupTaxa(scientificName);
      if (!match) {
        // A completed lookup with no match is a real miss: tombstone it so the
        // next run moves on, without losing the row for a future re-check.
        const metadata = {
          ...((row.metadata as Record<string, unknown> | null) ?? {}),
          inat_taxon_miss: { at: new Date().toISOString() },
        };
        const { error: missError } = await supabase
          .from('species')
          .update({ metadata })
          .eq('id', row.id);
        if (missError) errors.push(`${scientificName}: ${missError.message}`);
        skipped += 1;
        continue;
      }
      const update: Record<string, unknown> = { inat_taxon_id: match.inat_taxon_id };
      if (!row.common_name && match.common_name) update.common_name = match.common_name;
      const { error: updateError } = await supabase
        .from('species')
        .update(update)
        .eq('id', row.id);
      if (updateError) {
        errors.push(`${scientificName}: ${updateError.message}`);
        skipped += 1;
      } else {
        updated += 1;
      }
    } catch (err) {
      // Transport/API failure: do not tombstone, the next run retries.
      errors.push(
        `${scientificName}: ${err instanceof Error ? err.message : String(err)}`,
      );
      skipped += 1;
    }
    if ((updated + skipped) % BATCH_SIZE === 0) {
      logger.info(
        `iNaturalist taxon lookup progress: ${updated} updated, ${skipped} skipped`,
      );
    }
  }

  logJobSummary('inat-taxon-lookup', {
    processed: species?.length ?? 0,
    upserted: updated,
    skipped,
    errors,
  });

  logger.info(`iNaturalist taxon lookup ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runInatTaxonLookupEtl().catch((err) => {
    logger.error('iNaturalist taxon lookup ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}

// Also export the upsert helper so wikimedia-images.ts can re-use the
// species table writes. The intent: keep the data layer thin.
export { upsertBatch };
