-- Migration 115: group seats, dive packages and vouchers.
--
-- Three related booking features, kept on one mechanism:
--   * groups: one booking row now holds `seats` (1..12), so a diver books the
--     family or buddy pair in one go and `booked_count` moves by all of them.
--     The one-active-seat-per-user index is untouched: a group is one row.
--   * packages: a centre issues a credit of N dives; each booking from it
--     consumes the seats it covers at no charge.
--   * vouchers: the same credit, claimed with a code, usually a single gift
--     dive. A voucher is a package whose code the centre hands out.
--
-- Writes go through SECURITY DEFINER functions (a credit can only be created
-- by the centre's staff, claimed once, and spent once), so the table only needs
-- the diver's read policy.

-- 1) Group seats on the booking ----------------------------------------------
ALTER TABLE bookings
  ADD COLUMN IF NOT EXISTS seats SMALLINT NOT NULL DEFAULT 1
    CHECK (seats BETWEEN 1 AND 12);

-- 2) Packages and vouchers ----------------------------------------------------
CREATE TABLE IF NOT EXISTS diver_credits (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  operator_id UUID REFERENCES operators(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  code TEXT UNIQUE,
  label TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'package' CHECK (kind IN ('package', 'voucher')),
  dives_total SMALLINT NOT NULL CHECK (dives_total >= 1),
  dives_used SMALLINT NOT NULL DEFAULT 0 CHECK (dives_used >= 0),
  issued_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  expires_at DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_diver_credits_user
  ON diver_credits (user_id) WHERE user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_diver_credits_operator
  ON diver_credits (operator_id) WHERE operator_id IS NOT NULL;

ALTER TABLE bookings
  ADD COLUMN IF NOT EXISTS credit_id UUID REFERENCES diver_credits(id) ON DELETE SET NULL;

ALTER TABLE diver_credits ENABLE ROW LEVEL SECURITY;

-- The diver reads their own credits to pick one at checkout.
CREATE POLICY diver_credits_read_own ON diver_credits
  FOR SELECT USING (user_id = auth.uid());

GRANT SELECT ON diver_credits TO authenticated;

-- The caller's centre, from their membership (the invite flow leaves
-- accepted_at NULL, so no gate here, like the other operator policies).
CREATE OR REPLACE FUNCTION public.current_operator_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT operator_id FROM operator_users WHERE user_id = auth.uid() LIMIT 1;
$$;

-- A centre issues a package or voucher. A voucher carries a code the diver
-- claims; a package is claimed the same way when no diver is named.
CREATE OR REPLACE FUNCTION public.create_credit(
  p_label TEXT,
  p_kind TEXT DEFAULT 'package',
  p_dives INTEGER DEFAULT 1,
  p_expires_at DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_operator UUID := current_operator_id();
  v_code     TEXT;
  v_credit   diver_credits;
  v_kind     TEXT := CASE WHEN p_kind = 'voucher' THEN 'voucher' ELSE 'package' END;
BEGIN
  IF v_operator IS NULL THEN
    RETURN jsonb_build_object('error', 'No dive centre on this account');
  END IF;
  IF coalesce(trim(p_label), '') = '' THEN
    RETURN jsonb_build_object('error', 'Give the package a name');
  END IF;

  -- A readable, non-guessable claim code: 8 hex characters.
  LOOP
    v_code := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 8));
    EXIT WHEN NOT EXISTS (SELECT 1 FROM diver_credits WHERE code = v_code);
  END LOOP;

  INSERT INTO diver_credits (
    operator_id, code, label, kind, dives_total, issued_by, expires_at
  ) VALUES (
    v_operator, v_code, trim(p_label), v_kind,
    greatest(1, least(coalesce(p_dives, 1), 100)), auth.uid(), p_expires_at
  )
  RETURNING * INTO v_credit;

  RETURN jsonb_build_object(
    'credit_id', v_credit.id,
    'code', v_credit.code,
    'label', v_credit.label,
    'kind', v_credit.kind,
    'dives_total', v_credit.dives_total
  );
END;
$$;

