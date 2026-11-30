-- Migration 118: departure reminders, saved buddies and centre-logged dives.
--
--   * reminders: a diver sees "your trip is in two days" in the inbox, and the
--     centre can push the same reminder to everyone on a departure in one click.
--     The centre also gets one-click WhatsApp links from the dashboard.
--   * buddies: an explicit list of regular buddies (the form already suggests
--     names from history; this makes the shortlist editable).
--   * centre-logged dives: a dive the centre records for a customer carries
--     `logged_by_operator_id`, so the logbook says who entered it.

-- 1) Reminder bookkeeping -----------------------------------------------------
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS reminded_at TIMESTAMPTZ;

-- The notification types the dashboard/app now use.
ALTER TABLE public.notifications DROP CONSTRAINT IF EXISTS notifications_type_check;
ALTER TABLE public.notifications
  ADD CONSTRAINT notifications_type_check CHECK (type IN (
    'like', 'comment', 'reply', 'mention', 'follow', 'post', 'review',
    'operator_trip', 'waitlist_promoted', 'trip_changed', 'trip_cancelled',
    'booking_verified', 'reminder', 'weather_warning'
  ));

-- The diver's own upcoming trips, once each.
CREATE OR REPLACE FUNCTION public.departure_reminders()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking bookings%ROWTYPE;
  v_count   INTEGER := 0;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN jsonb_build_object('sent', 0);
  END IF;

  FOR v_booking IN
    SELECT b.*
    FROM bookings b
    JOIN booking_slots s ON s.id = b.slot_id
    WHERE b.user_id = auth.uid()
      AND b.status IN ('confirmed', 'pending_payment')
      AND b.reminded_at IS NULL
      AND s.is_active
      AND s.trip_date BETWEEN current_date AND current_date + 2
  LOOP
    PERFORM public.push_notification(
      v_booking.user_id, NULL, 'reminder', NULL, NULL,
      'booking', v_booking.id, 'departure'
    );
    UPDATE bookings SET reminded_at = now() WHERE id = v_booking.id;
    v_count := v_count + 1;
  END LOOP;

  RETURN jsonb_build_object('sent', v_count);
END;
$$;

-- The centre nudges everyone on one departure.
CREATE OR REPLACE FUNCTION public.remind_slot(p_slot_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot    booking_slots%ROWTYPE;
  v_booking bookings%ROWTYPE;
  v_count   INTEGER := 0;
BEGIN
  SELECT * INTO v_slot FROM booking_slots WHERE id = p_slot_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Slot not found');
  END IF;
  IF current_setting('role', true) <> 'service_role'
     AND NOT public.is_operator_admin(v_slot.operator_id) THEN
    RAISE EXCEPTION 'Not allowed to remind this departure' USING errcode = '42501';
  END IF;

  FOR v_booking IN
    SELECT * FROM bookings
    WHERE slot_id = p_slot_id AND status IN ('confirmed', 'pending_payment')
  LOOP
    PERFORM public.push_notification(
      v_booking.user_id, NULL, 'reminder', NULL, NULL,
      'booking', v_booking.id, 'departure'
    );
    UPDATE bookings SET reminded_at = now() WHERE id = v_booking.id;
    v_count := v_count + 1;
  END LOOP;

  RETURN jsonb_build_object('sent', v_count);
END;
$$;

-- One-click weather warning to everyone booked on a departure.
CREATE OR REPLACE FUNCTION public.notify_slot_weather(p_slot_id UUID, p_message TEXT DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot    booking_slots%ROWTYPE;
  v_booking bookings%ROWTYPE;
  v_count   INTEGER := 0;
  v_note    TEXT := left(coalesce(nullif(trim(p_message), ''), 'Weather warning for your trip'), 200);
BEGIN
  SELECT * INTO v_slot FROM booking_slots WHERE id = p_slot_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Slot not found');
  END IF;
  IF current_setting('role', true) <> 'service_role'
     AND NOT public.is_operator_admin(v_slot.operator_id) THEN
    RAISE EXCEPTION 'Not allowed to warn this departure' USING errcode = '42501';
  END IF;

  FOR v_booking IN
    SELECT * FROM bookings
    WHERE slot_id = p_slot_id AND status IN ('confirmed', 'pending_payment')
  LOOP
    PERFORM public.push_notification(
      v_booking.user_id, NULL, 'weather_warning', NULL, NULL,
      'booking', v_booking.id, v_note
    );
    v_count := v_count + 1;
  END LOOP;

  RETURN jsonb_build_object('sent', v_count);
END;
$$;

GRANT EXECUTE ON FUNCTION public.departure_reminders() TO authenticated;
GRANT EXECUTE ON FUNCTION public.remind_slot(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.notify_slot_weather(UUID, TEXT) TO authenticated;

-- 2) Saved buddies ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.diver_buddies (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name       TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 80),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, name)
);

CREATE INDEX IF NOT EXISTS diver_buddies_user_idx ON public.diver_buddies (user_id);

ALTER TABLE public.diver_buddies ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS diver_buddies_own ON public.diver_buddies;
CREATE POLICY diver_buddies_own ON public.diver_buddies
  FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

GRANT SELECT, INSERT, DELETE ON public.diver_buddies TO authenticated;

-- 3) Centre-logged dives ------------------------------------------------------
ALTER TABLE public.dive_logs
  ADD COLUMN IF NOT EXISTS logged_by_operator_id UUID REFERENCES public.operators(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS dive_logs_logged_by_operator_idx
  ON public.dive_logs (logged_by_operator_id)
  WHERE logged_by_operator_id IS NOT NULL;
