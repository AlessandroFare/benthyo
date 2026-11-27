/**
 * Dive Map Vision ETL — mine dive-site names out of dive maps found online.
 *
 * The most complete lists of dive sites are NOT in any database: they are in
 * the dive-shop maps that show up when you search "<place> dive sites" in an
 * image search — hand-drawn island maps with every named site around it
 * (e.g. the classic Malapascua maps with Gato Island, Monad Shoal, Lapus
 * Lapus, Ka Osting...). This ETL automates exactly what a human does:
 *
 *   1. DESTINATIONS — the checked-in world list (destinations.json, built once
 *      by build-destinations.ts and reviewed), or an explicit
 *      DIVE_MAP_DESTINATIONS override. A deterministic daily rotation walks the
 *      stable pool over successive nightly runs, so every destination on Earth
 *      is reached at bounded cost. (Without the file it falls back to
 *      LLM-enumeration per marine region, shared with dive-site-discovery.)
 *   2. IMAGE SEARCH — DuckDuckGo Images (free, no key; Tavily fallback) for
 *      "<destination> dive sites map"-style queries.
 *   3. VISION EXTRACTION — Groq Llama 4 Scout (free tier) reads each image;
 *      if it is a dive map, it returns the site names printed on it plus any
 *      extra hints (travel time, notable species like "thresher shark").
 *   4. VOTING — names are normalised and counted across all maps of the same
 *      destination. A name on 2+ independent maps is very likely real.
 *   5. VALIDATE + ENRICH — one text-LLM call per destination confirms the
 *      names are real dive sites (they came from OCR, so hallucination risk
 *      is low, but boat names / village names get filtered here) and adds
 *      type / difficulty / depth / description.
 *   6. GEOCODE — Nominatim, biased near the destination. Sites missing from
 *      OSM (most of them — that's the point of this ETL) are anchored near
 *      the destination with a small deterministic offset and marked
 *      coords_precision='destination_approx' so moderators can refine them.
 *
 * Discovered sites are stored unverified (verified=false, metadata.source =
 * 'dive_map_vision') with the evidence image URLs kept in metadata, so a
 * moderator can open the exact map the name came from.
 *
 * Requires GROQ_API_KEY (vision). OPENCODE_ZEN_API_KEY enables destination
 * enumeration + enrichment; without it, set DIVE_MAP_DESTINATIONS explicitly.
 *
 * Usage:
 *   DIVE_MAP_DESTINATIONS="Malapascua,Philippines;Dahab,Egypt" pnpm dive-map-vision
 *   DIVE_MAP_REGIONS=southeast_asia DIVE_MAP_MAX_DESTINATIONS=5 pnpm dive-map-vision
 */

