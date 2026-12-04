/**
 * Species Wikipedia enrichment — fills the biggest hole in the catalogue.
 *
 * After WoRMS/FishBase the species table has taxonomy, depth and names, but
 * ZERO descriptions (verified 2026-11-27: 0 of 7,450). Every species card in
 * the app therefore has nothing to show. Wikipedia is the one zero-budget
 * source that has a real first-paragraph description for essentially every
 * marine species, plus the English common name the extract states.
 *
 * For each species with an empty description we read the Wikipedia REST summary
 * for its scientific name and:
 *   - accept it only when it is a taxon page (the short description says
 *     "species/genus/family ..." or the extract contains the binomial), so a
 *     place that shares a name ("Monad shoal", HTTP 404) never lands as fauna;
 *   - set `description` to the first two sentences (max ~500 chars);
 *   - set `common_name` only when empty, parsed from the extract
 *     ("The sandbar shark, ...", "Sphyraena viridensis, the yellowmouth
 *     barracuda, ...");
 *   - record the page title/url in metadata.wikipedia for provenance.
 *
 * Images are NOT touched here: the dedicated Commons/iNaturalist steps enforce
 * the CC licence whitelist, and the summary thumbnail carries no licence.
 * Idempotent and resumable — each run continues where the last stopped.
 *
 * License: Wikipedia text is CC BY-SA; each row keeps its source URL so the app
 * can attribute it. Bounded by SPECIES_WIKI_MAX per run.
 */

import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { RateLimiter } from '../shared/rate-limiter';
import { getSupabase } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

const MAX_PER_RUN = Number(process.env.SPECIES_WIKI_MAX ?? 5000);
const PAGE_SIZE = 500;
const MIN_INTERVAL_MS = Number(process.env.SPECIES_WIKI_INTERVAL_MS ?? 120);
const USER_AGENT =
  process.env.WIKIPEDIA_USER_AGENT ?? 'Benthyo/1.0 (https://benthyo.com; contact@benthyo.com)';

type WikiLang = 'en' | 'it';

/** Language-specific surface: which empty field selects a row, where the miss
 * tombstone lives, and which name column the pass fills. The English pass owns
 * the description; the Italian pass only fills the Italian name. */
function wikiConfig(lang: WikiLang) {
  return lang === 'it'
    ? {
        base: process.env.WIKIPEDIA_SUMMARY_URL ?? 'https://it.wikipedia.org/api/rest_v1/page/summary/',
        missKey: 'wikipedia_it_miss',
        metaKey: 'wikipedia_it',
      }
    : {
        base: process.env.WIKIPEDIA_SUMMARY_URL ?? 'https://en.wikipedia.org/api/rest_v1/page/summary/',
        missKey: 'wikipedia_miss',
        metaKey: 'wikipedia',
      };
}

const limiter = new RateLimiter({ minIntervalMs: MIN_INTERVAL_MS, maxRetries: 2 });

/** The short description Wikidata gives taxon articles ("Species of shark"). */
const TAXON_WORDS =
  /species|subspecies|genus|family|fish|shark|ray|turtle|mollusc|crustacean|echinoderm|cnidarian|seagrass|marine|plant|animal|invertebrate|mammal|reptile|amphibian|taxon|sponge|worm|coral|octopus|squid|crab|shrimp|lobster|urchin|starfish|nudibranch|bivalve|gastropod|cephalopod/i;

/** Generic words a "The ..." extraction must never return as a common name. */
const GENERIC = new Set(['species', 'genus', 'family', 'animal', 'fish', 'plant', 'taxon']);

interface Summary {
  type?: string;
  title?: string;
  description?: string;
  extract?: string;
  content_urls?: { desktop?: { page?: string } };
}

/** First two sentences, capped — what a species card can actually show. */
export function firstSentences(text: string, maxChars = 500): string {
  const clean = text.replace(/\s+/g, ' ').trim();
  if (clean.length <= maxChars) return clean;
  const cut = clean.slice(0, maxChars);
  const end = Math.max(
    cut.lastIndexOf('. '),
    cut.lastIndexOf('! '),
    cut.lastIndexOf('? '),
  );
  return end > 120 ? cut.slice(0, end + 1) : `${cut.replace(/\s+\S*$/, '')}…`;
}

/** Pull a displayed common name out of the article's opening sentence. */
export function parseCommonName(extract: string, scientificName: string): string | null {
  const title = (s: string) => (s ? s.charAt(0).toUpperCase() + s.slice(1) : null);
  const sci = scientificName.trim();

  // "The sandbar shark, also known as the brown shark ..."
  const leading = extract.match(/^The ([a-z][^,.;]{2,45}?)(?:,| or | is | are | which )/i);
  if (leading) {
    const candidate = leading[1].toLowerCase();
    if (!GENERIC.has(candidate) && !candidate.includes(sci.split(' ')[0].toLowerCase())) {
      return title(candidate);
    }
  }

  // "Sphyraena viridensis, the yellowmouth barracuda, is a ..."
  // "Posidonia oceanica, commonly known as Neptune grass or ..., is a ..."
  const afterSci = extract.slice(sci.length).replace(/^\s*,?\s*/, '');
  const match = afterSci.match(
    /^(?:the |commonly known as |also known as |known as )([^,.;]{2,45}?)(?:,| or | is | are |\.)/i,
  );
  if (match) {
    const candidate = match[1].toLowerCase();
    if (!GENERIC.has(candidate) && !candidate.includes(sci.split(' ')[0].toLowerCase())) {
      return title(candidate);
    }
  }
  return null;
}

