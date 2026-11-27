/**
 * Species CSV round-trip: dump the whole catalogue to a CSV an external AI can
 * fill, then import it back.
 *
 *   SPECIES_CSV_FILE=species-fill.csv  pnpm species:export
 *   SPECIES_CSV_FILE=species-fill.csv  pnpm species:import        # fills gaps
 *   SPECIES_CSV_FILE=filled.csv        pnpm species:import --dry  # report only
 *
 * The export carries every fillable column with its current value, so the AI
 * sees what is already known and only has to fill the blanks. The import is
 * **fill-when-empty and validation-gated**: it never overwrites a value we
 * already have, drops anything that fails coercion (a non-numeric depth, an
 * IUCN code outside the enum, an implausible range), and stamps provenance in
 * `metadata.species_csv` so a bad batch can be traced and undone.
 *
 * Joins on `id` (authoritative) and falls back to `scientific_name`. Rows for
 * species we do not have are reported and skipped: inventing new species is a
 * separate, validated step, not a free-text import.
 *
 * `image_url` is deliberately not a fillable column: a pasted URL arrives with
 * no licence trail, and the licensed sources (iNaturalist, GBIF, Wikimedia,
 * species.blue) already own that field.
 */

import fs from 'node:fs';
import path from 'node:path';

import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { getSupabase } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

// ── the fillable surface ─────────────────────────────────────────────

type FieldType = 'text' | 'number' | 'enum';

interface Field {
  column: string;
  type: FieldType;
  /** Max characters kept for a text field. */
  max?: number;
}

/** IUCN codes the `conservation_status` enum accepts. */
export const CONSERVATION = new Set(['LC', 'NT', 'VU', 'EN', 'CR', 'DD', 'NE']);

const TEXT_MAX = 200;
const DESCRIPTION_MAX = 6000;
const SOURCE_MAX = 500;

/** Plausibility bounds, wide enough for real species, tight enough to reject junk. */
const DEPTH_BOUNDS = { min: 0, max: 11_000 };
const LENGTH_BOUNDS = { min: 0, max: 4_000 };

export const FIELDS: Field[] = [
  { column: 'common_name', type: 'text', max: TEXT_MAX },
  { column: 'common_name_it', type: 'text', max: TEXT_MAX },
  { column: 'common_name_es', type: 'text', max: TEXT_MAX },
  { column: 'description', type: 'text', max: DESCRIPTION_MAX },
  { column: 'family', type: 'text', max: TEXT_MAX },
  { column: 'genus', type: 'text', max: TEXT_MAX },
  { column: 'order_name', type: 'text', max: TEXT_MAX },
  { column: 'class_name', type: 'text', max: TEXT_MAX },
  { column: 'phylum', type: 'text', max: TEXT_MAX },
  { column: 'kingdom', type: 'text', max: TEXT_MAX },
  { column: 'min_depth_m', type: 'number' },
  { column: 'max_depth_m', type: 'number' },
  { column: 'typical_length_cm', type: 'number' },
  { column: 'conservation_status', type: 'enum' },
];

/** `source_url` is informational: it lands in metadata, never in a column. */
export const HEADER = ['id', 'scientific_name', ...FIELDS.map((f) => f.column), 'source_url'];

const SELECT_COLUMNS = HEADER.filter((c) => c !== 'source_url').join(',');

// ── CSV codec (RFC 4180: quote when needed, "" escapes a quote) ──────

