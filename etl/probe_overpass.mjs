const q = `[out:json][timeout:60];
node["amenity"="dive_centre"](38.0,12.0,38.5,12.5);
out center tags;`;

const mirrors = [
  'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
  'https://overpass.osm.jp/api/interpreter',
  'https://overpass.osm.ch/api/interpreter',
];

async function hit(url, withUa) {
  const headers = { 'Content-Type': 'application/x-www-form-urlencoded' };
  if (withUa) headers['User-Agent'] = 'BenthyoETL/1.0 (https://benthyo.com; dive-site ETL)';
  const t0 = Date.now();
  try {
    const r = await fetch(url, { method: 'POST', headers, body: `data=${encodeURIComponent(q)}` });
    const body = (await r.text()).slice(0, 90).replace(/\s+/g, ' ');
    return `${r.status} ${Date.now() - t0}ms  ${body}`;
  } catch (e) {
    return `ERR ${e.message}`;
  }
}

for (const m of mirrors) {
  console.log('\n' + m);
  console.log('  no-UA :', await hit(m, false));
  await new Promise((r) => setTimeout(r, 3000));
  console.log('  with-UA:', await hit(m, true));
  await new Promise((r) => setTimeout(r, 3000));
}