import '../shared/env';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { z } from 'zod';
import { logger, logJobSummary } from '../shared/logger';
import { getSupabase, upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { generateJson, isLlmConfigured, llmLabel } from '../shared/llm';
import {
  extractJsonFromImage,
  isVisionConfigured,
  visionLabel,
  buildVisionProviderSchedule,
  type VisionProviderId,
} from '../shared/vision';
import { searchImages, type ImageSearchResult } from '../shared/image-search';
import { readMapLabels, terminateOcr } from '../shared/ocr-map';
import { geocode } from '../shared/geocode';
import {
  geographyPoint,
  normalizeAccessType,
  normalizeCountryCode,
  normalizeDifficulty,
  normalizeSiteType,
  slugify,
  uniqueSlug,
  type DiveSiteRow,
} from '../shared/dive-site-utils';
import { resolveRegions } from '../shared/marine-regions';
import {
  destinationsFromEnv,
  enumerateDestinations,
  type Destination,
} from '../shared/destinations';

// ── Config ──────────────────────────────────────────────────────────

/** Destinations processed per run (each costs image search + N vision calls). */
const MAX_DESTINATIONS = Number(process.env.DIVE_MAP_MAX_DESTINATIONS ?? 30);
/** Images analysed per destination (vision budget is the run's bottleneck). */
const IMAGES_PER_DEST = Number(process.env.DIVE_MAP_IMAGES_PER_DEST ?? 6);
/** Minimum cross-map votes to keep a site (2 = must repeat on two maps). */
const MIN_VOTES = Number(process.env.DIVE_MAP_MIN_VOTES ?? 2);
/** LLM-enumerated destinations per region (pre-rotation pool size). */
const DESTS_PER_REGION = Number(process.env.DIVE_MAP_DESTS_PER_REGION ?? 30);

const SEARCH_QUERIES = ['dive sites map', 'dive site map diving'];

// ── Vision schema: what we read off a dive map image ───────────────

export const MapExtractionSchema = z.object({
  is_dive_map: z.boolean(),
  location_label: z.string().nullable().optional(),
  sites: z
    .array(
      z.object({
        name: z.string(),
        travel_time_minutes: z.preprocess(
          (v) => {
            // Models often return "" for "no travel time"; treat it as null,
            // not as an invalid number that rejects the whole extraction.
            if (v == null || v === '') return null;
            const n = Number(v);
            return Number.isNaN(n) ? null : n;
          },
          z.number().nullable().optional(),
        ),
        depth_hint: z.string().nullable().optional(),
        notable_species: z.preprocess(
          (v) => {
            if (v == null) return v;
            if (Array.isArray(v)) return v;
            // Model sometimes returns a comma-separated string instead of array.
            if (typeof v === 'string') return v.split(',').map((s) => s.trim()).filter(Boolean);
            return [String(v)];
          },
          z.array(z.string()).nullable().optional(),
        ),
      }),
    )
    .default([]),
});

type MapExtraction = z.infer<typeof MapExtractionSchema>;

// ── Enrichment schema: validate + describe extracted names ─────────

function numOrNull() {
  return z.preprocess(
    (v: unknown) => {
      if (v == null || v === '') return null;
      const n = Number(v);
      return Number.isNaN(n) ? null : n;
    },
    z.number().nullable(),
  );
}

const EnrichmentSchema = z.object({
  sites: z.array(
    z.object({
      name: z.string(),
      is_real_dive_site: z.boolean(),
      site_type: z
        .enum(['reef', 'wall', 'wreck', 'cave', 'pinnacle', 'muck', 'drift', 'arch', 'artificial reef', 'sandy', 'swim-through', 'other'])
        .nullable(),
      difficulty: z
        .enum(['beginner', 'intermediate', 'advanced', 'technical'])
        .nullable(),
      depth_min: numOrNull(),
      depth_max: numOrNull(),
      access_type: z.enum(['shore', 'boat', 'liveaboard', 'both']).nullable(),
      description: z.string().nullable(),
    }),
  ),
});

type EnrichedSite = z.infer<typeof EnrichmentSchema>['sites'][number];

// ── Aggregation ─────────────────────────────────────────────────────

interface VotedSite {
  /** Canonical display name (the most common raw spelling). */
  name: string;
  /** Normalised key used for voting/dedup. */
  key: string;
  votes: number;
  travelTimeMinutes: number | null;
  depthHint: string | null;
  notableSpecies: string[];
  evidenceImages: string[];
  sourcePages: string[];
}

/** Normalise a site name for voting: case/punct/parenthetical-insensitive. */
export function normalizeSiteName(raw: string): string {
  return raw
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/\([^)]*\)/g, ' ') // drop "(10 min)" / "(shallow)" qualifiers
    .replace(/[^a-z0-9\s]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    // "LAPUS II" and "Lapus 2" are the same site on two different maps.
    .replace(/\biii\b/g, '3')
    .replace(/\bii\b/g, '2');
}

/**
 * Tidy a raw OCR label for DISPLAY. `normalizeSiteName` already makes two
 * spellings share a key, so the vote/merge step folds the variants — but the
 * name that gets written is a raw spelling, and the Malapascua set reached the
 * database as "Mandarin)" and "Calangaman IsTM".
 *
 * Removes what a printed dive map wraps around a name: the trademark mark OCR'd
 * as "TM", stray punctuation, a map's index number ("48- Jeannie's Glory"), the
 * legend code it prints beside every label ("59 Sweet Dreams S", "B Ebo'sreef
 * B"), and an annotation the OCR cut off ("Cantarel (eagle Ray Wall"). A leading
 * number with no separator is deliberately KEPT: "3 Pools" is a real Dahab site.
 */