function csvCell(value: unknown): string {
  const s = value == null ? '' : String(value);
  return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

export function toCsv(rows: (string | number | null)[][]): string {
  return rows.map((row) => row.map(csvCell).join(',')).join('\r\n') + '\r\n';
}

/** Parses a CSV of strings. Tolerates CRLF, a BOM, quoted commas and newlines. */
export function parseCsv(input: string): string[][] {
  const text = input.charCodeAt(0) === 0xfeff ? input.slice(1) : input;
  const rows: string[][] = [];
  let row: string[] = [];
  let field = '';
  let quoted = false;

  const endRow = () => {
    row.push(field);
    rows.push(row);
    row = [];
    field = '';
  };

  for (let i = 0; i < text.length; i += 1) {
    const c = text[i];
    if (quoted) {
      if (c === '"') {
        if (text[i + 1] === '"') {
          field += '"';
          i += 1;
        } else {
          quoted = false;
        }
      } else {
        field += c;
      }
    } else if (c === '"') {
      quoted = true;
    } else if (c === ',') {
      row.push(field);
      field = '';
    } else if (c === '\n') {
      endRow();
    } else if (c === '\r') {
      if (text[i + 1] !== '\n') endRow();
    } else {
      field += c;
    }
  }
  if (field !== '' || row.length) endRow();
  return rows;
}

// ── validation ───────────────────────────────────────────────────────

/** Coerces one raw cell to the field's type, or null when it is unusable. */
export function sanitizeField(field: Field, raw: string): string | number | null {
  const value = raw.trim();
  if (!value) return null;

  if (field.type === 'text') {
    const clean = field.column === 'description'
      ? value.replace(/\r\n?/g, '\n').trim()
      : value.replace(/\s+/g, ' ');
    return clean ? clean.slice(0, field.max ?? TEXT_MAX) : null;
  }

  if (field.type === 'enum') {
    const code = value.toUpperCase();
    return CONSERVATION.has(code) ? code : null;
  }

  const n = Number(value);
  if (!Number.isFinite(n) || n < 0) return null;
  const bounds = field.column === 'typical_length_cm' ? LENGTH_BOUNDS : DEPTH_BOUNDS;
  if (n < bounds.min || n > bounds.max) return null;
  return n;
}

const isFilled = (v: unknown): boolean => v != null && v !== '';

/**
 * The fields to write for one row: a column is set only when our copy is empty
 * and the incoming value survives validation. Returns {} when nothing to do.
 */
export function buildUpdate(
  current: Record<string, unknown>,
  incoming: Record<string, string>,
): Record<string, unknown> {
  const update: Record<string, unknown> = {};
  for (const field of FIELDS) {
    if (isFilled(current[field.column])) continue;
    const value = sanitizeField(field, incoming[field.column] ?? '');
    if (value != null) update[field.column] = value;
  }
  // A reversed depth range is nonsense: drop it rather than store a lie.
  const lo = update.min_depth_m;
  const hi = update.max_depth_m;
  if (typeof lo === 'number' && typeof hi === 'number' && lo > hi) {
    delete update.min_depth_m;
    delete update.max_depth_m;
  }
  return update;
}

// ── export ───────────────────────────────────────────────────────────

interface SpeciesRow extends Record<string, unknown> {
  id: string;
  scientific_name: string;
}

async function exportCsv(file: string): Promise<void> {
  const supabase = getSupabase();
  const rows: SpeciesRow[] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await supabase
      .from('species')
      .select(SELECT_COLUMNS)
      .is('deleted_at', null)
      .order('scientific_name')
      .range(from, from + 999);
    if (error) throw new Error(`Failed to load species: ${error.message}`);
    rows.push(...((data ?? []) as unknown as SpeciesRow[]));
    if ((data?.length ?? 0) < 1000) break;
  }

  const body = rows.map((r) => HEADER.map((h) => r[h] as string | number | null));
  fs.writeFileSync(file, toCsv([HEADER, ...body]), 'utf8');

  const summary = {
    rows: rows.length,
    missing: Object.fromEntries(
      FIELDS.map((f) => [f.column, rows.filter((r) => !isFilled(r[f.column])).length]),
    ),
  };
  logJobSummary('species-csv export', { processed: rows.length, upserted: 0, skipped: 0, errors: [] });
  logger.info(`wrote ${file} (${rows.length} species)`);
  logger.info(`still empty per column: ${JSON.stringify(summary.missing)}`);
}

