# External APIs and data sources — what each one can do, and what we got wrong

One page per source, always the same shape, so a capability we are not using
cannot hide again:

1. **What we call** — endpoint, file in `etl/`, env knobs.
2. **Limits** — documented rate, page, timeout and auth limits.
3. **Fields and controls we do not use** — the point of this file.
4. **Pitfalls we already hit** — with the fix and the ADR.
5. **Licence / attribution** — what we must show, and what we may store.

Rule that came out of writing this: **coverage and correctness are properties of
our query, not of the source.** A source that "has" 20,000 dive sites returns the
ones we ask for. The bugs below were mostly not API failures — they were gaps
between what the documentation offers and what our code asked: nine ocean boxes
instead of the globe, a budget read at the wrong level, a filter the server
compared as text.

Read this before adding a filter, a cap, or a new import.

---

## Status

| source | used for | state |
|---|---|---|
| Overpass API (OSM) | dive sites, dive centres, wrecks | 🟠 area queries + `OVERPASS_COUNTRIES` now in code; worldwide tag counts measured |
| OpenStreetMap tags | the actual schema behind Overpass | 🟠 `scuba_diving:maxdepth`/`:depth`/`:entry` now read; `dive:type` unverified |
| Wikidata (WDQS) | wreck registry + photos | 🟢 |
| Wikivoyage | dive-site listings | 🟠 503 `[[` names: splitter fixed + tests, re-run pending |
| Wikimedia Commons | species photos | 🟢 |
| EMODnet wrecks (WFS) | wreck registry | 🟠 built on `wwshipwrecks` (string depth, 5k cap); `heritageshipwrecks` (7,073 rows, decimal depth) unused |
| GMRT PointServer | seabed depth estimate | 🟢 new (ADR-020) |
| GBIF | sightings | 🟢 after the per-region budget fix |
| OBIS / SEAMAP | sightings | 🟢 |
| WoRMS | taxon ids | 🟢 |
| FishBase (parquet) | species enrichment | 🟢 |
| iNaturalist | sightings, images, taxa | 🟠 v1 has no `latitude`: fixed to read `geojson`, re-run pending |
| OpenDiveMap | dive sites | 🟢 |
| Scubaspot catalogue | dive sites (name + coords) | 🟢 `/api/map/sites`, 21,504 rows, robots allows `/api/map/` |
| dive.site | dive sites (name + coords) | 🟢 page crawl only (Cloudflare, no sitemap); 5,407 sites, 321 new |
| divemap (divemap.blue) | dive sites (name + coords + stated depth) | 🟢 public JSON API, Apache-2.0; 458 sites, 322 new |
| scuba.guide | dive sites + species + operators (+ destinations) | 🟢 imported facts only; attribution required, commercial licence pending (user contacting) |
| scubaboard.com/divesites | dive sites (name + type + coords, KML) | 🟢 imported facts only, CC-BY-SA 2.0 + attribution; 11,519 placemarks → 8,990 new |
| OpenDiving Commons (opendiving.app) | dive sites (name + coords + depth range) | 🟢 imported facts only, per-row licence (ODbL / CC0 / US-PD); 4,270 → 2,036 new |
| RapidAPI World Scuba Diving Sites | dive-site lookup (evaluated) | ⚪ 20 req/day, no pagination, 200-row cap — not a bulk source |
| Natural Earth GeoJSON | offline country + admin-1 lookup | 🟢 public domain, 1°/cell index + nearest-coast fallback |
| Apify Google Maps | operators | 🟢 ($1.58/run measured) |
| Nominatim / Photon | reverse geocoding | 🟠 2,962 operators have no country |
| DiveNumber | optional enrichment | ⚪ off |
| Tavily | species text | 🟢 |
| Groq / Google / Mistral / OpenRouter | dive-map vision (VLM path) | ⚪ OCR is the default |
| Open-Meteo | sea state in the app | 🟢 |
| Esri ArcGIS tiles (Ocean, Dark Gray, Boundaries and Places, Street, Imagery) | map layers | 🟢 public, no key, display only |
| Supabase (PostgREST + Realtime) | the database and chat | 🟢 |

---

## Pitfalls already paid for

**Overpass — coverage was nine ocean boxes.** `OVERPASS_REGIONS` in
`etl/shared/dive-site-utils.ts` is a list of bounding boxes covering the oceans.
Nothing inland (lakes, quarries, caves), nothing on the South American Atlantic
coast, southern Africa, Japan/Korea/China or the US west coast. A competitor
lists 93 sites in Austria and 192 in the Netherlands — all inland. The fix is the
documented **area query** (`area["ISO3166-1"="IT"]`), which covers a country
whole and returns its ISO code with the data, removing the `country_code = 'XX'`
problem (1,671 curated sites) at the same time.