export function cleanLabel(raw: string): string {
  let text = raw
    .replace(/[\u2018\u2019\u201B\u02BC\uFFFD]/g, "'") // curly apostrophes
    // "Calangaman IsTM" -> "Calangaman Is"; "WhitetipTM" -> "Whitetip".
    .replace(/([a-z.])TM\b/g, '$1')
    // "Paradise TM" -> "Paradise".
    .replace(/\s*\bTM\b\s*$/i, ' ')
    .replace(/^[\s\-.,;:\/|()\[\]{}"'\u2013\u2014]+/, '')
    .replace(/[\s\-.,;:\/|()\[\]{}"'\u2013\u2014]+$/, '')
    // A cut-off annotation: "Cantarel (eagle Ray Wall" -> "Cantarel".
    .replace(/\s*\([^)]*$/, '')
    .replace(/\s+/g, ' ')
    .trim();

  // A map index in front of the name: "48- Jeannie's Glory" (separator) or
  // "59 Sweet Dreams" (bare number, but only when a full name follows, so a
  // real numbered one-word site like "3 Pools" stays).
  text = text
    .replace(/^\d{1,3}\s*[.\-,)]\s+/, '')
    .replace(/^\d{1,3}\s+(?=\S+\s+\S)/, '')
    .trim();

  // The legend code a map prints beside every name: a trailing "Bs"/"Bss"/"S"
  // ("59 Sweet Dreams S"), then a leading single-letter marker ("A Napoleon
  // Reef", "I N Forest Bs").
  text = text.replace(/\s+(?:[Bb]s{0,2}|[Ss]s?)[.!]?$/i, '').trim();
  for (let i = 0; i < 3; i += 1) {
    const stripped = text.replace(/^[A-Za-z][.\-]?\s+(?=[A-Z])/, '').trim();
    if (stripped === text) break;
    text = stripped;
  }

  // "Lapus - Lapus" and "Lapus Lapus" are the same site; the key already folds
  // them, this just stops the dash reaching the app.
  return text.replace(/\s+[\u2013\u2014-]\s+/g, ' ').trim();
}

/** Words that indicate the label is not a dive site (village, boat, shop). */
const NAME_BLOCKLIST =
  /\b(dive (center|centre|shop|resort)|divers|beach resort|the village|airport|pier|harbou?r|jetty|town|village)\b/i;

function isPlausibleSiteName(name: string): boolean {
  const n = name.trim();
  if (n.length < 3 || n.length > 60) return false;
  if (NAME_BLOCKLIST.test(n)) return false;
  // Pure numbers or single generic words are noise.
  if (/^\d+$/.test(n)) return false;
  return true;
}

function aggregateVotes(
  extractions: Array<{ extraction: MapExtraction; image: ImageSearchResult }>,
): VotedSite[] {
  const byKey = new Map<string, VotedSite & { spellings: Map<string, number> }>();

  for (const { extraction, image } of extractions) {
    // Dedup names within a single map so one map = max one vote per site.
    const seenInThisMap = new Set<string>();
    for (const site of extraction.sites) {
      // Clean first: the tidied name is what gets written, and the key and the
      // plausibility check should judge the tidied form.
      const name = cleanLabel(site.name);
      if (!isPlausibleSiteName(name)) continue;
      const key = normalizeSiteName(name);
      if (!key || seenInThisMap.has(key)) continue;
      seenInThisMap.add(key);

      let entry = byKey.get(key);
      if (!entry) {
        entry = {
          name,
          key,
          votes: 0,
          travelTimeMinutes: null,
          depthHint: null,
          notableSpecies: [],
          evidenceImages: [],
          sourcePages: [],
          spellings: new Map(),
        };
        byKey.set(key, entry);
      }
      entry.votes += 1;
      entry.spellings.set(name, (entry.spellings.get(name) ?? 0) + 1);
      if (entry.travelTimeMinutes == null && site.travel_time_minutes != null) {
        entry.travelTimeMinutes = site.travel_time_minutes;
      }
      if (entry.depthHint == null && site.depth_hint) entry.depthHint = site.depth_hint;
      for (const sp of site.notable_species ?? []) {
        if (!entry.notableSpecies.includes(sp)) entry.notableSpecies.push(sp);
      }
      if (entry.evidenceImages.length < 3 && !entry.evidenceImages.includes(image.imageUrl)) {
        entry.evidenceImages.push(image.imageUrl);
      }
      if (image.sourceUrl && entry.sourcePages.length < 3 && !entry.sourcePages.includes(image.sourceUrl)) {
        entry.sourcePages.push(image.sourceUrl);
      }
    }
  }

  return [...byKey.values()].map((entry) => {
    // Pick the most frequent raw spelling as the canonical display name.
    let best = entry.name;
    let bestCount = 0;
    for (const [spelling, count] of entry.spellings) {
      if (count > bestCount) {
        best = spelling;
        bestCount = count;
      }
    }
    const { spellings: _spellings, ...rest } = entry;
    return { ...rest, name: titleCase(best) };
  });
}

function titleCase(name: string): string {
  // Maps are often ALL CAPS ("MONAD SHOAL") or all lowercase ("secret wall").
  const lower = name.toLowerCase();
  return lower
    .replace(/(^|[\s\-/])([a-z])/g, (_m, sep: string, ch: string) => sep + ch.toUpperCase())
    // "LAPUS II" reads as "Lapus Ii" once cased; the site is Lapus 2.
    .replace(/\bIii$/i, '3')
    .replace(/\bIi$/i, '2');
}

function editDistance(a: string, b: string): number {
  const prev = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i += 1) {
    let diagonal = prev[0];
    prev[0] = i;
    for (let j = 1; j <= b.length; j += 1) {
      const above = prev[j];
      prev[j] = Math.min(
        prev[j] + 1,
        prev[j - 1] + 1,
        diagonal + (a[i - 1] === b[j - 1] ? 0 : 1),
      );
      diagonal = above;
    }
  }
  return prev[b.length];
}

/**
 * Same site, different OCR: "Monad Sheol" / "Monad Shoal", "2 Bogtong Bato" /
 * "Bugtong Bato", "Wines Dona Marilyn" / "Dona Marilyn". Tokens must match per
 * word (one typo allowed from 4 letters), so "Deep Rock" never becomes "Deep
 * Slope". The shorter name wins, because extra tokens are usually OCR debris.
 */
function fuzzySameName(a: string, b: string): boolean {
  const [short, long] = a.split(' ').length <= b.split(' ').length ? [a, b] : [b, a];
  const shortTokens = short.split(' ');
  const longTokens = long.split(' ');
  // A single generic word ("reef", "wall") must not swallow every compound.
  if (!shortTokens.some((t) => t.length >= 3)) return false;

  const used = new Set<number>();
  for (const token of shortTokens) {
    const index = longTokens.findIndex((candidate, i) => {
      if (used.has(i)) return false;
      if (candidate === token) return true;
      // "gard" / "garden", "Dak" / "Dakit Dakit": OCR truncates the tail of a
      // word. The floor is low because map labels are short, but the longer
      // token must still be a real word (>= 4 chars).
      if (token.length >= 3 && candidate.length >= 4) {
        const shorter = token.length <= candidate.length ? token : candidate;
        const longer = token.length <= candidate.length ? candidate : token;
        if (longer.startsWith(shorter) && shorter.length / longer.length >= 0.4) return true;
      }
      // "Ka Osting" / "Ke Osting": the map labels swap a two-letter article.
      // Digits are excluded so "Lapus 1" never swallows "Lapus 2".
      if (token.length <= 2 && candidate.length <= 2) {
        return /^[a-z]+$/.test(token) && /^[a-z]+$/.test(candidate);
      }
      return token.length >= 4 && candidate.length >= 4 && editDistance(token, candidate) <= 1;
    });
    if (index === -1) return false;
    used.add(index);
  }
  return true;
}

function mergeFuzzyDuplicates(sites: VotedSite[]): VotedSite[] {
  // Longest name first, so the complete label is the host and a truncated
  // reading ("North Pe" for "North Point") folds into it rather than the other
  // way round: the host's key and name are what get written.
  const byLength = [...sites].sort((a, b) => {
    const tokens = b.key.split(' ').length - a.key.split(' ').length;
    return tokens !== 0 ? tokens : b.key.length - a.key.length;
  });
  const merged: VotedSite[] = [];

  for (const site of byLength) {
    const host = merged.find((m) => fuzzySameName(site.key, m.key));
    if (!host) {
      merged.push({ ...site, evidenceImages: [...site.evidenceImages], sourcePages: [...site.sourcePages] });
      continue;
    }
    host.votes += site.votes;
    if (host.travelTimeMinutes == null) host.travelTimeMinutes = site.travelTimeMinutes;
    if (!host.depthHint) host.depthHint = site.depthHint;
    for (const species of site.notableSpecies) {
      if (!host.notableSpecies.includes(species)) host.notableSpecies.push(species);
    }
    for (const url of site.evidenceImages) {
      if (host.evidenceImages.length < 3 && !host.evidenceImages.includes(url)) {
        host.evidenceImages.push(url);
      }
    }
    for (const url of site.sourcePages) {
      if (host.sourcePages.length < 3 && !host.sourcePages.includes(url)) host.sourcePages.push(url);
    }
  }

  return merged;
}

function distanceKm(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const rad = Math.PI / 180;
  const dLat = (lat2 - lat1) * rad;
  const dLng = (lng2 - lng1) * rad;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(lat1 * rad) * Math.cos(lat2 * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(a));
}

/**
 * Names OSM already knows as settlements or beaches around the destination.
 * Dive maps label those too, and OCR cannot tell a barangay from a reef — the
 * Malapascua map carries Bakhaw, Pasil, Bantigue next to Monad Shoal. A free
 * Overpass query removes them deterministically. Islands are deliberately NOT
 * queried: "Gato Island" is a dive site.
 */
async function fetchOsmPlaceNames(lat: number, lng: number): Promise<string[]> {
  const placeFilter = '[place~"^(city|town|village|hamlet|suburb|neighbourhood|quarter|borough|locality)$"]';
  const query =
    `[out:json][timeout:60];(` +
    `node(around:15000,${lat},${lng})${placeFilter};` +
    `node(around:15000,${lat},${lng})[natural=beach];` +
    `way(around:15000,${lat},${lng})[natural=beach];` +
    `);out tags;`;

  const endpoints = [
    process.env.OVERPASS_API_URL ?? 'https://overpass-api.de/api/interpreter',
    'https://overpass.osm.ch/api/interpreter',
  ];

  for (const endpoint of endpoints) {
    try {
      const response = await fetch(endpoint, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'User-Agent': 'benthyo-etl/1.0 (dive map OCR de-duplication)',
        },
        body: new URLSearchParams({ data: query }).toString(),
        signal: AbortSignal.timeout(90_000),
      });
      if (!response.ok) continue;
      const json = (await response.json()) as {
        elements?: Array<{ tags?: { name?: string; 'name:en'?: string } }>;
      };
      const names: string[] = [];
      for (const element of json.elements ?? []) {
        for (const name of [element.tags?.name, element.tags?.['name:en']]) {
          if (name) names.push(normalizeSiteName(name));
        }
      }
      return names;
    } catch (err) {
      logger.warn(
        `OSM place lookup failed on ${endpoint}: ${err instanceof Error ? err.message : String(err)}`,
      );
    }
  }
  return [];
}

