-- 126_fix_set_operator_subscription_cast.sql
--
-- `set_operator_subscription` assigns its text parameters straight into the
-- `subscription_tier` / `subscription_status` enum columns, so every call —
-- including the Stripe webhook path — dies with
--   42804: column "subscription_tier" is of type subscription_tier but
--          expression is of type text
-- No operator subscription has ever been applied. Cast at the assignment;
-- the function already validates the labels, so the cast cannot fail.

CREATE OR REPLACE FUNCTION public.set_operator_subscription(
  p_operator_id uuid,
  p_tier        text,
  p_status      text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_tier NOT IN ('free', 'starter', 'pro') THEN
    RAISE EXCEPTION 'Invalid tier: %', p_tier USING ERRCODE = '22023';
  END IF;
  IF p_status NOT IN ('active', 'past_due', 'canceled', 'trialing') THEN
    RAISE EXCEPTION 'Invalid status: %', p_status USING ERRCODE = '22023';
  END IF;

  UPDATE operators
  SET subscription_tier   = p_tier::public.subscription_tier,
      subscription_status = p_status::public.subscription_status,
      updated_at          = now()
  WHERE id = p_operator_id;
END;
$$;
