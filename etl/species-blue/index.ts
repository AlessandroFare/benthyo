/**
 * Species enrichment from species.blue's free public REST API.
 *
 * species.blue (https://species.blue) exposes its curated dive-species
 * catalogue as an open Supabase PostgREST endpoint — no key beyond the public
 * anon key its own web bundle ships. Measured 2026-11-27: 1,505 species keyed by
 * WoRMS AphiaID, 4,515 localised rows (en/es/fr) and 2,189 licensed photos. 676
 * of them match our species by scientific name, filling gaps no other free
 * source covers: **Italian and Spanish names** (435 / 438 missing), size and
 * depth ranges (641), IUCN status, and CC-BY photos (495).
 *
 * Deliberately NOT imported: the short/full descriptions. They are good prose,
 * but species.blue states no licence for its text, so we keep descriptions to
 * the licensed sources we already use (Wikipedia CC BY-SA, GBIF).
 *
 * Fill-when-empty and idempotent: a re-run only touches rows still missing
 * data, so it needs no tombstone or resume bookkeeping.
 *
 *   SPECIES_BLUE_API=https://…  SPECIES_BLUE_MAX=5000  pnpm species-blue
 */

import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { getSupabase } from '../shared/supabase';
import { isMainModule } from '../shared/cli';

const API = process.env.SPECIES_BLUE_API ?? 'https://skfqeznlqqprmvamwyrf.supabase.co/rest/v1';
/** Public anon key (ships in species.blue's own client bundle). */
const KEY =
  process.env.SPECIES_BLUE_KEY ??
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNrZnFlem5scXFwcm12YW13eXJmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODMyNjcyNzAsImV4cCI6MjA5ODg0MzI3MH0.qhhnHOfnPSh6YU24vpHNZw0nAwuHce6MgFrVVWA0YD4';
const MAX_PER_RUN = Number(process.env.SPECIES_BLUE_MAX ?? 5000);
const USER_AGENT = process.env.SPECIES_BLUE_USER_AGENT ?? 'Benthyo/1.0 (+https://benthyo.com)';

/** IUCN codes accepted by our conservation_status enum. */
const CONSERVATION = new Set(['LC', 'NT', 'VU', 'EN', 'CR', 'DD', 'NE']);

interface BlueSpecies {
  id: string;
  scientific_name: string;
  size_max_cm: number | null;
  depth_min_m: number | null;
  depth_max_m: number | null;
  conservation_status: string | null;
}
interface BlueTranslation {
  species_id: string;
  language: string;
  common_name: string | null;
}
interface BluePhoto {
  species_id: string;
  url: string;
  credit: string | null;
  is_primary: boolean | null;
  display_order: number | null;
}

/**
 * Pull a CC licence out of a credit like "© X / iNaturalist (CC BY)". Returns
 * null when the credit names no redistributable licence, so unlicensed photos
 * are never imported.
 */
export function licenseFromCredit(credit: string | null): string | null {
  const m = (credit ?? '').match(/\((CC[^)]*)\)/i);
  return m ? m[1].trim() : null;
}

export interface BlueEnrichment {
  common_name?: string;
  common_name_it?: string;
  common_name_es?: string;
  typical_length_cm?: number;
  min_depth_m?: number;
  max_depth_m?: number;
  conservation_status?: string;
  image_url?: string;
  image_license?: string;
  image_source?: string;
  image_attribution?: string;
}

/** The best photo for a species: primary first, else lowest display order. */
export function pickPhoto(
  photos: BluePhoto[],
): { url: string; license: string; credit: string } | null {
  const ranked = [...photos]
    .map((p) => ({ ...p, license: licenseFromCredit(p.credit) }))
    .filter((p): p is BluePhoto & { license: string } => Boolean(p.url && p.license))
    .sort(
      (a, b) =>
        Number(Boolean(b.is_primary)) - Number(Boolean(a.is_primary)) ||
        (a.display_order ?? 0) - (b.display_order ?? 0),
    );
  const best = ranked[0];
  return best ? { url: best.url, license: best.license.toUpperCase(), credit: best.credit ?? '' } : null;
}

/**
 * Fields to write for one row, given what species.blue has and what the row is
 * missing. Exported so the fill-when-empty rules are unit-tested without a DB.
 */
export function buildUpdate(
  row: {
    common_name: string | null;
    common_name_it: string | null;
    common_name_es: string | null;
    image_url: string | null;
    min_depth_m: number | null;
    max_depth_m: number | null;
    typical_length_cm: number | null;
    conservation_status: string | null;
  },
  blue: {
    names: { en: string | null; it: string | null; es: string | null };
    species: BlueSpecies;
    photo: { url: string; license: string; credit: string } | null;
  },
): BlueEnrichment {
  const u: BlueEnrichment = {};
  if (!row.common_name && blue.names.en) u.common_name = blue.names.en;
  if (!row.common_name_it && blue.names.it) u.common_name_it = blue.names.it;
  if (!row.common_name_es && blue.names.es) u.common_name_es = blue.names.es;
  if (row.typical_length_cm == null && blue.species.size_max_cm != null)
    u.typical_length_cm = blue.species.size_max_cm;
  if (row.min_depth_m == null && blue.species.depth_min_m != null)
    u.min_depth_m = blue.species.depth_min_m;
  if (row.max_depth_m == null && blue.species.depth_max_m != null)
    u.max_depth_m = blue.species.depth_max_m;
  const cs = (blue.species.conservation_status ?? '').toUpperCase();
  if (!row.conservation_status && CONSERVATION.has(cs)) u.conservation_status = cs;
  if (!row.image_url && blue.photo) {
    u.image_url = blue.photo.url;
    u.image_license = blue.photo.license;
    u.image_source = 'species.blue';
    u.image_attribution = blue.photo.credit;
  }
  return u;
}

