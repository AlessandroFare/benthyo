import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { getSupabase } from '../shared/supabase';
import { decodeEwkbPoint } from '../shared/site-dedupe';
import { loadPlaceLookup, type AdminPlace } from '../shared/geo-boundaries';
import { isMainModule } from '../shared/cli';

/**
 * Fill `country_code` from each row's own coordinates with the offline Natural
 * Earth lookup (the one the dive-site importers use), for `operators` and
 * `dive_sites` alike.
 *
 * Operators: the OSM import tags a country from the area scope or the element,
 * but an ocean-box scope with untagged elements lands null. Dive sites: emodnet
 * shipped 'XX' (flag state only) and wikidata items often lack P17. Running it
 * again after any import is harmless.
 *
 *   pnpm operators:backfill-country
 *   pnpm sites:backfill-country
 */

/** Group row ids by the country their point falls in; unplaceable points are counted, not guessed. */
export function planCountryUpdates(
  rows: Array<{ id: string; location: string | null }>,
  lookup: (lat: number, lng: number) => AdminPlace,
): { byCountry: Map<string, string[]>; skipped: number } {
  const byCountry = new Map<string, string[]>();
  let skipped = 0;
  for (const row of rows) {
    const point = row.location ? decodeEwkbPoint(row.location) : null;
    if (!point) { skipped++; continue; }
    const { countryCode } = lookup(point.lat, point.lng);
    if (countryCode === 'XX') { skipped++; continue; }
    const ids = byCountry.get(countryCode);
    if (ids) ids.push(row.id);
    else byCountry.set(countryCode, [row.id]);
  }
  return { byCountry, skipped };
}

export type CountryTable = 'operators' | 'dive_sites';

async function fetchMissingCountry(table: CountryTable): Promise<Array<{ id: string; location: string | null }>> {
  const supabase = getSupabase();
  const rows: Array<{ id: string; location: string | null }> = [];
  // Page by id before writing anything, so the offset never shifts under an update.
  for (let from = 0; ; from += 1000) {
    const { data, error } = await supabase
      .from(table)
      .select('id,location')
      .or('country_code.is.null,country_code.eq.XX')
      .is('deleted_at', null)
      .order('id')
      .range(from, from + 999);
    if (error) throw new Error(error.message);
    if (!data?.length) break;
    rows.push(...(data as Array<{ id: string; location: string | null }>));
    if (data.length < 1000) break;
  }
  return rows;
}

export async function backfillCountry(table: CountryTable): Promise<void> {
  const startedAt = Date.now();
  const supabase = getSupabase();
  const lookup = await loadPlaceLookup();

  const rows = await fetchMissingCountry(table);
  logger.info(`${table} without a country: ${rows.length}`);
  const { byCountry, skipped } = planCountryUpdates(rows, lookup);

  let updated = 0;
  for (const [country, ids] of byCountry) {
    for (let i = 0; i < ids.length; i += 200) {
      const { error } = await supabase
        .from(table)
        .update({ country_code: country })
        .in('id', ids.slice(i, i + 200));
      if (error) throw new Error(`${country}: ${error.message}`);
      updated += Math.min(200, ids.length - i);
    }
  }

  logJobSummary(`${table}:backfill-country`, { processed: rows.length, upserted: updated, skipped, errors: [] });
  logger.info(
    `${table} country backfill done: ${updated} set across ${byCountry.size} countries, ${skipped} unplaceable, ${Date.now() - startedAt}ms`,
  );
}

const table: CountryTable = process.argv.includes('--sites') ? 'dive_sites' : 'operators';

if (isMainModule(import.meta.url)) {
  backfillCountry(table).catch((err) => {
    logger.error(`${table} country backfill failed`, { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}