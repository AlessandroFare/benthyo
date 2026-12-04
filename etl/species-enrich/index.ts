/**
 * Species enrichment from two free, structured, no-key APIs.
 *
 * After WoRMS/FishBase/Wikipedia the catalogue still had big holes (measured
 * 2026-11-27 on 7,311 species): 1,616 descriptions, 1,220 English common names,
 * 159 Italian/Spanish names, 211 images. This step fills them from:
 *
 *   - iNaturalist taxa API — one call returns the taxon id, the common names in
 *     every locale (`names`, e.g. it=Squalo grigio, es=Tiburón aleta de cartón),
 *     and a default photo. Only CC0 / CC-BY / CC-BY-SA photos are kept: iNat's
 *     default is often CC-BY-NC or all-rights-reserved, which a commercial site
 *     may not redistribute.
 *   - GBIF species API — the usage key plus `vernacularNames` (eng/ita/spa) and
 *     `descriptions` (GBIF aggregates FishBase/WoRMS text, so this covers many
 *     species that have no English Wikipedia article).
 *
 * Everything is fill-when-empty: an existing name, description or image is
 * never overwritten. Each row is tombstoned in `metadata.species_enrich` only
 * after both lookups completed (a network failure is retried on the next run),
 * so the run is resumable and never re-processes the same row. Bounded by
 * SPECIES_ENRICH_MAX per run.
 *
 * The GBIF usage key and the iNaturalist taxon id the lookups resolve are
 * persisted too: they unlock photos, maps and cross-source joins, and until
 * 2026-12-04 they were thrown away.
 *
 * Licensing: text from Wikipedia (used only as the iNat summary fallback) is
 * CC BY-SA and iNat/GBIF photo licences are stored per row in image_license /
 * image_attribution, so the app can attribute each one.
 */

import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { RateLimiter } from '../shared/rate-limiter';
import { getSupabase } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

const INAT_API = process.env.INAT_API_BASE ?? 'https://api.inaturalist.org/v1';
const GBIF_API = process.env.GBIF_API_BASE ?? 'https://api.gbif.org/v1';
const MAX_PER_RUN = Number(process.env.SPECIES_ENRICH_MAX ?? 1500);
const PAGE_SIZE = 200;
const USER_AGENT =
  process.env.SPECIES_ENRICH_USER_AGENT ?? 'Benthyo/1.0 (https://benthyo.com; contact@benthyo.com)';

// iNaturalist tolerates ~1 req/s; GBIF is far more generous.
const inatLimiter = new RateLimiter({ minIntervalMs: 1100, maxRetries: 2 });
const gbifLimiter = new RateLimiter({ minIntervalMs: 200, maxRetries: 2 });

/** Photo licences a commercial site may redistribute. NC/ND/ARR are rejected. */
const SAFE_IMAGE_LICENSES = new Set(['cc0', 'cc-by', 'cc-by-sa']);

interface InatName {
  locale?: string;
  name?: string;
}
interface InatPhoto {
  medium_url?: string;
  url?: string;
  square_url?: string;
  license_code?: string | null;
  attribution?: string;
}
interface InatTaxon {
  id: number;
  name: string;
  rank?: string;
  preferred_common_name?: string;
  names?: InatName[];
  default_photo?: InatPhoto | null;
}

export interface LocalizedNames {
  en: string | null;
  it: string | null;
  es: string | null;
}

/** First non-empty name whose locale starts with one of the prefixes. */
function nameByLocale(names: InatName[] | undefined, prefixes: string[]): string | null {
  for (const n of names ?? []) {
    const locale = (n.locale ?? '').toLowerCase();
    const value = (n.name ?? '').trim();
    if (value && prefixes.some((p) => locale === p || locale.startsWith(`${p}-`))) return value;
  }
  return null;
}

/** English / Italian / Spanish names from an iNaturalist `names` array. */
export function parseInatNames(taxon: InatTaxon | null | undefined): LocalizedNames {
  if (!taxon) return { en: null, it: null, es: null };
  return {
    en: nameByLocale(taxon.names, ['en']) ?? preferredEnglish(taxon),
    it: nameByLocale(taxon.names, ['it']),
    es: nameByLocale(taxon.names, ['es']),
  };
}

/**
 * `preferred_common_name` is whatever name iNat displays; for a taxon with no
 * English one that is the first it has, which is often Italian (Asterozoa ->
 * "Stelle di mare e ofiure"). It counts as English only when it is not one of
 * the other locale names.
 */
function preferredEnglish(taxon: InatTaxon): string | null {
  const preferred = (taxon.preferred_common_name ?? '').trim();
  if (!preferred) return null;
  const isOtherLocale = (taxon.names ?? []).some(
    (n) => !(n.locale ?? '').toLowerCase().startsWith('en') && (n.name ?? '').trim() === preferred,
  );
  return isOtherLocale ? null : preferred;
}

