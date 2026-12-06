// Hero photo for a dive site, from Wikimedia Commons, chosen by proximity to
// the site's coordinates. The app already reads `metadata.hero_image` and
// falls back to its drawn soundings when it is absent, so this job needs no
// app release to show its work.
//
// Licence and attribution are kept per row; NC/ND files are refused by
// lib.mjs. Files are mirrored into Supabase Storage so the app never hotlinks
// upload.wikimedia.org.
//
// usage:
//   node etl/site-photos/index.mjs --dry --limit 10
//   node etl/site-photos/index.mjs --limit 200 --concurrency 2
//   node etl/site-photos/index.mjs --popular --limit 1500   # sites with species
//   node etl/site-photos/index.mjs --recheck --ids ids.json
//
// shortcut: only the first 30 geosearch hits within --radius are scored, one
// Commons call per site. Widen the radius or page the results when the miss
// rate on well-photographed sites matters.

import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

import { UA, creditLine, nameTokens, pickBest, scoreCandidate, stripHtml } from './lib.mjs';

// ---- args ------------------------------------------------------------------
const argv = process.argv.slice(2);
const opt = (name, fallback = '') => {
  const i = argv.indexOf(`--${name}`);
  return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : fallback;
};
const flag = (name) => argv.includes(`--${name}`);

const DRY = flag('dry');
const RECHECK = flag('recheck');
const POPULAR = flag('popular');
const LIMIT = Number(opt('limit', 0));
const CONCURRENCY = Math.max(1, Number(opt('concurrency', 1)));
// 1 km, not 300 m: dive photos are geotagged from the boat and a wreck like
// the Thistlegorm sits 720 m from its catalogue coordinate. The name match is
// what keeps a bigger radius honest.
const RADIUS = Math.max(50, Number(opt('radius', 1000)));
const MIN_SCORE = Number(opt('min-score', 15));
const DELAY_MS = Math.max(0, Number(opt('delay', 400)));
const IDS = opt('ids') ? new Set(JSON.parse(fs.readFileSync(opt('ids'), 'utf8'))) : null;
const BUCKET = 'site-media';

// ---- env -------------------------------------------------------------------
const env = { ...process.env };
const ENV_FILE = path.join(process.cwd(), '.env');
if (fs.existsSync(ENV_FILE)) {
  for (const line of fs.readFileSync(ENV_FILE, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^([A-Z0-9_]+)=(.*)$/);
    if (m && env[m[1]] === undefined) env[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
}
const SB = env.SUPABASE_URL;
const KEY = env.SUPABASE_SERVICE_ROLE_KEY;
if (!SB || !KEY) throw new Error('SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required');
const REST = { apikey: KEY, Authorization: `Bearer ${KEY}`, 'content-type': 'application/json' };

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function rest(pathname, init = {}, attempt = 0) {
  const r = await fetch(`${SB}/rest/v1/${pathname}`, {
    ...init,
    headers: { ...REST, ...(init.headers || {}) },
  });
  if ((r.status === 429 || r.status >= 500) && attempt < 2) {
    await sleep(1000 * (attempt + 1));
    return rest(pathname, init, attempt + 1);
  }
  if (!r.ok) throw new Error(`${pathname}: ${r.status} ${await r.text()}`);
  return r;
}

// ---- commons ---------------------------------------------------------------
async function commons(params) {
  const url = new URL('https://commons.wikimedia.org/w/api.php');
  for (const [k, v] of Object.entries({ format: 'json', formatversion: '2', ...params })) {
    url.searchParams.set(k, String(v));
  }
  for (let attempt = 0; attempt < 3; attempt++) {
    const r = await fetch(url, { headers: { 'User-Agent': UA, 'Api-User-Agent': UA } });
    if (r.status === 429) {
      await sleep(2500 * (attempt + 1));
      continue;
    }
    if (!r.ok) throw new Error(`commons ${r.status}`);
    return await r.json();
  }
  throw new Error('commons 429 after 3 tries');
}

async function pickFor(site) {
  const data = await commons({
    action: 'query',
    generator: 'geosearch',
    ggscoord: `${site.lat}|${site.lng}`,
    ggsradius: RADIUS,
    ggsnamespace: 6,
    ggslimit: 30,
    prop: 'imageinfo',
    iiprop: 'url|size|mime|extmetadata',
    iiurlwidth: 1600,
  });
  const pages = data?.query?.pages ?? [];
  const tokens = nameTokens(site.name);
  const candidates = [];
  for (const page of pages) {
    // The file name lives on the page, not on imageinfo: without it the name
    // match and the junk filter would never see the title.
    const info = { ...(page.imageinfo?.[0] ?? {}), title: page.title };
    if (!info.url) continue;
    const scored = scoreCandidate(info, tokens, Math.max(page.index ?? 0, 0));
    if (!scored) continue;
    candidates.push({ ...scored, info });
  }
  return pickBest(candidates, MIN_SCORE);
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
      file_size_limit: 8388608,
      allowed_mime_types: ['image/jpeg', 'image/png', 'image/webp'],
    }),
  });
  if (!r.ok && r.status !== 400) console.log('bucket:', r.status, await r.text());
}

const extFor = (mime) => (mime === 'image/png' ? 'png' : mime === 'image/webp' ? 'webp' : 'jpg');

