-- 144_security_hardening_triggers_and_grants.sql
--
-- Security audit (2026-12-03) follow-up. Three classes of hole, all reachable
-- straight through PostgREST with a plain user JWT, plus ACL hygiene.
--
--   1. Verification columns are client-writable. `dive_logs.verified_by_operator_id`
--      and `sightings.verified_by` are set by a trigger/policy only on UPDATE
--      (or never), so a client could INSERT a row already marked "verified" and
--      pollute the logbook and the Darwin Core exports.
--   2. Waiver signatures are fabricable. `waiver_signatures` INSERT only pins
--      `user_id`, so `operator_id` and `signed_waiver_text_hash` come from the
--      client. A trigger recomputes both from the waiver row.
--   3. `create_credit` resolves the operator from the first membership with no
--      role filter, so any staff member can issue credits.
--
-- All triggers are SECURITY INVOKER on purpose: `current_user` is the effective
-- role of the statement, so a direct client write (authenticated/anon) is
-- policed while a write inside a SECURITY DEFINER RPC or by the service role is
-- left untouched — the same pattern as 131's protect_booking_writes.

-- ---------------------------------------------------------------------------
-- 1a. dive_logs: verification is the centre's to set, not the client's.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_dive_log_verification()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;

  IF (TG_OP = 'INSERT' AND NEW.verified_by_operator_id IS NOT NULL)
     OR (TG_OP = 'UPDATE'
         AND NEW.verified_by_operator_id IS DISTINCT FROM OLD.verified_by_operator_id) THEN
    RAISE EXCEPTION 'Dive verification is set by the dive centre'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_dive_log_verification ON public.dive_logs;
CREATE TRIGGER trg_protect_dive_log_verification
  BEFORE INSERT OR UPDATE ON public.dive_logs
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_dive_log_verification();

-- ---------------------------------------------------------------------------
-- 1b. sightings: same, on INSERT (the UPDATE policy already restricts experts).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_sighting_verification()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;

  IF NEW.verified_by IS NOT NULL OR NEW.verified_at IS NOT NULL THEN
    RAISE EXCEPTION 'Sighting verification is set by a taxonomy expert'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_sighting_verification ON public.sightings;
CREATE TRIGGER trg_protect_sighting_verification
  BEFORE INSERT ON public.sightings
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_sighting_verification();

-- ---------------------------------------------------------------------------
-- 2. waiver_signatures: operator and body hash are recomputed from the waiver,
--    never trusted from the request body.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.stamp_waiver_signature()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, extensions
AS $$
DECLARE
  v_waiver operator_waivers%ROWTYPE;
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;

  SELECT * INTO v_waiver FROM operator_waivers WHERE id = NEW.waiver_id;
  IF NOT FOUND OR NOT v_waiver.is_active THEN
    RAISE EXCEPTION 'Waiver not found or no longer active' USING ERRCODE = '22023';
  END IF;

  NEW.operator_id := v_waiver.operator_id;
  NEW.signed_waiver_text_hash := encode(digest(coalesce(v_waiver.body, ''), 'sha256'), 'hex');
  NEW.signed_waiver_version := v_waiver.version;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_stamp_waiver_signature ON public.waiver_signatures;
CREATE TRIGGER trg_stamp_waiver_signature
  BEFORE INSERT OR UPDATE ON public.waiver_signatures
  FOR EACH ROW
  EXECUTE FUNCTION public.stamp_waiver_signature();

-- ---------------------------------------------------------------------------
-- 3. create_credit: owner/admin only.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.create_credit(
  p_label text,
  p_kind text DEFAULT 'package'::text,
  p_dives integer DEFAULT 1,
  p_expires_at date DEFAULT NULL::date
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_operator UUID := current_operator_id();
  v_code     TEXT;
  v_credit   diver_credits;
  v_kind     TEXT := CASE WHEN p_kind = 'voucher' THEN 'voucher' ELSE 'package' END;
BEGIN
  IF v_operator IS NULL THEN
    RETURN jsonb_build_object('error', 'No dive centre on this account');
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM operator_users ou
    WHERE ou.operator_id = v_operator
      AND ou.user_id = auth.uid()
      AND ou.role IN ('owner', 'admin')
  ) THEN
    RETURN jsonb_build_object('error', 'Only an owner or admin can issue credits');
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
$function$;

-- ---------------------------------------------------------------------------
-- 4. ACL hygiene: action RPCs are not for anon / the world. (RLS predicate
--    helpers stay PUBLIC on purpose — revoking them would break every policy.)
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.verify_dive_log(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.export_user_data(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.create_credit(text, text, integer, date) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.redeem_credit_code(text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.approve_marketplace_listing(uuid) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.verify_dive_log(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.export_user_data(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.create_credit(text, text, integer, date) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.redeem_credit_code(text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.approve_marketplace_listing(uuid) TO authenticated, service_role;

-- Future functions in `public` must opt in to PUBLIC execute explicitly.
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon;