/** Is this summary actually about the taxon, not a place or a person? */
export function isTaxonSummary(summary: Summary, scientificName: string): boolean {
  if (summary.type !== 'standard') return false;
  const extract = summary.extract ?? '';
  if (TAXON_WORDS.test(summary.description ?? '')) return true;
  return extract.toLowerCase().includes(scientificName.toLowerCase());
}

async function fetchSummary(scientificName: string, lang: WikiLang): Promise<Summary | null> {
  const url = `${wikiConfig(lang).base}${encodeURIComponent(scientificName.replace(/ /g, '_'))}`;
  try {
    return await limiter.fetchJson<Summary>(url, {
      headers: { 'User-Agent': USER_AGENT, Accept: 'application/json' },
    });
  } catch {
    // 404 is normal (the name has no article); the limiter already retried.
    return null;
  }
}

export async function runSpeciesWikipediaEtl(lang: WikiLang = 'en'): Promise<void> {
  const startedAt = Date.now();
  const cfg = wikiConfig(lang);
  logger.info(`Starting Wikipedia species descriptions (${lang})`);

  const supabase = getSupabase();
  let processed = 0;
  let updated = 0;
  let skipped = 0;
  const errors: string[] = [];

  // Each pass re-selects species still missing its field, so updating a row
  // removes it from the next page — no offset bookkeeping, and a run that dies
  // halfway simply resumes next time.
  while (processed < MAX_PER_RUN) {
    const base = supabase
      .from('species')
      .select('id, scientific_name, common_name, common_name_it, description, metadata')
      .order('id')
      .limit(Math.min(PAGE_SIZE, MAX_PER_RUN - processed));
    const filtered =
      lang === 'it'
        ? base
            .is('common_name_it', null)
            .filter(`metadata->${cfg.missKey}`, 'is', null)
            // A page found with no Italian name (title == binomial) writes
            // metadata.wikipedia_it and leaves the name null; without this the
            // row would be re-fetched on every run.
            .filter('metadata->wikipedia_it', 'is', null)
        : base.is('description', null).filter(`metadata->${cfg.missKey}`, 'is', null);
    const { data: rows, error } = await filtered;

    if (error) throw new Error(`Failed to load species: ${error.message}`);
    if (!rows || rows.length === 0) break;

    for (const row of rows) {
      processed += 1;
      const sci = row.scientific_name as string;
      const summary = await fetchSummary(sci, lang);
      if (!summary || !isTaxonSummary(summary, sci) || !summary.extract) {
        skipped += 1;
        // Tombstone the miss in metadata, not as an empty description: '' reads
        // as a filled field in every query and UI that checks for null.
        await supabase
          .from('species')
          .update({
            metadata: {
              ...((row.metadata as Record<string, unknown> | null) ?? {}),
              [cfg.missKey]: { at: new Date().toISOString() },
            },
          })
          .eq('id', row.id);
        continue;
      }

      const metadata = {
        ...((row.metadata as Record<string, unknown> | null) ?? {}),
        [cfg.metaKey]: {
          title: summary.title ?? sci,
          url:
            summary.content_urls?.desktop?.page ??
            `https://${lang}.wikipedia.org/wiki/${encodeURIComponent(sci.replace(/ /g, '_'))}`,
          license: 'CC BY-SA 4.0',
          attribution: `Wikipedia (${lang})`,
          fetched_at: new Date().toISOString(),
        },
      };

      const update: Record<string, unknown> = { metadata };
      if (lang === 'it') {
        // The Italian article title is the common name when it differs from the
        // binomial; the English extract parser does not read Italian prose. The
        // description column stays English: a row whose English pass missed must
        // not get Italian prose that the English pass then refuses to replace.
        if (!row.common_name_it && summary.title && summary.title.toLowerCase() !== sci.toLowerCase()) {
          update.common_name_it = summary.title;
        }
      } else {
        update.description = firstSentences(summary.extract);
        update.common_name =
          row.common_name ??
          parseCommonName(summary.extract, sci) ??
          (summary.title && summary.title.toLowerCase() !== sci.toLowerCase()
            ? summary.title
            : null);
      }

      const { error: updateError } = await supabase
        .from('species')
        .update(update)
        .eq('id', row.id);

      if (updateError) {
        errors.push(`${sci}: ${updateError.message}`);
        skipped += 1;
      } else {
        updated += 1;
      }

      if (processed % 250 === 0) {
        logger.info(`Wikipedia species: ${updated} described, ${skipped} skipped`);
      }
    }
  }

  logJobSummary(`species-wikipedia-${lang}`, { processed, upserted: updated, skipped, errors });
  logger.info(`Wikipedia species ETL (${lang}) finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  // `SPECIES_WIKI_LANG=it pnpm species:wikipedia` runs the Italian-name pass;
  // the weekly chain calls both explicitly.
  const lang: WikiLang = process.env.SPECIES_WIKI_LANG === 'it' ? 'it' : 'en';
  runSpeciesWikipediaEtl(lang).catch((err) => {
    logger.error(`Wikipedia species ETL (${lang}) failed`, {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}