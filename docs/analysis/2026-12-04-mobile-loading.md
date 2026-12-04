# Mobile / web loading — measured, 2026-12-04

Analysis only. Nothing in this document has been implemented.

## How it was measured

- Live web build (`https://benthyo-app.pages.dev`) driven with Playwright + Chrome
  headless, 1280×900, cold context (no cache), logging every response with its
  wire size and arrival time.
- The signed-in pass used the demo account and stopped on `/map`.
- Server side: the map RPC was timed directly against production Postgres with
  `node scripts/prod-sql.mjs` (cold and warm), and the JSON payload measured.

## The numbers

| Thing | Measured |
|---|---|
| First load, whole shell | 3.87 MB, 31 requests |
| `main.dart.js` | 11.1 MB on disk, 2.0 MB over the wire |
| CanvasKit wasm | 1.57 MB |
| Fonts + shaders + 7 sounds | ~250 KB |
| Login (token + user row) | 1.7 s after tapping Sign in |
| `dive_site_map_points_all` | **2.21 MB over the wire, arrives 7.8 s after tap** |
| Same RPC, JSON in Postgres | 4.92 MB, 0.80 s warm / 2.74 s cold |
| Points returned | **50,110** (36,692 `dive_site` + 13,418 `wreck_registry`) |
| `diveSitesProvider` (Add Dive picker) | 8,000 full rows = **9.0 MB JSON** |
| Operators layer | 7,894 rows, **8 sequential requests** of 1,000 |
| Species catalogue, first page | 50 rows = 108 KB |

After login the app makes exactly three Supabase calls (token, user, map points).
So the map answer is not one cost among many — it *is* the loading time.

## Findings, ranked by what the diver feels

**1. The map downloads the whole world before drawing anything.**
`_loadPoints` awaits the 2.2 MB answer, then builds 50k `ClusterMarker`s. At 3 s
the screen is still empty; at 8 s it is full. A cached copy is only read when the
request *fails* (`_fetchAllMapPoints` catches and falls back), never before it.
There is no stale-while-revalidate.

**2. On web there is no cache at all.**
`site_catalog_cache_web.dart` is a deliberate no-op (no filesystem), and the
shipped `flutter_service_worker.js` unregisters itself. Every reload on web pays
the full 2.2 MB again. On mobile the same answer is written gzipped to disk.

**3. Every settled search re-downloads the 2.2 MB.**
Typing in the chart search debounces 300 ms, then writes `diveSiteFiltersProvider`,
which re-runs the same all-points RPC with `p_query`. One search = one more 2.2 MB.

**4. "Add Dive" loads 9 MB before the diver picks a site — and it is also
incomplete.** `dive_log_create_screen.dart:1153` watches `diveSitesProvider`,
which selects `*` (28 columns) for 8,000 sites. The picker only needs id, name,
region, type, depth. Worse, `fetchAll` is capped at 8,000 rows ordered by name
and there are 36,692 `dive_site` rows, so the last 28,692 sites are not in the
picker at all. This is a correctness bug, not only a loading cost.

**5. The Centres layer is an N+1.**
`fetchMapPoints` pages 1,000 at a time, sequentially, for 7,894 rows: 8 round
trips for what one RPC could return in ~250 KB.

**6. The species catalogue refetches from zero.**
`speciesListProvider` asks for `pages * 50` rows on every page increment, so
scrolling to page 10 has downloaded 50+100+…+500 rows instead of 500.

**7. The shell is heavy but not the main cost.**
2.0 MB JS + 1.57 MB CanvasKit. Unavoidable without changing renderer/build; the
map answer is bigger than both together.

## Fixes, in the order I would do them

