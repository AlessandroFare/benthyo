-- 134_waitlist_and_past_departures.sql
--
-- Three booking defects from the review:
--
--   1. cancel_booking promoted the first waiter with a bare INSERT. If that
--      waiter had since booked a seat directly (legitimate: book_slot never
--      checked the waitlist), the INSERT violated the unique index
--      bookings_one_active_per_slot_user and the whole cancellation transaction
--      rolled back — the diver could not cancel.
--   2. book_slot left the caller's waitlist row in place, so the case above was
--      easy to hit.
--   3. book_slot never checked the departure was still in the future: with
--      is_active = true a seat on a past departure could be booked.
--
-- Fix: skip waiters who already hold a seat, delete the caller's waitlist row on
-- a successful booking, and refuse a slot whose date/time has passed.

-- ---------------------------------------------------------------------------
-- book_slot: future-only, and clean up the caller's waitlist row.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.book_slot(
  p_slot_id UUID,
  p_user_id UUID,
  p_operator_id UUID,
  p_diver_name TEXT DEFAULT NULL,
  p_diver_email TEXT DEFAULT NULL,
  p_diver_phone TEXT DEFAULT NULL,
  p_seats INTEGER DEFAULT 1,
  p_credit_id UUID DEFAULT NULL,
  p_participant_kind TEXT DEFAULT 'diver'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot      booking_slots%ROWTYPE;
  v_booking   bookings;
  v_credit    diver_credits;
  v_uid       UUID := auth.uid();
  v_status    TEXT;
  v_seats     INTEGER := greatest(1, least(coalesce(p_seats, 1), 12));
  v_kind      TEXT := CASE WHEN p_participant_kind IN ('discover', 'companion')
                           THEN p_participant_kind ELSE 'diver' END;
  v_use_credit BOOLEAN := false;
BEGIN
  IF coalesce(current_setting('role', true), '') <> 'service_role'
     AND (v_uid IS NULL OR p_user_id IS DISTINCT FROM v_uid) THEN
    RETURN jsonb_build_object('error', 'Cannot book on behalf of another user');
  END IF;

  SELECT * INTO v_slot FROM booking_slots WHERE id = p_slot_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Slot not found');
  END IF;
  IF NOT v_slot.is_active THEN
    RETURN jsonb_build_object('error', 'Slot is not active');
  END IF;
  IF v_slot.trip_date < current_date
     OR (v_slot.depart_at IS NOT NULL AND v_slot.depart_at < now()) THEN
    RETURN jsonb_build_object('error', 'This departure is in the past');
  END IF;

  IF EXISTS (
    SELECT 1 FROM bookings
    WHERE slot_id = p_slot_id AND user_id = p_user_id AND status <> 'cancelled'
  ) THEN
    RETURN jsonb_build_object('error', 'You already have a seat on this departure',
                              'already_booked', true);
  END IF;

  IF v_slot.booked_count + v_seats > v_slot.max_capacity THEN
    RETURN jsonb_build_object('error', 'Not enough seats left on this departure',
                              'full', true);
  END IF;

  IF p_credit_id IS NOT NULL THEN
    SELECT * INTO v_credit FROM diver_credits WHERE id = p_credit_id FOR UPDATE;
    IF NOT FOUND OR v_credit.user_id IS DISTINCT FROM p_user_id THEN
      RETURN jsonb_build_object('error', 'Package or voucher not found');
    END IF;
    IF v_credit.dives_total - v_credit.dives_used < v_seats THEN
      RETURN jsonb_build_object('error', 'Not enough dives left on this package');
    END IF;
    IF v_credit.expires_at IS NOT NULL AND v_credit.expires_at < current_date THEN
      RETURN jsonb_build_object('error', 'This package has expired');
    END IF;
    IF v_credit.operator_id IS NOT NULL AND v_credit.operator_id <> v_slot.operator_id THEN
      RETURN jsonb_build_object('error', 'This package is for another dive centre');
    END IF;
    v_use_credit := true;
  END IF;

  UPDATE booking_slots
  SET booked_count = booked_count + v_seats, updated_at = now()
  WHERE id = p_slot_id;

  v_status := CASE
    WHEN v_use_credit THEN 'confirmed'
    WHEN COALESCE(v_slot.price_cents, 0) = 0 THEN 'confirmed'
    ELSE 'pending_payment'
  END;

  INSERT INTO bookings (
    slot_id, user_id, operator_id, status, price_cents, currency,
    diver_name, diver_email, diver_phone, paid_at, seats, credit_id,
    participant_kind, payment_mode
  ) VALUES (
    p_slot_id, p_user_id, v_slot.operator_id, v_status::booking_status,
    CASE WHEN v_use_credit THEN 0 ELSE v_slot.price_cents * v_seats END,
    v_slot.currency,
    COALESCE(p_diver_name, (SELECT full_name FROM users WHERE id = p_user_id)),
    p_diver_email, p_diver_phone,
    CASE WHEN v_status = 'confirmed' THEN now() ELSE NULL END,
    v_seats::smallint,
    CASE WHEN v_use_credit THEN p_credit_id ELSE NULL END,
    v_kind,
    CASE WHEN v_use_credit THEN 'credit'
         WHEN COALESCE(v_slot.price_cents, 0) = 0 THEN 'free'
         ELSE 'centre' END
  )
  RETURNING * INTO v_booking;

  IF v_use_credit THEN
    UPDATE diver_credits SET dives_used = dives_used + v_seats WHERE id = p_credit_id;
  END IF;

  -- The caller now holds a seat; a stale waitlist row would make a later
  -- promotion collide with this booking.
  DELETE FROM booking_waitlist WHERE slot_id = p_slot_id AND user_id = p_user_id;

  RETURN jsonb_build_object(
    'booking_id', v_booking.id,
    'price_cents', v_booking.price_cents,
    'currency', v_booking.currency,
    'status', v_booking.status,
    'seats', v_booking.seats,
    'used_credit', v_use_credit,
    'participant_kind', v_booking.participant_kind,
    'warnings', CASE WHEN v_kind = 'diver'
                     THEN public.diver_warnings(p_user_id, p_slot_id)
                     ELSE '[]'::jsonb END
  );
