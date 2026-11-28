-- Migration 102: one active booking per (slot, diver).
--
-- `book_slot` (migration 048) only checks capacity, so the same diver could
-- call it again on a departure they already hold: each call incremented
-- `booked_count` and inserted another `bookings` row. The demo account ended
-- up with three confirmed seats on one slot.
--
-- Fix, additive:
--   1. collapse the duplicates that already exist (keep the earliest, cancel
--      the rest);
--   2. re-sync `booked_count` for slots that carry booking rows so the count
--      matches reality again;
--   3. enforce the rule at the data layer with a partial unique index;
--   4. teach `book_slot` to refuse a second active seat before it touches
--      capacity.
--
-- The index and the guard are complementary: the guard returns a friendly
-- JSON error, the index is the race-proof backstop.

-- 1) Collapse existing duplicates -------------------------------------------
WITH ranked AS (
  SELECT id, row_number() OVER (
    PARTITION BY slot_id, user_id ORDER BY created_at, id
  ) AS rn
  FROM bookings
  WHERE status <> 'cancelled'
)
UPDATE bookings b
SET status = 'cancelled', updated_at = now()
FROM ranked r
WHERE b.id = r.id AND r.rn > 1;

-- 2) Re-sync booked_count from the live bookings ------------------------------
UPDATE booking_slots s
SET booked_count = sub.cnt, updated_at = now()
FROM (
  SELECT slot_id, count(*) AS cnt
  FROM bookings
  WHERE status <> 'cancelled'
  GROUP BY slot_id
) sub
WHERE s.id = sub.slot_id;

-- 3) At most one active seat per (slot, diver) -------------------------------
CREATE UNIQUE INDEX IF NOT EXISTS bookings_one_active_per_slot_user
  ON bookings (slot_id, user_id)
  WHERE status <> 'cancelled';

-- 4) book_slot: refuse a second active seat ----------------------------------
CREATE OR REPLACE FUNCTION book_slot(
  p_slot_id         UUID,
  p_user_id         UUID,
  p_operator_id     UUID,
  p_diver_name      TEXT DEFAULT NULL,
  p_diver_email     TEXT DEFAULT NULL,
  p_diver_phone     TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot    booking_slots%ROWTYPE;
  v_booking bookings;
  v_uid     UUID := auth.uid();
  v_status  TEXT;
BEGIN
  -- Non-service callers may only book for themselves.
  IF current_setting('role', true) <> 'service_role'
     AND v_uid IS NOT NULL
     AND p_user_id <> v_uid THEN
    RETURN jsonb_build_object('error', 'Cannot book on behalf of another user');
  END IF;

  SELECT * INTO v_slot FROM booking_slots WHERE id = p_slot_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Slot not found');
  END IF;
  IF NOT v_slot.is_active THEN
    RETURN jsonb_build_object('error', 'Slot is not active');
  END IF;

  -- A diver holds at most one seat per departure: joining again is not a
  -- second seat, and must not inflate booked_count.
  IF EXISTS (
    SELECT 1 FROM bookings
    WHERE slot_id = p_slot_id
      AND user_id = p_user_id
      AND status <> 'cancelled'
  ) THEN
    RETURN jsonb_build_object(
      'error', 'You already have a seat on this departure',
      'already_booked', true
    );
  END IF;

  IF v_slot.booked_count >= v_slot.max_capacity THEN
    RETURN jsonb_build_object('error', 'Slot is fully booked');
  END IF;

  UPDATE booking_slots
  SET booked_count = booked_count + 1, updated_at = now()
  WHERE id = p_slot_id;

  -- Free slots are confirmed immediately; paid slots await Stripe.
  v_status := CASE WHEN COALESCE(v_slot.price_cents, 0) = 0
                   THEN 'confirmed' ELSE 'pending_payment' END;

  INSERT INTO bookings (
    slot_id, user_id, operator_id, status, price_cents, currency,
    diver_name, diver_email, diver_phone, paid_at
  ) VALUES (
    p_slot_id, p_user_id, v_slot.operator_id, v_status::booking_status,
    v_slot.price_cents, v_slot.currency,
    COALESCE(p_diver_name, (SELECT full_name FROM users WHERE id = p_user_id)),
    p_diver_email, p_diver_phone,
    CASE WHEN v_status = 'confirmed' THEN now() ELSE NULL END
  )
  RETURNING * INTO v_booking;

  RETURN jsonb_build_object(
    'booking_id', v_booking.id,
    'price_cents', v_booking.price_cents,
    'currency', v_booking.currency,
    'status', v_booking.status
  );
END;
$$;

GRANT EXECUTE ON FUNCTION book_slot(UUID, UUID, UUID, TEXT, TEXT, TEXT) TO authenticated;
