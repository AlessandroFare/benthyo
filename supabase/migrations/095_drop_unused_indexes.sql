-- Migration 095: drop indexes that cost disk and serve no query.
--
-- The free-tier database limit is 500 MB and the project sits at 419 MB after
-- one GBIF region. These indexes are the cheapest space to reclaim, because
-- DROP INDEX releases the file immediately (unlike DELETE, whose space only
-- becomes reusable inside the database).
--
-- Measured with pg_stat_user_indexes on 2026-11-25:
--
--   idx_sightings_location        25 MB   gist(location)          0 scans
--   idx_dive_sites_metadata       11 MB   gin(metadata)           1 scan
--   idx_dive_sites_country_loc     6 MB   btree(country, location) 0 scans
--   idx_dive_sites_slug          2.3 MB   btree(slug)             duplicate
--
-- Why each is safe:
--   * sightings.location has no runtime spatial query. The occurrence matcher
--     uses ST_DWithin(ds.location, b.location) and the KNN operator on
--     `dive_sites`, so the sightings-side GIST is never chosen (0 scans). The
--     API exposes no "sightings near a point" endpoint. If one is added,
--     recreate it first.
--   * dive_sites.metadata is filtered only by ETL scripts (`metadata->>'source'`)
--     which run offline; a seq scan over ~31k rows is fine there.
--   * country_code + location: no query constrains on both. `nearby_dive_sites`
--     uses idx_dive_sites_curated_location, and country listings use
--     idx_dive_sites_country.
--   * idx_dive_sites_slug duplicates the unique constraint's index
--     (dive_sites_slug_key), which stays.
--
-- Afterwards, verify with:
--   select pg_size_pretty(pg_database_size(current_database()));

DROP INDEX IF EXISTS public.idx_sightings_location;
DROP INDEX IF EXISTS public.idx_dive_sites_metadata;
DROP INDEX IF EXISTS public.idx_dive_sites_country_location;
DROP INDEX IF EXISTS public.idx_dive_sites_slug;