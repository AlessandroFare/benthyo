-- Migration 122: an operator is created on the free plan, whatever the caller asks.
--
-- `operators_insert_auth` lets any authenticated user register an operator.
-- `prevent_subscription_self_upgrade` (migration 036) guards UPDATE only, so a
-- caller could INSERT a row with `subscription_tier = 'pro'` and
-- `subscription_status = 'active'` and start with a paid plan for free.
-- Verified with the demo login before this fix.

CREATE OR REPLACE FUNCTION force_operator_subscription_defaults()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF current_setting('role', true) = 'service_role'
     OR current_setting('request.jwt.claims', true)::jsonb ->> 'role'
        = 'subscription_admin'
  THEN
    RETURN NEW;
  END IF;

  NEW.subscription_tier := 'free';
  NEW.subscription_status := 'trialing';
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_force_operator_subscription_defaults ON operators;
CREATE TRIGGER trg_force_operator_subscription_defaults
  BEFORE INSERT ON operators
  FOR EACH ROW
  EXECUTE FUNCTION force_operator_subscription_defaults();