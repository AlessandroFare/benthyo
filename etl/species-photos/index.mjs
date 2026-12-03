// Fill missing species photos from Wikimedia Commons, then mirror them into
// Supabase Storage so the app never hotlinks upload.wikimedia.org.
//
// Why Commons and not iNaturalist: measured 2026-12-03, iNat `taxon_photos` is
// mostly cc-by-nc (10/11 on Apis mellifera) and the open-data S3 dump is 35 GB.
// GBIF occurrence media carries no width/height, so a size filter is impossible
// without downloading every file.
//
// Why categories and not full-text: `Category:<scientific name>` exists for most
// taxa (14/16 sampled) and its files are on-topic; the old search matched
// homonyms and returned drawings.
//
// usage:
//   node etl/species-photos/index.mjs --dry --limit 60
//   node etl/species-photos/index.mjs --concurrency 6   # all rows without a photo
//   node etl/species-photos/index.mjs --recheck         # re-score rows already filled
//   node etl/species-photos/index.mjs --ids bad.json    # re-pick a fixed list of ids
//   node etl/species-photos/index.mjs --existing        # move upload.wikimedia.org links
//
// Rows that yield no usable file are appended to miss.csv and skipped next time;
// delete a line there to retry it.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const args = process.argv.slice(2);
const flag = (name) => args.includes(`--${name}`);
const opt = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i === -1 ? fallback : args[i + 1];
};
const DRY = flag('dry');
const LIMIT = Number(opt('limit', 0)) || Infinity;
const OFFSET = Number(opt('offset', 0)) || 0;
const DELAY_MS = Number(opt('delay', 450));
// Re-score rows that already have a Commons photo and drop the ones whose only
// candidate is a plate or a museum label sheet.
const RECHECK = flag('recheck');
// Re-pick a fixed list: --ids path/to/ids.json (a JSON array of species ids).
const IDS = opt('ids', '') ? JSON.parse(fs.readFileSync(opt('ids', ''), 'utf8')) : null;
const BUCKET = 'species-media';
const UA = 'BenthyoETL/1.0 (https://benthyo.com; contact@benthyo.com)';
const MISS_FILE = path.join(process.cwd(), 'etl', 'species-photos', 'miss.csv');

// ---- env -------------------------------------------------------------------
const env = {};
for (const line of fs.readFileSync(path.join(process.cwd(), '.env'), 'utf8').split(/\r?\n/)) {
  const m = line.match(/^([A-Z0-9_]+)=(.*)$/);
  if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
}
const SB = env.SUPABASE_URL;
const KEY = env.SUPABASE_SERVICE_ROLE_KEY;
const REST = { apikey: KEY, Authorization: `Bearer ${KEY}`, 'content-type': 'application/json' };

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---- licence ---------------------------------------------------------------
// Commons returns "CC BY-SA 4.0" with spaces; the old job compared against
// "CC-BY-SA-4.0" and silently dropped every CC BY / CC BY-SA file.
function normaliseLicence(raw) {
  if (!raw) return null;
  const s = String(raw).replace(/<[^>]+>/g, '').replace(/[–—]/g, '-').replace(/\s+/g, ' ').trim();
  const low = s.toLowerCase();
  if (/\bnc\b|non-?commercial|\bnd\b|no-?deriv|fair use|copyright/.test(low)) return null;
  if (/^cc[- ]?zero|^cc0/.test(low)) return 'CC0';
  if (/^public domain|^pd([- ]|$)/.test(low)) return 'PD';
  const m = low.match(/^cc[- ]by(-sa)?(?:[ -](\d+(?:\.\d+)?))?/);
  if (!m) return null;
  const kind = m[1] ? 'CC BY-SA' : 'CC BY';
  return m[2] ? `${kind} ${m[2]}` : kind;
}

