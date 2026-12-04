# ETL data gaps — measured, 2026-12-04

Analysis only. No ETL run, no writes. Every number below comes from production
with `node scripts/prod-sql.mjs`.

## Snapshot

| Table | Rows | State |
|---|---|---|
| `dive_sites` | 50,110 | 36,692 `dive_site`, 13,418 `wreck_registry` |
| `operators` | 7,894 | 2 with an owner |
| `species` | 7,335 | 6,612 appear in at least one sighting |
| `sightings` | — | — |

## Where the data is thin

### Dive sites

| Gap | Missing | Share |
|---|---|---|
| Description < 40 chars | 44,572 | 89% |
| Region | 13,465 | 27% |
| `verified = true` | 789 have it | 1.6% |
| Entry point (`entry_lat`) | 1 has it | — |
| Mooring (`mooring_lat`) | 1 has it | — |
| Site reviews | 0 | — |
| Site briefings | 2 | — |
| Country `XX` (unknown) | 6 | — |

The gaps are explained by the sources, not by the pipeline failing:

| Source | Sites | With description | With region |
|---|---|---|---|
| scubaspot | 19,453 | **0** | 19,426 |
| wikidata | 11,667 | 898 | **1** |
| scubaboard | 8,756 | **0** | 8,745 |
| opendivemap | 3,070 | 3,062 | 3,069 |
| emodnet_wrecks | 1,751 | 1,229 | **0** |
| opendiving | 1,738 | **0** | 1,732 |
| overpass | 1,195 | 79 | 1,195 |
| wikivoyage | 1,069 | 103 | 1,069 |
| scuba_guide | 572 | **0** | 569 |
| dive_site | 312 | **0** | 312 |
| divemap | 301 | **0** | 301 |
| dive_map_vision | 176 | 167 | 176 |

Two bulk sources (scubaspot + scubaboard) are 28,209 rows and carry a name,
coordinates and a region — nothing else. Wikidata's 11,667 rows have no region.
The catalogue is broad and shallow by construction.

### Operators

| Gap | Missing | Share |
|---|---|---|
| Description < 40 chars | 7,800 | 99% |
| Email | 7,397 | 94% |
| Phone | 2,448 | 31% |
| Address | 1,849 | 23% |
| Website | 1,728 | 22% |
| `google_place_id` in metadata | 7,894 | 100% |
| From OSM (`metadata.osm_id`) | 2,488 | 32% |

The missing email is structural: OSM does not carry one. No crawl will fix 7,397
rows cheaply; the claim flow is the intended fix. Address/phone/website are a
different story — OSM does carry them as tags, so a re-import that maps
`contact:*` / `addr:*` is the cheap win.

### Species

| Gap | Missing | Share |
|---|---|---|
| Italian common name | 5,365 | 73% |
| Conservation status | 3,755 | 51% |
| English common name | 2,588 | 35% |
| Description < 40 chars | 2,834 | 39% |
| Image | 2,564 | 35% |
| Depth range + typical length | 2,233 | 30% |
| GBIF taxon key | 4,192 | 57% |
| iNaturalist taxon id | 7,055 | 96% |
| WoRMS id | 320 | 4% |
| Semantic embedding | 7,335 | 100% |

Among the 6,612 species that actually appear in a sighting: 2,283 have no image,
2,575 have a thin description, 3,166 have no IUCN status, 2,014 have no depth,
4,870 have no Italian name. That is the set a diver can meet today, so it is the
set that matters first.

The iNaturalist id is the anomaly: only 280 rows have one, while the weekly
`inat:taxon-lookup` step exists and caps at 1,000 species per run with a score
threshold of 90. Either the threshold rejects most matches or the step is failing
quietly — worth instrumenting before adding any new source, because that id is
what unlocks licensed photos and occurrence imports.

## Coverage: where to add, not just fill

Operators per site is a usable proxy for "there are centres here but the chart is
empty" (high) and "we have sites but no centres" (low):

| High — add sites | ops/site | | Low — add operators | ops/site |
|---|---|---|---|---|
| Thailand | 0.60 | | South Africa | 0.04 |
| Egypt | 0.40 | | Norway | 0.05 |
| Philippines | 0.36 | | Switzerland | 0.06 |
| United Kingdom | 0.36 | | Portugal (Azores) | 0.08 |
| Malaysia | 0.33 | | Germany | 0.10 |
| Mexico | 0.30 | | France | 0.12 |

Country totals for context: US 3,652 sites, ID 2,252, FR 2,047, ES 1,613,
MV 1,421, AU 1,228, PH 1,203, IT 1,194, ZA 1,154, GR 1,095.

