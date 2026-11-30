-- 125_medical_rpc_guard_and_decrypt.sql
--
-- Break-In pass follow-up (medical), found while auditing after 124.
--
--   1. submit_medical_form's guard (migration 075) is the same NULL shape as
--      the booking RPCs fixed in 124:
--        `if auth.uid() is not null and p_user_id is distinct from auth.uid()`
--      A caller with no session makes the first term NULL, so the whole IF is
--      not taken and the check is skipped. The function is SECURITY DEFINER and
--      PUBLIC-executable, so an anonymous caller could file a medical statement
--      for any user id.
--   2. The medical encryption does not work at all in production. pgcrypto is
--      installed in the `extensions` schema, but the encrypt/decrypt helpers set
--      no search_path and call pgp_sym_encrypt/decrypt unqualified. Called from
--      submit_medical_form (search_path = public) they raise
--      42883: function pgp_sym_encrypt(text, text, unknown) does not exist, so
--      every medical submission fails.
--   3. my_medical_submissions_decrypted (v1) never decrypts: it selects the
--      bytea `answers` column into a `jsonb` OUT parameter, so it raises
--      42P13: Final statement returns bytea instead of jsonb at column 10.
--
-- Fix: deny a session-less caller in submit_medical_form, give the crypto
-- helpers the `extensions` schema, make the read function actually decrypt, and
-- take PUBLIC/anon off the medical entry points.

-- ---------------------------------------------------------------------------
-- 1. submit_medical_form (body from 075, guard fixed)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.submit_medical_form(
  p_user_id        uuid,
  p_operator_id    uuid,
  p_trip_id        uuid,
  p_template_id    uuid,
  p_answers        jsonb,
  p_has_yes_answer boolean,
  p_signer_name    text
)
RETURNS public.medical_form_submissions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
declare
  v_row public.medical_form_submissions;
begin
  if coalesce(current_setting('role', true), '') <> 'service_role'
     and (auth.uid() is null or p_user_id is distinct from auth.uid()) then
    raise exception 'cannot submit a medical form for another diver'
      using errcode = '42501';
  end if;

  if p_operator_id is null then
    insert into public.medical_form_submissions (
      user_id, operator_id, trip_id, template_id, answers,
      has_yes_answer, signer_name
    )
    values (
      p_user_id, null, p_trip_id, p_template_id,
      encrypt_medical_answers_user(p_user_id, p_answers),
      p_has_yes_answer, p_signer_name
    )
    returning * into v_row;
  else
    insert into public.medical_form_submissions (
      user_id, operator_id, trip_id, template_id, answers,
      has_yes_answer, signer_name
    )
    values (
      p_user_id, p_operator_id, p_trip_id, p_template_id,
      encrypt_medical_answers(p_operator_id, p_answers),
      p_has_yes_answer, p_signer_name
    )
    returning * into v_row;
  end if;

  return v_row;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. pgcrypto lives in `extensions`: give the crypto helpers the schema
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.encrypt_medical_answers(uuid, jsonb) SET search_path = public, extensions;
ALTER FUNCTION public.encrypt_medical_answers_user(uuid, jsonb) SET search_path = public, extensions;
ALTER FUNCTION public.decrypt_medical_answers(uuid, bytea) SET search_path = public, extensions;
ALTER FUNCTION public.decrypt_medical_answers_user(uuid, bytea) SET search_path = public, extensions;

-- ---------------------------------------------------------------------------
-- 3. my_medical_submissions_decrypted (v1): decrypt the column, not raw bytea
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.my_medical_submissions_decrypted(p_user_id uuid)
RETURNS TABLE(
  id uuid, user_id uuid, operator_id uuid, trip_id uuid, template_id uuid,
  has_yes_answer boolean, signer_name text, signed_at timestamptz,
  created_at timestamptz, answers jsonb
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, extensions
AS $$
  SELECT
    s.id, s.user_id, s.operator_id, s.trip_id, s.template_id,
    s.has_yes_answer, s.signer_name, s.signed_at, s.created_at,
    CASE
      WHEN s.answers IS NULL THEN NULL
      WHEN s.operator_id IS NULL THEN decrypt_medical_answers_user(s.user_id, s.answers)
      ELSE decrypt_medical_answers(s.operator_id, s.answers)
    END
  FROM medical_form_submissions s
  WHERE s.user_id = p_user_id
  ORDER BY s.signed_at DESC
$$;

-- ---------------------------------------------------------------------------
-- 4. Grants: PUBLIC and anon off every medical entry point and the warnings
--    helper that leaked a diver's insurance/medical status to any caller.
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.submit_medical_form(
  uuid, uuid, uuid, uuid, jsonb, boolean, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_medical_form(
  uuid, uuid, uuid, uuid, jsonb, boolean, text
) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.submit_medical_form_v2(
  uuid, uuid, uuid, uuid, jsonb, boolean, text, text, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_medical_form_v2(
  uuid, uuid, uuid, uuid, jsonb, boolean, text, text, text
) TO authenticated, service_role;

-- diver_warnings takes the subject as an argument and has no app caller: only
-- book_slot and my_slot_warnings use it, both SECURITY DEFINER (owner rights).
REVOKE EXECUTE ON FUNCTION public.diver_warnings(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.diver_warnings(uuid, uuid) TO service_role;

REVOKE EXECUTE ON FUNCTION public.my_slot_warnings(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_slot_warnings(uuid) TO authenticated, service_role;
