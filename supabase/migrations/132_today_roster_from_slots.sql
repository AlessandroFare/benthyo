-- 132_today_roster_from_slots.sql
--
-- The operator dashboard's default page, "Today", reads operator_today_roster(),
-- which listed `operator_trip_schedule` + `trip_roster_entries`. Nothing writes
-- those tables any more: departures are published and booked on
-- `booking_slots`/`bookings` (migration 047/124), and 048 removed the last
-- bridge that mirrored a booking into the roster ("roster integration is a
-- separate, future concern"). So a centre that publishes slots and receives
-- app bookings saw an empty Today page.
--
-- Same signature and return type as 042, so the API and dashboard need no
-- change: the function now counts seats from `bookings` on the day's slots.
-- `status` is derived into the existing trip_schedule_status enum.

CREATE OR REPLACE FUNCTION operator_today_roster(
  p_operator_id UUID,
  p_date        DATE DEFAULT current_date
)
RETURNS TABLE (
  trip_id        UUID,
  trip_date      DATE,
  depart_at      TIMESTAMPTZ,
  site_name      TEXT,
  boat_name      TEXT,
  boat_capacity  SMALLINT,
  guide_name     TEXT,
  status         trip_schedule_status,
  booked_count   BIGINT,
  checked_in_count BIGINT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    s.id,
    s.trip_date,
    s.depart_at,
    COALESCE(ds.name, s.site_label) AS site_name,
    b.name AS boat_name,
    b.capacity AS boat_capacity,
    COALESCE(g.full_name, g.username) AS guide_name,
    CASE
      WHEN NOT s.is_active THEN 'cancelled'::trip_schedule_status
      WHEN COALESCE(SUM(bk.seats) FILTER (WHERE bk.status <> 'cancelled'), 0) > 0
        THEN 'confirmed'::trip_schedule_status
      ELSE 'planned'::trip_schedule_status
    END AS status,
    COALESCE(SUM(bk.seats) FILTER (WHERE bk.status <> 'cancelled'), 0) AS booked_count,
    COALESCE(SUM(bk.seats) FILTER (WHERE bk.status = 'checked_in'), 0) AS checked_in_count
  FROM booking_slots s
  LEFT JOIN dive_sites ds        ON ds.id = s.dive_site_id
  LEFT JOIN operator_boats b     ON b.id = s.boat_id
  LEFT JOIN users g              ON g.id = s.guide_id
  LEFT JOIN bookings bk          ON bk.slot_id = s.id
  WHERE s.operator_id = p_operator_id
    AND s.trip_date = p_date
    AND is_operator_member(p_operator_id)
  GROUP BY s.id, ds.name, s.site_label, b.name, b.capacity, g.full_name, g.username
  ORDER BY s.depart_at NULLS LAST, s.created_at;
$$;

GRANT EXECUTE ON FUNCTION operator_today_roster(UUID, DATE) TO authenticated;
