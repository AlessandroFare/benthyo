import '../shared/env';
import { getSupabase } from '../shared/supabase';
import { attention, renderReport, type ReportData, type SourceCount } from './weekly-report-lib';

const SOURCES = ['gbif', 'obis', 'seamap', 'inat', 'rls', 'user'] as const;

async function count(
  table: string,
  filters: Array<[string, string, unknown]> = [],
): Promise<number | null> {
  const supabase = getSupabase();
  let query = supabase.from(table).select('*', { count: 'exact', head: true });
  for (const [column, op, value] of filters) {
    // 'is'/'not' cover NULL; everything else (eq, gte, lte...) is the plain
    // PostgREST operator, so gte is not silently read as equality.
    if (op === 'is') query = query.is(column, value);
    else if (op === 'not') query = query.not(column, 'is', value);
    else query = query.filter(column, op, value);
  }
  const { count: n, error } = await query;
  if (error) {
    process.stderr.write(`count ${table} failed: ${error.message}\n`);
    return null;
  }
  return n ?? null;
}

const since = new Date(Date.now() - 7 * 86_400_000).toISOString();

const bySource: SourceCount[] = [];
for (const source of SOURCES) {
  const total = await count('sightings', [['source', 'eq', source]]);
  const lastSeven = await count('sightings', [
    ['source', 'eq', source],
    ['created_at', 'gte', since],
  ]);
  bySource.push({ source, total, lastSeven });
}

const data: ReportData = {
  generatedAt: new Date().toISOString(),
  sites: await count('dive_sites', [
    ['site_status', 'eq', 'dive_site'],
    ['deleted_at', 'is', null],
  ]),
  wrecks: await count('dive_sites', [
    ['site_status', 'eq', 'wreck_registry'],
    ['deleted_at', 'is', null],
  ]),
  sightings: await count('sightings'),
  unmatched: await count('sightings', [['dive_site_id', 'is', null]]),
  bySource,
  statsPairs: await count('species_dive_site_stats'),
  descriptions: await count('dive_sites', [
    ['site_status', 'eq', 'dive_site'],
    ['deleted_at', 'is', null],
    ['description', 'not', null],
  ]),
  briefings: await count('dive_sites', [['metadata->>briefing_version', 'eq', '1']]),
  climateRows: await count('site_climate'),
  species: await count('species', [['deleted_at', 'is', null]]),
  speciesWithPhoto: await count('species', [
    ['deleted_at', 'is', null],
    ['image_url', 'not', null],
  ]),
};

process.stdout.write(renderReport(data) + '\n');

const notes = attention(data);
if (notes.length > 0) {
  process.stdout.write('\n### Needs attention\n\n' + notes.map((n) => `- ${n}`).join('\n') + '\n');
}