-- Occurrence linking was timing out for large sources (OBIS: 17k sightings,
-- 0 linked). The lateral subquery sorted every curated site inside the 20 km
-- ring to pick the nearest one; at 6k sites x 17k rows that exceeds the 2 min
-- statement timeout, so the ETL's RPC call returned an error and nothing was
-- linked. Point the planner at a partial GiST index and ask for the nearest
-- neighbour with the KNN operator instead of an explicit sort.

CREATE INDEX IF NOT EXISTS idx_dive_sites_curated_location
  ON public.dive_sites USING gist (location)
  WHERE site_status = 'dive_site' AND deleted_at IS NULL;

CREATE OR REPLACE FUNCTION match_sightings_to_nearby_sites(
  p_source     TEXT,
  p_radius_km  DOUBLE PRECISION DEFAULT 20
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_matched INTEGER := 0;
BEGIN
  WITH candidates AS (
    SELECT
      s.id AS sighting_id,
      nn.id AS site_id
    FROM sightings s
    CROSS JOIN LATERAL (
      SELECT ds.id
      FROM dive_sites ds
      WHERE ds.site_status = 'dive_site'
        AND ds.deleted_at IS NULL
        AND ds.location IS NOT NULL
        -- Keep the explicit radius test for units and let the KNN operator
        -- drive index order, the canonical indexed nearest-neighbour form.
        AND ST_DWithin(ds.location, s.location, p_radius_km * 1000.0)
      ORDER BY ds.location <-> s.location
      LIMIT 1
    ) nn
    WHERE s.source = p_source
      AND s.dive_site_id IS NULL
      AND s.location IS NOT NULL
  ),
  upd AS (
    UPDATE sightings s
    SET dive_site_id = c.site_id
    FROM candidates c
    WHERE s.id = c.sighting_id
    RETURNING 1
  )
  SELECT count(*) INTO v_matched FROM upd;

  RETURN v_matched;
END;
$$;

GRANT EXECUTE ON FUNCTION match_sightings_to_nearby_sites(TEXT, DOUBLE PRECISION)
  TO service_role;
