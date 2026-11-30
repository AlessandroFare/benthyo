-- Migration 116: dive readiness, baptism/companion seats and no-shows.
--
-- Three gaps found in the audit, sharing one table change:
--   * readiness only compared certification. Nitrox, insurance and the medical
--     statement are now checked too, and the diver sees the same warnings before
--     they book.
--   * a departure seat can be a fun diver, a Discover Scuba (baptism) or a
--     companion who does not dive. Only the first needs a certification.
--   * a no-show is recorded on the booking (`no_show_at`) instead of a separate
--     roster the dashboard never used.

-- 1) Diver documents ----------------------------------------------------------
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS nitrox_certified     BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS insurance_expires_on DATE,
  ADD COLUMN IF NOT EXISTS medical_expires_on   DATE;

-- 2) What the departure asks for ---------------------------------------------
ALTER TABLE public.booking_slots
  ADD COLUMN IF NOT EXISTS requires_nitrox BOOLEAN NOT NULL DEFAULT false;

-- 3) Who is in the seat -------------------------------------------------------
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS participant_kind TEXT NOT NULL DEFAULT 'diver'
    CHECK (participant_kind IN ('diver', 'discover', 'companion')),
  ADD COLUMN IF NOT EXISTS no_show_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS payment_mode TEXT NOT NULL DEFAULT 'centre'
    CHECK (payment_mode IN ('centre', 'stripe', 'credit', 'free'));

CREATE INDEX IF NOT EXISTS bookings_no_show_idx
  ON public.bookings (user_id, no_show_at)
  WHERE no_show_at IS NOT NULL;

-- 4) The checks ---------------------------------------------------------------
-- A medical statement is valid for 12 months; a diver can also file an explicit
-- expiry date (paper statement) which wins when it is later.
CREATE OR REPLACE FUNCTION public.diver_warnings(p_user UUID, p_slot UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT coalesce(jsonb_agg(jsonb_build_object('code', code, 'message', message)), '[]'::jsonb)
  FROM (
    SELECT 'nitrox' AS code, 'Nitrox certification is not on file' AS message
    WHERE EXISTS (SELECT 1 FROM booking_slots s WHERE s.id = p_slot AND s.requires_nitrox)
      AND NOT coalesce((SELECT u.nitrox_certified FROM users u WHERE u.id = p_user), false)
    UNION ALL
    SELECT 'insurance', 'Dive insurance is missing or expired'
    WHERE NOT EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = p_user AND u.insurance_expires_on >= current_date
    )
    UNION ALL
    SELECT 'medical', 'Medical statement is missing or older than 12 months'
    WHERE NOT EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = p_user AND u.medical_expires_on >= current_date
    )
    AND NOT EXISTS (
      SELECT 1 FROM medical_form_submissions m
      WHERE m.user_id = p_user AND m.signed_at > now() - interval '12 months'
    )
  ) checks;
$$;

