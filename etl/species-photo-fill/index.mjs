// Hunt a real photograph for species still missing one, after the Commons
// category pass (species-photos) and before the congener/family fallbacks:
//
//   0. a diver-uploaded sighting photo of this species (uploader consented)
//   1. iNaturalist observations of the taxon: research or not, but marine,
//      CC0/CC-BY/CC-BY-SA, open-data domain only
//   2. Openverse by binomial: commercial licences only, both words in title
//
// Measured 2026-12-10 on the no-photo/no-congener pool: iNat ~18% of taxa
// with an iNat id, Openverse ~44% title match. Mirrored into species-media
// with licence + attribution, same contract as species-photos.
//
// usage:
//   node etl/species-photo-fill/index.mjs --dry --limit 30
//   node etl/species-photo-fill/index.mjs --concurrency 4

import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

import {
  UA,
  isMarineObservation,
  isOpenDataPhotoUrl,
  normaliseInatLicence,
  openverseLicenceLabel,
  openverseTitleMatches,
} from './lib.mjs';

const argv = process.argv.slice(2);
const flag = (name) => argv.includes(`--${name}`);
const opt = (name, fallback = '') => {
  const i = argv.indexOf(`--${name}`);
  return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : fallback;
};
const DRY = flag('dry');
const LIMIT = Number(opt('limit', 0));
const CONCURRENCY = Math.max(1, Number(opt('concurrency', 4)));
const DELAY_MS = Math.max(0, Number(opt('delay', 250)));
const BUCKET = 'species-media';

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
  if (!r.ok) throw new Error(`${pathname}: ${r.status} ${(await r.text()).slice(0, 160)}`);
  return r;
}

async function loadSpecies() {
  const out = [];
  for (let from = 0; ; from += 1000) {
    const page = await (
      await rest(
        `species?select=id,scientific_name,inat_taxon_id&image_url=is.null&order=id&limit=1000&offset=${from}`,
      )
    ).json();
    out.push(...page);
    if (page.length < 1000) break;
  }
  return out;
}

