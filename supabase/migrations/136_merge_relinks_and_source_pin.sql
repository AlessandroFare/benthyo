-- 136_merge_relinks_and_source_pin.sql
--
-- Two follow-ups:
--
--   1. merge_dive_sites() relinked sightings, dive_logs, feed, schedules, slots,
--      join tables and reviews, but not `saved_sites`, `dive_site_briefings` or
--      `user_life_list.site_ids`. After a merge those kept pointing at the
--      soft-deleted duplicate, so a diver's saved sites and the site briefings
--      disappeared from the app.
--   2. `sightings_insert_own` allowed a signed-in user to insert a row with an
--      arbitrary `source` (e.g. 'gbif'), which skips the aggregate trigger
--      (source <> 'user') and pollutes the public "scientific" dataset. The
--      client's own sightings must be source = 'user'.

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

  -- A saved site is only a marker; move it without duplicating the pair.
  INSERT INTO saved_sites (user_id, dive_site_id, created_at)
  SELECT user_id, p_canonical, created_at
  FROM saved_sites WHERE dive_site_id = p_duplicate
  ON CONFLICT (user_id, dive_site_id) DO NOTHING;
  DELETE FROM saved_sites WHERE dive_site_id = p_duplicate;

  -- A briefing the canonical already has in some language wins; never clobber it.
  INSERT INTO dive_site_briefings
    (dive_site_id, language, entry_notes, exit_notes, mooring_notes, hazards, updated_by, updated_at)
  SELECT p_canonical, language, entry_notes, exit_notes, mooring_notes, hazards, updated_by, updated_at
  FROM dive_site_briefings WHERE dive_site_id = p_duplicate
  ON CONFLICT (dive_site_id, language) DO NOTHING;
  DELETE FROM dive_site_briefings WHERE dive_site_id = p_duplicate;

  -- Life lists store the site ids a species was seen at; rewrite the pointer.
  UPDATE user_life_list
  SET site_ids = (
    SELECT array_agg(DISTINCT x)
    FROM unnest(array_replace(site_ids, p_duplicate, p_canonical)) AS x
  )
  WHERE p_duplicate = ANY(site_ids);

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

-- A client may only write sightings it owns and only as the 'user' source.
DROP POLICY IF EXISTS sightings_insert_own ON public.sightings;
CREATE POLICY sightings_insert_own ON public.sightings
  FOR INSERT
  WITH CHECK (auth.uid() = user_id AND coalesce(source, 'user') = 'user');
