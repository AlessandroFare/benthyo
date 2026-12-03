-- 131_bookings_direct_write_lockdown.sql
--
-- Break-In follow-up. The `bookings` table is reachable straight through
-- PostgREST with the caller's own JWT, and its policies only pinned the row to
-- the caller:
--
--   bookings_insert  FOR INSERT WITH CHECK (user_id = auth.uid())            -- 047:123
--   bookings_update  FOR UPDATE USING (user_id = auth.uid() OR ...)          -- 047:127
--
-- So a signed-in diver could, without going through book_slot:
--   * INSERT a booking with status='confirmed', seats=N, price_cents=0, which
--     skips the capacity check and the booked_count increment (overbooking,
--     fake roster, free seats);
--   * UPDATE their own row to status='confirmed', paid_at=now(),
--     price_cents=0, seats=99.
--
-- And `settle_at_centre` (117:46) wrote `v_booking.user_id <> auth.uid()`: with
-- no session auth.uid() is NULL, the whole conjunction is NULL, the IF is not
-- taken and the check is skipped — the same class of bug that 124 fixed in the
-- other booking RPCs but left here. Even signed in, a diver could mark a seat
-- confirmed as "pay at the centre" on a departure the centre wants prepaid.
--
-- Fix:
--   1. A BEFORE INSERT/UPDATE trigger that polices only *direct* client writes:
--      writes performed inside a SECURITY DEFINER RPC (book_slot, cancel_booking,
--      mark_no_show, ...) or by the service role run with a different
--      `current_user`, so they pass through untouched.
--   2. Re-assert the settle_at_centre authorization (NULL-safe) and refuse a
--      diver self-settling when the centre has Stripe connected.
--   3. REVOKE the direct INSERT/DELETE grants and drop PUBLIC/anon EXECUTE.

-- ---------------------------------------------------------------------------
-- 1. Only the centre may change status, price, seats or payment state.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_booking_writes()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  -- SECURITY INVOKER on purpose: `current_user` is the effective role of the
  -- statement that fired the trigger. A direct client write runs as
  -- `authenticated`/`anon`; a write inside book_slot/cancel_booking (SECURITY
  -- DEFINER, owned by postgres) or by the service role runs as the owner, so it
  -- is left alone. With SECURITY DEFINER the trigger would always see the
  -- owner and never guard anything.
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  IF TG_OP = 'INSERT' THEN
    -- A booking must be created by book_slot, which locks the slot, checks
    -- capacity and sets the price from the slot. A direct insert does none of
    -- that, so it is refused outright.
    RAISE EXCEPTION 'Book a departure through book_slot, not by inserting into bookings'
      USING ERRCODE = '42501';
  END IF;

  -- Operator admins manage their own bookings (check-in, no-show, waiver).
  IF public.is_operator_admin(OLD.operator_id) THEN
    RETURN NEW;
  END IF;

  -- A diver may edit only presentation details of their own booking.
  IF OLD.user_id = v_uid
     AND NEW.id IS NOT DISTINCT FROM OLD.id
     AND NEW.slot_id IS NOT DISTINCT FROM OLD.slot_id
     AND NEW.user_id IS NOT DISTINCT FROM OLD.user_id
     AND NEW.operator_id IS NOT DISTINCT FROM OLD.operator_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.price_cents IS NOT DISTINCT FROM OLD.price_cents
     AND NEW.currency IS NOT DISTINCT FROM OLD.currency
     AND NEW.seats IS NOT DISTINCT FROM OLD.seats
     AND NEW.credit_id IS NOT DISTINCT FROM OLD.credit_id
     AND NEW.payment_mode IS NOT DISTINCT FROM OLD.payment_mode
     AND NEW.paid_at IS NOT DISTINCT FROM OLD.paid_at
     AND NEW.no_show_at IS NOT DISTINCT FROM OLD.no_show_at
     AND NEW.stripe_payment_intent_id IS NOT DISTINCT FROM OLD.stripe_payment_intent_id
     AND NEW.stripe_client_secret IS NOT DISTINCT FROM OLD.stripe_client_secret
     AND NEW.stripe_checkout_session_id IS NOT DISTINCT FROM OLD.stripe_checkout_session_id
  THEN
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'Only the centre can change the status, price or seats of a booking'
    USING ERRCODE = '42501';
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_booking_writes ON public.bookings;
CREATE TRIGGER trg_protect_booking_writes
  BEFORE INSERT OR UPDATE ON public.bookings
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_booking_writes();

-- ---------------------------------------------------------------------------
-- 2. settle_at_centre: NULL-safe authz + no free online booking.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.settle_at_centre(p_booking_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_booking bookings%ROWTYPE;
BEGIN
  SELECT * INTO v_booking FROM bookings WHERE id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Booking not found');
  END IF;

  IF current_setting('role', true) <> 'service_role' THEN
    -- No session, no settlement.
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Not allowed to settle this booking' USING errcode = '42501';
    END IF;

    IF NOT public.is_operator_admin(v_booking.operator_id) THEN
      IF v_booking.user_id IS DISTINCT FROM auth.uid() THEN
        RAISE EXCEPTION 'Not allowed to settle this booking' USING errcode = '42501';
      END IF;
      -- A centre that connected Stripe wants to be paid online: the diver must
      -- not be able to mark the seat confirmed for free instead.
      IF EXISTS (
        SELECT 1 FROM public.operator_payment_settings s
        WHERE s.operator_id = v_booking.operator_id
      ) THEN
        RAISE EXCEPTION 'This centre takes payment online' USING errcode = '42501';
      END IF;
    END IF;
  END IF;

  UPDATE bookings
  SET status = 'confirmed', payment_mode = 'centre',
      stripe_checkout_session_id = NULL, updated_at = now()
  WHERE id = p_booking_id AND status = 'pending_payment';

  RETURN jsonb_build_object('ok', true, 'status', 'confirmed', 'payment_mode', 'centre');
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. Grants: no direct INSERT/DELETE, no PUBLIC/anon EXECUTE.
-- ---------------------------------------------------------------------------
REVOKE INSERT, DELETE ON public.bookings FROM anon, authenticated;

REVOKE EXECUTE ON FUNCTION public.settle_at_centre(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.settle_at_centre(UUID) TO authenticated, service_role;
