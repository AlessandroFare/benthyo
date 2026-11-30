-- Migration 123: retire the v1 medical RPCs for API roles.
--
-- The v2 wrappers (migration 043) are what the API calls: they take the real
-- key and salt and are granted to `authenticated`. The v1 helpers below derive
-- their key from the GUC / the dev fallback and are callable without a login.
-- They currently fail with a return-type mismatch (bytea vs jsonb), so they
-- leak nothing today, but a later type fix would hand an anonymous caller
-- another user's ciphertext under the public dev key. Only the service role
-- keeps them.

DO $$
DECLARE
  r REGPROCEDURE;
  locked TEXT[] := ARRAY[
    'medical_form_submissions_decrypted',
    'my_medical_submissions_decrypted',
    'submit_medical_form'
  ];
BEGIN
  FOR r IN
    SELECT p.oid::regprocedure
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = ANY (locked)
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', r);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', r);
  END LOOP;
END;
$$;