-- The diver claims a code once; the credit appears in their list.
CREATE OR REPLACE FUNCTION public.redeem_credit_code(p_code TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid    UUID := auth.uid();
  v_credit diver_credits;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error', 'Sign in to redeem a code');
  END IF;

  SELECT * INTO v_credit
  FROM diver_credits
  WHERE code = upper(trim(p_code))
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Code not found');
  END IF;
  IF v_credit.user_id IS NOT NULL THEN
    IF v_credit.user_id = v_uid THEN
      RETURN jsonb_build_object('error', 'You already redeemed this code');
    END IF;
    RETURN jsonb_build_object('error', 'This code has already been used');
  END IF;
  IF v_credit.expires_at IS NOT NULL AND v_credit.expires_at < current_date THEN
    RETURN jsonb_build_object('error', 'This code has expired');
  END IF;

  UPDATE diver_credits SET user_id = v_uid
  WHERE id = v_credit.id
  RETURNING * INTO v_credit;

  RETURN jsonb_build_object(
    'credit_id', v_credit.id,
    'label', v_credit.label,
    'kind', v_credit.kind,
    'dives_left', v_credit.dives_total - v_credit.dives_used
  );
END;
$$;

-- The centre's packages and vouchers for its dashboard.
CREATE OR REPLACE FUNCTION public.list_credits()
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT coalesce(jsonb_agg(
    jsonb_build_object(
      'id', c.id,
      'code', c.code,
      'label', c.label,
      'kind', c.kind,
      'dives_total', c.dives_total,
      'dives_used', c.dives_used,
      'expires_at', c.expires_at,
      'created_at', c.created_at,
      'claimed_by', u.username
    ) ORDER BY c.created_at DESC
  ), '[]'::jsonb)
  FROM diver_credits c
  LEFT JOIN users u ON u.id = c.user_id
  WHERE c.operator_id = current_operator_id();
$$;

GRANT EXECUTE ON FUNCTION public.create_credit(TEXT, TEXT, INTEGER, DATE) TO authenticated;
GRANT EXECUTE ON FUNCTION public.redeem_credit_code(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_credits() TO authenticated;

-- 3) book_slot: seats and credit ---------------------------------------------
-- The parameter list changes, so the old 6-argument version must go: leaving it
-- would resolve a 6-argument call to the old body.
DROP FUNCTION IF EXISTS public.book_slot(uuid, uuid, uuid, text, text, text);

CREATE OR REPLACE FUNCTION public.book_slot(
  p_slot_id UUID,
  p_user_id UUID,
  p_operator_id UUID,
  p_diver_name TEXT DEFAULT NULL,
  p_diver_email TEXT DEFAULT NULL,
  p_diver_phone TEXT DEFAULT NULL,
  p_seats INTEGER DEFAULT 1,
  p_credit_id UUID DEFAULT NULL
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

  -- One booking row per diver per departure: a group is one row with seats.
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
    diver_name, diver_email, diver_phone, paid_at, seats, credit_id
  ) VALUES (
    p_slot_id, p_user_id, v_slot.operator_id, v_status::booking_status,
    CASE WHEN v_use_credit THEN 0 ELSE v_slot.price_cents * v_seats END,
    v_slot.currency,
    COALESCE(p_diver_name, (SELECT full_name FROM users WHERE id = p_user_id)),
    p_diver_email, p_diver_phone,
    CASE WHEN v_status = 'confirmed' THEN now() ELSE NULL END,
    v_seats::smallint,
    CASE WHEN v_use_credit THEN p_credit_id ELSE NULL END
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
    'used_credit', v_use_credit
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.book_slot(UUID, UUID, UUID, TEXT, TEXT, TEXT, INTEGER, UUID)
  TO authenticated;

-- 4) cancel_booking: free every seat, give the dives back, then promote --------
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

  IF current_setting('role', true) <> 'service_role'
     AND v_booking.user_id <> auth.uid()
     AND NOT is_operator_admin(v_booking.operator_id) THEN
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

  -- A cancelled booking frees all the seats it held.
  UPDATE booking_slots
  SET booked_count = greatest(0, booked_count - v_booking.seats), updated_at = now()
  WHERE id = v_booking.slot_id
  RETURNING * INTO v_slot;

  -- A package booking returns its dives to the package.
  IF v_booking.credit_id IS NOT NULL THEN
    UPDATE diver_credits
    SET dives_used = greatest(0, dives_used - v_booking.seats)
    WHERE id = v_booking.credit_id;
  END IF;

  -- First waiter takes a freed seat, under the same payment rule.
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