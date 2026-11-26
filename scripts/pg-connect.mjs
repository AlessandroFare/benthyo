/**
 * One place for the production database connection used by the scripts.
 *
 * The read/write path is the pooler in DATABASE_URL, but Supavisor on this
 * project wedges for external clients (TCP connects, the SSLRequest is never
 * answered). The direct host is IPv6-only, so this tries the pooler first and
 * falls back to the database's IPv6 address, taken from DNS.
 */
import { readFileSync } from 'fs';
import dns from 'dns/promises';
import { Client } from 'pg';

export function readDatabaseUrl() {
  const env = readFileSync(new URL('../.env', import.meta.url), 'utf8');
  const raw = env.match(/^DATABASE_URL=(.*)$/m)?.[1]?.trim();
  if (!raw) throw new Error('DATABASE_URL missing from .env');
  return raw;
}

export async function connect() {
  const raw = readDatabaseUrl();
  const url = new URL(raw);
  const pass = encodeURIComponent(decodeURIComponent(url.password));

  const candidates = [raw];
  try {
    const ref = decodeURIComponent(url.username).split('.')[1];
    const [aaaa] = await dns.resolve6(`db.${ref}.supabase.co`);
    if (aaaa) candidates.push(`postgresql://postgres:${pass}@[${aaaa}]:5432${url.pathname}`);
  } catch {
    // No IPv6 record; the pooler is the only route.
  }

  let lastError;
  for (const connectionString of candidates) {
    const client = new Client({
      connectionString,
      ssl: { rejectUnauthorized: false },
      connectionTimeoutMillis: 20000,
      keepAlive: true,
    });
    try {
      await client.connect();
      return client;
    } catch (err) {
      lastError = err;
      await client.end().catch(() => undefined);
    }
  }
  throw lastError;
}
