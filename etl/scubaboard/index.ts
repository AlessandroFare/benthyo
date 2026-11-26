/**
 * ScubaBoard dive-site import — the per-country KML map at
 * scubaboard.com/divesites/.
 *
 * The directory is drawn from `map/kml.php?area=<ISO2>`, one KML file per
 * country. Each placemark is just a name, a `styleUrl#style-<type>` and
 * coordinates — no depth. The file carries its own copyright notice:
 * "Copyright ScubaCenter Contributors, CC-BY-SA 2.0". We keep
 * `metadata.source = 'scubaboard'`, the attribution and the source URL, and
 * take facts only.
 *
 * Rows already in our catalogue (same normalised name within 2 km) are skipped.
 * Depth is not in the source, so every row keeps the 30 m fallback flagged as
 * an estimate (ADR-020).
 *
 * Usage:
 *   pnpm scubaboard
 *   SCUBABOARD_DRY_RUN=1 pnpm scubaboard
 *   SCUBABOARD_DATA=records.json pnpm scubaboard        # offline file
 *   SCUBABOARD_COUNTRIES=IT,GR,HR pnpm scubaboard       # subset
 */
import fs from 'node:fs';
import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { upsertBatch } from '../shared/supabase';
import { isMainModule } from '../shared/cli';
import { loadPlaceLookup } from '../shared/geo-boundaries';
import {
  geographyPoint,
  isBusinessName,
  slugify,
  uniqueSlug,
  type DiveSiteRow,
} from '../shared/dive-site-utils';
import { isJunkName, loadExistingSiteIndex } from '../shared/site-dedupe';

const SITE_URL = process.env.SCUBABOARD_URL ?? 'https://scubaboard.com/divesites';
const DATA_FILE = process.env.SCUBABOARD_DATA;
const DRY_RUN = process.env.SCUBABOARD_DRY_RUN === '1';
const LIMIT = Number(process.env.SCUBABOARD_LIMIT ?? Infinity);
const COUNTRIES = process.env.SCUBABOARD_COUNTRIES?.split(',').map((s) => s.trim().toUpperCase()).filter(Boolean);
const FALLBACK_DEPTH = 30;

export interface ScubaboardRecord {
  name: string;
  type: string;
  lat: number;
  lng: number;
  iso: string;
}

/** The KML style names map onto our site_type enum. */
export function typeFromStyle(style: string | undefined): string {
  const s = (style ?? '').toLowerCase();
  if (s.includes('wreck')) return 'wreck';
  if (s.includes('cave') || s.includes('cavern')) return 'cave';
  if (s.includes('wall')) return 'wall';
  if (s.includes('pinnacle')) return 'pinnacle';
  if (s.includes('reef')) return 'reef';
  if (s.includes('muck') || s.includes('sand')) return 'muck';
  return 'other';
}

