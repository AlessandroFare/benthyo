# Architecture Decision Records

## ADR-001: Supabase Postgres as primary database

**Status:** Accepted

**Context:** Benthyo needs geospatial queries (PostGIS), row-level security, real-time subscriptions, and managed auth.

**Decision:** Use Supabase-hosted Postgres with PostGIS extension. Migrations live in `supabase/migrations/`.

**Consequences:** Tight coupling to Supabase auth and RLS. Spatial queries are efficient via GIST indexes. Edge Functions deploy alongside the database.

---

## ADR-002: Shared types package

**Status:** Accepted

**Context:** The API, dashboard, ETL scripts, and Edge Functions all need consistent entity shapes and API DTOs.

**Decision:** Publish `@benthyo/types` as a workspace package with enums, entities, pagination helpers, and Darwin Core types.

**Consequences:** Single source of truth for TypeScript types. Requires build step before dependent packages compile.

---

## ADR-003: Trigger-maintained aggregates

**Status:** Accepted

**Context:** Mobile app needs "species at site" and "my life list" in single-query reads without expensive JOINs.

**Decision:** Maintain `species_dive_site_stats` and `user_life_list` via an AFTER trigger on `sightings`.

**Consequences:** Write amplification on sighting inserts/updates/deletes. Reads are O(1) per user or site.

---

## ADR-004: Idempotent ETL with provenance

**Status:** Accepted

**Context:** GBIF, OBIS, and WoRMS pipelines run on schedules and must not create duplicate records.

**Decision:** Sightings use `(source, external_id)` unique constraint. Species upsert on `scientific_name`. Dive sites upsert on `slug`.

**Consequences:** User-submitted sightings have `source='user'` and NULL `external_id`, so the constraint does not apply to them.

---

## ADR-005: Cloudflare R2 for photo storage

**Status:** Accepted

**Context:** Sighting photos can be large and numerous. Supabase Storage has egress costs at scale.

**Decision:** Store photos in Cloudflare R2 with presigned upload URLs from the NestJS API.

**Consequences:** Additional service to configure. Zero egress fees within Cloudflare network.

---

## ADR-006: Darwin Core export via Edge Function

**Status:** Accepted

**Context:** Research partners need standards-compliant biodiversity data export (GBIF, OBIS compatible).

**Decision:** Implement `darwin-core-export` Edge Function mapping verified sightings to DwC Occurrence records with CC-BY 4.0 license.

**Consequences:** Export quality depends on expert verification workflow. Only `user` and `manual` source sightings are exported.

---

## ADR-007: Badge awarding on sighting insert

**Status:** Accepted

**Context:** Gamification badges should be awarded automatically when users hit milestones.

**Decision:** Database webhook on `sightings` INSERT triggers `on-sighting-created` Edge Function, which evaluates badge criteria and upserts `user_badges`.

**Consequences:** Badge checks run asynchronously. Criteria types: dive_count, species_count, site_count, region, manual.

---

## ADR-008: pnpm workspace + Melos

**Status:** Accepted

**Context:** Monorepo contains TypeScript (API, dashboard, packages, ETL) and Flutter (mobile).

**Decision:** pnpm workspaces for Node packages; Melos for Flutter multi-package management.

**Consequences:** Two package managers in one repo. CI runs both `pnpm` and `melos` jobs.

---

## ADR-009: Mediterranean-first seed data

**Status:** Accepted

**Context:** Launch market is Mediterranean dive tourism (Italy, Malta, Croatia, Greece, Spain, France).

**Decision:** Seed 50 real Mediterranean dive sites with GPS coordinates, 200 marine species with EN/IT/ES names, and 5 Italian dive center operators.

**Consequences:** Non-Mediterranean expansion requires additional seed/ETL coverage.

---

## ADR-010: Scheduled ETL via GitHub Actions

**Status:** Accepted

**Context:** External APIs (GBIF, OBIS, WoRMS, Overpass) should be polled on a schedule without dedicated infrastructure.

**Decision:** One workflow per ETL source with cron schedules and `workflow_dispatch` for manual runs.

