/**
 * Regenerate `destinations.json` — the checked-in world destination list that
 * dive-map-vision rotates through.
 *
 * The list is generated once and reviewed, then committed. The vision ETL no
 * longer enumerates with the LLM on every run: a stable pool is what lets the
 * day-index window guarantee that every destination on Earth is reached over
 * successive nightly runs (and it saves ~15 LLM calls per run).
 *
 *   pnpm --filter @benthyo/etl exec tsx dive-map-vision/build-destinations.ts
 *   DIVE_MAP_DESTS_PER_REGION=40 tsx dive-map-vision/build-destinations.ts
 */
import '../shared/env';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { logger } from '../shared/logger';
import { GLOBAL_MARINE_REGIONS } from '../shared/marine-regions';
import { enumerateDestinations } from '../shared/destinations';

const MAX_PER_REGION = Number(process.env.DIVE_MAP_DESTS_PER_REGION ?? 30);
const OUT = path.join(path.dirname(fileURLToPath(import.meta.url)), 'destinations.json');

const seen = new Set<string>();
const destinations: Array<{ name: string; country: string; region: string }> = [];

for (const region of GLOBAL_MARINE_REGIONS) {
  let found: Array<{ name: string; country: string }> = [];
  try {
    found = await enumerateDestinations(region, MAX_PER_REGION);
  } catch (err) {
    logger.warn(`${region.name}: ${err instanceof Error ? err.message : String(err)}`);
  }
  let added = 0;
  for (const d of found) {
    const key = `${d.name.toLowerCase()}|${d.country.toLowerCase()}`;
    if (seen.has(key)) continue; // regions overlap (e.g. Galápagos) — keep the first
    seen.add(key);
    destinations.push({ name: d.name, country: d.country, region: region.name });
    added += 1;
  }
  logger.info(`${region.name}: +${added} (total ${destinations.length})`);
}

if (destinations.length < 50) {
  throw new Error(`Only ${destinations.length} destinations — refusing to overwrite the list.`);
}

fs.writeFileSync(
  OUT,
  `${JSON.stringify({ generatedAt: new Date().toISOString(), destinations }, null, 2)}\n`,
);
logger.info(`Wrote ${destinations.length} destinations to ${OUT}`);