/** Parse one country KML into records; the country's ISO is the file's area. */
export function parseKml(kml: string, iso: string): ScubaboardRecord[] {
  const out: ScubaboardRecord[] = [];
  for (const pm of kml.matchAll(/<Placemark[\s\S]*?<\/Placemark>/g)) {
    const block = pm[0];
    const name = (block.match(/<name>([\s\S]*?)<\/name>/)?.[1] ?? '')
      .replace(/<!\[CDATA\[|\]\]>/g, '')
      .replace(/&amp;/g, '&')
      .replace(/&quot;/g, '"')
      .replace(/&#0?39;|&apos;/g, "'")
      .trim();
    const style = block.match(/<styleUrl>#?([^<]+)<\/styleUrl>/)?.[1];
    const coord = block.match(/<coordinates>\s*([-\d.]+),([-\d.]+)/);
    if (!name || !coord) continue;
    const lng = Number(coord[1]);
    const lat = Number(coord[2]);
    if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) continue;
    out.push({ name, type: typeFromStyle(style), lat, lng, iso });
  }
  return out;
}

/** The country picker on the directory page (ISO2 values). */
export function parseCountryCodes(html: string): string[] {
  const start = html.indexOf('id="dsCountry"');
  const end = start >= 0 ? html.indexOf('</select>', start) : -1;
  const slice = start >= 0 && end > start ? html.slice(start, end) : html;
  const codes = [...slice.matchAll(/<option[^>]*value=["']?([A-Z]{2})["']?/g)].map((m) => m[1]);
  return [...new Set(codes)];
}

async function fetchRecords(): Promise<ScubaboardRecord[]> {
  if (DATA_FILE) return JSON.parse(fs.readFileSync(DATA_FILE, 'utf8')) as ScubaboardRecord[];
  const ua = process.env.SCUBABOARD_USER_AGENT ?? 'BenthyoBot/1.0 (+https://benthyo.com; contact@benthyo.com)';
  const delayMs = Number(process.env.SCUBABOARD_DELAY_MS ?? 3000);
  let codes = COUNTRIES;
  if (!codes) {
    const page = await fetch(`${SITE_URL}/`, { headers: { 'user-agent': ua } });
    if (!page.ok) throw new Error(`ScubaBoard directory: HTTP ${page.status}`);
    codes = parseCountryCodes(await page.text());
  }

  // The map WAF answers 403 once requests come faster than ~1 every 3 s
  // (a 250 ms sweep tripped it after ~25 files). Back off hard on 403/429.
  const fetchKml = async (iso: string): Promise<string | null> => {
    for (let attempt = 1; attempt <= 4; attempt++) {
      const res = await fetch(`${SITE_URL}/map/kml.php?area=${iso}`, { headers: { 'user-agent': ua } });
      if (res.ok) return res.text();
      if (res.status === 403 || res.status === 429) {
        await new Promise((r) => setTimeout(r, 15000 * attempt));
        continue;
      }
      throw new Error(`${iso}: HTTP ${res.status}`);
    }
    return null;
  };

  const records: ScubaboardRecord[] = [];
  const failed: string[] = [];
  for (const iso of codes) {
    try {
      const kml = await fetchKml(iso);
      if (kml == null) failed.push(`${iso}:gave-up`);
      else records.push(...parseKml(kml, iso));
    } catch (err) {
      failed.push(`${iso}:${err instanceof Error ? err.message : String(err)}`);
    }
    await new Promise((r) => setTimeout(r, delayMs));
  }
  logger.info(`ScubaBoard KML: ${records.length} placemarks from ${codes.length} countries`);
  if (failed.length) logger.warn(`ScubaBoard countries failed: ${failed.length}`, { failed: failed.slice(0, 10) });
  return records;
}

export async function runScubaboardEtl(): Promise<void> {
  const startedAt = Date.now();
  const records = await fetchRecords();
  logger.info(`Records: ${records.length}`);

  const { index, slugs } = await loadExistingSiteIndex();
  logger.info(`Existing catalogue: ${index.size} names, ${slugs.size} slugs`);

  const place = await loadPlaceLookup();
  const seen = new Set(slugs);
  const rows: DiveSiteRow[] = [];
  let skippedExisting = 0;
  let skippedJunk = 0;

  for (const record of records) {
    if (rows.length >= LIMIT) break;
    const name = (record.name ?? '').trim();
    if (!name || isJunkName(name) || isBusinessName(name)) { skippedJunk++; continue; }
    if (index.has(name, record.lat, record.lng)) { skippedExisting++; continue; }
    index.add(name, record.lat, record.lng);

    // 'OO' is the map's "other oceans" bucket, not a country code.
    const isoOk = /^[A-Z]{2}$/.test(record.iso) && record.iso !== 'OO';
    const admin = place(record.lat, record.lng);
    rows.push({
      name,
      slug: uniqueSlug(slugify(name), 'sb', seen),
      description: null,
      location: geographyPoint(record.lng, record.lat),
      country_code: isoOk ? record.iso : admin.countryCode,
      region: admin.admin1,
      depth_min: 0,
      depth_max: FALLBACK_DEPTH,
      difficulty: 'intermediate',
      site_type: record.type,
      access_type: 'boat',
      verified: false,
      metadata: {
        source: 'scubaboard',
        scubaboard_iso: record.iso,
        scubaboard_url: `${SITE_URL}/`,
        attribution: 'Data: ScubaCenter Contributors (CC-BY-SA 2.0)',
        source_type: record.type,
        depth_estimated: true,
        coords_precision: 'catalog',
        catalog_stub: true,
      },
    });
  }

  logger.info(`New sites: ${rows.length} (existing ${skippedExisting}, junk ${skippedJunk})`);

  if (DRY_RUN) {
    logger.info('Dry run: no rows written');
    logJobSummary('scubaboard', { processed: records.length, upserted: 0, skipped: skippedExisting, errors: [] });
    return;
  }
  const result = await upsertBatch('dive_sites', rows as unknown as Record<string, unknown>[], 'slug');
  logJobSummary('scubaboard', {
    processed: records.length,
    upserted: result.upserted,
    skipped: skippedExisting + skippedJunk + result.skipped,
    errors: result.errors,
  });
  logger.info(`ScubaBoard ETL finished in ${Date.now() - startedAt}ms`);
}

if (isMainModule(import.meta.url)) {
  runScubaboardEtl().catch((err) => {
    logger.error('ScubaBoard ETL failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}
