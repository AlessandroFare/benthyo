/**
 * Species semantic embeddings — fills the one column nothing else writes.
 *
 * `species.embedding` (vector(384)) powers the "similar species" carousel via
 * `find_similar_species`, but the app ships no text model: the table was 0 of
 * 7,335 and every card fell back to same-genus/same-family. The ETL is the
 * only place that can produce the vector, so it does, once, here.
 *
 * Text is the same identity the card shows: binomial, common names, family and
 * the first part of the description. MiniLM-L6-v2 is Apache-2.0 and runs on
 * CPU through onnxruntime (q8 weights, ~23 MB, downloaded once per machine).
 *
 * Fill-when-empty and resumable: only rows whose `embedding` is still null are
 * read, so a run that dies halfway resumes, and a re-run after new species
 * arrive embeds only those. Each batch also appends its `species_embedding_audit`
 * rows (source 'etl'), as migration 032 expects.
 *
 * Usage:
 *   pnpm species:embeddings                 # every species without a vector
 *   SPECIES_EMBED_MAX=50 pnpm species:embeddings   # smoke test
 */
import '../shared/env';
import { pipeline } from '@huggingface/transformers';
import { logger, logJobSummary } from '../shared/logger';
import { getSupabase } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

const MODEL = process.env.SPECIES_EMBED_MODEL ?? 'onnx-community/all-MiniLM-L6-v2-ONNX';
// fp32: the repo ships fp32/fp16/q4; CPU onnxruntime has no fp16 kernels and
// q4 loses more ranking quality than the 70 MB download is worth (one per machine).
const DTYPE = (process.env.SPECIES_EMBED_DTYPE ?? 'fp32') as 'fp32' | 'fp16' | 'q4';
const MODEL_VERSION = 'all-MiniLM-L6-v2';
const PAGE_SIZE = 250;
const BATCH_SIZE = 24;
const MAX_PER_RUN = Number(process.env.SPECIES_EMBED_MAX ?? 0) || Infinity;

interface SpeciesRow {
  id: string;
  scientific_name: string;
  common_name: string | null;
  common_name_it: string | null;
  family: string | null;
  genus: string | null;
  description: string | null;
}

/** What the vector represents: the species as the card presents it. */
function embeddingText(row: SpeciesRow): string {
  const names = [row.common_name, row.common_name_it].filter(Boolean).join(', ');
  const taxonomy = [row.family, row.genus].filter(Boolean).join(', ');
  const description = (row.description ?? '').trim().slice(0, 700);
  return [
    row.scientific_name,
    names ? `(${names})` : '',
    taxonomy ? `Family ${taxonomy}.` : '',
    description,
  ]
    .filter(Boolean)
    .join(' ');
}

export async function runSpeciesEmbeddingsEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info(`Starting species embeddings (${MODEL})`);

  const supabase = getSupabase();
  // Loaded on the first batch, not up front: a weekly run with nothing pending
  // must not download 90 MB of weights to do nothing.
  type FeatureExtractor = (
    texts: string[],
    options: { pooling: 'mean'; normalize: boolean },
  ) => Promise<{ tolist(): number[][] }>;
  let extractor: FeatureExtractor | null = null;

  let processed = 0;
  let embedded = 0;
  const errors: string[] = [];

  while (processed < MAX_PER_RUN) {
    const limit = Math.min(PAGE_SIZE, MAX_PER_RUN - processed);
    const { data, error } = await supabase
      .from('species')
      .select('id, scientific_name, common_name, common_name_it, family, genus, description')
      .is('embedding', null)
      .is('deleted_at', null)
      .order('id')
      .limit(limit);

    if (error) throw new Error(`Failed to load species: ${error.message}`);
    const rows = (data ?? []) as SpeciesRow[];
    if (rows.length === 0) break;

    for (let i = 0; i < rows.length; i += BATCH_SIZE) {
      const batch = rows.slice(i, i + BATCH_SIZE);
      try {
        extractor ??= (await pipeline('feature-extraction', MODEL, {
          dtype: DTYPE,
        })) as unknown as FeatureExtractor;
        const output = await extractor(batch.map(embeddingText), {
          pooling: 'mean',
          normalize: true,
        });
        const vectors = output.tolist();

        const payload = batch.map((row, index) => ({
          id: row.id,
          embedding: vectors[index],
        }));

        const { data: written, error: rpcError } = await supabase.rpc(
          'bulk_set_species_embeddings',
          { p_rows: payload },
        );
        if (rpcError) throw new Error(rpcError.message);

        const { error: auditError } = await supabase.from('species_embedding_audit').insert(
          batch.map((row) => ({
            species_id: row.id,
            source: 'etl',
            model_version: MODEL_VERSION,
          })),
        );
        if (auditError) throw new Error(`audit: ${auditError.message}`);

        embedded += (written as number | null) ?? batch.length;
      } catch (err) {
        const message = err instanceof Error ? err.message : String(err);
        errors.push(`${batch[0]?.id ?? '?'}+${batch.length}: ${message}`);
        logger.warn(`embedding batch failed: ${message}`);
      }
    }

    processed += rows.length;
    logger.info(`species embeddings: ${embedded} written, ${processed} read`);
  }

  logJobSummary('species-embeddings', { processed, upserted: embedded, skipped: 0, errors });
  logger.info(`Species embeddings ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runSpeciesEmbeddingsEtl().catch((err) => {
    logger.error('species embeddings failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}