// Compose a factual, one-paragraph briefing for a dive site from columns the
// row already has. No model, no invented facts: every clause comes from
// site_type, depth, access_type, region/country or the wreck registry metadata.
//
// This runs instead of LLM prose because the catalogue is 36k sites and most
// descriptions are empty; an unreliable sentence on every page is worse than a
// dry one. Original text is preserved by the writer when it is replaced.

const TYPE_LABEL = {
  reef: 'Reef',
  wall: 'Wall',
  wreck: 'Wreck',
  cave: 'Cave',
  pinnacle: 'Pinnacle',
  muck: 'Muck',
  other: 'Dive site',
};

const ACCESS_LABEL = {
  shore: 'shore access',
  boat: 'boat access',
  liveaboard: 'liveaboard access',
};

const JUNK_EXACT = new Set([
  'n/a',
  'na',
  'none',
  'unknown',
  'popular mediterranean dive site.',
  'popular dive site.',
]);

// Source labels rather than descriptions: "reef in Australia" is a Wikidata
// class + country, not something a diver wrote.
const JUNK_PATTERN =
  /^(reef|wreck|ridge|glacier|dune|valley|seamount|island|bay|cape|point|bank|shoal|rock|pinnacle|wall|cave|shipwreck off the .+ coast)\s+in\s+.+$/i;

const countryNames = new Intl.DisplayNames(['en'], { type: 'region' });

function fairCountry(code) {
  if (!code || typeof code !== 'string') return null;
  const upper = code.trim().toUpperCase();
  if (!/^[A-Z]{2}$/.test(upper) || upper === 'XX') return null;
  try {
    return countryNames.of(upper) ?? null;
  } catch {
    return null;
  }
}

/** Trimmed, comparable text; null and whitespace both read as junk. */
function normalise(text) {
  return typeof text === 'string' ? text.trim() : '';
}

export function isJunkDescription(text) {
  const value = normalise(text);
  if (value.length === 0) return true;
  if (value.length < 40) return true;
  if (JUNK_EXACT.has(value.toLowerCase())) return true;
  return JUNK_PATTERN.test(value);
}

function metres(value) {
  const n = Number(value);
  if (!Number.isFinite(n) || n <= 0) return null;
  return n.toFixed(1).replace(/\.0$/, '');
}

function placeOf(site) {
  const region = normalise(site.region);
  const country = fairCountry(site.country_code);
  if (region && country && region.toLowerCase() !== country.toLowerCase()) {
    return `${region}, ${country}`;
  }
  return region || country || null;
}

function depthOf(site) {
  const min = metres(site.depth_min);
  const max = metres(site.depth_max);
  const estimated = site.metadata?.depth_estimated === true;
  if (min && max && min !== max) {
    return estimated ? `about ${min}–${max} m deep` : `${min}–${max} m deep`;
  }
  if (max) return estimated ? `down to about ${max} m` : `down to ${max} m`;
  if (min) return estimated ? `from about ${min} m` : `from ${min} m`;
  return null;
}

function yearOf(value) {
  const match = String(value ?? '').match(/\b(1[6-9]\d{2}|20\d{2})\b/);
  return match ? match[1] : null;
}

function wreckSentence(metadata) {
  if (!metadata || typeof metadata !== 'object') return null;
  const shipType = normalise(metadata.ship_type);
  const year = yearOf(metadata.date_sunk);
  const tonnage = Number(metadata.tonnage);
  const tons =
    Number.isFinite(tonnage) && tonnage > 0
      ? `, ${new Intl.NumberFormat('en').format(Math.round(tonnage))} t`
      : '';
  if (!shipType && !year) return null;

  if (shipType && year) {
    return `The wreck is recorded as a ${shipType.charAt(0).toLowerCase()}${shipType.slice(1)}, sunk in ${year}${tons}.`;
  }
  if (shipType) return `The wreck is recorded as a ${shipType.charAt(0).toLowerCase()}${shipType.slice(1)}${tons}.`;
  return `The wreck is recorded as sunk in ${year}${tons}.`;
}

/**
 * A site row (snake_case, as PostgREST returns it) -> one paragraph, or null
 * when the row carries too little to say anything factual.
 */
export function briefingFor(site) {
  const kind = TYPE_LABEL[site.site_type] ?? TYPE_LABEL.other;
  const label = kind === 'Dive site' ? kind : `${kind} dive`;
  const place = placeOf(site);
  const depth = depthOf(site);
  const access = ACCESS_LABEL[site.access_type] ?? null;

  const details = [depth, access].filter(Boolean);
  const head =
    label +
    (place ? ` in ${place}` : '') +
    (details.length ? `, ${details.join(', ')}` : '') +
    '.';

  // "Dive dive." when the row says nothing else: skip rather than pad.
  if (!place && details.length === 0) return null;

  const wreck = wreckSentence(site.metadata);
  return wreck ? `${head} ${wreck}` : head;
}
