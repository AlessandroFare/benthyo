/**
 * OCR reader for dive-map images — the zero-budget replacement for the VLM in
 * `dive-map-vision`.
 *
 * Dive-shop maps label every site in printed text, so reading that text is a
 * plain OCR problem. Tesseract with PSM 11 (sparse text) is the right mode:
 * the default page-segmentation treats the map as a page of paragraphs and
 * returns almost nothing. Measured on Malapascua maps (2026-11-25):
 *
 *   psm 3  → "af a / A", "ALL"
 *   psm 11 → "DONA MARILYN", "DEEP ROCK", "GALAPAGOS", "LAPUS II", "BANTIGUE"
 *
 * The extraction is noisy by nature, so this module only removes obvious
 * non-names (durations, URLs, compass letters, leading legend glyphs). The
 * real precision filter is the vote in dive-map-vision: a label must appear on
 * 2+ independent maps to be inserted.
 *
 * Tesseract needs no API key and no service; it runs locally in WASM and
 * downloads `eng.traineddata` (~4 MB) once into the tesseract cache.
 */
import { createWorker, PSM, type Worker } from 'tesseract.js';

import { logger } from './logger';
import { fetchImageAsDataUrl } from './vision';

export interface MapLabel {
  text: string;
  confidence: number;
}

const MIN_LINE_CONFIDENCE = 55;
const MAX_LABEL_LENGTH = 42;
const MAX_LABEL_WORDS = 4;

let workerPromise: Promise<Worker> | null = null;
let warned = false;

async function getWorker(): Promise<Worker> {
  workerPromise ??= createWorker('eng').then(async (worker) => {
    await worker.setParameters({
      tessedit_pageseg_mode: PSM.SPARSE_TEXT,
      preserve_interword_spaces: '1',
    });
    return worker;
  });
  return workerPromise;
}

export async function terminateOcr(): Promise<void> {
  if (!workerPromise) return;
  const worker = await workerPromise.catch(() => null);
  workerPromise = null;
  await worker?.terminate().catch(() => undefined);
}

/** Tesseract TSV: level 5 rows are words; words sharing block/par/line form a label. */
function linesFromTsv(tsv: string): MapLabel[] {
  const lines = new Map<string, { words: string[]; confidences: number[] }>();

  for (const row of tsv.split('\n').slice(1)) {
    const cols = row.split('\t');
    if (cols.length < 12 || cols[0] !== '5') continue;
    const confidence = Number(cols[10]);
    const text = cols.slice(11).join(' ').trim();
    if (!text || !Number.isFinite(confidence) || confidence < 0) continue;

    const key = `${cols[1]}/${cols[2]}/${cols[3]}/${cols[4]}`;
    const line = lines.get(key) ?? { words: [], confidences: [] };
    line.words.push(text);
    line.confidences.push(confidence);
    lines.set(key, line);
  }

  return [...lines.values()].map((line) => ({
    text: line.words.join(' ').replace(/\s+/g, ' ').trim(),
    confidence: line.confidences.reduce((a, b) => a + b, 0) / line.confidences.length,
  }));
}

