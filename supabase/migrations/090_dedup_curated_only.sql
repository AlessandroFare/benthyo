-- Dedup must only consider curated dive sites.
--
-- Since 086, wreck-registry rows live beside curated sites with
-- site_status = 'wreck_registry' and share names and coordinates with them
-- (that is why the stubs were separated in the first place). The matcher fed
-- every live row in, so a curated site could be merged INTO a registry entry:
-- compareCanonical ranks wikidata first, and wikidata rows are now registry
-- rows. The canonical would then be a hidden wreck, taking the curated site,
-- its sightings and its reviews off the map with it.

CREATE OR REPLACE FUNCTION dive_site_merge_candidates(
  p_limit  INTEGER DEFAULT 1000,
  p_offset INTEGER DEFAULT 0
)
RETURNS TABLE (
  id             UUID,
  name           TEXT,
  slug           TEXT,
  country_code   CHAR(2),
  region         TEXT,
  verified       BOOLEAN,
  user_created   BOOLEAN,
  source         TEXT,
  created_at     TIMESTAMPTZ,
  sighting_count BIGINT,
  lat            DOUBLE PRECISION,
  lng            DOUBLE PRECISION
)
LANGUAGE sql STABLE AS $$
  SELECT
    s.id,
    s.name,
    s.slug,
    s.country_code,
    s.region,
    s.verified,
    s.created_by IS NOT NULL,
    coalesce(s.metadata->>'source', ''),
    s.created_at,
    (SELECT count(*) FROM sightings sg
      WHERE sg.dive_site_id = s.id AND sg.deleted_at IS NULL),
    ST_Y(s.location::geometry),
    ST_X(s.location::geometry)
  FROM dive_sites s
  WHERE s.deleted_at IS NULL
    AND s.site_status = 'dive_site'
  ORDER BY s.created_at, s.id
  LIMIT greatest(p_limit, 1)
  OFFSET greatest(p_offset, 0);
$$;

REVOKE ALL ON FUNCTION dive_site_merge_candidates(INTEGER, INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION dive_site_merge_candidates(INTEGER, INTEGER) TO service_role;