| # | Fix | Effect | Effort |
|---|---|---|---|
| R1 | Persist map points on web (IndexedDB) and paint the cached copy first, refresh behind it | Repeat opens < 1 s instead of 8 s | 1–2 d |
| R2 | `catalog_version()` (max updated_at + count); client re-downloads only when it changes | Kills the 2.2 MB on unchanged catalogues | 0.5 d |
| R3 | Add Dive picker: RPC with 5 columns, or search-as-you-type; removes the 8,000-row cap too | 9 MB → ~0.4 MB, and the picker finally sees all 36,692 sites | 0.5 d |
| R4 | One `operator_map_points()` RPC | 8 requests → 1 | 0.5 d |
| R5 | Map payload diet: `wreck_registry` off by default, `name` only for sites with sightings or verified | 4.9 MB → ~2.5 MB | 1 d + product call |
| R6 | Server-side grid at low zoom, viewport at high zoom | 4.9 MB → 30–150 KB | 2–3 d, changes the contract |
| R7 | Species pages append instead of refetch | linear instead of quadratic | 2 h |
| R8 | Don't `await AppSound.init()` before `runApp`; load the first sound lazily | a few hundred ms on cold start | 1 h |

R1+R2 together are the cheapest large win: the first visit stays as it is, every
visit after is instant, and the map never re-downloads a catalogue that did not
change. R6 is the correct long-term shape but it is the only one that changes the
data contract, so it should come after R1–R2 prove the cache works.

## Implemented the same day

R1–R8 are closed. R5 and R6 were product/contract decisions rather than loading
bugs, and both are decided below with the measured numbers.

| # | What changed | Proof |
|---|---|---|
| R1 | `site_catalog_cache_web.dart` is a real IndexedDB cache (`benthyo_catalog`, store `kv`), one JSON record per cache file, keyed by the filter set. The map paints the cached answer first, then refreshes behind it. Migration 145 adds `region` to each point and a `version` to the answer. | 5.2 MB of chart JSON stored; on reload the chart is fully painted at 1.5 s ("All 50108") from IndexedDB. |
| R2 | `dive_site_catalog_version()` (migration 145). Cached answers carry the version; the chart asks for the 884-byte version and downloads the 2.2 MB answer only when it changed. | On reload: zero `dive_site_map_points_all`, only the 884-byte version check. |
| R3 | `diveSitesProvider` deleted. The Add Dive screen shows `_siteName`; the picker searches the catalogue server-side, and only once a query exists. | The 9 MB watch and the 8,000-row cap are gone; the picker reaches all 36,692 sites. |
| R4 | `operator_map_points()` (migration 145): every centre with coordinates in one answer. | 7,893 centres, 665 kB, one request instead of 8. |
| R7 | `SpeciesCatalogue` appends a 50-row page at a time and stops on a short page. | New unit test asserts offsets `[0, 50, 100]`, never 0 again. |
| R8 | `AppSound.init()` only reads the preference; players and the audio session are created on the first sound. | Boot no longer fetches the 7 audio files. |

Measured on a local release build with Playwright, same browser profile:

