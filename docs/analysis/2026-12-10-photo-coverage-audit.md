# Photo coverage audit — dive sites and centres (2026-12-10)

Dry-run, read-only. Sample: 120 random `dive_site` rows without a hero photo
(seed fixed, same sample across probes). Full JSON:
`%TEMP%\app-audit-r3\photo-audit.json`; scripts in `%TEMP%\photo-audit*.mjs`.

## Where we are today

| | count |
|---|---|
| Dive sites live (`site_status=dive_site`) | 36,692 |
| With `metadata.hero_image` | 3,160 (8.6%) |
| …of which licence/credit stored | 48 |
| …from OpenDiveMap (DiveSSI CDN, 200px thumbs, no licence) | 3,062 |
| Wreck registry rows (not on the chart) | 13,418, of which 11,667 carry a Wikidata QID |
| Operators (centres) | 8,490 — **0 with a public cover/logo** |
| Centres with Google `place_id` stored | 117 of 343 Apify rows |
| Google Maps photos mirrored | 676 rows in `operator_media`, private (members-only RLS, migration 153) |

Two structural facts:

1. **3,062 of the 3,160 heroes hotlink `cdn.divessi.com` at 200px with no
   licence or credit recorded.** They are the bulk of what users see today and
   the weakest legally and visually. They should be replaced first, source
   permitting, not treated as coverage.
2. The app's media-out path already exists for sites
   (`metadata.hero_image` + `hero_image_credit`, rendered in dive-site detail)
   and for sighting photos (`sightings.photo_urls`, 471 distinct sites in DB),
   but **centres have no public image field at all**: no `logo_url` column,
   and the only stored photos are the private Google ones.

## What each source yields (120-site sample, sites without photo today)

| Source / method | Hit rate | Usable? |
|---|---|---|
| Commons geosearch 1 km, strict scorer (current `etl/site-photos`) | **5.8%** (7/120) | Yes — already built, mirrored to Storage, licence-checked |
| Commons geosearch, any licensed file nearby | 45.8% | No — mostly wrong subjects (landmarks, town views) |
| Commons **name search**, strict scorer | 52.5% | Upper bound only — see below |
| Commons name search + underwater/locality guard | **11.7%** | Yes, with the guard; still needs eyeball pass per batch |
| Wikidata P18 via QID-by-name (found entity 31.7%) | 15.0% | Yes but overlaps Commons heavily (P18 files *are* Commons files) |
| iNaturalist obs ≤ ~550 m, research grade, photo licence CC0/CC-BY/CC-BY-SA | **26.7%** (any obs: 74.2%) | Yes — real underwater photos; licence is per-photo (`license_code`), open-data S3 domain only |
| Openverse by name, commercial licence, all distinctive tokens in title | 48.3% | Upper bound — title match ≠ this place (same failure as Commons name search); needs the same guard + licence per record |
| Europeana, Mapillary, Pixabay | not measured | No API key in `.env` today; needs a free key and `reusability`/licence capture |

Why name search collapses from 52.5% to 11.7%: the strict scorer matches
name tokens as substrings anywhere in file text. Eyeball checks:

- "Kogyo" → Tokyo Institute of Technology photos ("kogyo" ⊂ "Tokyo")
- "Zero Fighter Rabaul" → warplane photos above water
- "Traktor Wreck" → land tractors
- "East Point" → East Point, Georgia city hall

The guard that survives: underwater/diving terms in categories or description,
**or** file coordinates within 15 km of the site, **and** no land-subject terms.
Even guarded, "Aquarium" and "Chromis" pass wrongly — generic-name sites need
the locality check only.

Realistic union on the no-photo pool, with guards: Commons geo 5.8% ∪ Commons
name-guarded ~12% ∪ iNat open-licence ~27% (partial overlap) ≈ **35–40%** of
the remaining 33,532 sites, i.e. total coverage ~8.6% → **~42–45%**, with the
DiveSSI hotlinks progressively replaced by mirrored, licensed files.

## Centres

- Google Maps photos exist (676) but are licence-locked: private table, never
  public. Correct as-is. The public path is a "Photos on Google Maps" link —
  but only 117/343 Apify rows even store a `place_id`; the rest kept only the
  Maps URL in metadata, which still works as a link.