**Consequences:** GitHub Actions minutes consumption. Secrets must be configured per repository.

---

## ADR-011: Operator dashboard routes under `/operators/me/*`

**Status:** Accepted

**Context:** The B2B dashboard must resolve the active operator from the JWT without storing operator IDs in local storage.

**Decision:** Expose dashboard KPIs, charts, activity, and analytics bundles at `/operators/me/*`, resolving membership server-side.

**Consequences:** Route ordering in NestJS must declare `me/*` paths before `:slug` and `:operatorId` param routes.

---

## ADR-012: Health probes outside API prefix

**Status:** Accepted

**Context:** Railway and container orchestrators expect lightweight liveness/readiness endpoints.

**Decision:** Register `/health` and `/ready` on the NestJS root (outside `/api/v1`).

**Consequences:** Load balancers can probe health without auth; readiness checks Supabase connectivity.

---

## ADR-013: Dive exploration map layers

**Status:** Accepted

**Context:** A generic OpenStreetMap view is insufficient for dive site exploration. Divers need depth context (isolines), nautical marks, and aggregated current reports from logs.

**Decision:** Use flutter_map with selectable basemaps (Ocean, EMODnet bathymetry, satellite, standard PMTiles/OSM) and togglable overlays (EMODnet depth isolines, OpenSeaMap seamarks). Show typical current strength on markers and in the site preview sheet via a `site_dive_conditions` RPC aggregating dive logs.

**Consequences:** Third-party tile attribution is required. Live oceanographic current models are out of scope for Phase 1; diver-reported conditions are the source of truth until Copernicus/GFS integration is justified.

---

## ADR-014: Species photo ID via iNaturalist, not social scraping

**Status:** Accepted

**Context:** Feedback suggested scraping Instagram for marine life recognition. That raises ToS, copyright, and privacy issues and produces unreliable taxonomy.

**Decision:** Identify species from user photos through the existing NestJS → iNaturalist proxy (`POST /species/identify`). Enrich the catalog via GBIF, OBIS, WoRMS ETL and user sightings—not unauthorized social media scraping.

**Consequences:** Photo ID requires auth and a public image URL (R2 presign upload). Species not yet in the catalog show iNaturalist matches with a manual sighting fallback.

---

## ADR-015: ETL execution order is owned by the code

**Status:** Accepted

**Context:** The full data ETL has hard dependencies between steps, and the documented order had drifted from the executed order, causing confusion during audits.

**Decision:** [`etl/run-all-data.ts`](../etl/run-all-data.ts) is the single source of truth for ordering. README and this ADR are kept in sync with it. The order is:

1. **worms** — canonical taxonomy first, so GBIF/OBIS occurrences link by scientific name.
2. **dive sites in parallel** — `opendivemap`, `overpass`, `divenumber`, `dive-site-discovery`, `dive-map-vision`, so occurrences can match nearby sites.
3. **osm:operators, then apify:google-maps** — dive centres and liveaboards into `operators` (staged unclaimed), never `dive_sites`: a dive shop is a business, not a site.
4. **occurrences in parallel** — `gbif` and `obis` are independent, so they run concurrently via `Promise.all`.
5. **reconcile_unmatched_occurrences** — placeholder open-water sites for unmatched sightings (gbif then obis), then one set-based rebuild of `species_dive_site_stats`.
6. **inat:taxon-lookup** — resolves `inat_taxon_id`; MUST run before image backfills.
7. **image backfills** — `wikimedia` → `inaturalist` → `tavily`, in increasing cost / decreasing quality.
8. **species-wikipedia** — descriptions + English common names for species still empty (CC BY-SA); runs last so it never overwrites WoRMS/FishBase names.
9. **species-enrich** — iNaturalist localized names (en/it/es) + CC photos and GBIF vernaculars + descriptions, only where still empty (free, no key, resumable).

Each top-level step is failure-isolated (logged and skipped on error); the run exits non-zero if any step failed.

**Consequences:** GBIF and OBIS run concurrently, halving that stage's wall-clock time. A flaky upstream no longer aborts the whole nightly run. Any change to ordering must update `run-all-data.ts` first, then this ADR and the README.