// ---- junk filter -----------------------------------------------------------
// Never usable: a map, an engraving, a diagram or a museum label sheet is not a
// photo of the animal. Rejecting outright beats a fallback tier nobody can see.
// FMIB/BHL/PZSL are scanned books (engravings), not specimen photographs, so
// they belong here and not in SPECIMEN. "plate"/"drawing"/"pzsl" match as
// prefixes because the files are named "PZSL1848PlateMollusca1" and
// "Mactra_solidissima_(8_drawings)".
const JUNK =
  /\b(map|distribution|range map|fossil|extinct|skeleton|skull|stamp|logo|coa|diagram|sketch|engraving|lithograph|etching|tab|fig|figs|figure|figures|chart|label|labels|jar|slide|micrograph|silhouette|taxidermy)\b|\bpl-?\d|plates?|drawings?|illustrations?|pzsl|fmib|bhl|planches?|atlas|orig[ _]\d|\btaf/i;
// A real record of the taxon, but photographed as a museum specimen. Used only
// when the category has nothing living; tagged "specimen fallback" in the log.
// shortcut: a Naturalis scan can be the label card instead of the shell; there
// is no text signal that separates the two, so ~4% of specimens are label
// photos. Upgrade when a vision pass or an OCR check is affordable.
const SPECIMEN = /\b(shell|specimen|museum|naturalis|rmnh|usnm|mcz|preserved|collection|holotype|syntype|lectotype|herbarium|ethanol)\b/i;
// Also second tier, but matched on the file's own text only: a category such as
// "Cuisine of Isla Margarita" is an auto-tag that also sits on good studio
// photos of the animal, so it must not disqualify them.
const SCENE = /\b(fisherman|fishermen|pescador|fishing|fishery|catch|landed|dead|market|seafood|cuisine|dish|cooked|fried|grilled|eaten|eating|food|preparing|preparando|aquarium|aquaria|captive|harvest|farmed|held in a hand)\b/i;
// Scientific plates are almost always 19th century; a title carrying such a
// year is an illustration even when no other marker is present.
const PLATE_YEAR = /\b1[5-9]\d{2}\b/;

