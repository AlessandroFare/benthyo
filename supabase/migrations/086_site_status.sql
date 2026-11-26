-- Migration 086: separate curated dive sites from registry-only wrecks.
--
-- 25k of the 31k rows came from wreck registries (Wikidata items, EMODnet
-- hydrographic layers), not from divers. They are worth keeping: they are real
-- wrecks and a diver may search for one. They are not worth showing on the map
-- by default next to "Blue Hole, Dahab".
--
-- site_status carries that distinction. Defaults to 'dive_site' so every
-- curated and user-created row keeps today's behaviour; only the two registry
-- sources are demoted.

ALTER TABLE dive_sites
  ADD COLUMN site_status TEXT NOT NULL DEFAULT 'dive_site'
  CONSTRAINT dive_sites_site_status_check
    CHECK (site_status IN ('dive_site', 'wreck_registry'));

COMMENT ON COLUMN dive_sites.site_status IS
  'dive_site = curated/usable site shown by default; wreck_registry = imported from a hydrographic or Wikidata registry, searchable but hidden from default map/list queries.';

UPDATE dive_sites
SET site_status = 'wreck_registry'
WHERE metadata->>'source' IN ('wikidata', 'emodnet_wrecks');

CREATE INDEX idx_dive_sites_status ON dive_sites (site_status) WHERE deleted_at IS NULL;

-- Registry stubs carry no usable identity: "Unnamed Shipwreck - Canmore
-- 326825", "Unknown". Soft-delete (recoverable) rather than DELETE.
UPDATE dive_sites ds
SET deleted_at = now(),
    delete_reason = 'registry stub without a usable name'
WHERE ds.deleted_at IS NULL
  AND ds.metadata->>'source' = 'wikidata'
  AND (
    ds.name ILIKE 'Unnamed Shipwreck%'
    OR lower(trim(ds.name)) IN ('unknown', 'unnamed', 'shipwreck')
    OR length(trim(ds.name)) < 3
  )
  AND NOT EXISTS (SELECT 1 FROM sightings s WHERE s.dive_site_id = ds.id);

-- The depth in these rows was invented by the ETL when the source carried none
-- (a flat 0-30 m). Flag it so the UI can say "stimated" instead of asserting a
-- number the source never gave.
UPDATE dive_sites
SET metadata = metadata || jsonb_build_object('depth_estimated', true)
WHERE deleted_at IS NULL
  AND (
    (metadata->>'source' = 'wikidata' AND (metadata->>'depth_m') IS NULL)
    OR (metadata->>'source' = 'emodnet_wrecks' AND (metadata->>'least_depth_m') IS NULL)
  );

-- Default radius lookups follow the same rule: registry wrecks never compete
-- with a curated site for "near me".
CREATE OR REPLACE FUNCTION nearby_dive_sites(
  p_lat       DOUBLE PRECISION,
  p_lng       DOUBLE PRECISION,
  p_radius_km DOUBLE PRECISION DEFAULT 50
)
RETURNS TABLE (
  id           UUID,
  name         TEXT,
  slug         TEXT,
  country_code CHAR(2),
  region       TEXT,
  distance_m   DOUBLE PRECISION
)
LANGUAGE sql STABLE AS $$
  SELECT
    s.id,
    s.name,
    s.slug,
    s.country_code,
    s.region,
    ST_Distance(s.location, ST_MakePoint(p_lng, p_lat)::geography) AS distance_m
  FROM dive_sites s
  WHERE s.site_status = 'dive_site'
    AND s.deleted_at IS NULL
    AND ST_DWithin(
      s.location,
      ST_MakePoint(p_lng, p_lat)::geography,
      p_radius_km * 1000.0
    )
  ORDER BY distance_m ASC;
$$;

-- Occurrence linking must not attach a wildlife sighting to a random wrap
-- registry entry: only a real dive site can host a "species at this site" row.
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
        AND ST_DWithin(ds.location, s.location, p_radius_km * 1000.0)
      ORDER BY ST_Distance(ds.location, s.location) ASC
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
