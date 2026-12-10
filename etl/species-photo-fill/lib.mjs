// Pure helpers for species-photo-fill: licence and subject filters.

export const UA = 'BenthyoETL/1.0 (https://benthyo.com; contact@benthyo.com)';

const INAT_LICENCES = {
  cc0: 'CC0',
  'cc-by': 'CC BY',
  'cc-by-sa': 'CC BY-SA',
};

export function normaliseInatLicence(code) {
  return INAT_LICENCES[String(code ?? '').toLowerCase()] ?? null;
}

export function isOpenDataPhotoUrl(url) {
  try {
    return new URL(url).hostname === 'inaturalist-open-data.s3.amazonaws.com';
  } catch {
    return false;
  }
}

const MARINE_ICONIC = new Set([
  'Actinopterygii',
  'Anthozoa',
  'Bivalvia',
  'Cephalopoda',
  'Chlorophyta',
  'Cnidaria',
  'Ctenophora',
  'Echinodermata',
  'Gastropoda',
  'Malacostraca',
  'Mollusca',
  'Phaeophyceae',
  'Porifera',
  'Rhodophyta',
]);

export function isMarineObservation(obs) {
  if (obs?.depth != null && Number(obs.depth) > 0) return true;
  return MARINE_ICONIC.has(obs?.taxon?.iconic_taxon_name ?? '');
}

/**
 * Openverse title must carry the whole binomial: a two-word Latin name is
 * distinctive enough that title containment is a real subject match (unlike
 * English place names). Single-word names (genus-only rows) never match.
 */
export function openverseTitleMatches(scientificName, title) {
  const words = String(scientificName ?? '')
    .toLowerCase()
    .split(/[^a-z]+/)
    .filter((w) => w.length >= 3 && w !== 'spp');
  if (words.length < 2) return false;
  const haystack = String(title ?? '').toLowerCase();
  if (words[0] === words[1]) {
    // Tautonym (Chanos chanos): the title must say it twice.
    return haystack.split(words[0]).length - 1 >= 2;
  }
  return words.every((w) => haystack.includes(w));
}

/** Openverse licence code -> display label, commercial-safe only. */
export function openverseLicenceLabel(result) {
  const code = String(result?.license ?? '').toLowerCase();
  const version = result?.license_version ? ` ${result.license_version}` : '';
  if (code === 'cc0') return 'CC0';
  if (code === 'pdm') return 'PD';
  if (code === 'by') return `CC BY${version}`.trim();
  if (code === 'by-sa') return `CC BY-SA${version}`.trim();
  return null;
}
