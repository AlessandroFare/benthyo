import { logger } from './logger';

/**
 * The marine taxa the occurrence ETLs are allowed to import, by NAME.
 *
 * Names, never numbers. The previous hardcoded ids were wrong and pulled whole
 * non-marine clades into a dive catalog without a single error:
 *
 *   GBIF 11592253 "Elasmobranchii" -> Squamata      (lizards and snakes)
 *   GBIF 760      "Cephalopoda"    -> Arcellinida   (testate amoebae)
 *   GBIF 1065     "Echinodermata"  -> Gloeophyllales(bracket fungi)
 *   GBIF 756      "Crustacea"      -> Solifugae     (camel spiders)
 *   GBIF 204      "Actinopterygii" -> indexed with 0 occurrences (no fish at all)
 *   iNat 47119    "Mammalia"       -> Arachnida     (spiders, scorpions, mites)
 *   iNat 47158    "Malacostraca"   -> Insecta       (every insect)
 *   iNat 505527   "Elasmobranchii" -> a single moth species
 *
 * So each name here is resolved to its current id from the source API at run
 * time and dropped with a warning if it resolves to nothing or has no records.
 * A stale id can no longer quietly import the wrong kingdom.
 *
 * Fish are listed by reef family: GBIF's Actinopterygii node is not indexed for
 * occurrences, while the families below carry millions and are what divers
 * actually see. Bivalvia and Malacostraca are mostly marine but include
 * freshwater members; they are kept because crabs, shrimp and shells are
 * dive-relevant and the occasional freshwater record is a small, flagged noise
 * rather than a whole wrong class.
 */
export const MARINE_TAXA: readonly string[] = [
  // Reef and pelagic fish families
  'Pomacentridae', 'Serranidae', 'Acanthuridae', 'Labridae', 'Scaridae',
  'Chaetodontidae', 'Pomacanthidae', 'Lutjanidae', 'Haemulidae', 'Balistidae',
  'Muraenidae', 'Scombridae', 'Carangidae', 'Sparidae', 'Syngnathidae',
  'Diodontidae', 'Tetraodontidae', 'Holocentridae',
  // Sharks and rays
  'Elasmobranchii',
  // Other marine life divers log
  'Cetacea', 'Cephalopoda', 'Echinodermata', 'Cnidaria', 'Nudibranchia',
  'Malacostraca', 'Bivalvia',
];

export interface ResolvedTaxon {
  name: string;
  /** Source id: GBIF usage key or iNaturalist taxon id. */
  id: number;
  /** Occurrences/observations the source reports for it, used to drop dead ids. */
  records: number;
}

const UA = 'BenthyoETL/1.0 (https://benthyo.com; marine taxa resolver)';

async function getJson(url: string): Promise<any> {
  const res = await fetch(url, {
    headers: { 'User-Agent': UA },
    signal: AbortSignal.timeout(30_000),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

async function resolveGbif(name: string): Promise<ResolvedTaxon | null> {
  let key: number | undefined = (await getJson(
    `https://api.gbif.org/v1/species/match?name=${encodeURIComponent(name)}`,
  ))?.usageKey;

  if (!key) {
    // /species/match rejects a few high ranks outright; fall back to a name
    // search inside Animalia and take the exact match.
    const search = await getJson(
      `https://api.gbif.org/v1/species/search?q=${encodeURIComponent(name)}&highertaxonKey=1&limit=10`,
    );
    const hit = (search?.results ?? []).find(
      (r: any) => r.canonicalName?.toLowerCase() === name.toLowerCase(),
    );
    key = hit?.key ?? hit?.nubKey;
  }
  if (!key) return null;

  const occ = await getJson(`https://api.gbif.org/v1/occurrence/search?taxonKey=${key}&limit=0`);
  return { name, id: key, records: occ?.count ?? 0 };
}

async function resolveInat(name: string): Promise<ResolvedTaxon | null> {
  const search = await getJson(
    `https://api.inaturalist.org/v1/taxa?q=${encodeURIComponent(name)}&per_page=10`,
  );
  const hit = (search?.results ?? []).find(
    (t: any) => t.name?.toLowerCase() === name.toLowerCase(),
  );
  if (!hit) return null;

  const obs = await getJson(
    `https://api.inaturalist.org/v1/observations?taxon_id=${hit.id}&quality_grade=research&per_page=0`,
  );
  return { name, id: hit.id, records: obs?.total_results ?? 0 };
}

async function resolveAll(
  source: string,
  resolve: (name: string) => Promise<ResolvedTaxon | null>,
): Promise<ResolvedTaxon[]> {
  const out: ResolvedTaxon[] = [];
  for (const name of MARINE_TAXA) {
    try {
      const taxon = await resolve(name);
      if (!taxon) {
        logger.warn(`marine-taxa ${source}: "${name}" did not resolve — dropped`);
      } else if (taxon.records === 0) {
        logger.warn(`marine-taxa ${source}: "${name}" -> id ${taxon.id} has 0 records — dropped`);
      } else {
        out.push(taxon);
      }
    } catch (err) {
      logger.warn(
        `marine-taxa ${source}: "${name}" lookup failed (${err instanceof Error ? err.message : String(err)}) — dropped`,
      );
    }
    await new Promise((r) => setTimeout(r, 150));
  }
  logger.info(`marine-taxa ${source}: resolved ${out.length}/${MARINE_TAXA.length} taxa`);
  return out;
}

/** GBIF usage keys for the marine taxa, verified to have occurrences. */
export function resolveGbifTaxa(): Promise<ResolvedTaxon[]> {
  return resolveAll('gbif', resolveGbif);
}

/** iNaturalist taxon ids for the marine taxa, verified to have observations. */
export function resolveInatTaxa(): Promise<ResolvedTaxon[]> {
  return resolveAll('inat', resolveInat);
}