---

## ADR-016: Occurrence taxa are resolved by name at run time, never hardcoded

**Status:** Accepted

**Context:** The GBIF and iNaturalist occurrence ETLs selected taxa with hardcoded numeric ids. Those ids were wrong and failed silently: GBIF 11592253 "Elasmobranchii" is Squamata (lizards and snakes), 760 "Cephalopoda" is Arcellinida (testate amoebae), 1065 "Echinodermata" is Gloeophyllales (bracket fungi), 756 "Crustacea" is Solifugae (camel spiders); iNat 505527 "Elasmobranchii" is a single moth, 47119 "Mammalia" is Arachnida, 47158 "Malacostraca" is Insecta. The catalog therefore held lizards, spiders, insects, amoebae and fungi as "marine life", with no error raised anywhere. Additionally, GBIF's occurrence search **silently ignores unknown query params** (`isMarine=true` changes nothing), so a habitat filter is not available.

**Decision:** [`etl/shared/marine-taxa.ts`](../etl/shared/marine-taxa.ts) holds the allowed taxa as **names** (18 reef and pelagic fish families, Elasmobranchii, Cetacea, Cephalopoda, Echinodermata, Cnidaria, Nudibranchia, Malacostraca, Bivalvia) and resolves each to its current source id at run time, dropping any taxon that does not resolve or has zero records, with a warning. Both ETLs use it. A stale id can no longer import the wrong clade.

**Consequences:** One extra pair of API calls per taxon per run (cheap, cached in-process). Adding a taxon means editing one list of names. The junk already imported is removed by `supabase/migrations/093_prune_non_marine.sql`, which identifies those rows exactly through the provenance the ETLs recorded (`species.metadata.taxon_group` / `metadata.iconic_taxon`).

---

## ADR-017: Occurrence imports skip rows that are already stored

**Status:** Accepted

**Context:** Every occurrence ETL upserted everything it fetched. A GBIF re-run wrote 181,977 rows to add almost nothing, and that write volume — index maintenance and WAL, not the row count — exhausted the project's Disk IO budget and took the instance offline for hours.

**Decision:** Before writing, the occurrence ETLs (`gbif`, `obis`, `seamap`, `inat-observations`) read the `external_id`s already stored for their source and drop the rows already present (`filterNewSightings` in [`etl/shared/occurrence.ts`](../etl/shared/occurrence.ts), with `keepNewSightings` unit-tested). A re-run becomes a near no-op; only genuinely new records are written. Per-taxon fetch caps also dropped to `GBIF_MAX_RECORDS_PER_TAXON` (200) and `INAT_MAX_RECORDS_PER_TAXON` (150).

**Consequences:** Each occurrence run costs a bounded read of existing ids (paged over the `(source, external_id)` unique index) instead of a full rewrite; on the free tier that trade is strongly favourable. The prune of old rows is a separate, one-off maintenance statement that must be run alone, in a quiet window, via `scripts/prod-sql.mjs --no-timeout`.

---

## ADR-018: A source's own filter is a claim, not a guarantee — re-check it in code

**Status:** Accepted

**Context:** EMODnet's `wwshipwrecks` layer was fetched with `CQL_FILTER=depth < 50` to keep only diveable wrecks. `depth` is a **string** on that layer, so the server compared lexically: `"175"`, `"330"` and `"1200"` all sort before `"50"` and passed, and so did `"n/a"`. The server reported a plausible `matched=18820`, which was read as confirmation. 286 over-depth wrecks entered the registry. Separately, the wreck-name check used a truthiness test, and EMODnet writes the literal `"n/a"` for an unknown name — a non-empty string — so 3,113 rows (63% of that source) landed named `"n/a"`.

**Decision:** Never take an upstream filter as the guarantee; re-apply the rule to the parsed values in the mapper, where the type is known. Reject source filler values (`n/a`, `unknown`, `-`, …) explicitly, not by truthiness. Every mapper that writes to `dive_sites` must decide, in code, what it accepts.