- OSM `image` / `wikimedia_commons` / `logo` tags: the OSM operators ETL
  (3,039 rows) currently **drops these tags** (check: a 12-row live probe found
  0 image tags; Overpass was unreachable for a planet-wide count this run).
  Even at a few percent this is tens of centres, not a strategy — but saving
  the tags costs one line in `mapOperator` and future-proofs the claim flow.
- The scalable channel is the claim/upload flow: dashboard + mobile already
  have claim screens and presigned R2 uploads for other media; what is missing
  is a public `cover_url`/`logo_url` on `operators` (or a public-media flag on
  `operator_media`) plus an upload UI in the claim/dashboard path. Until a
  centre claims, generated cover (initial monogram) or its most-used site photo.

## Recommendation (cost/benefit order)

1. **Fix the existing job's aim**: add Commons name search (guarded) and
   iNaturalist open-data to `etl/site-photos`, in that order — both reuse the
   licence refusal, credit line and Storage mirroring already proven. Run
   `--popular` first (sites users actually open), then the long tail.
   Mirror everything; drop DivSSi hotlinks as replacements land.
2. **Reuse sighting photos in-app**: 471 sites already have a photo via
   sightings; show it as hero fallback before the generated cover. Cheap, no
   new pipeline. (Licence per photo is not stored on sightings — store
   `license_code` at import time going forward; existing rows are iNat
   open-data S3, which the iNat open-data terms cover.)
3. **Wikidata P18 for the 11,667 registry QIDs**: cheap SPARQL/API pass, same
   Commons mirror path. Only pays off if/when registry rows surface in UI.
4. **Centres**: save OSM image tags now; add public cover field + claim-upload;
   link out to Google Maps photos meanwhile. Europeana (wrecks, free key,
   `reusability` filter) and Mapillary (shore entrances/storefronts) are
   phase-2 niceties, each needs a key first.
5. Skip Flickr (non-commercial key), Unsplash/Pexels bulk copying (terms),
   Foursquare/Google photo storage (IDs/links only).

## Not verified

- Europeana/Mapillary/Pixabay rates (no keys).
- Planet-wide OSM image-tag rate for dive centres (Overpass unreachable from
  this machine today; 12/12 sampled centres had none).
- Union overlap measured per-site across sources (probes ran per-source on the
  same sample; ranges above assume partial overlap).
- Whether OpenDiveMap/DiveSSI terms permit the current hotlinks — flagged, not
  resolved. Treat those 3,062 as replace-first.

## Round 2 — the cascade (2026-12-10)

Scubaspot decoded by fetching live pages (`scubaspot.co/pages/*`,
`/dive-sites/<id>/<slug>`):

- **Site pages without community uploads have no photo at all**: the hero is a
  Mapbox static-map render centred on the site (600×400). With uploads, hero =
  user photo (`media.scubaspot.co/public/dive-site-media/...`). Pages also carry
  a marine-life strip (`/public/marine-life/<id>.jpg`) — species photos *at
  that site*.
- **Centre "logos"**: claimed centres show their uploaded profile image;
  unclaimed ones show a **generated numbered icon**
  (`/profile-icons-square/36.png`). Nobody scrapes 5,209 real logos.

So the competitor's recipe is: uploads on popular entities + generated
satellite hero everywhere + species photos + generated monogram icons. All of
it is replicable here, with measured layers:

### Dive sites — hero cascade (36,692 live sites)

| Layer | Source | Sites | Notes |
|---|---|---|---|
| 1. Real site photo | Commons geo/name-guarded/P18 (round 1) | ~6,700 of the no-hero pool (~18–20%) | mirrored, licensed, credited |
| 2. Sighting photo at this site | `sightings.photo_urls` already in DB | 471 sites | grows with UGC; popular sites overlap layer 1 |
| 3. **Top species seen here** | `species_dive_site_stats` + `species.image_url` | **7,009 sites (19%)** have a top species with photo | species coverage 4,780/9,978 overall, but top species are the common ones |
| 4. Place image ≤10 km | Wikipedia geosearch pageimage, junk-guarded | 8.3% raw (10/120), ~half usable after guard | e.g. "Hirondelle wreck" → a railway station. Low priority |
| 5. Satellite hero | Esri World Imagery `MapServer/export` single-image (verified: HTTP 200 jpeg) | 100% of the remainder | the Scubaspot trick; genuinely informative for reefs/jetties; needs Esri attribution (already shown in-app) and on-demand caching, not a 36k bulk download |
| 6. Generated cover | brand soundings/gradient by type | fallback only | current preview-card art |

