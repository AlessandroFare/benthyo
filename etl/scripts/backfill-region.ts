/**
 * Fill `region` on dive-site rows that have coordinates but no admin-1 name.
 *
 * The Wikidata and EMODnet importers wrote `region: null` while they already
 * resolved the country from the same point; this backfills those rows from the
 * offline Natural Earth admin-1 polygons in shared/geo-boundaries.ts — no API,
 * no rate limit, no licence question. Fill-when-empty and idempotent: only rows
 * still null are read, so a re-run picks up exactly what is left.
 *
 * Usage:
 *   pnpm sites:backfill-region
 */
import '../shared/env';
import { logger } from '../shared/logger';
import { getSupabase } from '../shared/supabase';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import { isMainModule } from '../shared/cli';

const PAGE = 1000;
const CONCURRENCY = 8;

/** PostgREST returns geography as EWKB hex; read the point's X/Y. */
function pointOf(value: unknown): { lat: number; lng: number } | null {
  if (typeof value !== 'string' || !/^[0-9a-f]+$/i.test(value)) return null;
  const b = Buffer.from(value, 'hex');
  if (b[0] !== 1) return null; // little-endian only, as PostgREST sends it
  const type = b.readUInt32LE(1);
  const offset = type & 0x20000000 ? 9 : 5; // skip SRID when the flag is set
  return { lng: b.readDoubleLE(offset), lat: b.readDoubleLE(offset + 8) };
}

interface Row {
  id: string;
  name: string;
  country_code: string | null;
  location: unknown;
}

export async function runBackfillRegion(): Promise<void> {
  const supabase = getSupabase();
  const place = await loadPlaceLookup();

  const rows: Row[] = [];
  for (let offset = 0; ; offset += PAGE) {
    const { data, error } = await supabase
      .from('dive_sites')
      .select('id, name, country_code, location')
      .is('region', null)
      .is('deleted_at', null)
      .order('id')
      .range(offset, offset + PAGE - 1);
    if (error) throw new Error(`Failed to load dive sites: ${error.message}`);
    rows.push(...((data ?? []) as Row[]));
    if ((data ?? []).length < PAGE) break;
  }

  let updated = 0;
  let skipped = 0;
  let failed = 0;
  let cursor = 0;

  async function worker() {
    while (cursor < rows.length) {
      const row = rows[cursor++];
      const point = pointOf(row.location);
      if (!point || !Number.isFinite(point.lat) || !Number.isFinite(point.lng)) {
        skipped += 1;
        continue;
      }
      const found = place(point.lat, point.lng);
      if (!found.admin1) {
        skipped += 1;
        continue;
      }
      const update: Record<string, unknown> = { region: found.admin1 };
      if (row.country_code === 'XX' && found.countryCode !== 'XX') {
        update.country_code = found.countryCode;
      }
      const { error } = await supabase.from('dive_sites').update(update).eq('id', row.id);
      if (error) {
        failed += 1;
        logger.warn(`region backfill failed for ${row.name}`, { error: error.message });
      } else {
        updated += 1;
        if (updated % 500 === 0) {
          logger.info(`region backfill: ${updated} updated, ${skipped} skipped, ${failed} failed`);
        }
      }
    }
  }

  await Promise.all(Array.from({ length: CONCURRENCY }, worker));
  logger.info(
    `region backfill finished: ${updated} updated, ${skipped} without an admin-1 match, ${failed} failed`,
  );
}

if (isMainModule(import.meta.url)) {
  runBackfillRegion().catch((err) => {
    logger.error('region backfill failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