async function fetchJson(url) {
  const r = await fetch(url, {
    headers: { 'User-Agent': UA, Accept: 'application/json' },
    signal: AbortSignal.timeout(25000),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

/** A diver-uploaded sighting photo of this species (consented at upload). */
async function fromSighting(sp) {
  const rows = await (
    await rest(
      `sightings?select=photo_urls,source&species_id=eq.${sp.id}&photo_urls=not.eq.[]&source=in.(user,manual)&order=observed_at.desc&limit=3`,
    )
  ).json();
  for (const row of rows ?? []) {
    const urls = Array.isArray(row.photo_urls) ? row.photo_urls : [];
    const url = urls.find((u) => typeof u === 'string' && u.startsWith('http'));
    if (url) {
      return {
        imageUrl: String(url),
        licence: null,
        attribution: 'Benthyo community',
        source: 'sighting',
        label: 'community sighting photo',
      };
    }
  }
  return null;
}

async function fromInat(sp) {
  if (!sp.inat_taxon_id) return null;
  const url = new URL('https://api.inaturalist.org/v1/observations');
  for (const [k, v] of Object.entries({
    taxon_id: sp.inat_taxon_id,
    photos: 'true',
    per_page: 10,
    page: 1,
    order: 'desc',
    order_by: 'votes',
  })) {
    url.searchParams.set(k, String(v));
  }
  const data = await fetchJson(url.toString());
  for (const obs of data.results ?? []) {
    if (!isMarineObservation(obs)) continue;
    const photo = obs.photos?.[0];
    const licence = normaliseInatLicence(photo?.license_code);
    if (!licence) continue;
    const imageUrl = String(photo?.url ?? '').replace(/\/square\./, '/medium.');
    if (!isOpenDataPhotoUrl(imageUrl)) continue;
    return {
      imageUrl,
      licence,
      attribution: String(photo?.attribution ?? '').trim() || null,
      source: 'inaturalist',
      label: obs.taxon?.preferred_common_name ?? obs.taxon?.name ?? 'iNaturalist',
    };
  }
  return null;
}

async function fromOpenverse(sp) {
  const url = new URL('https://api.openverse.org/v1/images/');
  for (const [k, v] of Object.entries({
    q: sp.scientific_name,
    license_type: 'commercial',
    page_size: 8,
    fields: 'title,license,license_version,url,thumbnail,width,height,creator,foreign_landing_url',
  })) {
    url.searchParams.set(k, String(v));
  }
  const data = await fetchJson(url.toString());
  for (const r of data.results ?? []) {
    if (!openverseTitleMatches(sp.scientific_name, r.title)) continue;
    const licence = openverseLicenceLabel(r);
    if (!licence) continue;
    // Prefer Openverse's own thumbnail: full originals routinely exceed the
    // storage bucket's size limit (413s), and a card only needs ~800px.
    const imageUrl = String(r.thumbnail ?? r.url ?? '');
    if (!imageUrl) continue;
    if (!r.thumbnail && r.width && Number(r.width) < 700) continue;
    return {
      imageUrl,
      licence,
      attribution: String(r.creator ?? '').trim() || null,
      source: 'openverse',
      label: String(r.title ?? '').slice(0, 80),
    };
  }
  return null;
}

const extFor = (mime) => (mime === 'image/png' ? 'png' : mime === 'image/webp' ? 'webp' : 'jpg');

async function mirror(speciesId, sourceUrl) {
  const img = await fetch(sourceUrl, {
    headers: { 'User-Agent': UA },
    signal: AbortSignal.timeout(30000),
  });
  if (!img.ok) throw new Error(`download ${img.status}`);
  const got = (img.headers.get('content-type') || '').split(';')[0];
  const served = /^image\/(jpeg|png|webp)$/.test(got) ? got : 'image/jpeg';
  const bytes = Buffer.from(await img.arrayBuffer());
  if (bytes.length < 3000) throw new Error(`tiny ${bytes.length}b`);
  const tag = crypto.createHash('md5').update(sourceUrl).digest('hex').slice(0, 6);
  const objectPath = `${speciesId}-${tag}.${extFor(served)}`;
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

async function patch(sp, pick, mirrored) {
  const r = await fetch(`${SB}/rest/v1/species?id=eq.${sp.id}`, {
    method: 'PATCH',
    headers: { ...REST, Prefer: 'return=minimal' },
    body: JSON.stringify({
      image_url: mirrored,
      image_license: pick.licence,
      image_attribution: pick.attribution,
      image_source: pick.source,
    }),
  });
  if (!r.ok) throw new Error(`patch ${r.status} ${(await r.text()).slice(0, 120)}`);
}

let queue = await loadSpecies();
if (LIMIT > 0) queue = queue.slice(0, LIMIT);
console.log(`species-photo-fill: ${queue.length} species without photo${DRY ? ' (dry)' : ''}`);

const counts = { sighting: 0, inaturalist: 0, openverse: 0, none: 0, failed: 0 };

async function worker() {
  for (;;) {
    const sp = queue.shift();
    if (!sp) return;
    try {
      const pick =
        (await fromSighting(sp).catch(() => null)) ??
        (await fromInat(sp).catch(() => null)) ??
        (await fromOpenverse(sp).catch(() => null));
      if (!pick) {
        counts.none++;
      } else {
        counts[pick.source]++;
        if (DRY) {
          console.log(
            `${sp.scientific_name.slice(0, 36).padEnd(36)} [${pick.source}] ${pick.licence ?? '-'} ${pick.label}`,
          );
        } else {
          const mirrored = await mirror(sp.id, pick.imageUrl);
          await patch(sp, pick, mirrored);
          console.log(
            `${sp.scientific_name.slice(0, 36).padEnd(36)} [${pick.source}] ${pick.licence ?? '-'} ${pick.label}`,
          );
        }
      }
    } catch (e) {
      counts.failed++;
      console.log(`  ! ${sp.scientific_name}: ${e.message}`);
    }
    await sleep(DELAY_MS);
  }
}

await Promise.all(Array.from({ length: CONCURRENCY }, worker));
console.log(
  `\nfilled: sighting ${counts.sighting}, inaturalist ${counts.inaturalist}, openverse ${counts.openverse}; none ${counts.none}, failed ${counts.failed}`,
);
