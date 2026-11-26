-- Make the occurrence match work through PostgREST.
--
-- match_sightings_to_nearby_sites walks every unmatched sighting of a source
-- through a KNN index descent. That is minutes of work: measured at 407 s for
-- 170k GBIF rows. Two separate limits make a single call impossible:
--   * the role's 2-minute statement_timeout, and
--   * the ~120 s upstream request cap in front of PostgREST (a probe RPC that
--     slept 150 s returned 504 "upstream request timeout" after 126 s).
-- A function's own `SET statement_timeout` does not help either: the timer is
-- armed when the statement starts, so the value is read too late (measured — a
-- probe with SET statement_timeout='0' is still cancelled by a 1 s caller
-- timeout).
--
-- So the function now matches one id-ordered batch of rows per call and returns
-- the cursor. The caller loops. Each batch is a few tens of seconds, so it fits
-- comfortably under both limits, and a re-run after a normal incremental import
-- finishes in one call.
--
-- service_role's statement_timeout is raised as well: it applies to the DB
-- session (PostgREST does not inherit it via SET ROLE, but a direct connection
-- created by a script does) and gives the batch that much more headroom.

ALTER ROLE service_role SET statement_timeout = '10min';

-- The candidate scan filters on source + dive_site_id IS NULL; without this the
-- planner seq-scans sightings on every call.
CREATE INDEX IF NOT EXISTS idx_sightings_unlinked_source
  ON public.sightings (source)
  WHERE dive_site_id IS NULL;

-- The return type changed from INTEGER, which CREATE OR REPLACE cannot do.
DROP FUNCTION IF EXISTS match_sightings_to_nearby_sites(TEXT, DOUBLE PRECISION);
DROP FUNCTION IF EXISTS match_sightings_to_nearby_sites(TEXT, DOUBLE PRECISION, UUID, INTEGER);

CREATE FUNCTION match_sightings_to_nearby_sites(
  p_source     TEXT,
  p_radius_km  DOUBLE PRECISION DEFAULT 20,
  p_after_id   UUID    DEFAULT NULL,
  p_limit      INTEGER DEFAULT 15000
)
RETURNS TABLE (matched INTEGER, last_id UUID)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_matched INTEGER := 0;
BEGIN
  WITH batch AS (
    SELECT s.id, s.location
    FROM sightings s
    WHERE s.source = p_source
      AND s.dive_site_id IS NULL
      AND s.location IS NOT NULL
      AND (p_after_id IS NULL OR s.id > p_after_id)
    ORDER BY s.id
    LIMIT greatest(p_limit, 1)
  ),
  picked AS (
    SELECT b.id AS sighting_id, nn.id AS site_id
    FROM batch b
    CROSS JOIN LATERAL (
      SELECT ds.id
      FROM dive_sites ds
      WHERE ds.site_status = 'dive_site'
        AND ds.deleted_at IS NULL
        AND ds.location IS NOT NULL
        -- Keep the explicit radius test for units and let the KNN operator
        -- drive index order, the canonical indexed nearest-neighbour form.
        AND ST_DWithin(ds.location, b.location, p_radius_km * 1000.0)
      ORDER BY ds.location <-> b.location
      LIMIT 1
    ) nn
  ),
  upd AS (
    UPDATE sightings s
    SET dive_site_id = p.site_id
    FROM picked p
    WHERE s.id = p.sighting_id
    RETURNING 1
  )
  -- One statement, because a CTE only exists inside the statement that
  -- declares it. The cursor advances over the batch, not over the matches, so
  -- rows with no site within range are not revisited; an exhausted table
  -- returns NULL and the caller stops.
  SELECT (SELECT count(*) FROM upd)::integer,
         (SELECT b.id FROM batch b ORDER BY b.id DESC LIMIT 1)
  INTO v_matched, last_id;

  matched := v_matched;
  RETURN NEXT;
END;
$$;

REVOKE ALL ON FUNCTION match_sightings_to_nearby_sites(TEXT, DOUBLE PRECISION, UUID, INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION match_sightings_to_nearby_sites(TEXT, DOUBLE PRECISION, UUID, INTEGER) TO service_role;