- first visit after login: one `dive_site_map_points_all`, 1.66 MB gzipped
  (36,690 dive sites; migration 146 dropped the wreck registry), stored as
  4.3 MB of JSON in IndexedDB (localStorage's ~5 MB origin cap is why IndexedDB);
- reload: chart complete at 1.5 s from IndexedDB, zero map RPC, two 884-byte
  version checks (the screen settles twice at boot, like the profile query before it);
- the catalogue version matched, so nothing was downloaded again.

`flutter analyze` stays at the 21-issue baseline with 0 errors, `flutter test`
passes 177/177, and `flutter build web --release` builds.

## R5 and R6, decided

**R5 — wreck registry off, name diet rejected.** Migration 146 takes
`wreck_registry` (13,418 rows: Wikidata items and EMODnet charted wrecks) out of
the default chart. They were 27% of the points and never appeared in the site
list either, so the chart and the list now count the same catalogue. The data
stays in `dive_sites` for a future wreck layer.

The second half of R5 — `name` only for sites with sightings or a verified flag —
was measured and rejected. Names are 512 KB of the 4.27 MB answer (12% raw, about
0.2 MB gzipped), and the device-side search and every single-pin callout read
them (`map_screen.dart` `_showPoints`, `label: point.name`). Dropping them for
the ~34,000 sites without a sighting would save ~0.2 MB once and break search
and labels for almost the whole catalogue. The ids, which the client cannot
invent, are the real cost: 36-char UUIDs on every point.

**R6 — no server-side grid, by design.** The offline-first pillar decides this:
the chart keeps the whole catalogue on the device so a pan works with no signal,
and a viewport-scoped endpoint would replace one download per catalogue version
with one request per pan, each useless offline. The client clustering already
does the work R6 was meant to move: `marker_cluster_layer.dart` projects the
catalogue to Web Mercator once per load and buckets it per integer zoom (three
levels cached), so a pan costs nothing and a zoom step is one pass. Revisit only
if the catalogue passes ~150k sites or the gzipped answer passes ~3 MB; at
36,690 sites it is 1.66 MB, downloaded once and then version-checked (884 B).

Both decisions keep the contract added in migration 145; nothing else changes.

## Second live audit (same day) — what held and what was stale

A second, Playwright-measured audit landed against the **live** build and a
**public clone** of the repo. The live numbers confirm this work: IndexedDB
`benthyo_catalog` holds 3.19 MB, a warm reload makes 43–49 requests / 10–23 KB
with **no map RPC**, the version check is a 0.9 KB POST, and centres arrive in
one `operator_map_points` call. The map RPC now measures **1.63–1.66 MB wire**
for 36,690 points and ~1.0 s of client long tasks (decode + projection + first
marker build) on the 50,110-point answer it measured; migration 146 removed the
wrecks since.

Its code findings B1, B2, B5 and B7 describe an older clone (pre-6b87d66 /
0808514): `diveSitesProvider` and the 8,000-row Add Dive watch are gone, the
species list appends 50 rows per page (`offset = pages * 50`, with a test),
IndexedDB caching is in the tree (`git log -S benthyo_catalog` → 0808514), and
centres are one RPC. The only residue was a stale "web is a no-op" comment in
`site_catalog_cache.dart`, now corrected; the last 8,000-row path, `search('')`
falling back to `fetchAll()`, was deleted with `fetchAll` itself, so a search
sheet opened empty can no longer pull the table.

One real finding was new and is fixed: **boot blocked the first paint on the
Liquid Glass shader pre-warm** (`await LiquidGlassWidgets.initialize(...)` before
`runApp`, 705–883 ms long task). `main.dart` now starts Supabase, the tile cache
and the sound preference in parallel, calls `runApp`, and only then pre-warms the
shaders after the first frame. The first glass surface may pay one shader compile
later; no screen waits on a blank frame.

Two decisions from that audit:

- **B3, drop `name` from the map array: rejected, measured.** Names are 512 KB of
  the 4.27 MB JSON (12%, not the 25–30% estimated), and they power the on-device
  search and every pin callout. The ids are the larger cost (31%) and cannot be
  removed either. The decode win would be ~0.1 s for a broken search.
- **B6, custom service worker: not before launch.** Flutter 3.50 ships an
  815-byte kill-switch worker (`self.registration.unregister()` + navigate), so
  the web shell is not precached and a cold visit needs the network. A real
  precache needs versioned assets and an update path; a stale shell is worse than
  a network requirement. The catalogue and the session survive in IndexedDB; the
  mobile app remains the offline-first product. Revisit after launch.

## What not to do

- Don't add a new REST endpoint for this. The reads are Supabase RPCs by design;
  a cache/version RPC is the same shape.
- Don't paginate the map by viewport without the cache: panning would queue
  requests and feel worse than today.
- Don't touch Riverpod/go_router or the offline-first design.
- `wreck_registry` is out of the default chart (migration 146), deliberately; a
  separate wreck layer is the way back, not a quiet row filter.

## Open questions for the other models

1. How much of the 7.8 s is Dart JSON decoding of 50k nested arrays vs network?
   A timeline trace (`flutter run --profile` on web, or Chrome Performance) would
   separate them.
2. Is client-side clustering of 50k markers the real frame cost at low zoom, or
   is the first paint dominated by the network? Measure both.
3. Does `--wasm` (skwasm) change the shell cost meaningfully on this build?

---

# Prompt for other models

Copy everything between the fences.

````text
You are auditing the data-loading performance of Benthyo, a Flutter app (iOS,
Android and web) in C:\Users\alefare\scuba\oceanlog\apps\mobile. Read-only: do
not change code, do not deploy, do not write to the production database.

Context
- Flutter 3.50, Riverpod, go_router, supabase_flutter. Reads go straight to
  Supabase (PostgREST + RPCs); the Nest API is used for writes and a few flows.
- Offline-first is a product pillar. No subscription, no ads. Do not propose a
  new framework, state manager, router or backend.
- The live web build is https://benthyo-app.pages.dev. A demo login exists:
  demo@benthyo.com / BenthyoDemo2026! (it is a seeded account, safe to use).
- Chrome is at C:/Program Files/Google/Chrome/Application/chrome.exe.
  playwright-core is installed at
  C:/Users/alefare/scuba/.agents/skills/App Designer/app-designer/node_modules.

What is already measured (verify, don't just repeat)
- First load: 3.87 MB, 31 requests; main.dart.js 2.0 MB on the wire (11.1 MB
  raw), CanvasKit wasm 1.57 MB.
- After login the app makes 3 Supabase calls; the map RPC
  dive_site_map_points_all returns 50,110 points, 2.21 MB on the wire
  (4.92 MB JSON), arriving ~7.8 s after the tap. In Postgres the function takes
  0.80 s warm / 2.74 s cold.
- On web, core/offline/site_catalog_cache_web.dart is a no-op and the shipped
  service worker unregisters itself, so every reload re-downloads everything.
- The Add Dive screen watches diveSitesProvider: 8,000 full rows, 9.0 MB JSON,
  and because the fetch is capped at 8,000 of 36,692 dive sites ordered by name,
  the picker cannot reach the rest.
- The Centres map layer pages 1,000 rows at a time for 7,894 operators (8
  sequential requests).
- speciesListProvider refetches pages*50 rows from offset 0 on every increment.

Your job
1. Reproduce the timeline with a Playwright script (cold context, no cache):
   capture every request with wire size and arrival time, plus screenshots at
   1/3/5/8/12 s. Then repeat with a warm profile (second navigation) to prove
   what the cache does today.
2. Separate the costs: network vs JSON decode vs widget build vs marker
   clustering. If you can, record a Chrome Performance trace of the map screen
   and report the long tasks with their durations.
3. Read these files before proposing anything:
   lib/features/dive_sites/map_screen.dart (especially _loadPoints),
   lib/features/dive_sites/dive_sites_providers.dart,
   lib/features/dive_sites/map_explore_providers.dart,
   lib/features/operators/operators_providers.dart,
   lib/features/species/species_providers.dart,
   lib/features/dive_logs/dive_log_create_screen.dart (the picker),
   lib/core/offline/site_catalog_cache_web.dart and _io.dart,
   lib/core/widgets/main_navigation.dart, lib/main.dart.
4. Produce a ranked list of fixes. For each: the exact file and function, the
   expected effect with a number, the effort in hours/days, and the risk.
   Prefer the smallest change that removes a download or a wait.
5. Say explicitly what you could not measure and why.

Rules
- Never run `supabase db push`. Never write to production.
- Do not log in with any account other than the demo one.
- Keep the offline-first behaviour: any cache must degrade to the network, never
  the other way round.
- Report in Italian, numbers in the text, no filler.

Output
A. A table: cost, measured value, evidence (request/trace), confidence.
B. Per finding: what the user sees, the cause, the fix, effort, risk.
C. A "do first / do later / do not do" split with one line of reasoning each.
D. Anything in the numbers above that you could not reproduce, and what you saw
   instead.
````