// ── Extraction ──────────────────────────────────────────────────────

/**
 * Dive maps are text: OCR reads them locally and for free. The VLM path stays
 * behind DIVE_MAP_OCR=false for maps whose labels are drawn as art.
 */
const USE_OCR = (process.env.DIVE_MAP_OCR ?? 'true') !== 'false';

async function extractSitesFromImage(
  image: ImageSearchResult,
  destination: Destination,
  preferredProviderId?: VisionProviderId,
): Promise<MapExtraction | null> {
  if (USE_OCR) {
    const labels = await readMapLabels(image.imageUrl);
    // A dive map labels a dozen sites; three readable labels is the floor for
    // "this image is a map" (a photo of a reef yields none).
    if (labels.length < 3) return null;
    const unique = [...new Map(labels.map((l) => [l.text.toLowerCase(), l])).values()];
    return {
      is_dive_map: true,
      location_label: null,
      sites: unique.map((label) => ({
        name: label.text,
        travel_time_minutes: null,
        depth_hint: null,
        notable_species: null,
      })),
    };
  }

  const place = destination.country
    ? `${destination.name}, ${destination.country}`
    : destination.name;
  return extractJsonFromImage(MapExtractionSchema, image.imageUrl, {
    system:
      'You read scuba-diving maps. Given an image, decide whether it is a dive-site map ' +
      '(a map, chart or infographic labelling named scuba dive sites) and transcribe EXACTLY ' +
      'the dive-site names printed on it. Do NOT invent names; only transcribe visible text. ' +
      'Exclude labels that are villages, beaches, dive shops, boats or roads. ' +
      'Respond with ONLY minified JSON matching: {"is_dive_map":boolean,' +
      '"location_label":string|null,"sites":[{"name":string,' +
      '"travel_time_minutes":number|null,"depth_hint":string|null,' +
      '"notable_species":string[]|null}]}',
    prompt:
      `This image came from a web search for dive sites at ${place}. ` +
      'If it is a dive map, transcribe every dive-site name on it (with travel time in minutes ' +
      'if printed, e.g. "(45 Min)", any depth text, and notable species drawn/named next to a ' +
      'site, e.g. a thresher shark icon). If it is not a dive map, return {"is_dive_map":false,' +
      '"location_label":null,"sites":[]}.',
    maxTokens: 1500,
  }, preferredProviderId);
}

