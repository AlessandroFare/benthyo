-- Migration 064: cross-source dive-site duplicate detection and merge.
--
-- Every ETL source slugs its own rows (odm-<id>, <name>, <qid>, <name-region>),
-- so the same physical site can land four to six times. The matching decision
-- lives in etl/shared/dive-site-dedup.ts (unit-tested); this migration only
-- exposes the coordinates and performs the atomic re-link + soft-delete.

-- Every site with coordinates, for the matcher. Service-role only: it exposes
-- rows the RLS policies hide.
CREATE OR REPLACE FUNCTION dive_site_merge_candidates()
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
  ORDER BY s.created_at;
$$;

REVOKE ALL ON FUNCTION dive_site_merge_candidates() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION dive_site_merge_candidates() TO service_role;

-- Move every child row of p_duplicate onto p_canonical, fill the canonical's
-- empty fields, then soft-delete the duplicate. All in one transaction: a
-- partial merge would strand sightings on a hidden row.
CREATE OR REPLACE FUNCTION merge_dive_sites(
  p_canonical UUID,
  p_duplicate UUID
)
RETURNS TABLE (relinked_sightings INTEGER, relinked_dive_logs INTEGER)
LANGUAGE plpgsql AS $$
DECLARE
  v_sightings INTEGER;
  v_logs      INTEGER;
BEGIN
  IF p_canonical = p_duplicate THEN
    RAISE EXCEPTION 'merge_dive_sites: canonical and duplicate are the same row';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM dive_sites WHERE id = p_canonical AND deleted_at IS NULL) THEN
    RAISE EXCEPTION 'merge_dive_sites: canonical % does not exist', p_canonical;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM dive_sites WHERE id = p_duplicate AND deleted_at IS NULL) THEN
    RAISE EXCEPTION 'merge_dive_sites: duplicate % does not exist', p_duplicate;
  END IF;

  -- Sightings first: the per-row aggregate trigger recomputes the canonical's
  -- species stats as they move. The duplicate's stale stats rows are dropped
  -- below.
  UPDATE sightings SET dive_site_id = p_canonical WHERE dive_site_id = p_duplicate;
  GET DIAGNOSTICS v_sightings = ROW_COUNT;
  DELETE FROM species_dive_site_stats WHERE dive_site_id = p_duplicate;

  UPDATE dive_logs SET dive_site_id = p_canonical WHERE dive_site_id = p_duplicate;
  GET DIAGNOSTICS v_logs = ROW_COUNT;
  UPDATE social_feed_posts       SET dive_site_id = p_canonical WHERE dive_site_id = p_duplicate;
  UPDATE operator_trip_schedule  SET dive_site_id = p_canonical WHERE dive_site_id = p_duplicate;
  UPDATE booking_slots           SET dive_site_id = p_canonical WHERE dive_site_id = p_duplicate;

  -- Join tables carry a composite primary key, so a pair may already exist.
  INSERT INTO operator_dive_sites (operator_id, dive_site_id)
  SELECT operator_id, p_canonical
  FROM operator_dive_sites WHERE dive_site_id = p_duplicate
  ON CONFLICT DO NOTHING;
  DELETE FROM operator_dive_sites WHERE dive_site_id = p_duplicate;

  INSERT INTO trip_sites (trip_id, dive_site_id, sort_order, planned_date)
  SELECT trip_id, p_canonical, sort_order, planned_date
  FROM trip_sites WHERE dive_site_id = p_duplicate
  ON CONFLICT (trip_id, dive_site_id) DO NOTHING;
  DELETE FROM trip_sites WHERE dive_site_id = p_duplicate;

  -- site_reviews' unique key includes a nullable column, so NULLs would not
  -- conflict; guard with NOT EXISTS instead of ON CONFLICT.
  INSERT INTO site_reviews
    (user_id, dive_site_id, dive_log_id, rating, visibility_m, current_note, body, created_at, updated_at)
  SELECT r.user_id, p_canonical, r.dive_log_id, r.rating, r.visibility_m, r.current_note, r.body,
         r.created_at, r.updated_at
  FROM site_reviews r
  WHERE r.dive_site_id = p_duplicate
    AND NOT EXISTS (
      SELECT 1 FROM site_reviews x
      WHERE x.dive_site_id = p_canonical
        AND x.user_id = r.user_id
        AND x.dive_log_id IS NOT DISTINCT FROM r.dive_log_id
    );
  DELETE FROM site_reviews WHERE dive_site_id = p_duplicate;

  -- Fill only what the canonical is missing; never overwrite curated content.
  UPDATE dive_sites c SET
    description = coalesce(c.description, d.description),
    region      = coalesce(c.region, d.region),
    verified    = c.verified OR d.verified,
    metadata    = c.metadata || jsonb_build_object(
      'merged_from',
      coalesce(c.metadata->'merged_from', '[]'::jsonb)
        || coalesce(d.metadata->'merged_from', '[]'::jsonb)
        || jsonb_build_array(coalesce(d.metadata->>'source', d.slug))
    )
  FROM dive_sites d
  WHERE c.id = p_canonical AND d.id = p_duplicate;

  -- Soft-delete rather than DELETE so a wrong merge stays recoverable, and RLS
  -- already hides deleted_at rows from every non-admin reader. The slug is
  -- renamed so a later ingest upserts a fresh row instead of silently updating
  -- a hidden one.
  UPDATE dive_sites
  SET deleted_at = now(),
      delete_reason = 'merged into ' || (SELECT slug FROM dive_sites WHERE id = p_canonical),
      slug = left(slug, 60) || '-merged-' || substr(id::text, 1, 8)
  WHERE id = p_duplicate;

  RETURN QUERY SELECT v_sightings, v_logs;
END;
$$;

REVOKE ALL ON FUNCTION merge_dive_sites(UUID, UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION merge_dive_sites(UUID, UUID) TO service_role;
