-- 143_suggest_entry_point_min_count.sql
--
-- `suggest_site_entry_point` is granted to `anon` and returns the average of
-- the divers' GPS entry points for a site. With a single log the "average" is
-- that diver's exact position, so any anonymous caller could read one person's
-- precise location. Return a point only once at least three divers have logged
-- there; below that, say there is no suggestion.

CREATE OR REPLACE FUNCTION public.suggest_site_entry_point(p_site_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_point record;
  v_min   integer := 3;
BEGIN
  SELECT
    avg(entry_lat) AS lat,
    avg(entry_lng) AS lng,
    count(*)::integer AS n
  INTO v_point
  FROM dive_logs
  WHERE dive_site_id = p_site_id
    AND entry_lat IS NOT NULL AND entry_lng IS NOT NULL
    AND deleted_at IS NULL;

  IF v_point.n < v_min THEN
    RETURN jsonb_build_object('ok', false, 'count', coalesce(v_point.n, 0));
  END IF;

  -- ~11 m precision: an aggregate of several divers is not any one position.
  RETURN jsonb_build_object(
    'ok', true,
    'lat', round(v_point.lat::numeric, 4),
    'lng', round(v_point.lng::numeric, 4),
    'count', v_point.n
  );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.suggest_site_entry_point(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.suggest_site_entry_point(uuid) TO anon, authenticated;