// ── Validation + enrichment (text LLM) ──────────────────────────────

/** Groq rejects a single request that lists ~80 names (HTTP 413). */
const ENRICH_BATCH_SIZE = 25;

async function enrichSites(
  destination: Destination,
  sites: VotedSite[],
): Promise<Map<string, EnrichedSite>> {
  const out = new Map<string, EnrichedSite>();
  if (!isLlmConfigured() || sites.length === 0) return out;

  const place = destination.country
    ? `${destination.name}, ${destination.country}`
    : destination.name;

  for (let i = 0; i < sites.length; i += ENRICH_BATCH_SIZE) {
    const batch = sites.slice(i, i + ENRICH_BATCH_SIZE);
    try {
      const result = await generateJson(EnrichmentSchema, {
        system:
          'You are a scuba-diving domain expert. The user gives you dive-site names transcribed ' +
          'from published dive maps of a destination, so most are real. Mark is_real_dive_site ' +
          'false ONLY for entries that are clearly not dive sites (boats, villages, resorts, ' +
          'generic labels). Never invent numeric data: use null when unsure.',
        prompt:
          `These names were transcribed from dive maps of ${place}: ` +
          `${batch.map((s) => `"${s.name}"`).join(', ')}. ` +
          'Return EXACTLY ONE entry for every name above, repeating the name verbatim, and set ' +
          'is_real_dive_site to false when the name is a beach, village, resort, boat or other ' +
          'non-dive-site label. Add site_type, difficulty, typical min/max depth in metres, ' +
          'access (shore/boat/liveaboard) and a one-sentence description.',
        temperature: 0.2,
      });
      for (const site of result.sites as EnrichedSite[]) {
        out.set(normalizeSiteName(site.name), site);
      }
    } catch (err) {
      logger.warn(
        `Enrichment failed for ${place} (batch ${i / ENRICH_BATCH_SIZE + 1}): ${
          err instanceof Error ? err.message : String(err)
        }`,
      );
    }
  }
  return out;
}

// ── Geocoding with destination-anchored fallback ────────────────────

/** Small deterministic offset (< ~2.5 km) from a name hash, so fallback
 * sites don't all stack on the destination's exact point. */