**Consequences:** Slightly more rows fetched (the server filter is kept only as a coarse pre-filter when it is cheap), but the catalog cannot be poisoned by a server-side type quirk. The junk already imported is removed by `supabase/migrations/094_prune_bad_wreck_registry.sql`, which soft-deletes placeholder-named and over-depth registry wrecks but keeps rows that carry sightings, and keeps *named* deep wrecks (a diver may search for HMS Curaçao at 118 m; 086 says registry wrecks are worth keeping). Offline mapper tests replace the live assertion that was testing the server's filter instead of our own.

---

## ADR-019: An env knob must mean what its name says

**Status:** Accepted

**Context:** `GBIF_MAX_RECORDS_PER_REGION` was documented as a per-region budget but read in the loop as `perRegionOverride ?? maxRecordsPerTaxon`, i.e. a **per-taxon** cap. With `GBIF_MAX_RECORDS_PER_REGION=5000` and 26 taxa, one region could fetch 26 x 5000 = 130,000 rows. The Mediterranean run processed 73,041 occurrences, wrote 57,781 sightings and grew the database by 110 MB - about a fifth of the 500 MB free-tier limit - in a single run that was meant to cost about 5,400 records.

**Decision:** The value is now a budget for the whole region, shared across taxa in order; the per-taxon cap (`GBIF_MAX_RECORDS_PER_TAXON`, default 200) remains the tighter bound per group. The rule is extracted into `taxonRecordBudget()` in [`etl/gbif/index.ts`](../etl/gbif/index.ts) and unit-tested, including the "26 taxa x 5000 fetches 5000" case, so the multiplication cannot come back silently.

**Consequences:** `GBIF_MAX_RECORDS_PER_REGION=5000` now costs roughly 5,000 rows (about 10 MB) per region, so region-by-region imports are affordable on the free tier. The rows the mis-set cap already wrote are kept: they are valid occurrences, and deleting them would not shrink the files without a `VACUUM FULL` (a rewrite). The lesson generalises: a budget variable is read once, at the level its name claims, and its sharing rule gets a test.

---

## ADR-020: A depth no source stated is an estimate, never a fact

**Status:** Accepted

**Context:** `dive_sites.depth_min` / `depth_max` are NOT NULL with no column default, so every mapper supplies a value, and four of them fill a hardcoded `30` when the source carries no depth at all (`overpass`, `wikivoyage`, the retired Google Maps importer, `opendivemap`). None set `metadata.depth_estimated`, although the mobile app already renders that flag as `~30 m` / `MAX DEPTH (EST.)`. Measured on 2026-11-25: 3,097 curated sites had exactly `depth_min = 0, depth_max = 30` (overpass 1,656, wikivoyage 1,205, apify 236), and the app stated "30 m" as a measurement on all of them. Depth is the first field a diver looks at, so a fabricated one is worse than a missing one.

**Decision:** Every mapper that writes `dive_sites` sets `depth_estimated: true` whenever the value it writes is not from the source. The already-written fabricated values are replaced by a measured seabed depth from **GMRT PointServer** (`scripts/backfill-depth.mjs`, free, key-less, no GDAL): the reading is accepted into `depth_max` only within **5–60 m** — below 5 m the pin is on the shore, above 60 m the coordinate is wrong — and every row keeps the estimate flag, because the seabed at a pin is not the diveable depth (a pinnacle rising 40 m → 8 m reads ~40 m). Readings outside the band stay in `metadata.seabed_depth_m` for a moderator and never reach the UI.

**Consequences:** 1,290 sites moved from a fabricated `30 m` to a measured value; 1,827 keep the fallback, now flagged as an estimate. 1,331 of the 3,097 pins fall on land per GMRT — a coordinate problem to fix separately, not a depth problem. No rows added, no measurable space cost. `depth_min = 0` means "entry depth unknown" and the app no longer prints `MIN DEPTH 0 m` or `0–30 m` (one `Units.depthRange` rule, unit-tested). Known limit: shoreline pins are not rescued by sampling neighbouring water points; that is a later improvement, and re-running the backfill picks up any new fabricated rows.