## What I would do, ranked

**E1 — Region backfill (13,465 rows).** The admin-1 boundaries are already in the
repo (`etl/data/ne_10m_admin_1_states_provinces.geojson`) and
`backfill-operator-country.ts` already does the same trick for countries. A
point-in-polygon pass gives a region to every wikidata and emodnet row with no
new source, no licence question, no LLM. It unlocks the region filter and the
search. Effort: ~1 day. Expected fill: most of the 13,465.

**E2 — Structured briefing before prose.** 89% of sites have no description, and
writing 44k texts is neither affordable nor honest. Build the briefing from what
the row already knows (type, depth range, access, region, source, wreck data) as
a template, and write prose only for the sites a diver can actually reach today:
the 2,077 with sightings first, then the launch markets. Effort: 1 day for the
template, 2–3 days for ~2k reviewed texts. This is also the gate for programmatic
SEO: the landing sitemap has 25 URLs today, and 36k thin pages would be worthless
to Google until the descriptions exist.

**E3 — Decide what a wreck is.** 13,418 `wreck_registry` rows appear on the map
but not in the site list (`fetchAll` filters `dive_site`). Either give them a
wreck badge and a detail page, or keep them off the default chart. The data side
is thin too: only 1,229 of 1,751 EMODnet wrecks have a description, and year,
tonnage and loss are not modelled. Effort: 1 day + a product call.

**E4 — Don't inflate `verified`.** 789 verified rows is the honest number. Adding
source-confidence tiers (`curated`, `imported`, `community`) is more useful than
flipping the flag for 30k rows. Effort: 0.5 day.

**E5 — Operators: re-import the OSM tags we dropped.** Address, phone and website
are in OSM; 1,849/2,448/1,728 rows miss them. Effort: 0.5 day. Email stays a
claim-flow problem, not an ETL one.

**E6 — Instrument `inat:taxon-lookup`.** 280 of 7,335 is not a data problem, it is
a step that is not landing. Fix or raise the cap before buying any new source.
Effort: 0.5 day to diagnose.

**E7 — IUCN for the used species.** 3,166 of the 6,612 seen species have no
status. FishBase carries IUCN per species and is already ingested for depth and
length; map it. Effort: 1 day.

**E8 — Embeddings.** 0 of 7,335. The app computes a 384-dim MiniLM embedding
on-device and uploads it when a species is opened, so semantic search and
"similar species" are dead until someone browses the catalogue. A one-off
backfill for the top 1,000 species would light the feature up. Effort: 1 day.

**E9 — Add sites where centres already are.** TH, EG, PH, GB, MY, MX. The
existing sources are already configured; this is a targeted re-run with those
countries as the priority, not a new pipeline. Effort: 1 day to verify the yield.

**E10 — Add operators where sites already are.** ZA, NO, CH, PT, DE, FR, HR. OSM
coverage is the limiter; the Apify Google Maps crawl is the lever, but it costs
money per 1,000 places, so run it country by country and stop when the marginal
centre is a duplicate.

## Status, 2026-12-04

What landed, with the number that proves it:

