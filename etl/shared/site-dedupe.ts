/**
 * Shared dive-site catalogue helpers.
 *
 * Both competitor importers (scubaspot, dive.site) arrive with names and
 * coordinates but no ids in our system, so they compare every candidate
 * against the live catalogue: same normalised name within 2 km means the site
 * already exists. The same index also drops duplicates inside one payload.
 */
import { getSupabase } from './supabase';
import { haversineMeters } from './dive-site-dedup';

/**
 * Name comparison form: case, accents and punctuation do not distinguish sites.
 *
 * Deliberately simpler than the clustering normalizer in `dive-site-dedup.ts`
 * (which also drops noise tokens like "the"/"wreck"): for import dedupe we must
 * stay conservative, so "The Old Wreck" and "Old Wreck" do not merge unless
 * they are also within 2 km.
 */
export function normalizeSiteName(name: string): string {
  return name
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

/** Decode the HTML entities the source pages leave in titles (Joe&#039;s Cave). */
export function decodeHtmlEntities(value: string): string {
  return value
    .replace(/&#(\d+);/g, (_, d) => String.fromCodePoint(Number(d)))
    .replace(/&#x([0-9a-f]+);/gi, (_, h) => String.fromCodePoint(parseInt(h, 16)))
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&nbsp;/g, ' ');
}

/** Obvious non-sites: scubaspot's payload carries a literal "Test". */
export function isJunkName(name: string): boolean {
  return /^(test|test site|new site|untitled|n\/a|na|null|undefined)$/i.test(name.trim());
}

/** A name-only site type guess; the source has no type field. */
export function guessSiteType(name: string): string {
  const n = name.toLowerCase();
  if (n.includes('wreck') || n.includes('relitto') || n.includes('epave')) return 'wreck';
  if (n.includes('wall') || n.includes('drop-off') || n.includes('dropoff')) return 'wall';
  if (n.includes('cave') || n.includes('cavern') || n.includes('grotto') || n.includes('grotta')) return 'cave';
  if (n.includes('pinnacle') || n.includes('seamount')) return 'pinnacle';
  if (n.includes('muck')) return 'muck';
  if (n.includes('reef') || n.includes('coral')) return 'reef';
  return 'other';
}

/** PostgREST returns `geography` as EWKB hex; read the little-endian doubles. */
export function decodeEwkbPoint(hex: string): { lat: number; lng: number } | null {
  const b = Buffer.from(hex, 'hex');
  if (b.length < 21 || b[0] !== 1) return null;
  const type = b.readUInt32LE(1);
  const offset = (type & 0x20000000) !== 0 ? 9 : 5;
  return { lng: b.readDoubleLE(offset), lat: b.readDoubleLE(offset + 8) };
}

interface ExistingSite {
  norm: string;
  lat: number;
  lng: number;
}

export class NearbyNames {
  private cells = new Map<string, ExistingSite[]>();
  private count = 0;
  constructor(private readonly radiusM = 2000, private readonly cell = 0.01) {}

  get size(): number {
    return this.count;
  }

  private keys(lat: number, lng: number): string[] {
    const keys: string[] = [];
    for (let dy = -2; dy <= 2; dy++) {
      for (let dx = -2; dx <= 2; dx++) {
        keys.push(`${Math.floor(lat / this.cell) + dy},${Math.floor(lng / this.cell) + dx}`);
      }
    }
    return keys;
  }

  add(name: string, lat: number, lng: number): void {
    const norm = normalizeSiteName(name);
    this.count += 1;
    const key = `${Math.floor(lat / this.cell)},${Math.floor(lng / this.cell)}`;
    const bucket = this.cells.get(key);
    if (bucket) bucket.push({ norm, lat, lng });
    else this.cells.set(key, [{ norm, lat, lng }]);
  }

  /** Same name within the radius (existing catalogue, or earlier in this run). */
  has(name: string, lat: number, lng: number): boolean {
    const norm = normalizeSiteName(name);
    for (const key of this.keys(lat, lng)) {
      const bucket = this.cells.get(key);
      if (!bucket) continue;
      for (const e of bucket) {
        if (e.norm === norm && haversineMeters(lat, lng, e.lat, e.lng) <= this.radiusM) return true;
      }
    }
    return false;
  }
}

/**
 * Load the catalogue index for import dedupe.
 *
 * `index` holds live rows only (deleted rows must not block a genuine new site).
 * `slugs` holds every row, deleted included: a soft-deleted row still owns its
 * slug, so reusing it makes the upsert land on the deleted row and stay hidden —
 * which is why a few sites kept coming back as "new" on every run.
 */
export async function loadExistingSiteIndex(): Promise<{ index: NearbyNames; slugs: Set<string> }> {
  return loadNameIndex('dive_sites');
}

/**
 * The same index over `operators`: an OSM dive centre and a Scubaspot one with
 * the same name within 2 km are the same business, so the importer skips it
 * instead of listing the same boat twice.
 */
export async function loadExistingOperatorIndex(): Promise<{
  index: NearbyNames;
  slugs: Set<string>;
}> {
  return loadNameIndex('operators');
}

async function loadNameIndex(table: string): Promise<{ index: NearbyNames; slugs: Set<string> }> {
  const index = new NearbyNames();
  const slugs = new Set<string>();
  const supabase = getSupabase();
  const PAGE = 1000;
  for (let from = 0; ; from += PAGE) {
    const { data, error } = await supabase
      .from(table)
      .select('name,slug,location,deleted_at')
      .range(from, from + PAGE - 1);
    if (error) throw error;
    if (!data?.length) break;
    for (const row of data as Array<{
      name: string;
      slug: string;
      location: string;
      deleted_at: string | null;
    }>) {
      slugs.add(row.slug);
      if (row.deleted_at) continue;
      const pt = decodeEwkbPoint(row.location);
      if (pt) index.add(row.name, pt.lat, pt.lng);
    }
    if (data.length < PAGE) break;
  }
  return { index, slugs };
}