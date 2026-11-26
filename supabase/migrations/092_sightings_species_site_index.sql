-- refresh_species_dive_site_stats() rebuilds species_dive_site_stats in one pass:
-- an INSERT ... GROUP BY, then a DELETE of stale pairs shaped
--
--   WHERE NOT EXISTS (SELECT 1 FROM sightings
--                     WHERE species_id = sdss.species_id
--                       AND dive_site_id = sdss.dive_site_id)
--
-- sightings had no index on (species_id, dive_site_id): idx_sightings_species
-- is (species_id, observed_at) and idx_sightings_site_time is (dive_site_id,
-- observed_at), so neither serves a probe constrained on both columns at once.
-- The planner then falls back to a per-pair scan, and over 5,291 pairs x ~181k
-- sightings the statement runs for minutes. Measured: cancelled by the role's
-- statement_timeout after 193 s, rolling the whole rebuild back.
--
-- This covering index makes each probe an index lookup, so the rebuild finishes
-- in seconds — comfortably inside both the role's statement_timeout and the
-- ~120 s upstream request cap the ETL's RPC call runs under.

CREATE INDEX IF NOT EXISTS idx_sightings_species_site
  ON public.sightings (species_id, dive_site_id)
  WHERE dive_site_id IS NOT NULL;
