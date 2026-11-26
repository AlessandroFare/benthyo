import type { SupabaseClient } from '@supabase/supabase-js';
import { logger } from './logger';
import { getSupabase, getSupabaseLongRunning } from './supabase';

/**
 * Normalisation helpers shared by the occurrence-based ETL sources
 * (obis, seamap, rls, gbif).
 *
 * These exist because external biodiversity APIs return values that do not
 * map cleanly onto the `sightings` table:
 *   - OBIS v3 returns `date_start` / `date_mid` as epoch MILLISECONDS, not
 *     ISO strings. Inserting the raw value into a `timestamptz` column throws
 *     "date/time field value out of range" / "time zone displacement out of
 *     range".
 *   - `individualCount` / `abundance` can be fractional (densities), but
 *     `sightings.count` is an `integer` with a `count > 0` check.
 *   - depth fields can be negative or absent, but `sightings.depth_m` has a
 *     `depth_m >= 0` check.
 */

function isValidDate(d: Date): boolean {
  return !Number.isNaN(d.getTime());
}

/**
 * Convert an external observation date into an ISO-8601 string, or null when
 * it cannot be parsed into a plausible value. Accepts epoch-millisecond
 * numbers / numeric strings (OBIS) and ISO date strings.
 */
export function normalizeObservedAt(raw: unknown): string | null {
  if (raw == null) return null;

  let date: Date | null = null;
  if (typeof raw === 'number') {
    date = new Date(raw);
  } else if (typeof raw === 'string') {
    const trimmed = raw.trim();
    if (trimmed === '') return null;
    // Epoch milliseconds (optionally negative) serialised as a string.
    if (/^-?\d{11,}$/.test(trimmed)) {
      date = new Date(Number(trimmed));
    } else {
      date = new Date(trimmed);
    }
  } else {
    return null;
  }

  if (!isValidDate(date)) return null;
  const year = date.getUTCFullYear();
  // Reject implausible years (data glitches that Postgres would reject anyway).
  if (year < 1700 || year > 2100) return null;
  return date.toISOString();
}

/** Coerce an external count/abundance into a positive integer (default 1). */
export function normalizeCount(raw: unknown): number {
  const n = Number(raw);
  if (!Number.isFinite(n) || n <= 0) return 1;
  return Math.max(1, Math.round(n));
}

/** Coerce an external depth into a non-negative number, or null. */
export function normalizeDepth(raw: unknown): number | null {
  if (raw == null || raw === '') return null;
  const n = Number(raw);
  if (!Number.isFinite(n) || n < 0) return null;
  return n;
}

/**
 * Fail fast if the configured ETL system user does not exist. Occurrence
 * imports write `sightings.user_id = ETL_SYSTEM_USER_ID`; when that id is
 * missing every single row fails the `sightings_user_id_fkey` constraint,
 * producing thousands of identical errors. A single up-front check turns that
 * into one actionable message.
 */
export async function assertSystemUserExists(
  supabase: SupabaseClient,
  systemUserId: string,
): Promise<void> {
  const { data, error } = await supabase
    .from('users')
    .select('id')
    .eq('id', systemUserId)
    .maybeSingle();
  if (error) {
    throw new Error(`Failed to verify ETL_SYSTEM_USER_ID: ${error.message}`);
  }
  if (!data) {
    throw new Error(
      'ETL_SYSTEM_USER_ID does not exist in public.users — ' +
        'seed a system user (see scripts/seed-etl-system-user.sql) before running occurrence imports',
    );
  }
}

/**
 * Link every unmatched sighting of a given source to its nearest dive site
 * within `radiusKm`.
 *
 * The SQL side matches one id-ordered batch per call and returns the cursor,
 * because matching a whole source at once is minutes of work and PostgREST
 * caps a request at ~120 s. The loop ends when a call reports no further rows.
 *
 * Non-fatal: a failure is logged and swallowed so the import is not lost —
 * run-all-data's reconciliation step will still pick up unmatched rows.
 */