const stripHtml = (s) =>
  String(s || '')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&#0?39;/g, "'")
    .replace(/&nbsp;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();

async function api(params) {
  const url = new URL('https://commons.wikimedia.org/w/api.php');
  for (const [k, v] of Object.entries({ format: 'json', formatversion: '2', ...params })) {
    url.searchParams.set(k, String(v));
  }
  // A request that never got an answer must not look like "this taxon has no
  // photo": in --recheck and --ids a null clears the row. Throw instead, so
  // the caller counts it as a failure and leaves the old image alone.
  for (let attempt = 0; attempt < 3; attempt++) {
    const r = await fetch(url, { headers: { 'User-Agent': UA, 'Api-User-Agent': UA } });
    if (r.status === 429) { await sleep(3000 * (attempt + 1)); continue; }
    if (!r.ok) throw new Error(`commons ${r.status}`);
    return await r.json();
  }
  throw new Error('commons 429 after 3 tries');
}

function scoreFile(info, binomial) {
  const meta = info.extmetadata || {};
  const cats = stripHtml(meta.Categories?.value);
  const title = info.title || '';
  const object = stripHtml(meta.ObjectName?.value);
  const desc = stripHtml(meta.ImageDescription?.value);
  const text = `${title} ${object} ${desc}`;

  if (JUNK.test(`${cats} ${text}`)) return null;
  const fallback =
    SPECIMEN.test(`${cats} ${title} ${object} ${desc}`) ||
    SCENE.test(`${title} ${object} ${desc}`) ||
    PLATE_YEAR.test(title);

  const assessment = stripHtml(meta.Assessments?.value);
  let score = 0;
  if (/\b(featured|quality|valued)\b/i.test(assessment)) score += 50;
  if (/\b(underwater|marine life|in situ|scuba)\b/i.test(cats)) score += 25;
  // A file named after the taxon is nearly always a portrait of it; a scene
  // that merely happens to sit in the category (a fisherman, a market) is not.
  if (title.toLowerCase().includes(binomial.toLowerCase())) score += 40;
  const ratio = info.width / info.height;
  if (ratio >= 1.2 && ratio <= 1.85 && info.width >= 1000) score += 15;
  if (/^(cc0|pd)/i.test(normaliseLicence(stripHtml(meta.LicenseShortName?.value)) || '')) score += 10;
  if (fallback) score -= 100;
  if (/^image\/(jpeg|webp)$/.test(info.mime)) score += 5;
  return { score, fallback };
}

async function pickFromCommons(scientificName) {
  const binomial = scientificName.replace(/_/g, ' ');
  const category = `Category:${binomial}`;
  const data = await api({
    action: 'query',
    generator: 'categorymembers',
    gcmtitle: category,
    gcmtype: 'file',
    // shortcut: only the first 50 files of a category are scored, one request
    // per taxon; big categories may hold a better photo beyond that.
    gcmlimit: '50',
    prop: 'imageinfo',
    iiprop: 'url|size|mime|extmetadata',
    iiurlwidth: '800',
  });
  const pages = data?.query?.pages;
  if (!pages?.length) return null;

  let living = null;
  let specimen = null;
  for (const page of pages) {
    const info = page.imageinfo?.[0];
    if (!info) continue;
    if (!/^image\/(jpeg|png|webp)$/.test(info.mime || '')) continue;
    if (info.width < 600 || info.height < 400) continue;
    const licence = normaliseLicence(stripHtml(info.extmetadata?.LicenseShortName?.value));
    if (!licence) continue;
    const scored = scoreFile(info, binomial);
    if (scored === null) continue;
    const candidate = { score: scored.score, licence, info, specimen: scored.fallback };
    const slot = scored.fallback ? 'specimen' : 'living';
    if (slot === 'living' && (!living || candidate.score > living.score)) living = candidate;
    if (slot === 'specimen' && (!specimen || candidate.score > specimen.score)) specimen = candidate;
  }
  const best = living || specimen;
  if (!best) return null;
  // Museum files often carry the taxon author in Artist ("Linnaeus, 1767"),
  // which reads as nonsense under the photo; CC0/PD need no credit anyway.
  const rawArtist = stripHtml(best.info.extmetadata?.Artist?.value);
  const artist = /^[A-Z][a-z]+(?: [a-z]+)?,\s*\d{4}$/.test(rawArtist) ? '' : rawArtist;
  return {
    url: best.info.url,
    thumbUrl: best.info.thumburl || best.info.url,
    licence: best.licence,
    artist,
    credit: stripHtml(best.info.extmetadata?.Credit?.value),
    width: best.info.width,
    height: best.info.height,
    mime: best.info.mime,
    title: best.info.descriptionurl ? decodeURIComponent(best.info.descriptionurl.split('/wiki/')[1] || '') : '',
    score: best.score,
    specimen: best.specimen,
    source: `commons category${best.specimen ? ' (specimen fallback)' : ''}`,
  };
}

// ---- storage ---------------------------------------------------------------
async function ensureBucket() {
  if (DRY) return;
  const r = await fetch(`${SB}/storage/v1/bucket`, {
    method: 'POST',
    headers: REST,
    body: JSON.stringify({
      id: BUCKET,
      name: BUCKET,
      public: true,
      file_size_limit: 5242880,
      allowed_mime_types: ['image/jpeg', 'image/png', 'image/webp'],
    }),
  });
  if (!r.ok && r.status !== 400) console.log('bucket:', r.status, await r.text());
}

const extFor = (mime) => (mime === 'image/png' ? 'png' : mime === 'image/webp' ? 'webp' : 'jpg');

async function mirror(speciesId, pick) {
  let img;
  for (let i = 0; i < 3; i++) {
    img = await fetch(pick.thumbUrl, { headers: { 'User-Agent': UA } });
    if (img.status !== 429) break;
    await sleep(2000 * (i + 1));
  }
  if (!img.ok) throw new Error(`download ${img.status}`);
  const bytes = Buffer.from(await img.arrayBuffer());
  if (bytes.length < 5000) throw new Error(`tiny ${bytes.length}b`);
  // The source is part of the name so a replaced photo gets a new URL instead
  // of being hidden behind a one-year cache at the old one.
  const tag = crypto.createHash('md5').update(pick.thumbUrl).digest('hex').slice(0, 6);
  const objectPath = `${speciesId}-${tag}.${extFor(pick.mime)}`;
  const up = await fetch(`${SB}/storage/v1/object/${BUCKET}/${objectPath}`, {
    method: 'POST',
    headers: {
      apikey: KEY,
      Authorization: `Bearer ${KEY}`,
      'content-type': pick.mime,
      'cache-control': '31536000',
      'x-upsert': 'true',
    },
    body: bytes,
  });
  if (!up.ok) throw new Error(`upload ${up.status} ${(await up.text()).slice(0, 120)}`);
  return `${SB}/storage/v1/object/public/${BUCKET}/${objectPath}`;
}

async function patch(speciesId, fields) {
  const r = await fetch(`${SB}/rest/v1/species?id=eq.${speciesId}`, {
    method: 'PATCH',
    headers: { ...REST, Prefer: 'return=minimal' },
    body: JSON.stringify(fields),
  });
  if (!r.ok) throw new Error(`patch ${r.status} ${(await r.text()).slice(0, 120)}`);
}

// ---- mirror existing hotlinks ----------------------------------------------
// The 88 photos already in the DB still point at upload.wikimedia.org, and 50
// of them loading at once is what returns 429 and paints a broken box. Their
// licence and credit are already correct; only the URL moves.
if (flag('existing')) {
  await ensureBucket();
  const rows = await (await fetch(
    `${SB}/rest/v1/species?select=id,scientific_name,image_url&image_url=like.*upload.wikimedia.org*&limit=500`,
    { headers: REST },
  )).json();
  console.log('hotlinked rows:', rows.length);

  // A thumb URL ends in "800px-Name.jpg"; the API only knows "File:Name.jpg".
  // Stored URLs also carry "?utm_source=..." from the old job's API call.
  const nameOf = (url) => {
    const file = url.split('/').pop().split(/[?#]/)[0];
    return decodeURIComponent(file).replace(/^\d+px-/, '');
  };
  const titleOf = (url) => 'File:' + nameOf(url);
  // Special:FilePath always serves a resized copy, so a row whose name does not
  // resolve through the API can never fall back to a 12 MB original.
  const resized = (url) =>
    `https://commons.wikimedia.org/wiki/Special:FilePath/${encodeURIComponent(nameOf(url))}?width=800`;
  const titles = [...new Set(rows.map((r) => titleOf(r.image_url)))];
  const thumbs = new Map();
  for (let i = 0; i < titles.length; i += 50) {
    const data = await api({
      action: 'query',
      titles: titles.slice(i, i + 50).join('|'),
      prop: 'imageinfo',
      iiprop: 'url|size|mime',
      iiurlwidth: '1000',
    });
    for (const page of data?.query?.pages || []) {
      const info = page.imageinfo?.[0];
      if (info) thumbs.set(page.title, info);
    }
    await sleep(DELAY_MS);
  }

  let moved = 0;
  for (const r of rows) {
    const info = thumbs.get(titleOf(r.image_url));
    try {
      const pick = {
        thumbUrl: info ? info.thumburl || info.url : resized(r.image_url),
        mime: info?.mime || 'image/jpeg',
      };
      const url = await mirror(r.id, pick);
      await patch(r.id, { image_url: url });
      moved++;
      console.log(`  ${r.scientific_name.padEnd(30)} ${(info ? `${info.width}x${info.height}` : 'unknown').padEnd(11)} -> storage`);
    } catch (e) {
      console.log(`  ! ${r.scientific_name}: ${e.message}`);
    }
    await sleep(DELAY_MS);
  }
  console.log(`moved ${moved}/${rows.length} off upload.wikimedia.org`);
  process.exit(0);
}

// ---- main ------------------------------------------------------------------
const skip = new Set();
if (fs.existsSync(MISS_FILE)) {
  for (const line of fs.readFileSync(MISS_FILE, 'utf8').split(/\r?\n/).slice(1)) {
    const id = line.split(',')[0];
    if (id) skip.add(id);
  }
  console.log(`skipping ${skip.size} rows already known to have no Commons category`);
}

const targets = [];
if (IDS) {
  // A long id list cannot go in one query string: PostgREST answers with a
  // header the client refuses. Ask for them in blocks.
  for (let i = 0; i < IDS.length; i += 100) {
    const block = IDS.slice(i, i + 100);
    const page = await (await fetch(
      `${SB}/rest/v1/species?select=id,scientific_name,class_name&id=in.(${block.join(',')})&deleted_at=is.null&order=id&limit=100`,
      { headers: REST },
    )).json();
    targets.push(...page);
  }
} else {
  const where = RECHECK ? 'image_source=eq.wikimedia_commons' : 'image_url=is.null';
  for (let off = OFFSET; targets.length < LIMIT; off += 500) {
    const page = await (await fetch(
      `${SB}/rest/v1/species?select=id,scientific_name,class_name&${where}&deleted_at=is.null&order=id&limit=${Math.min(500, LIMIT - targets.length)}&offset=${off}`,
      { headers: REST },
    )).json();
    targets.push(...page.filter((t) => !skip.has(t.id)));
    if (page.length < 500) break;
  }
}
console.log(`targets: ${targets.length}${DRY ? ' (dry run: nothing is written)' : ''}`);

await ensureBucket();

const hits = [], misses = [];
let cursor = 0;
let done = 0;
let cleared = 0;
async function worker() {
  while (cursor < targets.length) {
    const t = targets[cursor++];
    let pick = null;
    let failed = false;
    try {
      pick = await pickFromCommons(t.scientific_name);
    } catch (e) {
      failed = true;
      console.log(`  ! ${t.scientific_name}: ${e.message}`);
    }
    if (!pick) {
      // A network failure must never wipe a good row.
      if (!failed) misses.push(t);
      if (!failed && (RECHECK || IDS) && !DRY) {
        await patch(t.id, { image_url: null, image_license: null, image_source: null, image_attribution: null });
        cleared++;
        console.log(`${String(++done).padStart(4)}/${targets.length} DROP ${t.scientific_name}`);
      } else {
        console.log(`${String(++done).padStart(4)}/${targets.length} MISS ${t.scientific_name}`);
      }
      await sleep(DELAY_MS);
      continue;
    }
    let url = pick.thumbUrl;
    if (!DRY) {
      try {
        url = await mirror(t.id, pick);
        await patch(t.id, {
          image_url: url,
          image_license: pick.licence,
          image_source: 'wikimedia_commons',
          // CC0/PD often has no author; never invent a copyright holder.
          image_attribution: pick.artist
            ? `© ${pick.artist} / Wikimedia Commons (${pick.licence})`
            : `Wikimedia Commons (${pick.licence})`,
        });
      } catch (e) {
        console.log(`  ! ${t.scientific_name}: ${e.message}`);
        misses.push(t);
        await sleep(DELAY_MS);
        continue;
      }
    }
    hits.push({ ...t, pick, url });
    console.log(
      `${String(++done).padStart(4)}/${targets.length} ${pick.specimen ? 'SPEC' : 'live'} ${pick.licence.padEnd(12)} ${t.scientific_name.padEnd(30)} ${pick.width}x${pick.height} ${path.basename(pick.title || '')}`.slice(0, 180),
    );
    await sleep(DELAY_MS);
  }
}
await Promise.all(Array.from({ length: Math.max(1, Number(opt('concurrency', 1))) }, worker));

const rate = hits.length / Math.max(1, hits.length + misses.length);
console.log(`\nhits ${hits.length}, misses ${misses.length} (${(rate * 100).toFixed(1)}%)`);
const byScore = hits.reduce((a, h) => ((a[h.pick.licence] = (a[h.pick.licence] || 0) + 1), a), {});
console.log('by licence:', JSON.stringify(byScore));
console.log('specimen fallbacks:', hits.filter((h) => h.pick.specimen).length);
if (RECHECK) console.log('dropped (only a plate or label sheet):', cleared);

const dir = path.join(process.cwd(), 'etl', 'species-photos');
fs.mkdirSync(dir, { recursive: true });
if (!DRY && misses.length) {
  const header = fs.existsSync(MISS_FILE) ? '' : 'species_id,scientific_name,class_name\n';
  const lines = misses.map((m) => `${m.id},"${m.scientific_name.replace(/"/g, '""')}",${m.class_name || ''}`);
  fs.appendFileSync(MISS_FILE, header + lines.join('\n') + '\n');
}
fs.writeFileSync(path.join(dir, 'last-run.json'), JSON.stringify({ dry: DRY, hits, misses: misses.map((m) => m.scientific_name) }, null, 1));
console.log('wrote etl/species-photos/last-run.json');
