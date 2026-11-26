const fs = require('fs');
const env = fs.readFileSync('C:/Users/alefare/scuba/oceanlog/.env', 'utf8');
const url = env.match(/^DATABASE_URL=(.*)$/m)[1].trim();
const { Client } = require('pg');

async function tryPort(port) {
  const u = new URL(url.replace(/^postgresql:/, 'http:'));
  const conn = `postgresql://${u.username}:${u.password}@${u.hostname}:${port}/postgres`;
  const c = new Client({ connectionString: conn, ssl: { rejectUnauthorized: false }, connectionTimeoutMillis: 20000, query_timeout: 20000 });
  const t = Date.now();
  try {
    await c.connect();
    const v = await c.query('select current_user as u');
    console.log(`port ${port}: OK (${Date.now() - t}ms) user=${v.rows[0].u}`);
    await c.end();
    return true;
  } catch (e) {
    console.log(`port ${port}: FAIL (${Date.now() - t}ms) ${e.message}`);
    try { await c.end(); } catch {}
    return false;
  }
}

(async () => {
  await tryPort(6543);
  await tryPort(5432);
})();