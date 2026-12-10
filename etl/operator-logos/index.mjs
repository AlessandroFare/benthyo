// Brand visuals for dive centres from their own websites: og:image as the
// public cover, the site icon as the logo. The app reads
// `metadata.cover_url` / `metadata.logo_url` and falls back to a generated
// monogram tile, so this job needs no app release to show its work.
//
// Licence posture: the cover is the image the centre itself publishes for
// sharing (its storefront hero); we mirror a copy into our Storage like
// site-photos does for Commons, with the source recorded. Claimed listings
// are skipped — owners manage their own visuals from the dashboard.
//
// usage:
//   node etl/operator-logos/index.mjs --dry --limit 30
//   node etl/operator-logos/index.mjs --limit 500 --concurrency 4
//   node etl/operator-logos/index.mjs --recheck   # refresh rows already filled

import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

import {
  UA,
  extractIconLinks,
  extractOgImage,
  isUsableCover,
  pickIcon,
  websiteUrl,
} from './lib.mjs';

const argv = process.argv.slice(2);
const opt = (name, fallback = '') => {
  const i = argv.indexOf(`--${name}`);
  return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : fallback;
};
const flag = (name) => argv.includes(`--${name}`);

const DRY = flag('dry');
const RECHECK = flag('recheck');
const LIMIT = Number(opt('limit', 0));
const CONCURRENCY = Math.max(1, Number(opt('concurrency', 4)));
const DELAY_MS = Math.max(0, Number(opt('delay', 250)));
const BUCKET = 'site-media';
const MAX_COVER_BYTES = 2 * 1024 * 1024;
const MAX_ICON_BYTES = 300 * 1024;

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

async function loadOperators() {
  const out = [];
  for (let from = 0; ; from += 1000) {
    const page = await (
      await rest(`operators?select=id,name,website,metadata&website=not.is.null&order=id&limit=1000&offset=${from}`)
    ).json();
    for (const op of page) {
      if (op.metadata?.unclaimed === false) continue; // claimed: owner's own visuals
      if (!RECHECK && op.metadata?.logo_url && op.metadata?.cover_url) continue;
      out.push(op);
    }
    if (page.length < 1000) break;
  }
  return out;
}

async function fetchHomepage(url) {
  const r = await fetch(url, {
    headers: { 'User-Agent': UA, Accept: 'text/html,*/*' },
    redirect: 'follow',
    signal: AbortSignal.timeout(15000),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return { finalUrl: r.url, html: (await r.text()).slice(0, 300000) };
}

const extFor = (mime) => (mime === 'image/png' ? 'png' : mime === 'image/webp' ? 'webp' : 'jpg');

async function mirror(operatorId, kind, sourceUrl, maxBytes) {
  const img = await fetch(sourceUrl, {
    headers: { 'User-Agent': UA },
    signal: AbortSignal.timeout(20000),
  });
  if (!img.ok) throw new Error(`download ${img.status}`);
  const got = (img.headers.get('content-type') || '').split(';')[0];
  const served = /^image\/(jpeg|png|webp)$/.test(got) ? got : 'image/jpeg';
  const bytes = Buffer.from(await img.arrayBuffer());
  if (bytes.length < 300 || bytes.length > maxBytes) return null;
  const tag = crypto.createHash('md5').update(sourceUrl).digest('hex').slice(0, 6);
  const objectPath = `operators/${operatorId}-${kind}-${tag}.${extFor(served)}`;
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
  if (!up.ok) throw new Error(`upload ${up.status}`);
  return `${SB}/storage/v1/object/public/${BUCKET}/${objectPath}`;
}

async function harvest(op) {
  const site = websiteUrl(op.website);
  if (!site) return null;
  const { finalUrl, html } = await fetchHomepage(site.toString());
  const base = new URL(finalUrl);
  let cover = null;
  const og = extractOgImage(html);
  if (og) {
    try {
      const absolute = new URL(og, base).toString();
      if (isUsableCover(absolute)) cover = absolute;
    } catch { /* relative junk */ }
  }
  let icon = pickIcon(extractIconLinks(html), base);
  if (!icon) icon = new URL('/favicon.ico', base).toString();
  return { cover, icon };
}

async function patch(op, fields) {
  const r = await fetch(`${SB}/rest/v1/operators?id=eq.${op.id}`, {
    method: 'PATCH',
    headers: { ...REST, Prefer: 'return=minimal' },
    body: JSON.stringify({ metadata: { ...(op.metadata ?? {}), ...fields } }),
  });
  if (!r.ok) throw new Error(`patch ${r.status} ${(await r.text()).slice(0, 120)}`);
}

let queue = await loadOperators();
if (LIMIT > 0) queue = queue.slice(0, LIMIT);
console.log(`operator-logos: ${queue.length} centre(s)${DRY ? ' (dry)' : ''}`);

const counts = { cover: 0, logo: 0, neither: 0, failed: 0 };

async function worker() {
  for (;;) {
    const op = queue.shift();
    if (!op) return;
    try {
      const found = await harvest(op);
      if (!found || (!found.cover && !found.icon)) {
        counts.neither++;
        console.log(`  - ${op.name}: no usable visuals`);
      } else {
        const fields = {};
        if (found.cover) {
          const mirrored = DRY ? null : await mirror(op.id, 'cover', found.cover, MAX_COVER_BYTES).catch(() => null);
          fields.cover_url = mirrored ?? found.cover;
          fields.cover_source = mirrored ? 'website_og_mirrored' : 'website_og';
          counts.cover++;
        }
        if (found.icon) {
          // Icons are only stored once mirrored: an unverified /favicon.ico
          // guess is often a 404, and the app derives the Google favicon
          // service URL at runtime when no logo_url is stored.
          const mirrored = DRY ? null : await mirror(op.id, 'logo', found.icon, MAX_ICON_BYTES).catch(() => null);
          if (mirrored) {
            fields.logo_url = mirrored;
            fields.logo_source = 'website_icon_mirrored';
            counts.logo++;
          } else if (DRY) {
            counts.logo++;
            console.log(`    icon (dry): ${found.icon.slice(0, 120)}`);
          }
        }
        if (!DRY) await patch(op, fields);
        console.log(
          `${op.name.slice(0, 40).padEnd(40)} cover=${fields.cover_source ?? '-'} logo=${fields.logo_source ?? '-'}`,
        );
        if (DRY && fields.cover_url) console.log(`    og: ${String(fields.cover_url).slice(0, 120)}`);
      }
    } catch (e) {
      counts.failed++;
      console.log(`  ! ${op.name}: ${e.message}`);
    }
    await sleep(DELAY_MS);
  }
}

await Promise.all(Array.from({ length: CONCURRENCY }, worker));
console.log(
  `\ncentres: cover ${counts.cover}, logo ${counts.logo}, neither ${counts.neither}, failed ${counts.failed}`,
);
if (counts.failed > 0 && counts.cover + counts.logo === 0) process.exitCode = 1;