export async function matchSightingsToSites(
  source: string,
  radiusKm: number,
): Promise<number> {
  const supabase = getSupabaseLongRunning();
  let after: string | null = null;
  let total = 0;

  // 400 pages at 15k rows is 6M rows; far past any real source, and stops a
  // server that always returns a cursor from looping forever.
  for (let page = 0; page < 400; page += 1) {
    const { data, error } = await supabase.rpc('match_sightings_to_nearby_sites', {
      p_source: source,
      p_radius_km: radiusKm,
      p_after_id: after,
    });
    if (error) {
      logger.warn(`match_sightings_to_nearby_sites(${source}) failed: ${error.message}`);
      return total;
    }
    const row = (Array.isArray(data) ? data[0] : data) as
      | { matched?: number; last_id?: string | null }
      | null;
    total += Number(row?.matched ?? 0);
    if (!row?.last_id) break;
    after = row.last_id;
  }

  logger.info(`Batch-matched ${total} ${source} sightings to nearby dive sites`);
  return total;
}

/**
 * Keep only the rows whose (source, external_id) is not already stored.
 *
 * Re-running a source used to rewrite everything it fetched: a GBIF re-import
 * upserted 181,977 rows to add almost nothing, and that write volume is what
 * exhausted the free-tier Disk IO budget. Reading the existing ids first turns
 * a repeat run into a near no-op.
 *
 * Pure, so the comparison is unit-tested without a database.
 */
export function keepNewSightings<T extends { source?: unknown; external_id?: unknown }>(
  rows: T[],
  existing: Set<string>,
): T[] {
  return rows.filter((row) => {
    if (!row.external_id || typeof row.source !== 'string') return true;
    return !existing.has(`${row.source}\u0000${String(row.external_id)}`);
  });
}

/** Every external_id already stored for one source, paged over the unique index. */
async function fetchExistingExternalIds(source: string): Promise<Set<string>> {
  const supabase = getSupabase();
  const pageSize = 1000;
  const out = new Set<string>();

  for (let from = 0; ; from += pageSize) {
    const { data, error } = await supabase
      .from('sightings')
      .select('external_id')
      .eq('source', source)
      .order('external_id', { ascending: true })
      .range(from, from + pageSize - 1);
    if (error) {
      throw new Error(`Failed to page sightings.external_id for ${source}: ${error.message}`);
    }
    const batch = data ?? [];
    for (const row of batch) {
      const id = (row as { external_id?: string | null }).external_id;
      if (id) out.add(`${source}\u0000${id}`);
    }
    if (batch.length < pageSize) break;
  }
  return out;
}

/**
 * Filter a batch of sighting rows down to the ones not already imported.
 * Non-fatal by caller convention: a lookup failure propagates, and the import
 * decides whether to write everything anyway.
 */
export async function filterNewSightings<T extends { source?: unknown; external_id?: unknown }>(
  rows: T[],
): Promise<T[]> {
  const sources = [
    ...new Set(rows.map((r) => (typeof r.source === 'string' ? r.source : '')).filter(Boolean)),
  ];
  const existing = new Set<string>();
  for (const source of sources) {
    for (const id of await fetchExistingExternalIds(source)) existing.add(id);
  }
  return keepNewSightings(rows, existing);
}

/**
 * Rebuild species_dive_site_stats in one set-based pass.
 *
 * The per-row trigger skips ETL rows (see migration 088) because recomputing an
 * aggregate per inserted sighting made the bulk import quadratic. This is the
 * step that gives ETL sightings their site statistics.
 *
 * Non-fatal: a failure is logged and swallowed.
 */
export async function refreshSiteSpeciesStats(supabase: SupabaseClient): Promise<void> {
  const { error } = await supabase.rpc('refresh_species_dive_site_stats');
  if (error) {
    logger.warn(`refresh_species_dive_site_stats failed: ${error.message}`);
    return;
  }
  logger.info('Rebuilt species_dive_site_stats');
}