**Overpass — the operator mapper kept the tags but not the country.** Fixed
2026-11-26. `etl/osm-operators/` maps `addr:*` → `address`, `website`, `phone`,
`email` into columns. It read only a tag-supplied `ISO3166-1:alpha2`/`addr:country`
for the country, so the 2,962 ocean-box operators with untagged elements had no
`country_code`. The mapper now falls back to the offline Natural Earth lookup
(`loadPlaceLookup`) from the element's own point, the same fix the dive-site
importers use; a point that lands in no country stays null. Existing rows were
backfilled with `pnpm operators:backfill-country` (`etl/scripts/backfill-operator-country.ts`,
which reads each operator's `location` and writes the country): **0 of 3,039 OSM
operators left without one.**

**Overpass — the depth tags the dive community actually uses were invisible.**
The query read `seamark:depth` (charted) but not `scuba_diving:maxdepth` /
`scuba_diving:depth` / `scuba_diving:entry` — a mapper's own survey of the site,
which is a *real* depth and beats the GMRT seabed estimate at the same pin. Same
family as ADR-020: an estimate must not stand where a stated value exists.

**EMODnet — the server's filter was a string comparison.** `CQL_FILTER=depth < 50`
on a layer where `depth` is text compared lexically: `"175"`, `"1200"` and
`"n/a"` all passed and it reported a plausible `matched=18820`. ADR-018: re-check
every rule in code against parsed values; use the server filter only as a coarse
pre-filter.

**EMODnet — a truthiness check accepted the literal `"n/a"`.** 3,113 rows (63% of
that source) were named "n/a". ADR-018: reject source filler values explicitly.

**Wikidata — four of the six category QIDs were the wrong item.** Fixed
2026-11-26. `etl/wikidata/index.ts` queries `P31/P279*` against a QID per
category, and the QIDs had been typed from memory: `Q206137` was meant to be
"coral reef" but is **Rockall**, `Q1435205` ("cenote") is a Czech village,
`Q740445` ("blue hole") is **mountain ridge**, and `Q271669` ("seamount") is
**landform** — the top of the class tree, so it pulled in glaciers, canyons and
escarpments. 9,045 landforms had landed as dive sites (glaciers in Antarctica,
crags in Derbyshire). The real QIDs are `Q11292` coral reef, `Q334743` cenote,
`Q7180402` blue hole, `Q503269` seamount. `wikidata.test.ts` now asks Wikidata
for the label behind each QID and fails when it is not the one the code claims —
a wrong constant here is silent and expensive. The 9,045 rows were soft-deleted
(only items that really belong to one of the four corrected classes survived,
checked live against Wikidata) and the corrected import added 747 real features
(107 coral reefs, 23 cenotes, 11 blue holes, 633 seamounts on Wikidata).

**Wikivoyage — a listing exists twice per page with two different names.**
Fixed 2026-11-26. A page carries the same site as a bare `{{marker}}` and as a
`see` listing whose name is a link (`[[Diving the Cape Peninsula/Windmill
Beach|Windmill Beach]]`). `runWikivoyageEtl` dedups on the listing name, so the
raw wikitext key of the two differed and both were imported (87 duplicate
rows). `parseListings` now runs `cleanSiteName` before the key is formed, so the
two collapse; the stray `[[`-marked markers were also shipped as geography
("The [[Tsitsikamma National Park", "[[Margate (KwaZulu-Natal)") and are gone.
487 rows were renamed and re-slugged in place.

**Operators — the same business mapped twice.** Fixed 2026-11-26. The OSM
operator import keys by slug, and the same dive centre is routinely mapped as
both a node and a building way (and again by the Google Maps crawl), so 568
rows were copies. `pnpm dedupe:operators`
(`etl/scripts/dedupe-operators.ts`) collapses same normalised name + country
within 100 m, copies the dropped row's empty contact fields onto the keeper,
and soft-deletes the rest; it runs in `run-all-data` after both imports.

**GBIF — an env knob did not mean what its name said.** `GBIF_MAX_RECORDS_PER_REGION`
was read as a per-taxon cap, so 26 taxa × 5,000 could fetch 130,000 rows for one
region. ADR-019: a budget is read once at the level its name claims, with a test.

**Wikidata/Wikivoyage — the source's own dump is not the API.** RLS
(`api.reeflifesurvey.com`) is dead; its data lives in OBIS, Zenodo and the AODN
WFS. An ETL must say which of those it reads.

**App side — a tile layer is not a dataset.** Esri Ocean, EMODnet bathymetry and
OpenSeaMap paint the map; we have no right to mine them for data, and the
bathymetry WCS is a separate service from the tiles.

**Landing side — the same rule, three Esri layers.** `apps/landing/assets/catalog.js`
and `explore.js` draw two base families from `server.arcgisonline.com` with no key:
`Ocean/World_Ocean_Base` (inverted in CSS and desaturated into a dark sea chart),
`Canvas/World_Dark_Gray_Base` (the "street" base) and
`Reference/World_Boundaries_and_Places` (place labels, on its own pane so the
invert filter never touches it). `Canvas/World_Dark_Gray_Reference` was tried as
the label layer and returns a blank tile below z3; `cartodb/dark_all` was tried and
now serves an "API KEY REQUIRED" watermark tile. Neither is used.

---

## Licences — what we may ship, and where we are exposed

The app is meant to take money (Stripe), so "free to use" is not the test;
"commercial use, redistribution and derivative data" is.

| source | licence | commercial? | in the product today |
|---|---|---|---|
| OpenStreetMap / Overpass | ODbL 1.0 | ✅ attribution + share-alike on derived DB | yes |
| OpenDiving Commons (pool as a whole) | ODbL 1.0; per-row CC0 / US-PD on the curated seeds | ✅ attribution + share-alike (its OSM seeds make it a Derivative DB of OSM) | yes — `metadata.opendiving_source` tells the two apart |
| Wikidata | CC0 | ✅ | yes |
| Wikivoyage text | CC BY-SA 4.0 | ✅ attribution (we store `license` + `page_title`) | yes |
| Wikimedia Commons images | per file, CC/PD whitelist | ✅ credit the **author** | yes |
| GBIF occurrences | per dataset, CC0/CC-BY | ✅ (check the dataset's own licence) | yes |
| OBIS occurrences | per dataset, CC-BY/CC0 | ✅ | yes |
| WoRMS taxonomy | CC BY 4.0 | ✅ attribution | yes |
| EMODnet wrecks + bathymetry | CC BY 4.0 | ✅ attribution + DTM DOI | yes |
| GMRT | citation requested | ✅ cite GMRT | yes |
| OpenSeaMap tiles | CC BY-SA 2.0 (data ODbL) | ✅ attribution, share-alike for data | display |
| Esri Ocean / Dark Gray / Boundaries and Places tiles | Esri Master Agreement | ✅ display only — **no deriving data** | display |
| Esri World Street Map / World Imagery tiles | Esri Master Agreement | ✅ display only | display (mobile) |
| **FishBase (parquet)** | **CC BY-NC 4.0** | ❌ **non-commercial** | **no — never run (0 rows)** |
| **Open-Meteo free API** | free tier = non-commercial | ❌ **subscriptions/ads need the paid plan** | **yes (sea state)** |
| Copernicus Marine (KD490, Med L4 gap-free 1 km) | Copernicus Marine licence / CC BY 4.0 | ✅ free, commercial allowed, attribution + DOI | no — probed 2026-12-03, not adopted (see below) |
| iNaturalist | per observation/photo, CC0–CC-BY-NC | ⚠️ must filter `license_code` | yes |
| Apify → Google Maps | Google ToS + Apify pay-per-result | ⚠️ scraped third-party content | yes (316 unclaimed operators) |
| Tavily (species text) | no storage/redistribution grant found | ⚠️ treat as unverified | yes (species descriptions) |

Three real exposures: **Open-Meteo is the only source of sea state in the app** and
its free tier forbids commercial use; **FishBase is NC** and its ETL is one
command away from running; **Tavily** grants no right to store the text we already
put into species descriptions. All three need a decision before launch, not after.

**Copernicus Marine — probed, not adopted (2026-12-03).** The path works with no
account: the ARCO Zarr store on `s3.waw3-1.cloudferro.com` is public, and reading a
blosc/lz4 chunk gives `KD490` for any Mediterranean point. The L4 gap-free 1 km
daily product (`OCEANCOLOUR_MED_BGC_L4_NRT_009_142`, dataset
`cmems_obs-oc_med_bgc-transp_nrt_l4-gapfree-multi-1km_P1D-m`, DOI
`10.48670/moi-00298`) returned a Secchi estimate of 14–17 m (Portofino), 30–35 m
(Ustica) and 34–42 m (Gozo) in late November 2026. It is not shipped because the
app has **no ground truth**: the 18 `dive_logs.visibility_m` rows in production are
the demo seed (a linear 10→24 m sequence), and the only real row (Ustica,
2026-12-01, 15 m) is half the satellite estimate. Without 50+ real rows across
several sites the correction cannot be fitted, and a 2× error is worse than no
number. Attribution if it is ever shipped: `Generated using E.U. Copernicus Marine
Service Information` plus the product DOI, and an explicit "estimate" label —
Secchi is not a diver's horizontal visibility. Probe: `etl/probe-cmems-kd490.py`.

---

## Overpass API (OpenStreetMap)

**What we call.** `etl/overpass/index.ts` (dive sites) and
`etl/osm-operators/index.ts` (operators), queries built in
`etl/shared/dive-site-utils.ts` (`buildOverpassQuery`, `buildOperatorQuery`,
`countryRegions`, `WORLD_COUNTRY_CODES`). Knobs: `OVERPASS_API_URL`,
`OVERPASS_REGIONS`, `OVERPASS_COUNTRIES`, `OVERPASS_TILE_SPAN_DEG`,
`OVERPASS_PASSES`. Mirrors in `OVERPASS_MIRRORS`; `overpass.osm.ch` was removed
because it answers `elements: []` for queries the main instance answers.

**Documented limits.** overpass-api.de (FOSSGIS): ≤10,000 queries/day, ≤1 GB/day,
≤10 min/day of processing; **regular use is divided by 100** (<100 queries,
<10 MB/day) — a global sweep does not fit that, so it needs a mirror or a
self-hosted instance. No parallel scripts; identifying User-Agent required;
pause 30 s on 429/406; commercial use → self-host or a paid mirror. Query budget
`[timeout:180]` default, `[maxsize:512 MB]` default. Mirrors with no stated
ceiling: VK Maps, private.coffee (notify them for large runs). Several mirrors
have **no attic data**, so `[date]`/`[diff]` silently fail there. Exceeding
`maxsize`/`timeout` aborts the server query (non-OK HTTP) — but note that a
mirror can also answer 200 with a short result, which is silent truncation.

**Measured today (`out count`, worldwide, no bbox).** This is the honest ceiling
for anything we can take from OSM alone:

| query | worldwide |
|---|---|
| `sport=scuba_diving` with a name (node/way/relation) | **4,188** |
| `sport=scuba_diving`, named or not | **4,769** |
| `historic=wreck` with a name | 2,044 |
| `amenity=dive_centre` + `shop=scuba_diving` | could not be measured (mirrors at capacity) |

So OSM can never supply 21,504 dive sites: the competitor's number is a
dive-centre catalogue, not OSM. Our job is to take all ~4,769 and make each one
richer (depth, type, entry, fauna), which is already true of ours.

**Fields and controls we do not use.**

- **Area queries instead of bounding boxes** — ✅ implemented. `OVERPASS_COUNTRIES=all`
  (or a comma list of ISO codes) adds one `area["ISO3166-1"=..][admin_level=2]`
  query per country; `OVERPASS_REGIONS` still selects the ocean boxes. Off by
  default because 249 area queries is past the free overpass-api.de budget
  ("regular use ÷ 100" = <100/day): a global sweep wants a mirror (kumi.systems,
  private.coffee) or a self-hosted instance. Area ids are `3600000000 + relation
  id`; areas are precomputed with a lag of hours. Areas exist only for relations
  that carry a name/postal tag, which is why the boxes are kept alongside.
- ✅ **`sport:scuba_diving=yes`** (a site shared with another sport) is now
  queried; `scuba_diving:divespot=yes` and `club=scuba_diving` are still not
  (`club` is an operator, not a site).
- ✅ **Depth and entry data**: `scuba_diving:maxdepth` → `scuba_diving:depth` →
  `seamark:depth` now feed `depth_max` (parsed, first number wins), and
  `scuba_diving:entry` feeds `access_type`. `scuba_diving:hazard` and
  `scuba_diving:drift` are still ignored (no column).
- **`out center` vs `out geom`** — ways and relations carry no coordinates
  without one of them; `out center` is the bbox centre and can fall *outside* a
  polygon (a reef drawn as an area). We use `out center tags`.
- **Incremental fetches**: `changed:"d1","d2"` (fastest, can be the only filter)
  and `newer:"date"`, plus `[diff]`/`[adiff]` — no full re-sweep needed. Still
  unused; every run is a full sweep.
- Deprecated tags we correctly ignore: `sport=diving`, `shop=dive`,
  `shop=diving`, `scuba_diving:dangers`. `dive:type` is not on any tag page —
  do not add it.

**Pitfalls we already hit.** CSV output gives no error signal, so a short result
can be silent truncation — we use JSON for that reason. A bbox smaller than the
data still times out if the query is expensive: hence tiling. Adjacent boxes
overlap (caribbean/north_atlantic, southeast_asia/indian_ocean) and boxes overlap
the country areas, so the same element arrives twice: `runOverpassEtl` and
`runOsmOperatorsEtl` now de-duplicate by `type/id` before mapping, or the second
copy would mint a second slug and a second row.

**Licence.** ODbL 1.0. Attribution "© OpenStreetMap contributors" wherever the
data appears; a derived database must stay ODbL (this affects any future public
data export, not the app itself).

---

## Wikidata (WDQS), Wikivoyage, Wikimedia Commons

**What we call.** `etl/wikidata/index.ts` (SPARQL, `WIKIDATA_SPARQL_URL`),
`etl/wikivoyage/index.ts` (`WIKIVOYAGE_API_URL`, `WIKIVOYAGE_MAX_PAGES`),
`etl/species-photos/index.mjs` (Commons categories, `COMMONS_API_URL`).

The photo ETL reads `Category:<binomial>` only (not full-text search), mirrors
the file into our Storage bucket and refuses maps, museum labels, scanned book
pages, comparative plates (three or more taxa named in the caption) and NC/ND
licences. A photograph always beats a drawing; with `--illustration` a drawing
is accepted as a stand-in when the category holds no photo, named after the
taxon (or its synonym) in the caption. Those rows carry
`image_source = wikimedia_illustration` so the app credits them as
"Illustration:" instead of "Photo:".

**Documented limits.** WDQS: hard 60 s per query, one client ≤60 s of processing
per 60 s, ≤30 error queries/min, anonymous ≈4 qps / ≤240 req/min, 429 carries
`Retry-After`, a missing/generic User-Agent gets blocked. POST for long queries.
The **v2 endpoint (`query-next.wikidata.org`, QLever) drops geospatial**
(`wikibase:around`, `wikibase:box`, `geof:distance`) and the `mwapi` service — do
not switch to it while we filter by coordinates. MediaWiki: serial requests, no
parallelism, batch titles with `|` (≤50), `maxlag=5` on jobs, `Retry-After` on
429, UA required or HTTP 403 (a `maxlag` error comes back as HTTP 200 with a body
— parse the body, not the status).

**Fields and controls we do not use.**

- `wikibase:label` automatic mode (`?itemLabel`) — localised labels without
  manual label joins. We query `label_en/it/es` by hand.
- **P4511 "vertical depth"** is the correct depth property (we already use it —
  P2044 is elevation above sea level and was the trap). P5524 is horizontal
  depth. `Q2141554` recreational dive site / `Q26205080` underwater diving site
  are the `P31` values for dive sites, which we do not query at all.
- Wikivoyage wikitext in **batches of 50 titles** via
  `action=query&prop=revisions&rvprop=content` — we fetch page by page.
  `{{listing}}` params (`name, alt, lat, long, url, hours, price, wikidata,
  wikipedia, image, content`) are all in the wikitext.
- Commons `iiprop=extmetadata` (we do use it) also returns `AttributionRequired`
  and `Credit`, which we do not store.

**Pitfalls.** A `{{listing}}` without `lat/long` has no coordinates and is
dropped — fine. Wikivoyage's re-use page asks API consumers for **one page per
30 s**; our rate limiter runs at 500 ms. The general API etiquette only asks for
serial requests, so the two documents disagree; batching 50 titles per request
satisfies both and is the fix.

**Licence.** Wikidata CC0. Wikivoyage text CC BY-SA 4.0 — we store `license` and
`page_title`, which is the attribution; a derivative must stay CC BY-SA. Commons:
free licences only, credit the **author** (we store `Artist`), and a few
Wikivoyage images are non-free — Commons-only is the safe path.

---

## GBIF, OBIS, WoRMS, FishBase

**What we call.** `etl/gbif/index.ts`, `etl/obis/index.ts`,
`etl/seamap/index.ts` (OBIS megafauna), `etl/worms/index.ts`,
`etl/fishbase/index.ts`. Knobs: `GBIF_MAX_RECORDS_PER_REGION`,
`GBIF_MAX_RECORDS_PER_TAXON`, `OBIS_MAX_RECORDS`, `SEAMAP_MAX_RECORDS`,
`WORMS_*`, `FISHBASE_*`.

**Documented limits.** GBIF search: `limit` caps at **300**, and
**offset + limit ≤ 100,000** (`offset=100001` → HTTP 400). Beyond that the
documented route is the **download API** (`POST /v1/occurrence/download/request`,
registered user + HTTP Basic, poll the key, then fetch `downloadLink`), which is
uncapped and gives a citable DOI. OBIS v3: `size` caps at **10,000**, deep paging
via `after=<last id>` (cursor), `areaid=<MRGID>` filters by Marine Regions area.
WoRMS: **204 with an empty body** means "no match" — not 404. Wikivoyage aside,
none of these publish a per-second number; all publish "do not harvest, use the
dump".

**Fields and controls we do not use.**

- GBIF download API — the only honest way to pull a whole taxon or region.
- GBIF `issues[]` (e.g. `TAXON_MATCH_HIGHERRANK`, `COORDINATE_ROUNDED`) to reject
  bad records *before* they land, instead of filtering after.
- OBIS `after=` cursor and `areaid` (MRGID) instead of offset windows.
- OBIS `aphiaID` + `scientificNameID` (LSID) as the cross-source join key —
  WoRMS AphiaID is the one stable id both GBIF and OBIS can be mapped to.
- WoRMS: the documented instruction is to **use the database dump**, not the
  REST API, for bulk work; also `children`/`synonyms`/`classification`, which
  would let us collapse synonyms properly.
- FishBase: `DepthRangeShallow`/`DepthRangeDeep`, `DemersPelag`, common names —
  all real, all **NC** (next paragraph).

**Pitfalls.** We hit the lexical `depth < 50` and the `"n/a"` name on EMODnet,
and the per-taxon cap misreading on GBIF (ADR-018, ADR-019). Same family:
`filterNewSightings` makes a re-run cheap but **does not deepen coverage** —
GBIF returns the same first-N prefix per taxon.

**Licence.** GBIF and OBIS are per-dataset CC0/CC-BY: check the dataset, not the
portal. WoRMS CC BY 4.0. **FishBase parquet is CC BY-NC 4.0 (non-commercial)** —
the ETL has never written a row (`metadata.fishbase` count is 0 in production),
so nothing to remove today, but it must not run for a commercial product without
permission from the FishBase team.

---

## Bathymetry, sea state and map tiles

**What we call.** `scripts/backfill-depth.mjs` → GMRT PointServer. The app
(`apps/mobile/lib/core/config/map_config.dart`,
`features/dive_sites/services/marine_currents_service.dart`) → Open-Meteo
weather + marine, Esri Ocean / World Street / World Imagery basemaps, EMODnet
bathymetry baselayer + contours, OpenSeaMap seamarks. The landing chart
(`apps/landing/assets/{catalog,explore}.js`) → Esri Ocean Base + Dark Gray Base +
Boundaries and Places, three layers, no EMODnet and no OpenSeaMap.

**Documented limits and the better option.**

- **EMODnet Bathymetry has a documented single-point query**:
  `GET https://rest.emodnet-bathymetry.eu/depth_sample?geom=POINT(lon lat)` →
  min/max/avg/stdev/smoothed for that grid cell, plus the source. Grid: DTM 2024
  ≈ 1/16′ (**~115 m**), HR-DTM in selected areas 1/32–1/512′, GEBCO 2019 (~500 m)
  outside Europe. That is **finer and more uniform than GMRT nearshore in Europe**
  and it is the source whose tiles we already display. There is also
  `/depth_profile?geom=LINESTRING(...)` for a transect.
- GMRT: `PointServer` returns the highest-resolution available (swath ≈100 m);
  `GridServer` can return a **whole area in one request** instead of 3,097 point
  calls. `elevation` is signed metres (we convert).
- Open-Meteo free tier: **<10,000 calls/day, 5,000/hour, 600/min, per IP**, and
  **non-commercial only**. Marine variables we already pay the call for and do
  not show: `sea_level_height_msl` (tide), `ocean_current_velocity/direction`,
  `swell_wave_*` splits, `sea_surface_temperature`. One request can carry many
  coordinates. Tides/currents are computed at 0.08° (~8 km) and are explicitly
  **not for navigation**.
- Esri Ocean Basemap: public, no key, display-only, "not for navigation"; the
  legacy layer is in mature support and retires in Dec 2029. Deriving data from
  the tiles is not covered by any licence we hold.
- Landing chart: the same Esri terms cover Ocean Base, Dark Gray Base and
  Boundaries and Places. Ocean Base stops returning tiles past z12, so the landing
  chart switches to the Dark Gray base at z≥9 (`catalog.js` default `z >= 9 ?
  'street' : 'ocean'`) rather than showing an empty basemap up close.
- OpenSeaMap: tiles CC BY-SA 2.0, the seamark data ODbL (share-alike on derived
  data).

**Pitfall we paid for.** GMRT answers with the *seabed at the pin*, so 1,331 of
3,097 pins fell on land and 210 in water shallower than 5 m. Neither service can
separate a small pinnacle from the surrounding seabed at 115 m resolution — the
value is a bound, never the dive profile (ADR-020).

**Licence.** EMODnet CC BY 4.0 (attribute + DTM DOI
`10.12770/cf51df64-56f9-4a99-b1aa-36b8d7b743a1`). Open-Meteo data CC BY 4.0 with
the attribution string `Weather data by Open-Meteo.com`, **but the free API tier
is non-commercial**: subscriptions or ads require the paid plan. GMRT asks for a
citation.

---

## EMODnet wrecks, OpenDiveMap, Apify, DiveNumber

**What we call.** `etl/emodnet-wrecks/index.ts` (`emodnet:wwshipwrecks`),
`etl/opendivemap/index.ts`, `etl/apify-google-maps/index.ts`,
`etl/divenumber/index.ts` (off). Knobs: `EMODNET_WRECK_MAX_ROWS`,
`OPENDIVEMAP_MAX_SITES`, `APIFY_MAX_COST_PER_REGION_USD`, `ETL_ENABLE_DIVENUMBER`.

**Documented limits and the corrected facts.**

- **EMODnet WFS has two working paths** (re-checked live 2026-11-26):
  `https://ows.emodnet-humanactivities.eu/geoserver/emodnet/wfs` is the
  per-layer service and the one to use; `https://ows.emodnet-humanactivities.eu/wfs`
  also answers GetCapabilities. Neither is disabled — our old 400 was a CQL
  filter naming a property that does not exist, not the endpoint.
  Live hit counts: `heritageshipwrecks` **7,073**, `wwshipwrecks` **67,391**.
- **`depth` is `xsd:string` on `wwshipwrecks`** (that is the lexical-comparison
  bug). The **`heritageshipwrecks`** layer we thought was broken answers **200
  with 7,073 rows**, and there `least_depth`/`max_depth` are **`xsd:decimal`**.
  Our 400 was an `Illegal property name` on a CQL filter, not the layer.
- **WFS paging**: `count` + `startIndex` works and each response carries a `next`
  link; `sortBy=wreck_id` is echoed in that link, giving stable, resumable paging
  (our 5,000-row cap is self-imposed — `CountDefault` is 1,000,000).
- **Bulk download**: `outputFormat=SHAPE-ZIP` returns the whole layer as one ZIP
  — no paging, no cap. There are also dated metadata-record ZIPs.
- **OpenDiveMap docs are at `opendivemap.com/docs`** (`docs.opendivemap.com` does
  not resolve). No auth for reads, `limit` defaults to 100, **max 1,000**,
  `offset` paging, and `/v1/stats` says ~3,123 sites total → the whole set is
  ~4 calls. Fields include `environment`, `topologies[]`, `max_depth`, `entry`,
  `tags{}`, plus `/v1/enums` and `/v1/sites/:id/history`. **No `depth_min`, no
  marine life, no photos.** Licence **ODbL**.
- **Apify**: a sync run is hard-capped at 300 s (HTTP 408) — long crawls must use
  `POST /v2/acts/{id}/runs` and poll. For pay-per-result actors **`maxItems` caps
  the charge, not the returned items**; `maxTotalChargeUsd` caps the spend. Free
  plan = $5 prepaid/month, access **blocks until the next cycle** when exceeded.
- **DiveNumber has no public API** (`api.`/`docs.` do not resolve) — the source
  stays off.
- **Apify wrote dive businesses into `dive_sites` (fixed 2026-11-26).** An early
  crawl landed 236 `Dive club`/`Dive shop`/`SCUBA tour agency` rows in
  `dive_sites` (slug `gmaps-*`). They are businesses: 96 already existed as
  `operators` under the same slug, the other 140 were inserted as unclaimed
  operators, and all 236 `dive_sites` rows were soft-deleted
  (`delete_reason` recorded). Apify now writes `operators` only.
- **Wrecks shipped `country_code = 'XX'` (fixed 2026-11-26).** The datasets carry
  a flag state / country *name*, not an ISO code, so the mapper hardcoded `XX`.
  Both EMODnet layers and the Wikidata wreck item now resolve the country from
  the point itself with the offline Natural Earth lookup (`loadPlaceLookup`), the
  same fallback the site importers use; only a point no country owns stays `XX`
  (international waters: the Titanic, mid-Atlantic wrecks, seamounts — 289 rows,
  all honest). `pnpm sites:backfill-country` repaired the stored rows.
- **The same business name rules out a dive site everywhere.** `isBusinessName`
  (`etl/shared/dive-site-utils.ts`) rejects `Dive Centre`/`Plongée`/`Tauchschule`
  /`Dive Shop` names and is now called by the opendiving, scubaspot, scubaboard,
  overpass and wikivoyage mappers, so a re-run cannot put them back. It stays
  deliberately narrow: "Brighton Marina", "Shark Hotel" and "Rescue ship X" are
  real shore-dive and wreck names, so only an unambiguous dive-business phrase
  is rejected. 56 rows from the early scubaspot/overpass/wikivoyage imports were
  moved to `operators` (all 56 already existed there) and soft-deleted, and the
  HTML entities the crawlers left (`&amp;`) were fixed on 6 more. Root cause:
  those importers predate the guard.

**Fields and controls we do not use.**

- EMODnet `heritageshipwrecks` (7,073 rows, real decimal depths, `statutory`,
  `obj_desc`, `sink_yr`) — currently 400-ing and entirely unused.
- EMODnet `outputFormat=SHAPE-ZIP` / `resultType=hits` (cheap totals) and
  `sortBy` + `next`-link paging.
- OpenDiveMap `limit=1000` + `offset`, `/v1/enums` (typed site types) and
  `/v1/sites/:id/history` (edit provenance).

**Pitfalls.** The 5,000-row cap and the string `depth` were both ours. The
`heritageshipwrecks` 400 was a filter on a column that does not exist, not a
broken layer.

**Licence.** EMODnet wrecks: the layer's CSW record says **CC BY 4.0**, originator
**AND-International** ("downloaded from the EMODnet Portal"); the abstract also
mentions OGL v3 — credit EMODnet and the originator. OpenSeaMap and OpenDiveMap
are ODbL (share-alike on derived data). Apify results are scraped Google Maps
content: keep them `unclaimed` and do not present them as first-party.

---

## iNaturalist, LLM providers, Tavily, GMRT, Supabase

**What we call.** `etl/inat-observations/index.ts`,
`etl/inaturalist-images/index.ts`, `etl/inat-taxon-lookup/index.ts`,
`etl/dive-map-vision/index.ts` (OCR default; VLM behind `DIVE_MAP_OCR=false`),
`etl/tavily-species/index.ts`, `scripts/backfill-depth.mjs` (GMRT), and the
Supabase JS client + Realtime. Knobs: `INAT_*`, `DIVE_MAP_OCR`,
`ETL_LLM_PROVIDER`, `TAVILY_*`.

**Documented limits.**

- iNaturalist: 100 req/min hard, "keep to 60/min and <10,000/day"; `per_page`
  max ~200; the **`page` parameter is officially unreliable for large result
  sets** — use `id_above` / `id_below` (or `d1`/`d2`). Unique fields: `id`,
  `uuid`, `uri`.
- Groq vision (free plan, per org): 30 RPM, 1,000 RPD, 8K TPM; **max 3 images
  per request, 2,048 input tokens each**; URL payload ≤20 MB (larger → 400);
  429 = rate limit, 400 = payload.
- Gemini vision: image = 258 tokens if both sides ≤384 px, else 768×768 tiles at
  258 each; up to 3,600 files per request; `response_schema` gives JSON-schema
  structured output; free-tier RPM/RPD numbers are **no longer published** —
  read them in AI Studio, and they are "not guaranteed".
- Tavily: 1 credit (basic) / 2 (advanced) per search, free plan 1,000 credits/
  month, 100 RPM; `max_results` ≤20.
- GMRT: `PointServer` returns the highest-resolution data available; `GridServer`
  takes a whole bbox with a `resolution` (max ≈100 m at the equator) — one request
  instead of 3,097; outside multibeam cover it is filled with GEBCO (~500 m).
- Supabase/PostgREST: **1,000 rows per response by default** (page with
  `.range()`); Realtime free plan 200 concurrent connections, 100 msg/s, 100
  channel joins/s. Supabase's own guidance is to **avoid bulk imports through the
  API** — use `COPY`/`pgloader` for large loads.

**Fields and controls we do not use.**

- iNat `id_above`/`id_below` + `updated_since` incremental sync (we cap with
  `INAT_MAX_RECORDS_PER_TAXON` instead).
- iNat licence filters (`photo_license=cc0,cc-by,cc-by-sa`, `licensed=true`) to
  keep only commercially usable images.
- Groq/Gemini `response_schema` structured output instead of free-text then
  post-hoc parsing of site names.
- Tavily `include_domains` / `chunks_per_source`.
- GMRT `GridServer` bulk + `resolution=max` for nearshore depth.
- Supabase `COPY`/`pgloader` instead of per-row upserts.

**Pitfalls.** The GMRT single-point route (3,097 calls) is what put 1,331 pins on
land — the value is a seabed bound, not the dive profile (ADR-020). iNat reports
`license_code` per observation but a per-photo licence field is only in the v2
responses — filter before storing, not after.

**Licence.** iNat: per observation/photo, must filter `license_code`
(NC variants are non-commercial; `static.inaturalist.org` photos are not
open-licensed). Tavily: **no grant found** to store returned content in a
database — treat the text as unverified until checked. GMRT: cite
`Ryan et al. 2009, doi:10.1029/2008GC002332`, "not for navigation". Groq/Gemini
output is ours to use under their API terms; input images are the dive-centre
maps we already hold.

---

## Scubaspot, dive.site, Natural Earth boundaries

**What we call.** `etl/scubaspot/index.ts` (`pnpm scubaspot`),
`etl/dive-site/index.ts` (`pnpm dive-site`, reads the crawl file documented in
`scripts/scrape-dive-site.md`), and `etl/shared/geo-boundaries.ts` (offline
country + admin-1). Knobs: `SCUBASPOT_MAP_URL`, `SCUBASPOT_LIMIT`,
`DIVE_SITE_DATA`, `DIVE_SITE_LIMIT`, both `*_DRY_RUN`.

**Documented limits (measured 2026-11-26).**

- **Scubaspot** exposes the whole catalogue at `GET /api/map/sites`: a 933 KB
  columnar JSON — `i` ids, `n` names, `x`/`y` lng/lat **delta-encoded × 1e4**,
  `r` rating, `c` category. 21,504 rows, no auth, one request. Its `robots.txt`
  explicitly allows `/api/map/`. `r` is null for 21,455 rows and `c` is 0 for all
  but 49, so the payload is effectively name + coordinates.
- **dive.site** has **no bulk API**: `sitemap.xml` is 404, `/in/<continent>/`
  redirects to `/locations/`, and plain HTTP is Cloudflare `403 Just a moment`.
  The catalogue is server-rendered; the only bulk facts are `/locations/`
  (2 MB, the whole location tree) and per-page `var markerSites = [...]` for
  coordinates. 264 country pages, 426 listing pages, **5,407 sites**.
  `/public/files/markers.json` and `dive_markers.json` are anonymous dive-log
  points (no names), not sites.
- **Rate limiting**: dive.site returns `429` then a Cloudflare `challenge`
  (`cf-mitigated: challenge`) after ~100 rapid requests. Two workers at 300 ms
  (~2.5 req/s) ran clean; an 8-way burst was blocked within seconds. Recovery
  needs one real navigation so the challenge JS runs and re-issues clearance.
- **Natural Earth** `ne_10m_admin_0_countries` + `admin_1_states_provinces`
  GeoJSON (~17 MB) are public domain and downloaded once to `etl/data/`
  (gitignored). Lookups are 1°/cell-indexed; a point at sea falls back to the
  nearest coastline within 200 km, which is the right country for a boat site.

**Fields and controls we do not use.**

- Scubaspot `r`/`c` beyond storage, and no per-site page fetch (would add type,
  depth, description, photos — but also 21k page loads).
- dive.site per-site pages carry dive logs (depth, species counts, photos, a
  hand-drawn site map) — only name/coordinates/region are taken.
- Natural Earth `ne_10m_admin_2` for sub-region destination pages.

**Pitfalls.** Overlap is high: dive.site's 4,981 distinct names yielded only
**321** sites that were genuinely new after name+2 km matching. Scubaspot added
**19,582**. Coordinates from both are catalogue-precision, so `depth_max` stays
the 30 m estimate with `depth_estimated: true` (ADR-020) and rows are
`verified: false`.

**Licence.** Both are third-party user-contributed catalogues: keep
`metadata.source` (`scubaspot` | `dive_site`) and the source URL on every row,
never present them as first-party, and remove on request. Natural Earth is
public domain (no attribution required). dive.site's `robots.txt` sets
Content-Signal reservations for AI training; we take facts for a dive-site
index, not training data.

**Dive centres (2026-11-29).** `etl/scubaspot-centers/index.ts`
(`pnpm scubaspot:centers`) reads `GET /api/map/centers`, also allowed by
`robots.txt`: one 1.4 MB request, `[path, name, lng, lat, type, locality,
verified, country]` for **5,209 centres in 151 countries**. Type maps straight
onto `operators.operator_type` (3,064 dive centers, 2,004 resorts, 141
liveaboards). After name+2 km dedupe against the existing operator index,
**4,888** were new and 321 were already there (OSM, Google Maps, Wikivoyage) —
far less overlap than the dive sites, because OSM only tags a centre a mapper
has actually walked past.

Contact fields need one page per centre (`/pages/<slug>`, schema.org
`LocalBusiness`): `sameAs[0]` → `website`, `telephone`, `address`. Only those
facts are stored — the page's description is Scubaspot's own writing and its
photos are their art, so neither is copied. **Rate limit: the whole IP gets
`403` after roughly 2,300 page loads** (both the bot UA and a browser UA; no
`retry-after`). The run therefore writes every row first, enriches what it can,
and stops on the first 403; `SCUBASPOT_CENTERS_TOPUP=1` (or `--topup`) re-reads
just the imported rows still without a website, so a second run after the block
lifts finishes the job. Knobs: `SCUBASPOT_CENTERS_LIMIT`,
`SCUBASPOT_CENTERS_ENRICH=0`, `SCUBASPOT_CENTERS_CONCURRENCY`,
`SCUBASPOT_CENTERS_DRY_RUN`.

---

## divemap, scuba.guide, ScubaBoard, RapidAPI dive-site APIs

**What we call.** `etl/divemap/index.ts` (`pnpm divemap`) reads
`https://divemap.blue/api/v1/dive-sites/?page=N&page_size=100`
(`DIVEMAP_API_URL`, `DIVEMAP_DATA`, `DIVEMAP_LIMIT`, `DIVEMAP_DRY_RUN`).
`etl/scuba-guide/index.ts` (`pnpm scuba-guide`) reads
`https://scuba.guide/api/v1/*` (`SCUBA_GUIDE_API_URL`, `SCUBA_GUIDE_DATA`,
`SCUBA_GUIDE_COORDS`, `SCUBA_GUIDE_ONLY`, `SCUBA_GUIDE_DRY_RUN`).
`etl/scubaboard/index.ts` (`pnpm scubaboard`) reads the per-country KML at
`scubaboard.com/divesites/map/kml.php?area=<ISO2>` (`SCUBABOARD_URL`,
`SCUBABOARD_DATA`, `SCUBABOARD_COUNTRIES`, `SCUBABOARD_DELAY_MS`,
`SCUBABOARD_LIMIT`, `SCUBABOARD_DRY_RUN`). RapidAPI is evaluated only, not
imported.

**Documented limits (measured 2026-11-26).**

- **divemap** (github.com/kargig/divemap, Apache-2.0): public FastAPI, `{items:[...]}`
  envelope, `page`/`page_size` paging (max 100/page). 458 dive sites; `robots.txt`
  allows the list route (it only disallows `/admin/`, `/*?search=*`, etc.) and the
  anonymous limit is 150 req/min. 418 rows carry a real `max_depth`, 447 have
  coordinates.
- **scuba.guide**: free read-only JSON, no key. Envelope `{data, meta}` with
  `meta.count`, attribution and `as_of`. `/api/v1/sites` caps at **2,000** rows
  and has no offset (only `limit`, max 2,000) — the whole catalogue is those
  2,000. Also countries (85, with `iso2`), destinations (188, with lat/lon),
  species (178), wrecks (76), operators (89), liveaboards (49), chambers (56),
  parks (36). **1,139 of the 2,000 sites carry no lat/lon** — they are
  name+destination only. `SCUBA_GUIDE_COORDS` gives them coordinates researched
  elsewhere; **426 unresolvable-by-name sites were researched on the web** (own
  HTML fetch + JSON-LD/map-embed parse + a judge model) and a review gate kept
  **94** — the rest stay unplaceable rather than guessed. Placed rows carry
  `metadata.coords_precision: "researched"` + `metadata.coords_source`.
- **ScubaBoard** `scubaboard.com/divesites/`: the directory is drawn from KML via
  `map/kml.php?area=<ISO2>` (one file per country, 250 in the picker; Italy alone
  returns 310 placemarks, France 846, the US 1,257). Each placemark is just
  `name`, a `styleUrl`
  (reef/wreck/…), and coordinates — no depth. Data is **CC-BY-SA 2.0**
  ("ScubaCenter Contributors"). Its `robots.txt` names ~100 AI crawlers and ends
  each block with `Disallow: /` (there is no `User-agent: *` group, so a generic
  bot is not disallowed, but the intent is clear). The map WAF answers **403 once
  requests come faster than ~1 every 3 s** (a 250 ms sweep tripped it after ~25
  files), so the importer waits 3 s between files and backs off 15 s×attempt on
  403/429. A full 250-country sweep took ~13 min for 11,519 placemarks from 89
  countries, 0 failures.
- **RapidAPI World Scuba Diving Sites** (`world-scuba-diving-sites-api.p.rapidapi.com`):
  free plan **20 requests per ~24 h**; each call returns at most **200 rows**;
  `page`/`offset` are ignored (page 2 returns the same first id) and a generic or
  short query returns 400. It is a per-place lookup, not a catalogue.

**Fields and controls we do not use.**

- divemap's prose (`description`, `marine_life`, `safety_information`) is not
  copied — only facts, plus the stated `max_depth` (which sets
  `depth_estimated: false`, unlike the 30 m fallback).
- scuba.guide prose (destination `summary`, `season_note`, chamber `note`) is not
  copied. Per-site `current`, visibility, water temperature and `best_months` land
  in `metadata` but are not surfaced fields. **Wrecks are skipped**: scuba.guide's
  76 wrecks carry no coordinates and cannot be placed (we already hold 21k
  registry wrecks).
- ScubaBoard's map tiles (`map/image.php`) and the forum are not touched.

**What scuba.guide gave (imported 2026-11-26).**

- **605 dive sites** (511 from the catalogue + 94 placed by researched
  coordinates, below; 465+ carry a stated depth, so `depth_estimated: false`),
  0 with `XX` country. Country comes from scuba.guide's own `iso2`; `region`
  from Natural Earth `admin1`, like every other catalogue importer.
- **62 new species** by `scientific_name` (common name, IUCN status, size, depth
  range, group, danger); the other 116 already existed.
- **126 operators** (89 dive centres/resorts + 49 liveaboards → `operators`,
  `metadata.unclaimed: true`), placed at their destination centroid.

**What ScubaBoard gave (imported 2026-11-26).**

- **8,990 new dive sites** from 11,519 placemarks (2,529 already in the catalogue
  by normalised name within 2 km, 0 junk). Every row carries `metadata.source =
  "scubaboard"`, the attribution string, `scubaboard_iso`, the source URL and
  `source_type`, with `depth_estimated: true` (the KML has no depth, so all get the
  30 m fallback). `site_type` is read from the KML `styleUrl`; `country_code` comes
  from the area ISO (the `OO` "other oceans" bucket is re-derived from Natural
  Earth), `region` from Natural Earth `admin1`. Re-run is idempotent (0 new).

**Pitfalls.**

- Soft-deleted dive sites keep their unique slug. An importer that lists only
  live rows regenerated that slug, upserted into the deleted row and left
  `deleted_at` set, so the same 5 scubaspot rows reappeared as "new" every run.
  `loadExistingSiteIndex` now loads **all** slugs (deleted included) and keeps
  the name index live-only.
- `uniqueSlug` used to return the same `base-suffix` for two different rows, and
  one silently overwrote the other in the same upsert; it now increments until
  the slug is free. This recovered 5 divemap rows and 5 scubaspot rows.
- scuba.guide species/wrecks are keyed by `scientific_name`/name with no id of
  ours; the importer inserts only names we lack and never overwrites an existing
  species row.

**Licence.**

- divemap is Apache-2.0 code with user-contributed data: keep
  `metadata.source = "divemap"` and the source URL, never present it as
  first-party, remove on request.
- scuba.guide is editorial data (not scraped). Its API says free for
  "reasonable personal and research use", **attribution required** ("Data:
  Scuba Guide" with a link), and **commercial licensing via its contact page**.
  Imported with `metadata.source = "scuba_guide"` + `scuba_guide_url` + the
  attribution string on every row; the user is contacting scuba.guide for the
  commercial licence. Do not ship commercially until that is settled.
- ScubaBoard data is CC-BY-SA 2.0: imported with attribution
  ("Data: ScubaCenter Contributors, CC-BY-SA 2.0") on every row via
  `metadata.source = "scubaboard"` + `scubaboard_url`; the share-alike term means
  the imported rows stay replaceable and must not be relicensed as proprietary.
  The user accepted the AI-crawler caveat and asked to import.
- RapidAPI terms are per-plan; the free tier is too small to matter here.

---

## OpenDiving Commons (opendiving.app)

**What we call.** `etl/opendiving/index.ts` (`pnpm opendiving`) reads
`https://opendiving.app/api/v1/commons/dive-sites` (`OPENDIVING_API_URL`,
`OPENDIVING_DATA`, `OPENDIVING_LIMIT`, `OPENDIVING_DRY_RUN`) — one GeoJSON
FeatureCollection. The sibling repository
[opendiving/opendiving](https://github.com/opendiving/opendiving) is a logbook
app (a product, no catalogue), so the useful artefact is
[opendiving-commons](https://github.com/opendiving/opendiving-commons), which
publishes this pool (one `.geojson` file per site under `sites/`; the API is the
live export).

**What it is.** 4,270 dive sites, each with a Point, a `name`, an optional
`depth_from`/`depth_to` range, optional `other_names`, `water_type`, a
Natural-Earth-resolved `location.name`, and the upstream id in `external_ids`.
Seeded from OpenStreetMap (3,560), Wikidata (290), FWC artificial reefs (278),
NOAA Florida Keys moorings (89), NOAA Thunder Bay moorings (51) and 2
contributions; every record states its own licence in
`extensions.opendivingcommons.license` and its `retrieved` date.

**Documented limits (measured 2026-11-26).** No key, no paging: one 2 MB JSON
document, ~0.7 s, returns the whole pool. `/api/v1/commons` and `/api/v1` are
404; `/api/v1/commons/dive-sites` is the only collection. Coordinates are
longitude-first (GeoJSON). 528 of 4,270 records carry a depth range; 126 carry
`other_names`; `water_type` is null on 4,217 (fresh on 51, salt on 2). Only
dive sites are offered — no species, operators or wrecks.

**Fields we do not use.** The "no scraping / no navigation" policy is the
source's, not a field. `location.name` is kept in `metadata.source_location`
(the app's `country_code`/`region` come from Natural Earth, like every other
importer). `seeded_from` duplicates `external_ids` for the seeds.

**What it gave (imported 2026-11-26).** **2,036 new dive sites** (2,183 already
known by normalised name within 2 km, 51 business names rejected, 0 junk, 0
missing coords). 356 carry a stated depth range (`depth_estimated: false`), the
rest the 30 m fallback (ADR-020). `country_code` from Natural Earth is `XX` on
0 rows. By upstream source: openstreetmap 1,534 · fwc-artificial-reefs 244 ·
wikidata 165 · noaa-florida-keys-moorings 66 · noaa-thunder-bay-moorings 25 ·
contribution 2. Re-run is idempotent (0 new).

**Pitfalls.**

- The pool's OpenStreetMap seeds carry no tags, so `isBusinessPoi(tags)` (the
  Overpass guard) cannot run — a name-only `isBusinessName` replaces it
  (dive centre/club/school/shop/resort/safari, `plongée`, `tauchschule`,
  `duik*`, rescue, marina/hotel/charter, `rent`) **unless** the name also names
  a site (`Hausriff ... Resort`, `Catfish Hotel Sink` are kept). 51 rows dropped.
- The OpenStreetMap seeds are the same data the Overpass ETL reads; importing
  both is fine (dedupe is name + 2 km), but the Overpass area sweep is still the
  richer route (it keeps the tags, so `scuba_diving:maxdepth` and entry type).

**Licence.** The pool as a whole is **ODbL 1.0** — its OpenStreetMap seeds make
it a Derivative Database of OpenStreetMap, so a substantial copy must be shared
alike with the notice kept. Within it, the Wikidata seeds are **CC0**, the FWC
and NOAA seeds are **public domain** (US-Gov / FWC), and every contribution is
CC0. We already hold OSM data in the catalogue under the same ODbL (the Overpass
and `osm-operators` ETLs), so this adds no new exposure, but each row records its
own `metadata.licence`, `metadata.opendiving_source` and the credit line
("Data: OpenDiving Commons contributors, © OpenStreetMap contributors"). Rows can
be told apart — and dropped — by `metadata.opendiving_source = 'openstreetmap'`
(1,534) if a licence decision ever requires it.