async function mirror(siteId, pick) {
  const source = pick.info.thumburl || pick.info.url;
  let img;
  for (let i = 0; i < 3; i++) {
    img = await fetch(source, { headers: { 'User-Agent': UA } });
    if (img.status !== 429) break;
    await sleep(2000 * (i + 1));
  }
  if (!img.ok) throw new Error(`download ${img.status}`);
  const got = (img.headers.get('content-type') || '').split(';')[0];
  const served = /^image\/(jpeg|png|webp)$/.test(got) ? got : 'image/jpeg';
  const bytes = Buffer.from(await img.arrayBuffer());
  if (bytes.length < 5000) throw new Error(`tiny ${bytes.length}b`);

  const tag = crypto.createHash('md5').update(source).digest('hex').slice(0, 6);
  const objectPath = `${siteId}-${tag}.${extFor(served)}`;
  const up = await fetch(`${SB}/storage/v1/object/${BUCKET}/${objectPath}`, {
    method: 'POST',
    headers: {
      apikey: KEY,
      Authorization: `Bearer ${KEY}`,
      'content-type': served,
      'cache-control': '31536000',
      'x-upsert': 'true',
    },
    body: bytes,
  });
  if (!up.ok) throw new Error(`upload ${up.status} ${(await up.text()).slice(0, 120)}`);
  return `${SB}/storage/v1/object/public/${BUCKET}/${objectPath}`;
}

async function patch(siteId, metadata) {
  const r = await fetch(`${SB}/rest/v1/dive_sites?id=eq.${siteId}`, {
    method: 'PATCH',
    headers: { ...REST, Prefer: 'return=minimal' },
    body: JSON.stringify({ metadata }),
  });
  if (!r.ok) throw new Error(`patch ${r.status} ${(await r.text()).slice(0, 120)}`);
}

// ---- sites -----------------------------------------------------------------
async function loadSites() {
  const points = await (
    await rest('rpc/dive_site_map_points_all', { method: 'POST', body: '{}' })
  ).json();
  const coords = new Map();
  for (const p of points?.points ?? []) coords.set(p[2], { lat: Number(p[0]), lng: Number(p[1]) });

  const out = [];
  for (let from = 0; ; from += 1000) {
    const page = await (
      await rest(
        `dive_sites?select=id,name,region,country_code,metadata&site_status=eq.dive_site&deleted_at=is.null&order=id&limit=1000&offset=${from}`,
      )
    ).json();
    for (const site of page) {
      const c = coords.get(site.id);
      if (!c) continue;
      if (!RECHECK && site.metadata?.hero_image) continue;
      out.push({ ...site, ...c });
    }
    if (page.length < 1000) break;
  }
  return out;
}

async function popularIds() {
  // PostgREST caps every answer at 1000 rows, so a single "limit 5000" only
  // ever saw the top ~100 sites. Page until enough distinct sites are found.
  const ids = new Set();
  for (let from = 0; from < 20000 && ids.size < 2000; from += 1000) {
    const rows = await (
      await rest(
        `species_dive_site_stats?select=dive_site_id&order=sighting_count.desc&limit=1000&offset=${from}`,
      )
    ).json();
    for (const row of rows) ids.add(row.dive_site_id);
    if (rows.length < 1000) break;
  }
  return ids;
}

// ---- run -------------------------------------------------------------------
await ensureBucket();
let queue = await loadSites();
if (IDS) queue = queue.filter((s) => IDS.has(s.id));
if (POPULAR) {
  const wanted = await popularIds();
  queue = queue.filter((s) => wanted.has(s.id));
}
if (LIMIT > 0) queue = queue.slice(0, LIMIT);

console.log(
  `site-photos: ${queue.length} site(s)${POPULAR ? ' (popular)' : ''}${DRY ? ' (dry)' : ''}`,
);

let done = 0;
let misses = 0;
let failed = 0;

async function worker() {
  for (;;) {
    const site = queue.shift();
    if (!site) return;
    try {
      const pick = await pickFor(site);
      if (!pick) {
        misses += 1;
        console.log(`  - ${site.name}: no usable photo`);
      } else {
        const title = stripHtml(String(pick.info.title ?? '').replace(/^File:/, ''));
        if (DRY) {
          console.log(
            `${String(++done).padStart(4)} ${site.name.slice(0, 32).padEnd(32)} score ${pick.score} ${pick.licence.padEnd(11)} ${title}`,
          );
        } else {
          const url = await mirror(site.id, pick);
          await patch(site.id, {
            ...(site.metadata ?? {}),
            hero_image: url,
            hero_image_licence: pick.licence,
            hero_image_credit: creditLine(pick.info.extmetadata?.Artist?.value, pick.licence),
            hero_image_source: pick.info.descriptionurl ?? null,
            hero_image_version: 1,
          });
          console.log(
            `${String(++done).padStart(4)} ${site.name.slice(0, 32).padEnd(32)} score ${pick.score} ${pick.licence.padEnd(11)} ${title}`,
          );
        }
      }
    } catch (e) {
      failed += 1;
      console.log(`  ! ${site.name}: ${e.message}`);
    }
    await sleep(DELAY_MS);
  }
}

await Promise.all(Array.from({ length: CONCURRENCY }, worker));
console.log(`\nsites ${done}, no photo ${misses}, failed ${failed}`);
if (failed > 0) process.exitCode = 1;
