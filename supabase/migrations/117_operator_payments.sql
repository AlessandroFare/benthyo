-- Migration 117: each centre brings its own Stripe account.
--
-- The platform never holds the money: a centre pastes its own Stripe secret key
-- in Settings (encrypted by the API before it reaches this table), and booking
-- PaymentIntents are created on that account. A centre that has not connected
-- Stripe simply gets "pay at the centre" bookings, which is the pilot default.
--
-- No platform Stripe account is needed for either path. Reading or writing this
-- table is service-role only: the browser never sees the secret key.

CREATE TABLE IF NOT EXISTS public.operator_payment_settings (
  operator_id              UUID PRIMARY KEY REFERENCES public.operators(id) ON DELETE CASCADE,
  -- AES-256-GCM ciphertext produced by the API; never the raw key.
  stripe_secret_key        TEXT NOT NULL,
  stripe_publishable_key   TEXT,
  updated_by               UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  updated_at               TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- The Checkout Session a pending booking is waiting on, so a return from
-- Stripe can be verified server-side instead of trusting the redirect.
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS stripe_checkout_session_id TEXT;

ALTER TABLE public.operator_payment_settings ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.operator_payment_settings FROM anon, authenticated;

COMMENT ON TABLE public.operator_payment_settings IS
  'Bring-your-own Stripe: encrypted key for the centre''s own Stripe account. Service role only.';

-- A centre without online payment takes the money at the desk. The seat is
-- confirmed straight away instead of waiting for a payment that cannot happen.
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
  IF current_setting('role', true) <> 'service_role'
     AND v_booking.user_id <> auth.uid()
     AND NOT public.is_operator_admin(v_booking.operator_id) THEN
    RAISE EXCEPTION 'Not allowed to settle this booking' USING errcode = '42501';
  END IF;

  UPDATE bookings
  SET status = 'confirmed', payment_mode = 'centre',
      stripe_checkout_session_id = NULL, updated_at = now()
  WHERE id = p_booking_id AND status = 'pending_payment';

  RETURN jsonb_build_object('ok', true, 'status', 'confirmed', 'payment_mode', 'centre');
END;
$$;

GRANT EXECUTE ON FUNCTION public.settle_at_centre(UUID) TO authenticated;
