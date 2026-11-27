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
  '404.html',
  'robots.txt', '_redirects', '_headers',
  'assets/styles.css', 'assets/explore.css', 'assets/explore.js', 'assets/catalog.js', 'assets/site.js',
  'assets/home.js',
  'assets/app-demo.css', 'assets/app-demo.js',
  'assets/demo.js',
  'assets/favicon.svg', 'assets/logo.svg', 'assets/appstore.svg', 'assets/googleplay.png',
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

// ----------------------------------------------------------- generated pages
const generated = buildPages();

// ------------------------------------------------------- explore snapshots
// scripts/explore-data.mjs writes these. Regenerate before building when the
// ETL has changed: `node scripts/explore-data.mjs` (or `pnpm explore:data`).
const exploreSrc = path.join(here, 'assets', 'explore');
if (fs.existsSync(exploreSrc)) {
  fs.cpSync(exploreSrc, path.join(out, 'assets', 'explore'), { recursive: true });
}

// -------------------------------------------------------- substitute + report
function walk(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else if (entry.name.endsWith('.html')) {
      let html = fs.readFileSync(full, 'utf8');
      let touched = false;
      for (const [token, markup] of Object.entries(partials)) {
        if (html.includes(token)) { html = html.replaceAll(token, markup); touched = true; }
      }
      if (touched) fs.writeFileSync(full, html);
    }
  }
}
walk(out);

const count = (dir) => fs.readdirSync(dir, { withFileTypes: true })
  .reduce((n, e) => n + (e.isDirectory() ? count(path.join(dir, e.name)) : 1), 0);
const bytes = (dir) => fs.readdirSync(dir, { withFileTypes: true })
  .reduce((n, e) => n + (e.isDirectory() ? bytes(path.join(dir, e.name)) : fs.statSync(path.join(dir, e.name)).size), 0);

console.log(
  `dist/ staged: ${count(out)} files, ${bytes(out) / 1024 / 1024 >= 1
    ? (bytes(out) / 1024 / 1024).toFixed(1) + ' MB'
    : (bytes(out) / 1024).toFixed(0) + ' KB'} (${generated} generated pages)`,
);
