# Scraping dive.site into a records file

dive.site publishes no bulk API: `sitemap.xml` 404s, and a plain HTTP request
gets Cloudflare's `403 Just a moment...`. The catalogue is server-rendered, and
each site page hides its coordinate in an inline `var markerSites = [...]`; the
name and destination come from `<title>` ("NAME dive site in REGION").

Everything below runs in the in-app browser console **on a dive.site tab**, so
requests carry Cloudflare's clearance cookie. dive.site throttles bursts hard
(429 then a challenge after ~100 rapid requests), so keep concurrency low.

## 1. Enumerate every site slug

```js
// From https://dive.site/locations/ (the tree is in one 2 MB page).
window.__countries = [...new Set([...document
  .querySelectorAll('a[href^="https://dive.site/in/"]')]
  .map(a => a.href))]
  .filter(u => new URL(u).pathname.replace(/\/$/, '').split('/').filter(Boolean).length === 3);

window.__slugs = {}; window.__i = 0;
// Repeat with concurrency ~8 across countries until __i === __countries.length.
```

Each country page paginates with `?page=N`; read `Page 1 / N` from the first
page and fetch the rest, collecting every `/explore/site/<slug>` link.

## 2. Read coordinates for the slugs you need

The full crawl is ~5,400 pages; compare against our catalogue first and fetch
only the ones we lack (`scripts/_dive-site-dedupe.mjs`). Then:

```js
// concurrency 2, 300 ms gap, abort on 429/403 and re-solve the challenge
// by navigating to the site once before resuming.
for (const slug of queue) {
  const html = await (await fetch('/explore/site/' + slug)).text();
  const title = (html.match(/<title>([^<]*)<\/title>/) || [])[1] || '';
  const [name, region] = title.split(' dive site in ');
  const ll = html.match(/"longitude":"([-\d.]+)","latitude":"([-\d.]+)"/);
  // -> { slug, name, lat: +ll[2], lng: +ll[1], region }
}
```

Write the array to `etl/data/dive-site-records.json` (gitignored) and run
`pnpm dive-site`. The importer decodes HTML entities, re-checks the live
catalogue and tags every row `metadata.source = "dive_site"`.