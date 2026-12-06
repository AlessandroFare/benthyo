// Pick a hero photo for a dive site from Wikimedia Commons, near its
// coordinates. Pure selection logic lives here so it is testable without the
// Commons API: the runner only fetches and mirrors.
//
// Commons is the source because species-photos already proved its licence
// metadata is trustworthy (NC/ND refused) and every file is attributed.

export const UA = 'BenthyoETL/1.0 (https://benthyo.com; contact@benthyo.com)';

export function stripHtml(value) {
  return String(value ?? '')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#0?39;/g, "'")
    .replace(/&nbsp;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

/** Commons licence -> 'CC0' | 'PD' | 'CC BY 4.0' | ... | null when refused. */
export function normaliseLicence(raw) {
  const s = stripHtml(raw).replace(/[–—]/g, '-').replace(/\s+/g, ' ').trim();
  if (!s) return null;
  const low = s.toLowerCase();
  if (/\bnc\b|non-?commercial|\bnd\b|no-?deriv|fair use|copyright/.test(low)) return null;
  if (/^cc[- ]?zero|^cc0/.test(low)) return 'CC0';
  if (/^public domain|^pd([- ]|$)/.test(low)) return 'PD';
  const m = low.match(/^cc[- ]by(-sa)?(?:[ -](\d+(?:\.\d+)?))?/);
  if (!m) return null;
  const kind = m[1] ? 'CC BY-SA' : 'CC BY';
  return m[2] ? `${kind} ${m[2]}` : kind;
}

// Words that describe every site, so a filename containing only these says
// nothing about which site it shows.
const GENERIC = new Set([
  'the', 'and', 'near', 'dive', 'diving', 'site', 'reef', 'wreck', 'shallow',
  'deep', 'north', 'south', 'east', 'west', 'upper', 'lower', 'outer', 'inner',
  'island', 'point', 'bay', 'beach', 'coast', 'sea', 'underwater',
  'wall', 'rock', 'pinnacle', 'cave', 'cavern', 'canyon', 'muck', 'shoal',
  'bank', 'ledge', 'garden', 'grotto', 'coral',
]);

export function nameTokens(name) {
  return String(name ?? '')
    .toLowerCase()
    .split(/[^a-z0-9]+/)
    .filter((t) => t.length >= 4 && !GENERIC.has(t));
}

// Never a hero for a dive site: a map, a diagram, a memorial, or the local
// cats. Matched on the file's own naming, not on categories (a category such
// as "Dahab" also sits on good photos).
const JUNK =
  /(?<![a-z])(map|maps|diagram|chart|logo|coa|stamp|poster|plaque|memorial|memorials|grave|cemetery|signpost|sign|signage|label|screenshot|drawing|sketch|engraving|lithograph|cat|cats|dog|dogs|portrait|market|restaurant|hotel|menu|statue|monument)(?![a-z])/i;

/** The file's own text (title, object name, description). */
export function fileText(info) {
  const title = stripHtml(String(info.title ?? '').replace(/^File:/, ''));
  const object = stripHtml(info.extmetadata?.ObjectName?.value);
  const desc = stripHtml(info.extmetadata?.ImageDescription?.value);
  return `${title} ${object} ${desc}`.trim();
}

/**
 * Score one Commons candidate. Returns null when it can never be used (junk,
 * too small, refused licence, portrait crop). Higher is better; `index` is the
 * geosearch order, which is nearest first.
 */
export function scoreCandidate(info, tokens, index = 0) {
  const licence = normaliseLicence(info.extmetadata?.LicenseShortName?.value);
  if (!licence) return null;
  if (!/^image\/(jpeg|png|webp)$/.test(info.mime ?? '')) return null;
  const width = Number(info.width ?? 0);
  const height = Number(info.height ?? 0);
  if (width < 1200 || height < 400) return null;
  const ratio = width / height;
  // The hero is a wide banner and crops with BoxFit.cover: a portrait file is
  // mostly thrown away.
  if (ratio < 1.05) return null;

  const text = fileText(info);
  if (JUNK.test(text)) return null;

  const categories = stripHtml(info.extmetadata?.Categories?.value);
  const lower = text.toLowerCase();
  const matches = tokens.filter((t) => lower.includes(t)).length;

  // Proximity alone is not enough, and one shared word is not either: on the
  // popular sites it picked a jellyfish for "Blue Fish Wall" and an 1881
  // railway for "Adelaide Scuba". Every distinctive word of the site name must
  // be in the file's own text before it can be the hero, and a name with no
  // distinctive word ("The Wall", a CJK name) gets none: the brand's drawn
  // soundings are better than a random nearby snapshot.
  if (tokens.length === 0 || matches < tokens.length) return null;

  let score = matches * 35;
  if (index > 0) score -= Math.min(index, 10); // nearer first, gently
  if (/\b(featured|quality)\b/i.test(stripHtml(info.extmetadata?.Assessments?.value))) score += 20;
  if (/\b(underwater|marine life|scuba|diving|snorkel)\b/i.test(categories)) score += 15;
  if (ratio >= 1.2 && ratio <= 1.95) score += 10;
  if (width >= 1600) score += 10;
  if (/^(cc0|pd)$/.test(licence)) score += 5;

  return { score, licence, width, height };
}

/** Best usable candidate, or null. Threshold keeps a random nearby snapshot out. */
export function pickBest(candidates, minimum = 15) {
  let best = null;
  for (const candidate of candidates) {
    if (!candidate || candidate.score < minimum) continue;
    if (!best || candidate.score > best.score) best = candidate;
  }
  return best;
}

/**
 * The line the app shows under the photo. Some Artist fields carry a whole
 * permission paragraph ("... Credit information This work was created by ...")
 * plus stylesheet text, so cut at that marker and cap the length.
 */
export function creditLine(artist, licence) {
  let clean = stripHtml(artist).split(/\bCredit information\b/i)[0].trim();
  if (clean.length > 70) clean = `${clean.slice(0, 67).trimEnd()}…`;
  const who = clean || 'Wikimedia Commons';
  return `${who} · ${licence} · Wikimedia Commons`;
}