-- The app asks this before confirming a booking, so the warning is not a
-- surprise after the seat is held.
CREATE OR REPLACE FUNCTION public.my_slot_warnings(p_slot_id UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.diver_warnings(auth.uid(), p_slot_id);
$$;

GRANT EXECUTE ON FUNCTION public.diver_warnings(UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.my_slot_warnings(UUID) TO authenticated;

-- 5) Readiness for the centre ------------------------------------------------
DROP FUNCTION IF EXISTS public.slot_readiness(UUID);

CREATE OR REPLACE FUNCTION public.slot_readiness(p_slot_id UUID)
RETURNS TABLE (
  user_id            UUID,
  username           TEXT,
  full_name          TEXT,
  certification_level cert_level,
  total_dives        INTEGER,
  last_dive_date     DATE,
  days_since_last_dive INTEGER,
  required_level     TEXT,
  cert_ok            BOOLEAN,
  rusty              BOOLEAN,
  participant_kind   TEXT,
  nitrox_required    BOOLEAN,
  nitrox_ok          BOOLEAN,
  insurance_expires_on DATE,
  insurance_ok       BOOLEAN,
  medical_expires_on DATE,
  medical_ok         BOOLEAN,
  diver_phone        TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot booking_slots%rowtype;
  v_site dive_sites%rowtype;
  v_required integer;
BEGIN
  SELECT * INTO v_slot FROM booking_slots WHERE id = p_slot_id;
  IF NOT FOUND THEN RETURN; END IF;

  IF current_setting('role', true) <> 'service_role'
     AND NOT public.is_operator_admin(v_slot.operator_id) THEN
    RAISE EXCEPTION 'Not allowed to read this roster' USING errcode = '42501';
  END IF;

  IF v_slot.dive_site_id IS NOT NULL THEN
    SELECT * INTO v_site FROM dive_sites WHERE id = v_slot.dive_site_id;
  END IF;

  v_required := CASE coalesce(v_site.difficulty::text, 'beginner')
    WHEN 'technical' THEN 4
    WHEN 'advanced'  THEN 3
    WHEN 'intermediate' THEN 2
    ELSE 1
  END;
  IF coalesce(v_site.depth_max, 0) > 40 THEN v_required := greatest(v_required, 3); END IF;
  IF coalesce(v_site.depth_max, 0) > 18 THEN v_required := greatest(v_required, 2); END IF;

  RETURN QUERY
  SELECT
    u.id,
    u.username::text,
    u.full_name,
    u.certification_level,
    u.total_dives,
    l.last_dive,
    CASE WHEN l.last_dive IS NULL THEN NULL ELSE (current_date - l.last_dive) END,
    CASE v_required WHEN 4 THEN 'Divemaster' WHEN 3 THEN 'Rescue'
                    WHEN 2 THEN 'Advanced Open Water' ELSE 'Open Water' END,
    -- A baptism or a companion does not need a certification.
    b.participant_kind <> 'diver'
      OR coalesce(public.cert_rank(u.certification_level), 0) >= v_required,
    (l.last_dive IS NULL OR current_date - l.last_dive > 180),
    b.participant_kind,
    v_slot.requires_nitrox,
    (NOT v_slot.requires_nitrox OR b.participant_kind <> 'diver' OR coalesce(u.nitrox_certified, false)),
    u.insurance_expires_on,
    (u.insurance_expires_on IS NOT NULL AND u.insurance_expires_on >= current_date),
    greatest(
      u.medical_expires_on,
      (SELECT max(m.signed_at)::date FROM medical_form_submissions m
       WHERE m.user_id = u.id AND m.signed_at > now() - interval '12 months')
    ),
    (
      coalesce(u.medical_expires_on >= current_date, false)
      OR EXISTS (SELECT 1 FROM medical_form_submissions m
                 WHERE m.user_id = u.id AND m.signed_at > now() - interval '12 months')
    ),
    b.diver_phone
  FROM public.bookings b
  JOIN public.users u ON u.id = b.user_id
  LEFT JOIN LATERAL (
    SELECT max(d.dive_date) AS last_dive
    FROM public.dive_logs d
    WHERE d.user_id = u.id AND d.deleted_at IS NULL
  ) l ON true
  WHERE b.slot_id = p_slot_id AND b.status <> 'cancelled'
  ORDER BY u.full_name NULLS LAST, u.username;
END;
$$;

GRANT EXECUTE ON FUNCTION public.slot_readiness(UUID) TO authenticated;

-- 6) book_slot: participant kind and the checks ------------------------------
DROP FUNCTION IF EXISTS public.book_slot(UUID, UUID, UUID, TEXT, TEXT, TEXT, INTEGER, UUID);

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
  IF current_setting('role', true) <> 'service_role'
     AND v_uid IS NOT NULL AND p_user_id <> v_uid THEN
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

GRANT EXECUTE ON FUNCTION public.book_slot(UUID, UUID, UUID, TEXT, TEXT, TEXT, INTEGER, UUID, TEXT)
  TO authenticated;

-- 7) No-show ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.mark_no_show(p_booking_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking bookings%ROWTYPE;
BEGIN
  SELECT * INTO v_booking FROM bookings WHERE id = p_booking_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Booking not found');
  END IF;
  IF current_setting('role', true) <> 'service_role'
     AND NOT public.is_operator_admin(v_booking.operator_id) THEN
    RAISE EXCEPTION 'Not allowed to change this booking' USING errcode = '42501';
  END IF;

  UPDATE bookings SET no_show_at = now(), updated_at = now()
  WHERE id = p_booking_id AND status IN ('confirmed', 'checked_in');

  RETURN jsonb_build_object('ok', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.clear_no_show(p_booking_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking bookings%ROWTYPE;
BEGIN
  SELECT * INTO v_booking FROM bookings WHERE id = p_booking_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Booking not found');
  END IF;
  IF current_setting('role', true) <> 'service_role'
     AND NOT public.is_operator_admin(v_booking.operator_id) THEN
    RAISE EXCEPTION 'Not allowed to change this booking' USING errcode = '42501';
  END IF;

  UPDATE bookings SET no_show_at = NULL, updated_at = now() WHERE id = p_booking_id;
  RETURN jsonb_build_object('ok', true);
END;
$$;

GRANT EXECUTE ON FUNCTION public.mark_no_show(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.clear_no_show(UUID) TO authenticated;
