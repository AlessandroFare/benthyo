// Fill the empty (and the source-label) dive-site descriptions with a factual
// briefing composed from columns the row already has. See lib.mjs for why this
// is deterministic and not LLM prose.
//
// Writes through public.apply_site_briefings (migration 151) in batches, keeps
// the replaced text in metadata.description_original, and marks the row with
// metadata.briefing_version so a second run never touches it again.
//
// usage:
//   node etl/site-briefing/index.mjs --dry --limit 10
//   node etl/site-briefing/index.mjs --limit 500
//   node etl/site-briefing/index.mjs            # every site still missing one
//   node etl/site-briefing/index.mjs --ids ids.json

import fs from 'node:fs';
import path from 'node:path';

import { briefingFor, isJunkDescription } from './lib.mjs';

// ---- args ------------------------------------------------------------------
const argv = process.argv.slice(2);
const opt = (name, fallback = '') => {
  const i = argv.indexOf(`--${name}`);
  return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : fallback;
};
const flag = (name) => argv.includes(`--${name}`);

const DRY = flag('dry');
const LIMIT = Number(opt('limit', 0));
const BATCH = Math.max(1, Number(opt('batch', 400)));
const IDS = opt('ids') ? new Set(JSON.parse(fs.readFileSync(opt('ids'), 'utf8'))) : null;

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

async function rest(pathname, init = {}, attempt = 0) {
  const r = await fetch(`${SB}/rest/v1/${pathname}`, {
    ...init,
    headers: { ...REST, ...(init.headers || {}) },
  });
  if ((r.status === 429 || r.status >= 500) && attempt < 2) {
    await new Promise((resolve) => setTimeout(resolve, 1000 * (attempt + 1)));
    return rest(pathname, init, attempt + 1);
  }
  if (!r.ok) throw new Error(`${pathname}: ${r.status} ${await r.text()}`);
  return r;
}

// ---- sites -----------------------------------------------------------------
// Dive centres imported from OSM sit in the same table with an `amenity` tag;
// a briefing about a dive centre would be nonsense, so they stay out.
const FIELDS =
  'id,name,site_type,access_type,depth_min,depth_max,region,country_code,description,metadata';
const FILTERS = 'site_status=eq.dive_site&deleted_at=is.null&metadata->tags->>amenity=is.null';

async function batchRows() {
  const rows = [];
  for (let from = 0; ; from += 1000) {
    const r = await rest(
      `dive_sites?select=${FIELDS}&${FILTERS}&order=id&limit=1000&offset=${from}`,
    );
    const page = await r.json();
    for (const site of page) {
      if (IDS && !IDS.has(site.id)) continue;
      if (site.metadata?.briefing_version) continue;
      if (!isJunkDescription(site.description)) continue;
      const briefing = briefingFor(site);
      if (!briefing) continue;
      const original = (site.description ?? '').trim();
      rows.push({
        site_id: site.id,
        description: briefing,
        original_description: original.length > 0 ? original : null,
      });
      if (LIMIT > 0 && rows.length >= LIMIT) return rows;
    }
    if (page.length < 1000) break;
  }
  return rows;
}

// ---- run -------------------------------------------------------------------
const rows = await batchRows();
console.log(`site-briefing: ${rows.length} site(s) to fill${DRY ? ' (dry)' : ''}`);
if (DRY) {
  for (const row of rows.slice(0, 10)) console.log(`  ${row.site_id}  ${row.description}`);
  process.exit(0);
}

let written = 0;
for (let i = 0; i < rows.length; i += BATCH) {
  const chunk = rows.slice(i, i + BATCH);
  const r = await rest('rpc/apply_site_briefings', {
    method: 'POST',
    body: JSON.stringify({ p_rows: chunk }),
  });
  const count = Number(await r.json());
  written += count;
  console.log(`  ${Math.min(i + BATCH, rows.length)}/${rows.length} rows, ${written} written`);
}

console.log(`\nsite-briefing: ${written} description(s) written`);