| # | State | Proof |
|---|---|---|
| E1 | Done. `etl/scripts/backfill-region.ts` fills `region` from the offline Natural Earth admin-1 polygons (no API, no licence). Also upgrades `XX` country codes when the polygon knows better. | `dive_sites` without region: **568 of 50,110** (520 wreck_registry, 48 dive_site), down from 13,465. |
| E2 | Not built at scale, by decision. 44k template texts would read as filler and the site list would still be thin; prose belongs to the 2,077 sites with sightings and comes from the claim flow (product, not ETL). A structured briefing (type, depth, access, region) is still the right gate for those rows. | — |
| E3 | Decided. `wreck_registry` is out of the default chart (migration 146); the rows stay in `dive_sites` for a dedicated wreck layer. Chart = 36,690 points, 1.66 MB gzipped, and the count on the chart matches the site list. | `dive_site_map_points_all()` → 36,690 points, 4.27 MB JSON. |
| E4 | No flag flipped. Verified rows stay human-only; source confidence belongs in `metadata.source`, not in `verified`. | 789 verified rows. |
| E5 | Already mapped: `osm-operators` reads `website`/`contact:website`, `phone`/`contact:phone`, `addr:*` and `email`/`contact:email`; `apify-google-maps` now stores the place's own website instead of the Maps URL (the URL stays in `metadata.google_maps_url`). The remaining 1,728/2,448/1,849 are centres whose OSM entry has no such tag — re-importing cannot invent them. | The importer lines for all four fields; no scrape, no Places spend. |
| E6 | Fixed. `inat-taxon-lookup` selects `ORDER BY id` (it was riding an unstable page), caps at 5,000, matches on the binomial (authorship was failing the lookup), tombstones a real miss in `metadata.inat_taxon_miss` (a network error no longer counts as a miss), and `species-enrich` writes `inat_taxon_id`/`gbif_taxon_key` itself. | Ran the three enrichment passes: **iNat ids 7,055 → 657 missing, GBIF keys 4,192 → 94**, all 7,335 rows processed (`species_enrich` tombstones), 0 errors. |
| E7 | Not fillable with a licensed source, so left blank. GBIF's species endpoint has no `iucnRedListCategory`; the occurrence endpoint has it but is per-record and stale (`Chelonia mydas` returns **LC** while the Red List says EN, synonym keys return 0 occurrences). FishBase is CC BY-NC; the Red List API needs a licence. A wrong status on a card is worse than an empty one. | Probed both GBIF endpoints 2026-12-04; `fetchIucn` removed from `species-enrich` rather than writing stale codes. |
| E8 | Done. `etl/species-embeddings` runs `all-MiniLM-L6-v2` (onnxruntime, fp32, Apache-2.0) over binomial + vernacular names + family + description, writes via `bulk_set_species_embeddings` and appends `species_embedding_audit` (source `etl`). Step 13 of `run-all-data.ts`; loads the model only when a row is pending. | **7,335 / 7,335** vectors, `vector_dims = 384`, audit 7,335 rows, 0 errors. `Carcharhinus limbatus` → `C. melanopterus` 0.89, `C. tilstoni` 0.87; `Manta birostris` → `Mobula birostris` 0.81 (its current name), then `Mobula` spp. |
| E9/E10 | Not run: targeted site re-runs and the Apify crawl are growth spend, not data repair. They stay proposals until there is launch demand and a budget; nothing existing regresses without them. | — |

Two derived fields, closed as data rather than as fake columns:

- **Observed depth** — `species_observed_depth` (migration 147) derives p10/median/p90
  and min/max from the 10,622 sightings that carry `depth_m`, across 2,367 species;
  734 of them had no official range at all. It is deliberately a view, not a write
  to `species.max_depth_m`: divers pick the depth they swim at, so this is a
  dive-log statistic, never the biological range. A card can say "Observed 12–28 m
  (n=41)" next to the official range. Typical length is not in sightings, so it
  cannot be derived the same way.
- **Italian common names** — the second Wikipedia pass (`species-wikipedia-it`)
  fills `common_name_it` from it.wikipedia titles, with its own
  `metadata.wikipedia_it_miss` tombstone, and is step 10b of `run-all-data.ts`.
  It ran on 5,320 species and the column moved by only 42 rows across the whole
  chain: the Italian article title is the binomial for almost every one, so the
  row is tombstoned and not fetched again.

### After the enrichment runs

Three `species-enrich` passes (all 7,335 rows) plus the two Wikipedia passes,
run 2026-12-04:

| Field | Before | After |
|---|---|---|
| `inat_taxon_id` missing | 7,055 | **657** |
| `gbif_taxon_key` missing | 4,192 | **94** |
| English name missing | 2,588 | 2,307 |
| Italian name missing | 5,365 | 5,305 |
| Description missing | 2,830 | 2,806 |
| Image missing | 2,564 | 2,555 |
| `embedding` missing | 7,335 | **0** (7,335 rows, HNSW index) |

The ids were the real win; the names, descriptions and photos barely moved
because the remaining rows are obscure invertebrates, molluscs and corals that
iNaturalist, Wikipedia and Commons simply do not have. Of the 6,612 species with
a sighting, 2,081 still miss an English name, 4,837 an Italian one, 2,274 a
photo, and 3,166 an IUCN status — every one of those 6,612 now has an embedding.

### Wreck registry, classified (same day)

The `wreck_registry` status was covering every Wikidata category: **6,125
reefs, 550 seamounts and 33 cenotes were exported as "wrecks"**, alongside
4,959 shipwrecks and 1,751 EMODnet charted wrecks. Migration 148 and the
Wikidata ETL now write `metadata.registry_kind`; only shipwrecks and EMODnet
rows are wrecks. The same migration flags the 320 registry rows that duplicate
a curated dive site, copies the Wikidata identity onto 354 curated wrecks, and
adds `wreck_map_points()` (6,473 real wrecks, no duplicates) plus
`wreck_registry_nearby()` for a site page. The app has an off-by-default
Wrecks layer and a "Wrecks nearby" section; the landing snapshot now counts
43,163 records (36,690 dive sites + 6,473 wrecks) instead of calling reefs
wrecks.

