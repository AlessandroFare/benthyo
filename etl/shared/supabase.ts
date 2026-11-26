import { createClient, type SupabaseClient } from '@supabase/supabase-js';

import { logger } from './logger';

let client: SupabaseClient | null = null;

export function getSupabase(): SupabaseClient {
  if (client) return client;

  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;

  if (!url || !key) {
    throw new Error('SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required');
  }

  client = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      // A request that never answers used to hang the whole ETL for good: OBIS
      // sat 68 minutes on one upsert with zero open Postgres queries. Bounding
      // every call turns that into a retryable error.
      fetch: (input, init) => fetch(input, { ...init, signal: AbortSignal.timeout(120_000) }),
    },
  });

  return client;
}

let longClient: SupabaseClient | null = null;

/**
 * A client whose requests may run for up to 20 minutes, for maintenance RPCs
 * that are slow by nature: matching ~180k sightings to their nearest dive site
 * takes minutes. The 120 s guard on getSupabase() would abort the call while
 * the server kept working, so a follow-up step (the species stats rebuild)
 * could start before the match had finished.
 */
export function getSupabaseLongRunning(): SupabaseClient {
  if (longClient) return longClient;

  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    throw new Error('SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required');
  }

  longClient = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: (input, init) => fetch(input, { ...init, signal: AbortSignal.timeout(1_200_000) }),
    },
  });

  return longClient;
}

export interface UpsertResult {
  processed: number;
  upserted: number;
  skipped: number;
  errors: string[];
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

export async function upsertBatch<T extends Record<string, unknown>>(
  table: string,
  rows: T[],
  onConflict: string,
  opts?: { chunkSize?: number; delayMs?: number },
): Promise<UpsertResult> {
  const supabase = getSupabase();
  const result: UpsertResult = {
    processed: rows.length,
    upserted: 0,
    skipped: 0,
    errors: [],
  };

  if (rows.length === 0) return result;

  // 50 rows/250 ms capped the occurrence imports at a few rows per second:
  // GBIF alone queues 200k sightings. 250 rows per request is still small for
  // PostgREST and ~8x faster; a failing chunk still retries row by row.
  const chunkSize = opts?.chunkSize ?? 250;
  const delayMs = opts?.delayMs ?? 75;
  for (let i = 0; i < rows.length; i += chunkSize) {
    const chunk = rows.slice(i, i + chunkSize);
    if (i > 0) await sleep(delayMs);
    if (rows.length > chunkSize * 20 && i > 0 && i % (chunkSize * 20) === 0) {
      logger.info(`upsert ${table}: ${i}/${rows.length} rows`);
    }

    const tryUpsert = async (payload: Record<string, unknown>[]) => {
      try {
        const { error } = await supabase.from(table).upsert(payload, {
          onConflict,
          ignoreDuplicates: false,
        });
        return error?.message ?? null;
      } catch (err) {
        return err instanceof Error ? err.message : String(err);
      }
    };

    let error = await tryUpsert(chunk as unknown as Record<string, unknown>[]);
    // One retry covers a socket dropped by the pooler between two batches.
    if (error) error = await tryUpsert(chunk as unknown as Record<string, unknown>[]);

    if (error) {
      // A request that timed out will time out again 250 times: skip the batch
      // and report it instead of burning hours in the row-by-row fallback.
      if (/timeout|abort|fetch failed|socket|ECONN/i.test(error)) {
        result.errors.push(`Batch of ${chunk.length} skipped: ${error}`);
        result.skipped += chunk.length;
        continue;
      }

      // Data error: retry one row at a time to isolate bad rows
      for (const row of chunk) {
        const rowError = await tryUpsert([row as unknown as Record<string, unknown>]);

        if (rowError) {
          result.errors.push(`Row "${(row as Record<string, unknown>)[onConflict]}": ${rowError}`);
          result.skipped += 1;
        } else {
          result.upserted += 1;
        }
      }
    } else {
      result.upserted += chunk.length;
    }
  }

  return result;
}

/**
 * `.in(column, values)` puts the values in the query string, so a list of tens
 * of thousands of names overflows the URL and PostgREST answers with an error
 * (the caller used to read `data: null` as "no match" and silently drop every
 * row). Always page this lookup.
 */
export async function selectInChunks<T>(
  table: string,
  columns: string,
  column: string,
  values: string[],
  chunkSize = 150,
): Promise<T[]> {
  const supabase = getSupabase();
  const rows: T[] = [];
  for (let i = 0; i < values.length; i += chunkSize) {
    const { data, error } = await supabase
      .from(table)
      .select(columns)
      .in(column, values.slice(i, i + chunkSize));
    if (error) {
      throw new Error(`Failed to select ${table}.${column}: ${error.message}`);
    }
    rows.push(...((data ?? []) as T[]));
  }
  return rows;
}

export async function fetchExistingKeys(
  table: string,
  column: string,
  values: string[],
): Promise<Set<string>> {
  const supabase = getSupabase();
  const existing = new Set<string>();
  const chunkSize = 200;

  for (let i = 0; i < values.length; i += chunkSize) {
    const chunk = values.slice(i, i + chunkSize);
    const { data, error } = await supabase.from(table).select(column).in(column, chunk);

    if (error) {
      throw new Error(`Failed to fetch existing ${table}.${column}: ${error.message}`);
    }

    for (const row of data ?? []) {
      const value = (row as unknown as Record<string, string>)[column];
      if (value) existing.add(value);
    }
  }

  return existing;
}