async function fetchAll<T>(table: string, select: string): Promise<T[]> {
  const out: T[] = [];
  for (let from = 0; ; from += 1000) {
    const res = await fetch(`${API}/${table}?select=${select}&limit=1000&offset=${from}`, {
      headers: {
        apikey: KEY,
        Authorization: `Bearer ${KEY}`,
        Accept: 'application/json',
        'User-Agent': USER_AGENT,
      },
    });
    if (!res.ok) throw new Error(`${table}: HTTP ${res.status}`);
    const rows = (await res.json()) as T[];
    out.push(...rows);
    if (rows.length < 1000) break;
  }
  return out;
}

// ── API → lookup keyed by lower-case scientific name ─────────────────

interface BlueRecord {
  name: string;
  names: { en: string | null; it: string | null; es: string | null };
  species: BlueSpecies;
  photo: { url: string; license: string; credit: string } | null;
}

export async function loadBlueLookup(): Promise<Map<string, BlueRecord>> {
  const [species, translations, photos] = await Promise.all([
    fetchAll<BlueSpecies>(
      'species',
      'id,scientific_name,size_max_cm,depth_min_m,depth_max_m,conservation_status',
    ),
    fetchAll<BlueTranslation>('species_translations', 'species_id,language,common_name'),
    fetchAll<BluePhoto>('species_photos', 'species_id,url,credit,is_primary,display_order'),
  ]);

  const namesById = new Map<string, { en: string | null; it: string | null; es: string | null }>();
  for (const t of translations) {
    const value = (t.common_name ?? '').trim() || null;
    if (!value) continue;
    const cur = namesById.get(t.species_id) ?? { en: null, it: null, es: null };
    const lang = (t.language ?? '').toLowerCase();
    if (lang.startsWith('en') && !cur.en) cur.en = value;
    else if (lang.startsWith('it') && !cur.it) cur.it = value;
    else if (lang.startsWith('es') && !cur.es) cur.es = value;
    namesById.set(t.species_id, cur);
  }
  const photosById = new Map<string, BluePhoto[]>();
  for (const p of photos) {
    const list = photosById.get(p.species_id) ?? [];
    list.push(p);
    photosById.set(p.species_id, list);
  }

  const lookup = new Map<string, BlueRecord>();
  for (const s of species) {
    if (!s.scientific_name) continue;
    lookup.set(s.scientific_name.toLowerCase().trim(), {
      name: s.scientific_name,
      names: namesById.get(s.id) ?? { en: null, it: null, es: null },
      species: s,
      photo: pickPhoto(photosById.get(s.id) ?? []),
    });
  }
  return lookup;
}

const chunk = <T,>(arr: T[], size: number): T[][] => {
  const out: T[][] = [];
  for (let i = 0; i < arr.length; i += size) out.push(arr.slice(i, i + size));
  return out;
};

export async function runSpeciesBlueEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting species.blue enrichment (names/depth/size/IUCN/photos)');

  const lookup = await loadBlueLookup();
  logger.info(`species.blue: ${lookup.size} species loaded`);

  const supabase = getSupabase();
  const names = [...lookup.values()].map((r) => r.name);
  let processed = 0;
  let updated = 0;
  let namesFilled = 0;
  let imagesFilled = 0;
  const errors: string[] = [];

  outer: for (const nameChunk of chunk(names, 300)) {
    const { data: rows, error } = await supabase
      .from('species')
      .select(
        'id, scientific_name, common_name, common_name_it, common_name_es, image_url, min_depth_m, max_depth_m, typical_length_cm, conservation_status',
      )
      .is('deleted_at', null)
      .in('scientific_name', nameChunk);

    if (error) throw new Error(`Failed to load species: ${error.message}`);

    for (const row of rows ?? []) {
      if (processed >= MAX_PER_RUN) break outer;
      processed += 1;
      const blue = lookup.get(String(row.scientific_name).toLowerCase().trim());
      if (!blue) continue;

      const update = buildUpdate(row as never, blue);
      if (Object.keys(update).length === 0) continue;

      const { error: updateError } = await supabase.from('species').update(update).eq('id', row.id);
      if (updateError) {
        errors.push(`${row.scientific_name}: ${updateError.message}`);
        continue;
      }
      updated += 1;
      if (update.common_name || update.common_name_it || update.common_name_es) namesFilled += 1;
      if (update.image_url) imagesFilled += 1;
    }
  }

  logJobSummary('species-blue', { processed, upserted: updated, skipped: 0, errors });
  logger.info(
    `species-blue filled ${namesFilled} name sets and ${imagesFilled} images (${Date.now() - startedAt}ms)`,
  );
}

if (isMainModule(import.meta.url)) {
  runSpeciesBlueEtl().catch((err) => {
    logger.error('species-blue ETL failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