Expected result: every site shows something real and recognisable; ~35–40%
show an actual underwater/site photo (layers 1–3), the rest a satellite view
of the actual spot instead of an empty gradient. Layers 2–3 need no new
fetching at all — the data is in the DB today (8,423 sites have ≥1 linked
sighting; 8,127 have species stats).

### Centres — logo cascade (8,490 operators, 76% have a website)

Measured on a 60-centre sample with websites (49 fetched OK):

| Layer | Rate | Notes |
|---|---|---|
| Claimed upload (future) | — | dashboard/R2 presign exists; needs public cover field |
| Website `og:image` | 28/49 fetched (57%) | storefront/hero shots; grey-zone to mirror — small thumb + link-out is the usual directory practice; needs guards (exclude youtube/generic) |
| Brand icon (site icon link / Google favicon 128px) | 42/60 (70%) | low-risk identification use; Clearbit logo API returned 0/60 (free tier dead) |
| Generated monogram/icon | 100% | the Scubaspot numbered-icon equivalent |

Websites by source: scubaspot 4,740/4,956, OSM 1,280/3,039, Apify 334/343.
Combined og+icon ≈ 55–60% of all centres get a real brand visual today;
the rest get a clean generated monogram instead of a blank.

### Implementation order proposed

1. **DB-only hero fallback** (no network): `hero_image` resolution order
   site_photo → sighting_photo → top_species_photo, exposed via the existing
   site RPCs/`metadata` backfill. Instantly covers layers 2–3 (~7,400 sites)
   and labels each correctly in UI ("Seen here: <species>").
2. **Satellite hero** on-demand: API worker renders Esri export at the site's
   bbox, caches to R2, keys by site id. Only for sites actually viewed.
3. **Extend `etl/site-photos`**: guarded name search + iNat open-data +
   Wikipedia place (guarded), `--popular` first; replacements retire DiveSSI
   hotlinks.
4. **Centres**: save OSM image tags (one line), website icon/og harvest into a
   new public `logo_url`/`cover_url`, monogram fallback in app, "Photos on
   Google" link-out where `place_id` exists.
5. **UGC growth**: "add a photo to this site" upload (sighting flow already
   uploads photos; a site-photo gallery per site is the long-term layer 1).

## Round 3 — species cascades (2026-12-10)

Same treatment for species and their sightings. Baseline: 4,780/9,978 species
(47.9%) had a photo; only 2,198/220,690 sightings (1%) carry their own photo,
but 87% of photo-less sightings have a species photo to show.

Measured layers on the 2,250 species with neither own photo nor congener:

| Layer | Coverage of the residual pool |
|---|---|
| Same-family photo already in DB | 77.2% (1,736) — zero network |
| Own sighting photo (user/manual sightings) | 24 species |
| iNaturalist observations by taxon (marine, CC0/BY/BY-SA, open-data) | 9/49 checked (18%) |
| GBIF occurrence media | 62/73 have media, **0** with a commercial-safe licence in the first 5 — dead end |
| Openverse by binomial (both words in title) | 45/102 (44%) |
| Wikipedia pageimage by scientific name | 0/120 — dead end |

Implemented:

- `species-congener` family pass: 1,736 same-family lookalikes stored in
  metadata with licence; app caption "Photo of X, same family Y".
- `species-photo-fill` ETL: sighting → iNat taxon observations → Openverse
  by binomial (thumbnail preferred to dodge bucket size limits; tautonym
  titles must repeat the word). Dry-run eyeballed: exact-binomial hits.
- App: `displayImageUrl` = own → congener → family → generated thumb
  (gradient + group glyph + binomial initials); sighting cards always
  render a thumb; site-hero species layer uses the same chain.

Snapshot after the first fill minutes: own photo 4,842 (48.5%), congener
2,948, family 1,736, **511 species (5.1%) with no relative photo** — those
render the generated thumb. Photo-fill keeps converting the residual pool
to own photos; the Commons illustration pass (`species-photos
--illustration`) is the next lever for whatever remains.

Centres snapshot: cover_url on 2,786 operators, mirrored logo_url on
4,750 (of 6,447 with a website; 1,122 fetches failed on dead sites and
retry idempotently; runtime Google-favicon derivation covers the rest).
Sites: hero_image 3,515 (9.6%), of which commons-geo 75 + commons-name 112
+ inat 173 newly mirrored with licences; DiveSSI hotlinks 3,058 at snapshot
time, being replaced by `--recheck` in batches.