END;
$$;

-- ---------------------------------------------------------------------------
-- cancel_booking: promote a waiter who does not already hold a seat.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cancel_booking(p_booking_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking  bookings%ROWTYPE;
  v_slot     booking_slots%ROWTYPE;
  v_waiting  booking_waitlist%ROWTYPE;
  v_promoted bookings;
  v_status   TEXT;
BEGIN
  SELECT * INTO v_booking FROM bookings WHERE id = p_booking_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Booking not found');
  END IF;

  IF coalesce(current_setting('role', true), '') <> 'service_role'
     AND (auth.uid() IS NULL
          OR (v_booking.user_id IS DISTINCT FROM auth.uid()
              AND NOT is_operator_admin(v_booking.operator_id))) THEN
    RAISE EXCEPTION 'Not authorized to cancel this booking'
      USING errcode = '42501';
  END IF;

  UPDATE bookings
  SET status = 'cancelled', updated_at = now()
  WHERE id = p_booking_id AND status IN ('pending_payment', 'confirmed')
  RETURNING * INTO v_booking;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Booking cannot be cancelled');
  END IF;

  UPDATE booking_slots
  SET booked_count = greatest(0, booked_count - v_booking.seats), updated_at = now()
  WHERE id = v_booking.slot_id
  RETURNING * INTO v_slot;

  IF v_booking.credit_id IS NOT NULL THEN
    UPDATE diver_credits
    SET dives_used = greatest(0, dives_used - v_booking.seats)
    WHERE id = v_booking.credit_id;
  END IF;

  -- First waiter who does not already hold a seat on this departure: promoting
  -- someone who booked directly would collide on the unique index and abort the
  -- whole cancellation.
  SELECT w.* INTO v_waiting
  FROM booking_waitlist w
  WHERE w.slot_id = v_booking.slot_id
    AND NOT EXISTS (
      SELECT 1 FROM bookings b2
      WHERE b2.slot_id = w.slot_id AND b2.user_id = w.user_id AND b2.status <> 'cancelled'
    )
  ORDER BY w.created_at
  LIMIT 1
  FOR UPDATE;

  IF FOUND AND v_slot.is_active AND v_slot.booked_count < v_slot.max_capacity THEN
    v_status := CASE WHEN COALESCE(v_slot.price_cents, 0) = 0
                     THEN 'confirmed' ELSE 'pending_payment' END;

    INSERT INTO bookings (
      slot_id, user_id, operator_id, status, price_cents, currency,
      diver_name, diver_email, diver_phone, paid_at, seats, participant_kind,
      payment_mode
    ) VALUES (
      v_slot.id, v_waiting.user_id, v_slot.operator_id, v_status::booking_status,
      v_slot.price_cents, v_slot.currency,
      (SELECT full_name FROM users WHERE id = v_waiting.user_id),
      NULL, NULL,
      CASE WHEN v_status = 'confirmed' THEN now() ELSE NULL END,
      1, 'diver',
      CASE WHEN v_status = 'confirmed' THEN 'free' ELSE 'centre' END
    )
    ON CONFLICT DO NOTHING
    RETURNING * INTO v_promoted;

    IF v_promoted.id IS NOT NULL THEN
      UPDATE booking_slots
      SET booked_count = booked_count + 1, updated_at = now()
      WHERE id = v_slot.id;

      DELETE FROM booking_waitlist WHERE id = v_waiting.id;

      PERFORM public.push_notification(
        v_waiting.user_id, NULL, 'waitlist_promoted', NULL, NULL,
        'booking_slot', v_slot.id, v_status
      );
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'booking_id', v_booking.id,
    'status', v_booking.status,
    'promoted_booking_id', v_promoted.id
  );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.book_slot(
  UUID, UUID, UUID, TEXT, TEXT, TEXT, INTEGER, UUID, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.book_slot(
  UUID, UUID, UUID, TEXT, TEXT, TEXT, INTEGER, UUID, TEXT
) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.cancel_booking(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_booking(UUID) TO authenticated, service_role;
