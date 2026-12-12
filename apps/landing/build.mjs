// Stage the static site into dist/ so the deploy does not upload shots/ or scripts.
//   node build.mjs && npx wrangler pages deploy dist --project-name benthyo
//
// Steps: copy the hand-written files, generate the marketing pages (pages.mjs),
// substitute the shared nav/footer/dock partials into every HTML file, then
// report what was staged.
import fs from 'node:fs';
import path from 'node:path';
import { buildPages } from './scripts/pages.mjs';

const here = path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1'));
const out = path.join(here, 'dist');

fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(path.join(out, 'assets'), { recursive: true });

// ------------------------------------------------------------- hand-written
const files = [
  'index.html', 'explore.html', 'support.html', 'dive-sites.html', 'centres.html', 'species.html',
  'privacy.html', 'terms.html',
  '404.html', 'relief.html',
  'robots.txt', '_redirects', '_headers',
  'assets/styles.css', 'assets/explore.css', 'assets/explore.js', 'assets/catalog.js', 'assets/site.js',
  'assets/relief.js',
  'assets/home.js',
  'assets/app-demo.css', 'assets/app-demo.js',
  'assets/demo.js',
  'assets/fonts/plus-jakarta-sans-var.woff2',
  'assets/icon.png', 'assets/favicon.png', 'assets/apple-touch-icon.png',
  'assets/appstore.svg', 'assets/googleplay.png',
];
for (const f of files) {
  const src = path.join(here, f);
  if (fs.existsSync(src)) fs.cpSync(src, path.join(out, f));
}
for (const f of fs.readdirSync(path.join(here, 'assets'))) {
  if (f.endsWith('.jpg')) fs.cpSync(path.join(here, 'assets', f), path.join(out, 'assets', f));
}
// Sample community media (assets/demo.js) — stills, one clip and the credits.
fs.cpSync(path.join(here, 'assets', 'demo'), path.join(out, 'assets', 'demo'), { recursive: true });

// ------------------------------------------------------------------ partials
const partials = {
  '<!--#nav-->': fs.readFileSync(path.join(here, 'partials', 'nav.html'), 'utf8'),
  '<!--#footer-->': fs.readFileSync(path.join(here, 'partials', 'footer.html'), 'utf8'),
  '<!--#dock-->': fs.readFileSync(path.join(here, 'partials', 'dock.html'), 'utf8'),
};

// -------------------------------------------------------------- live counts
// The catalogue counts live in assets/explore/meta.json (written by the ETL,
// see scripts/explore-data.mjs). Pages carry {{sites}} / {{wrecks}} / etc. and
// are filled here so the copy can never drift from the data. Hand-write a new
// number never; change the ETL and rebuild.
const meta = JSON.parse(fs.readFileSync(path.join(here, 'assets', 'explore', 'meta.json'), 'utf8'));
const num = (v) => v.toLocaleString('en-US');
const counts = {
  '{{sites}}': num(meta.sites.dive_site),
  '{{wrecks}}': num(meta.sites.wreck_registry),
  '{{records}}': num(meta.sites.total),
  '{{centres}}': num(meta.operators),
  '{{species}}': num(meta.species),
};

// ----------------------------------------------------------- generated pages
const generated = buildPages();

// ------------------------------------------------------- explore snapshots
// scripts/explore-data.mjs writes these. Regenerate before building when the
// ETL has changed: `node scripts/explore-data.mjs` (or `pnpm explore:data`).
const exploreSrc = path.join(here, 'assets', 'explore');
if (fs.existsSync(exploreSrc)) {
  fs.cpSync(exploreSrc, path.join(out, 'assets', 'explore'), { recursive: true });
}

// The home hero draws a zoomed-out cluster map; it does not need 50k points.
// Ship a spread sample so the first paint is not waiting on the full 6 MB.
const sitesOut = path.join(out, 'assets', 'explore', 'sites.json');
if (fs.existsSync(sitesOut)) {
  const rows = JSON.parse(fs.readFileSync(sitesOut, 'utf8'));
  const step = Math.max(1, Math.ceil(rows.length / 2500));
  const sample = rows.filter((_, i) => i % step === 0);
  fs.writeFileSync(
    path.join(out, 'assets', 'explore', 'sites-demo.json'),
    JSON.stringify(sample),
  );
}

// -------------------------------------------------------- substitute + report
function walk(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else if (entry.name.endsWith('.html') || entry.name.endsWith('.js')) {
      let text = fs.readFileSync(full, 'utf8');
      let touched = false;
      for (const [token, markup] of Object.entries(counts)) {
        if (text.includes(token)) { text = text.replaceAll(token, markup); touched = true; }
      }
      if (entry.name.endsWith('.html')) {
        for (const [token, markup] of Object.entries(partials)) {
          if (text.includes(token)) { text = text.replaceAll(token, markup); touched = true; }
        }
      }
      if (touched) fs.writeFileSync(full, text);
    }
  }
}
walk(out);

// ------------------------------------------------------------ sitemap + robots
// The catalogue is ~37k records behind JS shells; at least every staged page
// must be discoverable. Generated from the files we actually shipped, so it
// cannot list a page that does not exist.
function writeSitemap() {
  const urls = [];
  (function scan(dir, prefix) {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, e.name);
      if (e.isDirectory()) {
        scan(full, `${prefix}/${e.name}`);
        continue;
      }
      if (!e.name.endsWith('.html') || e.name === '404.html') continue;
      const rel = `${prefix}/${e.name}`;
      urls.push(rel === '/index.html' ? '/' : rel.replace(/\/index\.html$/, '/'));
    }
  })(out, '');
  const body = urls
    .sort()
    .map((u) => `  <url><loc>https://benthyo.pages.dev${u}</loc></url>`)
    .join('\n');
  fs.writeFileSync(
    path.join(out, 'sitemap.xml'),
    `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${body}\n</urlset>\n`,
  );
  const robots = path.join(out, 'robots.txt');
  const text = fs.readFileSync(robots, 'utf8').trimEnd();
  if (!text.includes('Sitemap:')) {
    fs.writeFileSync(robots, `${text}\nSitemap: https://benthyo.pages.dev/sitemap.xml\n`);
  }
  return urls.length;
}
const urlCount = writeSitemap();

const count = (dir) => fs.readdirSync(dir, { withFileTypes: true })
  .reduce((n, e) => n + (e.isDirectory() ? count(path.join(dir, e.name)) : 1), 0);
const bytes = (dir) => fs.readdirSync(dir, { withFileTypes: true })
  .reduce((n, e) => n + (e.isDirectory() ? bytes(path.join(dir, e.name)) : fs.statSync(path.join(dir, e.name)).size), 0);

console.log(
  `dist/ staged: ${count(out)} files, ${bytes(out) / 1024 / 1024 >= 1
    ? (bytes(out) / 1024 / 1024).toFixed(1) + ' MB'
    : (bytes(out) / 1024).toFixed(0) + ' KB'} (${generated} generated pages, ${urlCount} urls in sitemap)`,
);
