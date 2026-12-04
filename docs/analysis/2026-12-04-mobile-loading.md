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

R1–R4, R7 and R8 are in the tree. R5 and R6 stay open on purpose: both are
product/contract decisions, not loading bugs.

| # | What changed | Proof |
|---|---|---|
| R1 | `site_catalog_cache_web.dart` is a real IndexedDB cache (`benthyo_catalog`, store `kv`), one JSON record per cache file, keyed by the filter set. The map paints the cached answer first, then refreshes behind it. Migration 145 adds `region` to each point and a `version` to the answer. | 5.2 MB of chart JSON stored; on reload the chart is fully painted at 1.5 s ("All 50108") from IndexedDB. |
| R2 | `dive_site_catalog_version()` (migration 145). Cached answers carry the version; the chart asks for the 884-byte version and downloads the 2.2 MB answer only when it changed. | On reload: zero `dive_site_map_points_all`, only the 884-byte version check. |
| R3 | `diveSitesProvider` deleted. The Add Dive screen shows `_siteName`; the picker searches the catalogue server-side, and only once a query exists. | The 9 MB watch and the 8,000-row cap are gone; the picker reaches all 36,692 sites. |
| R4 | `operator_map_points()` (migration 145): every centre with coordinates in one answer. | 7,893 centres, 665 kB, one request instead of 8. |
| R7 | `SpeciesCatalogue` appends a 50-row page at a time and stops on a short page. | New unit test asserts offsets `[0, 50, 100]`, never 0 again. |
| R8 | `AppSound.init()` only reads the preference; players and the audio session are created on the first sound. | Boot no longer fetches the 7 audio files. |

Measured on a local release build with Playwright, same browser profile:

- first visit after login: one `dive_site_map_points_all`, 2.31 MB, stored as
  5.2 MB of JSON in IndexedDB (localStorage's ~5 MB origin cap is why IndexedDB);
- reload: chart complete at 1.5 s from IndexedDB, zero map RPC, two 884-byte
  version checks (the screen settles twice at boot, like the profile query before it);
- the catalogue version matched, so nothing was downloaded again.

`flutter analyze` stays at the 21-issue baseline with 0 errors, `flutter test`
passes 177/177, and `flutter build web --release` builds.

## What not to do

- Don't add a new REST endpoint for this. The reads are Supabase RPCs by design;
  a cache/version RPC is the same shape.
- Don't paginate the map by viewport without the cache: panning would queue
  requests and feel worse than today.
- Don't touch Riverpod/go_router or the offline-first design.
- Don't "optimise" by dropping `wreck_registry` silently: 13,418 points are a
  product decision, not a bug.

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
