-- Verification ladder: a dive site is `verified` only when two independent
-- sources agree it exists. Before, merge_dive_sites OR-ed the two flags, which
-- cannot fire because every ETL source writes verified = false; nothing was
-- ever verified, so the "Verified sites only" filter stayed empty.
--
-- Independence is per source name, not per row: three rows from opendivemap are
-- still one source. User-created sites are trusted outright, and 'user' never
-- counts as one of the two.

CREATE OR REPLACE FUNCTION dive_site_source_names(
  p_metadata JSONB,
  p_slug     TEXT DEFAULT NULL
)
RETURNS TEXT[]
LANGUAGE sql IMMUTABLE AS $$
  SELECT array_agg(DISTINCT src ORDER BY src)
  FROM (
    SELECT jsonb_array_elements_text(coalesce(p_metadata->'merged_from', '[]'::jsonb)) AS src
    UNION
    SELECT coalesce(p_metadata->>'source', p_slug)
  ) t
  WHERE src IS NOT NULL AND src <> '' AND src <> 'user';
$$;

-- Two independent sources, as the ladder requires.
CREATE OR REPLACE FUNCTION dive_site_is_verified(
  p_metadata JSONB,
  p_slug     TEXT DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql IMMUTABLE AS $$
  SELECT coalesce(array_length(dive_site_source_names(p_metadata, p_slug), 1), 0) >= 2;
$$;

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
  -- verified is not folded in: it is recomputed from the merged source list.
  UPDATE dive_sites c SET
    description = coalesce(c.description, d.description),
    region      = coalesce(c.region, d.region),
    metadata    = c.metadata || jsonb_build_object(
      'merged_from',
      coalesce(c.metadata->'merged_from', '[]'::jsonb)
        || coalesce(d.metadata->'merged_from', '[]'::jsonb)
        || jsonb_build_array(coalesce(d.metadata->>'source', d.slug))
    ),
    verified = c.created_by IS NOT NULL OR dive_site_is_verified(
      c.metadata || jsonb_build_object(
        'merged_from',
        coalesce(c.metadata->'merged_from', '[]'::jsonb)
          || coalesce(d.metadata->'merged_from', '[]'::jsonb)
          || jsonb_build_array(coalesce(d.metadata->>'source', d.slug))
      ),
      c.slug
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

-- Apply the ladder to rows that already carry merged_from (the merges run
-- before this migration). Returns how many sites became verified.
CREATE OR REPLACE FUNCTION refresh_site_verification()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_flipped INTEGER;
BEGIN
  UPDATE dive_sites
  SET verified = true
  WHERE deleted_at IS NULL
    AND verified = false
    AND metadata ? 'merged_from'
    AND dive_site_is_verified(metadata, slug);
  GET DIAGNOSTICS v_flipped = ROW_COUNT;

  -- Rows that only ever had one source and were marked verified by hand stay
  -- as they are; the ladder only adds confidence, it does not remove it.

  RETURN v_flipped;
END;
$$;

GRANT EXECUTE ON FUNCTION refresh_site_verification() TO service_role;
