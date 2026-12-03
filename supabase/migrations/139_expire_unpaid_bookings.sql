-- 139_expire_unpaid_bookings.sql
--
-- A booking held with `pending_payment` (Stripe checkout started, or the redirect
-- never came back) kept its seat forever: there is no webhook for a centre's own
-- Checkout sessions and no expiry anywhere in the code. One diver abandoning the
-- redirect removes a seat from sale permanently.
--
-- `expire_unpaid_bookings(hours)` cancels stale holds and returns the seats to
-- the slot. It is called hourly by .github/workflows/housekeeping.yml through the
-- REST API with the service-role key (pg_cron is not installed on the project).
-- Service-role only: a client must not be able to cancel other people's holds.

CREATE OR REPLACE FUNCTION public.expire_unpaid_bookings(p_hours INTEGER DEFAULT 24)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count INTEGER;
BEGIN
  WITH expired AS (
    UPDATE bookings
    SET status = 'cancelled', updated_at = now()
    WHERE status = 'pending_payment'
      AND created_at < now() - make_interval(hours => greatest(1, p_hours))
    RETURNING slot_id, seats
  ), totals AS (
    SELECT slot_id, sum(seats)::int AS seats FROM expired GROUP BY slot_id
  ), released AS (
    UPDATE booking_slots s
    SET booked_count = greatest(0, s.booked_count - t.seats), updated_at = now()
    FROM totals t
    WHERE s.id = t.slot_id
  )
  SELECT count(*) INTO v_count FROM expired;

  RETURN v_count;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.expire_unpaid_bookings(INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.expire_unpaid_bookings(INTEGER) TO service_role;