const fs = require('fs');
const env = fs.readFileSync('C:/Users/alefare/scuba/oceanlog/.env', 'utf8');
const url = env.match(/^DATABASE_URL=(.*)$/m)[1].trim();
const { Client } = require('pg');
(async () => {
  const c = new Client({ connectionString: url, ssl: { rejectUnauthorized: false }, connectionTimeoutMillis: 15000 });
  try {
    await c.connect();
    const v = await c.query('select version() as v, current_user as u');
    console.log('OK', v.rows[0].u, '|', v.rows[0].v.slice(0, 40));
    await c.end();
  } catch (e) {
    console.log('FAIL', e.message);
    try { await c.end(); } catch {}
  }
})();