/** A redistributable image, or null when the licence is not safe. */
export function pickLicensedPhoto(
  photo: InatPhoto | null | undefined,
): { url: string; license: string; attribution: string } | null {
  if (!photo) return null;
  const license = (photo.license_code ?? '').toLowerCase();
  if (!SAFE_IMAGE_LICENSES.has(license)) return null;
  const url = photo.medium_url ?? photo.url ?? photo.square_url;
  if (!url) return null;
  return { url, license, attribution: photo.attribution ?? '' };
}

/** Strip the handful of HTML tags Wikipedia/iNat summaries carry. */
export function stripHtml(text: string): string {
  return text
    .replace(/<[^>]+>/g, '')
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&nbsp;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

interface GbifDescription {
  description?: string;
  language?: string;
  type?: string;
}

/** Morphometrics / citation fragments GBIF carries that are not descriptions. */
const BOILERPLATE =
  /^(references?|remarks?|material examined|associated|specimens?|literature|notes?|diagnosis|measurements?|synonymy|type material)\b/i;

/** The most usable GBIF description: English-ish, 60–800 chars, no boilerplate. */
export function pickGbifDescription(results: GbifDescription[] | undefined): string | null {
  const usable = (results ?? [])
    .map((d) => ({
      text: stripHtml(d.description ?? ''),
      lang: (d.language ?? '').toLowerCase(),
      type: (d.type ?? '').toLowerCase(),
    }))
    .filter(
      (d) =>
        d.text.length >= 60 &&
        d.text.length <= 800 &&
        /[a-z]/.test(d.text) &&
        !/^IUCN standard name/i.test(d.text) &&
        !BOILERPLATE.test(d.text) &&
        !/et al\./.test(d.text) &&
        !/^[A-Z][a-z]+ \(\d{4}\)/.test(d.text),
    )
    .sort((a, b) => {
      // Prefer a real description/biology text, then English.
      const rank = (t: string) => (t.includes('description') ? 2 : t.includes('biology') ? 1 : 0);
      return rank(b.type) - rank(a.type) || Number(b.lang.startsWith('en')) - Number(a.lang.startsWith('en'));
    });
  return usable[0]?.text ?? null;
}

/** "Pterois volitans (Linnaeus, 1758)" and "Pterois volitans" are one taxon. */
function binomial(name: string): string {
  return name.toLowerCase().trim().split(/\s+/).slice(0, 2).join(' ');
}

function exactMatch(taxon: InatTaxon | undefined, scientificName: string): InatTaxon | null {
  if (!taxon?.name) return null;
  return binomial(taxon.name) === binomial(scientificName) ? taxon : null;
}

async function fetchInatTaxon(scientificName: string): Promise<InatTaxon | null> {
  // Search the binomial only: iNat does not index the authorship, and a name
  // carrying "(Linnaeus, 1758)" used to return nothing.
  const url =
    `${INAT_API}/taxa?q=${encodeURIComponent(binomial(scientificName))}` +
    '&per_page=5&all_names=true&locale=en';
  const data = await inatLimiter.fetchJson<{ results?: InatTaxon[] }>(url, {
    headers: { 'User-Agent': USER_AGENT, Accept: 'application/json' },
  });
  for (const t of data.results ?? []) {
    const hit = exactMatch(t, scientificName);
    if (hit) return hit;
  }
  return null;
}

async function fetchGbif(scientificName: string): Promise<{
  key: number | null;
  en: string | null;
  it: string | null;
  es: string | null;
  description: string | null;
}> {
  const match = await gbifLimiter.fetchJson<{ usageKey?: number; matchType?: string }>(
    `${GBIF_API}/species/match?name=${encodeURIComponent(scientificName)}`,
    { headers: { 'User-Agent': USER_AGENT } },
  );
  if (!match.usageKey || match.matchType === 'NONE') {
    return { key: null, en: null, it: null, es: null, description: null };
  }
  const key = match.usageKey;

  const [vn, desc] = await Promise.all([
    gbifLimiter
      .fetchJson<{ results?: Array<{ vernacularName?: string; language?: string }> }>(
        `${GBIF_API}/species/${key}/vernacularNames?limit=200`,
        { headers: { 'User-Agent': USER_AGENT } },
      )
      .catch(() => ({ results: [] })),
    gbifLimiter
      .fetchJson<{ results?: GbifDescription[] }>(`${GBIF_API}/species/${key}/descriptions?limit=10`, {
        headers: { 'User-Agent': USER_AGENT },
      })
      .catch(() => ({ results: [] })),
  ]);

  const pick = (lang: string) =>
    (vn.results ?? []).find((v) => v.language === lang && (v.vernacularName ?? '').trim())
      ?.vernacularName?.trim() ?? null;

  return {
    key,
    en: pick('eng'),
    it: pick('ita'),
    es: pick('spa'),
    description: pickGbifDescription(desc.results),
  };
}

// IUCN is deliberately not filled here. GBIF's species endpoint carries no
// `iucnRedListCategory`; the occurrence endpoint does, but it is per-record and
// stale (Chelonia mydas comes back LC while the Red List says EN, and synonym
// keys return no occurrences). FishBase is CC BY-NC and the Red List API needs
// a licence, so an empty status is the honest state until a licensed source.

export async function runSpeciesEnrichEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting species enrichment (iNaturalist names/photos + GBIF names/descriptions)');

  const supabase = getSupabase();
  let processed = 0;
  let updated = 0;
  let namesFilled = 0;
  let descFilled = 0;
  let imagesFilled = 0;
  let keysFilled = 0;
  let skipped = 0;
  const errors: string[] = [];

  while (processed < MAX_PER_RUN) {
    // Re-select the first page of untried rows each pass; marking a row tried
    // removes it from the next page, so no offset bookkeeping is needed.
    const { data: rows, error } = await supabase
      .from('species')
      .select(
        'id, scientific_name, common_name, common_name_it, common_name_es, description, image_url, gbif_taxon_key, inat_taxon_id, metadata',
      )
      .filter('metadata->species_enrich', 'is', null)
      .order('id')
      .limit(Math.min(PAGE_SIZE, MAX_PER_RUN - processed));

    if (error) throw new Error(`Failed to load species: ${error.message}`);
    if (!rows || rows.length === 0) break;

    for (const row of rows) {
      processed += 1;
      const sci = row.scientific_name as string;
      const update: Record<string, unknown> = {};
      let gotName = false;
      let gotDesc = false;
      let gotImage = false;
      let gotKey = false;

      let taxon: InatTaxon | null;
      let gbif: Awaited<ReturnType<typeof fetchGbif>>;
      try {
        taxon = await fetchInatTaxon(sci);
        gbif = await fetchGbif(sci);
      } catch (err) {
        // A failed lookup is not a miss: leave the row untombstoned so the
        // next run retries it instead of burying the gap forever.
        errors.push(`${sci}: ${err instanceof Error ? err.message : String(err)}`);
        skipped += 1;
        continue;
      }
      const inatNames = parseInatNames(taxon);

      const en = (row.common_name as string | null) || inatNames.en || gbif.en;
      const it = (row.common_name_it as string | null) || inatNames.it || gbif.it;
      const es = (row.common_name_es as string | null) || inatNames.es || gbif.es;
      if (!row.common_name && en) { update.common_name = en; gotName = true; }
      if (!row.common_name_it && it) { update.common_name_it = it; gotName = true; }
      if (!row.common_name_es && es) { update.common_name_es = es; gotName = true; }

      // The lookups already resolved both ids; persist them so photos, maps
      // and cross-source joins can use them.
      if (!(row.inat_taxon_id as number | null) && taxon) {
        update.inat_taxon_id = taxon.id;
        gotKey = true;
      }
      if (!(row.gbif_taxon_key as number | null) && gbif.key) {
        update.gbif_taxon_key = gbif.key;
        gotKey = true;
      }

      const description = (row.description as string | null) || '';
      if (!description.trim() && gbif.description) {
        update.description = gbif.description;
        gotDesc = true;
      }

      if (!row.image_url) {
        const photo = pickLicensedPhoto(taxon?.default_photo);
        if (photo) {
          update.image_url = photo.url;
          update.image_license = photo.license.toUpperCase();
          update.image_source = 'inaturalist';
          update.image_attribution = photo.attribution;
          gotImage = true;
        }
      }

      const metadata = {
        ...((row.metadata as Record<string, unknown> | null) ?? {}),
        species_enrich: {
          at: new Date().toISOString(),
          inat: Boolean(taxon),
          gbif: Boolean(gbif.key),
        },
      };

      // Always write the tombstone, even when nothing was filled.
      if (Object.keys(update).length === 0) {
        const { error: markError } = await supabase
          .from('species')
          .update({ metadata })
          .eq('id', row.id);
        if (markError) {
          errors.push(`${sci}: ${markError.message}`);
          skipped += 1;
        } else {
          skipped += 1;
        }
        continue;
      }

      const { error: updateError } = await supabase
        .from('species')
        .update({ ...update, metadata })
        .eq('id', row.id);

      if (updateError) {
        errors.push(`${sci}: ${updateError.message}`);
        skipped += 1;
      } else {
        updated += 1;
        if (gotName) namesFilled += 1;
        if (gotDesc) descFilled += 1;
        if (gotImage) imagesFilled += 1;
        if (gotKey) keysFilled += 1;
      }

      if (processed % 200 === 0) {
        logger.info(
          `species-enrich: ${processed} tried, ${namesFilled} names, ${descFilled} desc, ${imagesFilled} images, ${keysFilled} keys`,
        );
      }
    }
  }

  logJobSummary('species-enrich', {
    processed,
    upserted: updated,
    skipped,
    errors,
  });
  logger.info(
    `species-enrich filled ${namesFilled} name sets, ${descFilled} descriptions, ${imagesFilled} images, ${keysFilled} taxon keys`,
  );
  logger.info(`Species enrichment finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runSpeciesEnrichEtl().catch((err) => {
    logger.error('Species enrichment ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}