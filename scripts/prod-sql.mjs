/**
 * Run SQL against the production Supabase database.
 *
 * The connection (pooler first, then the database's IPv6 address) lives in
 * scripts/pg-connect.mjs.
 *
 *   node scripts/prod-sql.mjs --file supabase/migrations/089_x.sql
 *   node scripts/prod-sql.mjs --query "select count(*) from sightings"
 *   node scripts/prod-sql.mjs --no-timeout --query "select refresh_species_dive_site_stats()"
 *
 * --no-timeout lifts the role's statement_timeout for this session. It has to
 * be a session-level SET before the statement: a SET inside a function body is
 * read after the timer is armed and does not lift it (measured).
 */
import { readFileSync } from 'fs';
import { connect } from './pg-connect.mjs';

const args = process.argv.slice(2);
const fileArg = args.indexOf('--file');
const queryArg = args.indexOf('--query');
if (fileArg === -1 && queryArg === -1) {
  console.error('usage: node scripts/prod-sql.mjs (--file <path> | --query "<sql>")');
  process.exit(2);
}

const client = await connect();
try {
  // Long maintenance passes (the site-stats rebuild) exceed the role's 2-minute
  // statement_timeout; a session-level SET before the statement does apply.
  if (args.includes('--no-timeout')) await client.query('set statement_timeout = 0');
  const sql = fileArg !== -1 ? readFileSync(args[fileArg + 1], 'utf8') : args[queryArg + 1];
  const result = await client.query(sql);
  const results = Array.isArray(result) ? result : [result];
  for (const r of results) {
    console.log(JSON.stringify(r.rows ?? { command: r.command, rowCount: r.rowCount }));
  }
} finally {
  await client.end();
}