// ── import ───────────────────────────────────────────────────────────

async function importCsv(file: string, dryRun: boolean): Promise<void> {
  const table = parseCsv(fs.readFileSync(file, 'utf8'));
  const header = (table.shift() ?? []).map((h) => h.trim().toLowerCase());
  const col = (name: string) => header.indexOf(name);
  if (col('id') === -1 && col('scientific_name') === -1) {
    throw new Error('CSV needs an id or scientific_name column');
  }

  const supabase = getSupabase();
  const byId = new Map<string, SpeciesRow>();
  const byName = new Map<string, SpeciesRow>();
  for (let from = 0; ; from += 1000) {
    const { data, error } = await supabase
      .from('species')
      .select(`${SELECT_COLUMNS},metadata`)
      .is('deleted_at', null)
      .order('scientific_name')
      .range(from, from + 999);
    if (error) throw new Error(`Failed to load species: ${error.message}`);
    for (const row of (data ?? []) as unknown as SpeciesRow[]) {
      byId.set(row.id, row);
      byName.set(String(row.scientific_name).toLowerCase().trim(), row);
    }
    if ((data?.length ?? 0) < 1000) break;
  }

  const errors: string[] = [];
  let processed = 0;
  let updated = 0;
  let skipped = 0;
  let unknown = 0;

  for (const cells of table) {
    if (cells.every((c) => !c.trim())) continue; // blank line
    const incoming: Record<string, string> = {};
    for (const f of FIELDS) incoming[f.column] = cells[col(f.column)] ?? '';
    const sourceUrl = (col('source_url') >= 0 ? cells[col('source_url')] : '').slice(0, SOURCE_MAX).trim();

    const id = col('id') >= 0 ? cells[col('id')].trim() : '';
    const name = col('scientific_name') >= 0 ? cells[col('scientific_name')].trim() : '';
    const row = (id && byId.get(id)) || (name && byName.get(name.toLowerCase())) || null;
    if (!row) {
      unknown += 1;
      continue;
    }

    processed += 1;
    const update = buildUpdate(row, incoming);
    if (Object.keys(update).length === 0) {
      skipped += 1;
      continue;
    }
    if (dryRun) {
      updated += 1;
      continue;
    }

    const metadata = {
      ...((row.metadata as Record<string, unknown> | null) ?? {}),
      species_csv: { at: new Date().toISOString(), source: sourceUrl || 'external-csv' },
    };
    const { error } = await supabase.from('species').update({ ...update, metadata }).eq('id', row.id);
    if (error) {
      errors.push(`${row.scientific_name}: ${error.message}`);
      continue;
    }
    updated += 1;
  }

  logJobSummary(dryRun ? 'species-csv import (dry)' : 'species-csv import', {
    processed,
    upserted: updated,
    skipped,
    errors,
  });
  logger.info(
    `import: ${processed} matched, ${updated} ${dryRun ? 'would fill' : 'filled'}, ` +
      `${skipped} already complete, ${unknown} unknown rows skipped`,
  );
}

// ── cli ──────────────────────────────────────────────────────────────

async function main(): Promise<void> {
  const mode = (process.argv[2] ?? 'export').toLowerCase();
  const dryRun = process.argv.includes('--dry');
  const fallback = mode === 'import' ? 'species-fill.csv' : `species-fill-${new Date().toISOString().slice(0, 10)}.csv`;
  const file = path.resolve(process.env.SPECIES_CSV_FILE ?? process.argv.find((a) => a.endsWith('.csv')) ?? fallback);

  if (mode === 'export') await exportCsv(file);
  else if (mode === 'import') await importCsv(file, dryRun);
  else throw new Error(`unknown mode "${mode}" (use export|import)`);
}

if (isMainModule(import.meta.url)) {
  main().catch((err) => {
    logger.error('species-csv failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}
