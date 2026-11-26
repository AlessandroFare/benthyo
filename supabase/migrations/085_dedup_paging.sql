-- Migration 085: page the dedup candidate feed.
--
-- PostgREST caps a response at db-max-rows (1000 by default), so
-- dedup-dive-sites only ever saw the first 1000 sites and reported zero
-- clusters on a 31k table. The caller now walks pages and concatenates them.
--
-- The zero-argument overload is dropped rather than overloaded: with two
-- signatures, a call with no named arguments is ambiguous.

DROP FUNCTION IF EXISTS dive_site_merge_candidates();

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
  ORDER BY s.created_at, s.id
  LIMIT greatest(p_limit, 1)
  OFFSET greatest(p_offset, 0);
$$;

REVOKE ALL ON FUNCTION dive_site_merge_candidates(INTEGER, INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION dive_site_merge_candidates(INTEGER, INTEGER) TO service_role;
