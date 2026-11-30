-- 124_booking_and_medical_rpc_authz.sql
--
-- Break-In pass follow-up (verifier F85 + the medical read path).
--
-- Two bugs, both reachable by an anonymous/authenticated caller straight
-- through PostgREST. Supabase grants EXECUTE on a new function to PUBLIC by
-- default, so a later "GRANT ... TO authenticated" never removed the anon
-- grant, and these are SECURITY DEFINER (RLS bypassed inside).
--
--   1. book_slot / join_waitlist / leave_waitlist / cancel_booking checked
--      ownership as `... AND auth.uid() IS NOT NULL AND p_user_id <> auth.uid()`.
--      With no session auth.uid() is NULL, so the term is NULL, the IF is not
--      taken and the check is skipped: an anonymous caller could book, join,
--      leave or cancel a seat for any user id.
--   2. my_medical_submissions_decrypted_v2 took the subject's id straight from
--      the caller and was granted to authenticated, so any signed-in user could
--      read another diver's decrypted answers on a deploy that fell back to the
--      dev key.
--
-- Fix: a caller without a session is denied (not mistaken for service_role),
-- the subject must be the caller, and PUBLIC/anon lose EXECUTE on all five.

-- ---------------------------------------------------------------------------
-- book_slot (9-arg, latest body from 116)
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
-- join_waitlist (body from 106)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.join_waitlist(p_slot_id uuid, p_user_id uuid)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot     booking_slots%rowtype;
  v_uid      uuid := auth.uid();
  v_position integer;
BEGIN
  IF coalesce(current_setting('role', true), '') <> 'service_role'
     AND (v_uid IS NULL OR p_user_id IS DISTINCT FROM v_uid) THEN
    RETURN jsonb_build_object('error', 'Cannot join a waitlist for another user');
  END IF;

  SELECT * INTO v_slot FROM booking_slots WHERE id = p_slot_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Slot not found');
  END IF;
  IF NOT v_slot.is_active THEN
    RETURN jsonb_build_object('error', 'Slot is not active');
  END IF;

  IF EXISTS (
    SELECT 1 FROM bookings
    WHERE slot_id = p_slot_id AND user_id = p_user_id AND status <> 'cancelled'
  ) THEN
    RETURN jsonb_build_object('error', 'You already have a seat on this departure',
                              'already_booked', true);
  END IF;

  IF v_slot.booked_count < v_slot.max_capacity THEN
    RETURN jsonb_build_object('error', 'This departure still has seats',
                              'has_space', true);
  END IF;

  INSERT INTO booking_waitlist (slot_id, user_id) VALUES (p_slot_id, p_user_id)
  ON CONFLICT (slot_id, user_id) DO NOTHING;

  SELECT count(*) INTO v_position
  FROM booking_waitlist
  WHERE slot_id = p_slot_id
    AND created_at <= (SELECT created_at FROM booking_waitlist
                       WHERE slot_id = p_slot_id AND user_id = p_user_id);

  RETURN jsonb_build_object('ok', true, 'position', v_position);
END;
$$;

-- ---------------------------------------------------------------------------
-- leave_waitlist (body from 106)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.leave_waitlist(p_slot_id uuid, p_user_id uuid)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF coalesce(current_setting('role', true), '') <> 'service_role'
     AND (auth.uid() IS NULL OR p_user_id IS DISTINCT FROM auth.uid()) THEN
    RETURN jsonb_build_object('error', 'Cannot leave another user''s waitlist spot');
  END IF;

  DELETE FROM booking_waitlist
  WHERE slot_id = p_slot_id AND user_id = p_user_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

-- ---------------------------------------------------------------------------
-- cancel_booking (body from 115)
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

  SELECT * INTO v_waiting
  FROM booking_waitlist
  WHERE slot_id = v_booking.slot_id
  ORDER BY created_at
  LIMIT 1
  FOR UPDATE;

  IF FOUND AND v_slot.is_active AND v_slot.booked_count < v_slot.max_capacity THEN
    v_status := CASE WHEN COALESCE(v_slot.price_cents, 0) = 0
                     THEN 'confirmed' ELSE 'pending_payment' END;

    INSERT INTO bookings (
      slot_id, user_id, operator_id, status, price_cents, currency,
      diver_name, diver_email, diver_phone, paid_at
    ) VALUES (
      v_slot.id, v_waiting.user_id, v_slot.operator_id, v_status::booking_status,
      v_slot.price_cents, v_slot.currency,
      (SELECT full_name FROM users WHERE id = v_waiting.user_id),
      NULL, NULL,
      CASE WHEN v_status = 'confirmed' THEN now() ELSE NULL END
    )
    RETURNING * INTO v_promoted;

    UPDATE booking_slots
    SET booked_count = booked_count + 1, updated_at = now()
    WHERE id = v_slot.id;

    DELETE FROM booking_waitlist WHERE id = v_waiting.id;

    PERFORM public.push_notification(
      v_waiting.user_id, NULL, 'waitlist_promoted', NULL, NULL,
      'booking_slot', v_slot.id, v_status
    );
  END IF;

  RETURN jsonb_build_object(
    'booking_id', v_booking.id,
    'status', v_booking.status,
    'promoted_booking_id', v_promoted.id
  );
END;
$$;

-- ---------------------------------------------------------------------------
-- my_medical_submissions_decrypted_v2 (body from 043 + subject binding)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.my_medical_submissions_decrypted_v2(
  p_user_id    UUID,
  p_master_key TEXT,
  p_salt       TEXT
)
RETURNS TABLE (
  id UUID,
  user_id UUID,
  operator_id UUID,
  trip_id UUID,
  template_id UUID,
  has_yes_answer BOOLEAN,
  signer_name TEXT,
  signed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ,
  answers JSONB
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF coalesce(current_setting('role', true), '') <> 'service_role'
     AND (auth.uid() IS NULL OR p_user_id IS DISTINCT FROM auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized to read another diver''s medical submissions'
      USING errcode = '42501';
  END IF;

  PERFORM apply_medical_session_keys(p_master_key, p_salt);
  RETURN QUERY
    SELECT * FROM my_medical_submissions_decrypted(p_user_id);
END;
$$;

-- ---------------------------------------------------------------------------
-- Grants: PUBLIC and anon must not reach any of the five.
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.book_slot(
  UUID, UUID, UUID, TEXT, TEXT, TEXT, INTEGER, UUID, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.book_slot(
  UUID, UUID, UUID, TEXT, TEXT, TEXT, INTEGER, UUID, TEXT
) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.join_waitlist(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.join_waitlist(UUID, UUID) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.leave_waitlist(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leave_waitlist(UUID, UUID) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.cancel_booking(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_booking(UUID) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.my_medical_submissions_decrypted_v2(UUID, TEXT, TEXT)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_medical_submissions_decrypted_v2(UUID, TEXT, TEXT)
  TO authenticated, service_role;