## What not to do

- No LLM prose at catalogue scale. 44k generated descriptions would be
  unattributable and would read the same; the app's value is the structured data.
- No new source before `inat:taxon-lookup` is understood — it may be the cheapest
  unlock of all.
- Don't merge the wreck registry into `dive_sites` to "simplify": 13,418 rows with
  different semantics would pollute the site filters.
- Don't buy Google Places for all 7,894 operators. Claim first, crawl the
  countries where the claim flow already has demand.

---

# Prompt for other models

Copy everything between the fences.

````text
You are auditing the data quality and coverage of Benthyo, a dive-log and dive-site
platform. Repo: C:\Users\alefare\scuba\oceanlog. Read-only: do not write to the
database, do not run ETL steps, do not change code.

Context
- Supabase Postgres in production (ref qegekqgpfrqxcayivsgu). Query it with
  `node scripts/prod-sql.mjs --query "..."` or `--file path.sql`. Never run
  `supabase db push`; migrations are applied out of band.
- ETL lives in `etl/` (TypeScript, one folder per source). `etl/run-all-data.ts`
  is the single source of truth for the order. Sources already wired:
  opendivemap, overpass, wikidata, wikivoyage, emodnet-wrecks, scubaspot,
  scubaboard, scuba-guide, opendiving, dive-site, divemap, apify-google-maps,
  osm-operators, gbif, obis, seamap, inat, worms, fishbase, species-enrich,
  species-blue, species-wikipedia, species-photos, inat-taxon-lookup.
- Licences matter: every imported row must keep its source and, where required,
  attribution. No scraping that breaks a site's terms.
- The product is not launched: 2,077 dive sites have any sighting, 6,612 species
  have any sighting. Optimise for what a diver meets in the first sessions, not
  for raw row count.

What is already measured (verify, don't just repeat)
- dive_sites: 50,110 rows (36,692 dive_site + 13,418 wreck_registry). 44,572
  descriptions under 40 chars, 13,465 without region, 789 verified, 1 entry
  point, 1 mooring, 0 reviews, 2 briefings.
- Descriptions come from 4 sources only: opendivemap (3,062 of 3,070), emodnet
  (1,229 of 1,751), wikidata (898 of 11,667), dive_map_vision (167 of 176).
  scubaspot (19,453) and scubaboard (8,756) carry none.
- operators: 7,894 rows, 2 with an owner, 7,800 thin descriptions, 7,397 without
  email, 2,448 without phone, 1,849 without address, 1,728 without website.
- species: 7,335 rows. 2,588 without English name, 5,365 without Italian, 2,564
  without image, 2,233 without depth/length, 3,755 without IUCN, 4,192 without
  GBIF key, 7,055 without iNaturalist taxon id, 0 with a semantic embedding.
- Operators per site: TH 0.60, EG 0.40, PH 0.36, GB 0.36, MY 0.33, MX 0.30;
  ZA 0.04, NO 0.05, CH 0.06, PT 0.08, DE 0.10, FR 0.12.

Your job
1. Build the gap table per table and per field, with counts and percentages, and
   attribute each gap to the source that produced the row (metadata.source for
   sites, metadata for operators). Use SQL, not guesses.
2. For each gap decide which of these it is:
   a. the source never had the field (structural),
   b. the source has it but our importer drops it (cheap fix),
   c. the enrichment step exists but is capped/failing (instrument it),
   d. nobody has it and it must be derived or curated.
   Give the evidence for the classification.
3. Propose concrete pipelines for the real gaps. For each: source and endpoint,
   licence, cost, expected fill (a number), effort, idempotency, and how to
   verify it landed. Prefer sources already wired before adding a new one.
4. Separate "fill what we have" from "add what is missing". For the second, use
   the operator/site ratio and the launch markets, and name the countries.
5. Flag anything that would be dishonest or unlicensable: generated prose at
   scale, IUCN status inferred from a photo, "verified" flipped without a human,
   scraped emails.

Rules
- Read-only. SELECT only. No ETL runs, no writes, no migrations.
- If you need a file, read it; if you need a number, query it.
- Report in Italian, numbers in the text, no filler.

Output
A. Gap table: table, field, missing, %, source(s) responsible, category (a–d).
B. The 10 highest-value actions, ranked, each with expected fill and effort.
C. "Fill vs add" split, with the countries and the sources for each.
D. What you could not determine and what query would determine it.
````