export function deterministicOffset(name: string): { dlat: number; dlng: number } {
  let hash = 0;
  for (let i = 0; i < name.length; i += 1) {
    hash = (hash * 31 + name.charCodeAt(i)) | 0;
  }
  const a = ((hash & 0xffff) / 0xffff - 0.5) * 0.04; // ±0.02° ≈ ±2.2 km
  const b = (((hash >>> 16) & 0xffff) / 0xffff - 0.5) * 0.04;
  return { dlat: a, dlng: b };
}

// ── Destination resolution with daily rotation ──────────────────────

/**
 * The checked-in world destination list (see build-destinations.ts). Reading it
 * instead of re-enumerating with the LLM every run is what makes the daily
 * rotation actually walk the whole planet: the pool is the same on Monday and
 * on Friday, so the day-index window is guaranteed to advance through it.
 */
const DESTINATIONS_FILE = path.join(
  path.dirname(fileURLToPath(import.meta.url)),
  'destinations.json',
);

interface StoredDestinations {
  generatedAt: string;
  destinations: Array<Destination & { region: string }>;
}

function loadStoredDestinations(): StoredDestinations | null {
  try {
    const raw = JSON.parse(fs.readFileSync(DESTINATIONS_FILE, 'utf-8')) as StoredDestinations;
    return Array.isArray(raw.destinations) && raw.destinations.length > 0 ? raw : null;
  } catch {
    return null;
  }
}

/** Take the `size`-wide window that today's day index opens on a stable pool. */
function rotate(pool: Destination[], size: number): Destination[] {
  if (pool.length <= size) return pool;
  const start = (Math.floor(Date.now() / 86_400_000) * size) % pool.length;
  const window: Destination[] = [];
  for (let i = 0; i < size; i += 1) window.push(pool[(start + i) % pool.length]);
  return window;
}

async function resolveDestinations(errors: string[]): Promise<Destination[]> {
  const explicit = destinationsFromEnv('DIVE_MAP_DESTINATIONS');
  if (explicit) return explicit.slice(0, MAX_DESTINATIONS);

  const stored = loadStoredDestinations();
  if (stored) {
    const regions = new Set(resolveRegions('DIVE_MAP_REGIONS').map((r) => r.name));
    const pool = stored.destinations.filter((d) => regions.has(d.region));
    logger.info(
      `Destinations: ${pool.length} in scope from ${path.basename(DESTINATIONS_FILE)} ` +
        `(generated ${stored.generatedAt.slice(0, 10)})`,
    );
    return rotate(pool, MAX_DESTINATIONS);
  }

  if (!isLlmConfigured()) {
    logger.warn(
      'No DIVE_MAP_DESTINATIONS, no destinations.json and no LLM API key — cannot enumerate destinations.',
    );
    return [];
  }

  const regions = resolveRegions('DIVE_MAP_REGIONS');
  const pool: Destination[] = [];
  for (const region of regions) {
    try {
      pool.push(...(await enumerateDestinations(region, DESTS_PER_REGION)));
    } catch (err) {
      errors.push(
        `enumerateDestinations(${region.name}): ${err instanceof Error ? err.message : String(err)}`,
      );
    }
  }
  return rotate(pool, MAX_DESTINATIONS);
}

// ── Main run ────────────────────────────────────────────────────────

/** Destinations processed in parallel. Shared HTTP limiters keep every provider inside its policy. */
const DEST_CONCURRENCY = 4;

interface DestinationResult {
  rows: DiveSiteRow[];
  candidates: number;
  skipped: number;
  errors: string[];
}