const NOISE_PATTERNS: RegExp[] = [
  /^[\d\s.,:;'"()\-–—/+%°*|]+$/, // numbers, punctuation, measurements
  /^\(?\d+\s*(m|ft|km|min|mins|minutes?|hrs?|hours?)\)?$/i,
  /https?:\/\/|www\.|@[\w.-]+\.\w+|\.(com|net|org|ph|id|eg|info)\b/i,
  /^(n|s|e|w|ne|nw|se|sw|north|south|east|west)$/i,
  /^(map|maps|legend|scale|depth|dive|diving|dive\s*sites?|reef\s*map|latitude|longitude)$/i,
  // Marine-life labels drawn next to an icon (a thresher shark is not a site).
  /^(threshers?|sharks?|turtles?|mantas?|rays?|whales?|dolphins?|seahorses?|frogfish|octopus|nudi\w*|barracuda|tuna|jacks?|snappers?|anemone|clownfish|moray|coral|corals)$/i,
  /(©|all rights|copyright)/i,
];

/**
 * Strip what OCR adds around a printed label: legend glyphs in front of the
 * text ("~Z dona marilyn"), trailing ticks ("secret wall ="), durations that
 * ended up on the same line ("gato island 45 min"), a map's index number
 * ("48- Jeannie's Glory"), the per-label legend codes dive maps print beside
 * every name ("59 Sweet Dreams S", "B Ebo'sreef B"), and annotations OCR cut
 * off mid-word ("Cantarel (eagle Ray Wall").
 */
export function cleanLabel(raw: string): string {
  let text = raw
    .replace(/[\u2018\u2019\u201B\u02BC\uFFFD]/g, "'") // curly apostrophes
    .replace(/\s+/g, ' ')
    .replace(/^[^\p{L}\p{N}]+/u, '')
    .replace(/[\s=~|*·:;"'”’#.,()\[\]{}\u2013\u2014-]+$/u, '')
    .replace(/\s*\(?\b\d+\s*(?:min|mins|minutes?)\b\)?$/i, '')
    .trim();

  // Legend markers run into the label ("Znorth point", "Zz dona marilyn",
  // "Z 2 Buttons"). Only strip when a real multi-word label is left, so
  // "Zodiac" survives intact.
  const withoutMarker = text.replace(/^[zZ]{1,2}\s*(?=[\p{L}\p{N}])/u, '');
  if (withoutMarker.split(' ').length >= 2) text = withoutMarker;

  // A cut-off annotation: "Cantarel (eagle Ray Wall" -> "Cantarel".
  text = text.replace(/\s*\([^)]*$/, '').trim();

  // A map index in front of the name: "48- Jeannie's Glory" (separator) or
  // "59 Sweet Dreams" (bare number, but only when a full name follows, so a
  // real numbered one-word site like "3 Pools" stays).
  text = text
    .replace(/^\d{1,3}\s*[.\-,)]\s+/, '')
    .replace(/^\d{1,3}\s+(?=\S+\s+\S)/, '')
    .trim();

  // The legend code the map prints beside every name: a trailing "Bs"/"Bss"/"S"
  // ("59 Sweet Dreams S"), then a leading single-letter marker ("A Napoleon
  // Reef", "I N Forest Bs"). Repeat so a label loses both markers.
  text = text.replace(/\s+(?:[Bb]s{0,2}|[Ss]s?)[.!]?$/i, '').trim();
  for (let i = 0; i < 3; i += 1) {
    const stripped = text.replace(/^[A-Za-z][.\-]?\s+(?=[A-Z])/, '').trim();
    if (stripped === text) break;
    text = stripped;
  }

  return text.trim();
}

/** Common words that mean a label is a sentence fragment, not a site name. */
const STOPWORDS = new Set([
  'a', 'an', 'the', 'of', 'and', 'or', 'in', 'on', 'at', 'to', 'from', 'with',
  'then', 'is', 'are', 'be', 'near', 'off', 'by', 'for', 'as', 'it', 'its',
  'here', 'there', 'this', 'that', 'these', 'those', 'lots', 'few', 'some',
  'all', 'more', 'less', 'big', 'small', 'large', 'many', 'most', 'up', 'down',
  'left', 'right', 'outer', 'inner', 'new', 'old', 'great', 'little', 'you',
  'can', 'see', 'find', 'are', 'was',
]);

export function isPlausibleMapLabel(raw: string): boolean {
  const text = cleanLabel(raw);
  if (text.length < 3 || text.length > MAX_LABEL_LENGTH) return false;
  const tokens = text.split(' ').filter(Boolean);
  if (tokens.length > MAX_LABEL_WORDS) return false;
  if (!/[A-Za-z]{3}/.test(text)) return false;
  // OCR noise leaves digit/letter gluing ("Bugtong 6at0", "IsTM4"). Real site
  // names only mix digits and letters as separate tokens ("Lapus 2").
  if (/\p{L}\d|\d\p{L}/u.test(text)) return false;
  // A one-word fragment ("Gas", "Dat", "Tho") is not a name; the real
  // single-word sites ("Twins", "Galapagos", "Tawigan") are longer.
  if (tokens.length === 1 && tokens[0].length < 5) return false;
  // A leading map index glued to a cut-off label ("46 Sme", "15 Mic") or a bare
  // leading zero ("0 Shoal") is debris; a real numbered site keeps a full word
  // ("3 Pools", "1000 Steps").
  if (/^\d+$/.test(tokens[0] ?? '')) {
    if (tokens[0] === '0') return false;
    if (tokens.length > 1 && tokens[1].length <= 4) return false;
  }
  // A label built only from filler words is a sentence cut across the page
  // ("Lots Of", "Then Sl").
  if (tokens.every((t) => t.length <= 2 || STOPWORDS.has(t.toLowerCase()))) return false;
  return !NOISE_PATTERNS.some((pattern) => pattern.test(text));
}

/**
 * Read every text label Tesseract can find in one image. Never throws: an
 * image that cannot be downloaded or read returns an empty list, because one
 * broken host must not stop a destination.
 */
export async function readMapLabels(imageUrl: string): Promise<MapLabel[]> {
  const dataUrl = await fetchImageAsDataUrl(imageUrl);
  if (!dataUrl) return [];

  try {
    const sharp = (await import('sharp')).default;
    const raw = Buffer.from(dataUrl.slice(dataUrl.indexOf(',') + 1), 'base64');
    // 2400 px is the point where the small map captions ("(45 min)", site
    // names on a legend) stop dissolving; normalize evens out the tinted
    // backgrounds dive maps love.
    const prepared = await sharp(raw)
      .rotate()
      .grayscale()
      .normalize()
      .resize({ width: 2400, withoutEnlargement: false })
      .png()
      .toBuffer();

    const worker = await getWorker();
    const { data } = await worker.recognize(prepared, {}, { text: true, tsv: true });

    return linesFromTsv(data.tsv ?? '')
      .filter((line) => line.confidence >= MIN_LINE_CONFIDENCE)
      .map((line) => ({ text: cleanLabel(line.text), confidence: line.confidence }))
      .filter((line) => isPlausibleMapLabel(line.text));
  } catch (err) {
    if (!warned) {
      warned = true;
      logger.warn(
        `OCR unavailable, dive maps skipped: ${err instanceof Error ? err.message : String(err)}`,
      );
    }
    return [];
  }
}
