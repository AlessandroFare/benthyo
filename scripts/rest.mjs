/**
 * Query PostgREST with the service key.
 *
 * The REST path is the only one that answers reliably from here: Supavisor
 * wedges for external clients, so scripts/prod-sql.mjs needs the direct IPv6
 * address for anything the pooler would normally serve.
 *
 *   node scripts/rest.mjs "operators?select=id,name&limit=3"
 *   node scripts/rest.mjs "rpc/match_sightings_to_nearby_sites" '{"p_source":"obis"}'
 */
import { readFileSync } from 'fs';

const env = readFileSync(new URL('../.env', import.meta.url), 'utf8');
const url = env.match(/^SUPABASE_URL=(.*)$/m)?.[1]?.trim();
const key = env.match(/^SUPABASE_SERVICE_ROLE_KEY=(.*)$/m)?.[1]?.trim();
if (!url || !key) throw new Error('SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY missing');

const path = process.argv[2];
if (!path) {
  console.error('usage: node scripts/rest.mjs "<path?query>" [json-body]');
  process.exit(2);
}
const body = process.argv[3];

const started = Date.now();
const res = await fetch(`${url}/rest/v1/${path}`, {
  method: body ? 'POST' : 'GET',
  headers: {
    apikey: key,
    Authorization: `Bearer ${key}`,
    'Content-Type': 'application/json',
  },
  body,
});
const text = await res.text();
console.log(`status=${res.status} after=${((Date.now() - started) / 1000).toFixed(1)}s`);
console.log(text.slice(0, 2000));