async function processDestination(
  dest: Destination,
  seenNames: Set<string>,
): Promise<DestinationResult> {
  const result: DestinationResult = { rows: [], candidates: 0, skipped: 0, errors: [] };
  const place = dest.country ? `${dest.name}, ${dest.country}` : dest.name;

  // Anchor: geocode the destination itself. Without an anchor we cannot
  // place fallback coordinates, so we skip the destination entirely.
  const anchor = await geocode(place);
  if (!anchor) {
    result.errors.push(`geocode anchor failed: ${place}`);
    return result;
  }
  const bias = {
    swlat: anchor.lat - 0.5,
    swlng: anchor.lng - 0.5,
    nelat: anchor.lat + 0.5,
    nelng: anchor.lng + 0.5,
  };

  // 1. Image search across query variants, dedup by URL.
  const images: ImageSearchResult[] = [];
  const seenUrls = new Set<string>();
  for (const suffix of SEARCH_QUERIES) {
    const found = await searchImages(`${place} ${suffix}`, IMAGES_PER_DEST);
    for (const img of found) {
      if (seenUrls.has(img.imageUrl)) continue;
      seenUrls.add(img.imageUrl);
      images.push(img);
    }
    if (images.length >= IMAGES_PER_DEST) break;
  }
  if (images.length === 0) {
    logger.warn(`No images found for ${place}`);
    return result;
  }

  // 2. Vision extraction — dispatched CONCURRENTLY across providers.
  // Each image gets a preferred provider from a weighted round-robin
  // (weights mirror measured sustainable throughput: Google 14, Groq 3,
  // OpenRouter 3, Mistral 1), so multiple providers work in parallel instead
  // of falling back serially through the same chain for every single image.
  const candidateImages = images.slice(0, IMAGES_PER_DEST);
  const providerSchedule = buildVisionProviderSchedule(candidateImages.length);
  const extractionResults = await Promise.all(
    candidateImages.map((image, i) =>
      extractSitesFromImage(image, dest, providerSchedule[i]).then((extraction) =>
        extraction?.is_dive_map && extraction.sites.length > 0
          ? { extraction, image }
          : null,
      ),
    ),
  );
  const extractions = extractionResults.filter(
    (r): r is { extraction: MapExtraction; image: ImageSearchResult } => r !== null,
  );
  logger.info(
    `${place}: ${extractions.length}/${Math.min(images.length, IMAGES_PER_DEST)} images were dive maps`,
  );
  if (extractions.length === 0) return result;

  // 3. Vote across maps, drop names already in the DB and OSM settlements.
  //    Cross-map agreement is the precision filter: a real site name repeats
  //    on the destination's maps, an OCR fragment or one-off misread does not.
  const osmPlaces = await fetchOsmPlaceNames(anchor.lat, anchor.lng);
  const voted = mergeFuzzyDuplicates(aggregateVotes(extractions))
    .filter((s) => !seenNames.has(s.key))
    .filter((s) => !osmPlaces.some((placeKey) => fuzzySameName(s.key, placeKey)));
  result.candidates = voted.length;
  if (voted.length === 0) return result;

  // 4. Validate + enrich via text LLM (skips gracefully when unconfigured).
  const enriched = await enrichSites(dest, voted);

  // 5. Geocode each site; fallback anchors near the destination.
  // The slug is assigned after the pool drains, so two concurrent destinations
  // cannot claim the same one.
  for (const site of voted) {
    const info = enriched.get(site.key);
    // Cross-map agreement is the main filter. A name seen on one map only is
    // kept when the domain model confirms it AND it is a full name (two words
    // or more) — never a lone OCR token like "Gas" or "Dat" that the model will
    // describe anyway. Enrichment can also REJECT a name it knows is no dive
    // site; it never confirms one into existence on its own.
    const confirmedSingle =
      info?.is_real_dive_site === true && site.name.split(' ').filter(Boolean).length >= 2;
    if (site.votes < MIN_VOTES && !confirmedSingle) {
      result.skipped += 1;
      continue;
    }
    if (info && !info.is_real_dive_site) {
      result.skipped += 1;
      continue;
    }

    let lat: number;
    let lng: number;
    let countryCode = anchor.countryCode;
    let coordsPrecision: 'geocoded' | 'destination_approx';
    const geo = await geocode(`${site.name}, ${place}`, bias);
    // Nominatim happily matches "Coral Garden" to another continent. A result
    // further than 150 km from the destination is a different place with the
    // same name, so the site keeps a destination-anchored point instead.
    if (geo && distanceKm(anchor.lat, anchor.lng, geo.lat, geo.lng) <= 150) {
      lat = geo.lat;
      lng = geo.lng;
      countryCode = geo.countryCode ?? countryCode;
      coordsPrecision = 'geocoded';
    } else {
      const off = deterministicOffset(site.key);
      lat = anchor.lat + off.dlat;
      lng = anchor.lng + off.dlng;
      coordsPrecision = 'destination_approx';
    }

    const hint = [info?.description, info?.site_type, dest.name].filter(Boolean).join(' ');
    result.rows.push({
      name: site.name,
      slug: '',
      description: info?.description ?? null,
      location: geographyPoint(lng, lat),
      country_code: normalizeCountryCode(countryCode ?? undefined),
      region: dest.name,
      depth_min: info?.depth_min ?? 0,
      depth_max: info?.depth_max ?? 30,
      difficulty: normalizeDifficulty(info?.difficulty ?? undefined, hint),
      site_type: normalizeSiteType(info?.site_type ?? 'other'),
      access_type: normalizeAccessType(info?.access_type ?? undefined, hint),
      verified: false,
      metadata: {
        source: 'dive_map_vision',
        destination: dest.name,
        destination_country: dest.country || null,
        map_votes: site.votes,
        maps_analyzed: extractions.length,
        coords_precision: coordsPrecision,
        travel_time_minutes: site.travelTimeMinutes,
        depth_hint: site.depthHint,
        notable_species: site.notableSpecies.length > 0 ? site.notableSpecies : null,
        evidence_images: site.evidenceImages,
        source_pages: site.sourcePages,
      },
    });
  }

  return result;
}

export async function runDiveMapVisionEtl(): Promise<void> {
  const startedAt = Date.now();
  logger.info('Starting dive map vision ETL (image search + vision extraction)');

  if (!USE_OCR && !isVisionConfigured()) {
    logger.warn(
      'Skipping dive-map-vision: OCR disabled (DIVE_MAP_OCR=false) and no vision provider set. ' +
        'Leave OCR on to read maps locally, or set GROQ_API_KEY for the VLM path.',
    );
    logJobSummary('dive-map-vision', { processed: 0, upserted: 0, skipped: 0, errors: [] });
    return;
  }
  logger.info(
    USE_OCR
      ? 'Extraction: local OCR (tesseract, free)'
      : `Extraction: ${visionLabel()}${isLlmConfigured() ? `, enrichment: ${llmLabel()}` : ''}`,
  );

  const errors: string[] = [];
  const destinations = await resolveDestinations(errors);
  if (destinations.length === 0) {
    logJobSummary('dive-map-vision', { processed: 0, upserted: 0, skipped: 0, errors });
    return;
  }
  logger.info(
    `Destinations this run: ${destinations.map((d) => d.name).join(', ')}`,
  );

  const dryRun = process.env.DIVE_MAP_DRY_RUN === '1';
  const existingSites = dryRun
    ? []
    : ((await getSupabase().from('dive_sites').select('slug, name')).data ?? []);
  const seenSlugs = new Set(existingSites.map((s) => s.slug as string));
  const seenNames = new Set(
    existingSites.map((s) => normalizeSiteName(s.name as string)),
  );
  logger.info(`Existing: ${seenSlugs.size} dive sites already in DB${dryRun ? ' (dry run: ignored)' : ''}`);

  // Destinations are independent; the shared HTTP limiters (Nominatim 1 req/s,
  // DuckDuckGo 1.5s) already serialize the calls that must be serialized, so a
  // small pool overlaps the slow parts without breaking any provider policy.
  const results: DestinationResult[] = new Array(destinations.length);
  let nextDestination = 0;
  await Promise.all(
    Array.from({ length: Math.min(DEST_CONCURRENCY, destinations.length) }, async () => {
      while (nextDestination < destinations.length) {
        const index = nextDestination++;
        results[index] = await processDestination(destinations[index], seenNames);
      }
    }),
  );

  const siteRows: DiveSiteRow[] = [];
  let candidatesTotal = 0;
  let skippedTotal = 0;
  for (const result of results) {
    candidatesTotal += result.candidates;
    skippedTotal += result.skipped;
    errors.push(...result.errors);
    for (const row of result.rows) {
      // Same site extracted from two destinations in this run — keep the first.
      const key = normalizeSiteName(row.name);
      if (seenNames.has(key)) {
        skippedTotal += 1;
        continue;
      }
      seenNames.add(key);
      row.slug = uniqueSlug(
        slugify(`${row.name}-${row.region}`),
        String(siteRows.length),
        seenSlugs,
      );
      siteRows.push(row);
    }
  }

  logger.info(`Candidates: ${candidatesTotal}, rows to upsert: ${siteRows.length}`);

  const approxCount = siteRows.filter(
    (r) => (r.metadata as { coords_precision?: string })?.coords_precision === 'destination_approx',
  ).length;
  logger.info(
    `Coordinates: ${siteRows.length - approxCount} geocoded, ${approxCount} destination-approx`,
  );

  if (siteRows.length === 0) {
    logJobSummary('dive-map-vision', {
      processed: candidatesTotal,
      upserted: 0,
      skipped: skippedTotal,
      errors,
    });
    logger.info('No new dive sites extracted from maps');
    return;
  }

  if (dryRun) {
    const outPath = path.join(process.cwd(), 'dive-map-vision-dry-run.jsonl');
    fs.writeFileSync(outPath, siteRows.map((r) => JSON.stringify(r)).join('\n') + '\n');
    logger.info(`Dry run — wrote ${siteRows.length} rows to ${outPath} (nothing upserted)`);
    logJobSummary('dive-map-vision', {
      processed: candidatesTotal,
      upserted: 0,
      skipped: skippedTotal,
      errors,
    });
    return;
  }

  const result = await upsertBatch(
    'dive_sites',
    siteRows as unknown as Record<string, unknown>[],
    'slug',
  );

  logJobSummary('dive-map-vision', {
    processed: candidatesTotal,
    upserted: result.upserted,
    skipped: result.skipped + skippedTotal,
    errors: [...errors, ...result.errors],
  });

  logger.info(`Dive map vision ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runDiveMapVisionEtl()
    .catch((err) => {
      logger.error('Dive map vision ETL failed', {
        error: err instanceof Error ? err.message : String(err),
      });
      process.exit(1);
    })
    // The OCR worker holds the event loop open; without this the script hangs
    // after "finished".
    .finally(() => terminateOcr());
}
