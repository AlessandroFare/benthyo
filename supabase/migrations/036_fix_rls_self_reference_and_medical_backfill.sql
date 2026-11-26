-- Migration 036: Fix two logic bugs found in review.
--
-- Bug 1 (026): operators_update_member WITH CHECK used self-referencing
-- subqueries to detect subscription column changes. In Postgres RLS,
-- WITH CHECK has no OLD row — the subquery reads the current row state,
-- which is the NEW row being written, so it always matches itself.
-- Fix: replace the WITH CHECK clause with a BEFORE UPDATE trigger that
-- explicitly compares OLD vs NEW and raises if subscription columns
-- change for non-privileged callers.
--
-- Bug 2 (030): The backfill ALTER COLUMN answers TYPE BYTEA called
-- encrypt_medical_answers(operator_id, answers) for ALL rows, including
-- those where operator_id IS NULL. Those rows must be encrypted with
-- encrypt_medical_answers_user(user_id, answers) instead. On a fresh
-- db reset medical_form_submissions is empty so this is a no-op, but
-- any real database with global-template submissions would have errored.

-- ---------------------------------------------------------------------------
-- Bug 1: BEFORE UPDATE trigger to prevent subscription self-upgrade.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION prevent_subscription_self_upgrade()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Allow service_role and subscription_admin to do anything.
  IF current_setting('role', true) = 'service_role'
     OR current_setting('request.jwt.claims', true)::jsonb ->> 'role'
        = 'subscription_admin'
  THEN
    RETURN NEW;
  END IF;

  -- For everyone else, block changes to subscription_tier / subscription_status.
  IF NEW.subscription_tier IS DISTINCT FROM OLD.subscription_tier THEN
    RAISE EXCEPTION 'Cannot modify subscription_tier directly. Use set_operator_subscription().'
      USING ERRCODE = '42501';
  END IF;

  IF NEW.subscription_status IS DISTINCT FROM OLD.subscription_status THEN
    RAISE EXCEPTION 'Cannot modify subscription_status directly. Use set_operator_subscription().'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_subscription_self_upgrade ON operators;
CREATE TRIGGER trg_prevent_subscription_self_upgrade
  BEFORE UPDATE ON operators
  FOR EACH ROW
  EXECUTE FUNCTION prevent_subscription_self_upgrade();

-- Now tighten the RLS policy so the WITH CHECK is a no-op guard (the
-- trigger does the real work). We keep the USING clause so only
-- owner/admin staff can UPDATE operators at all.
DROP POLICY IF EXISTS operators_update_member ON operators;
CREATE POLICY operators_update_member
  ON operators
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM operator_users
      WHERE operator_id = operators.id
        AND user_id = auth.uid()
        AND role IN ('owner', 'admin')
    )
  )
  WITH CHECK (
    -- WITH CHECK is intentionally permissive; the real guard is the
    -- BEFORE UPDATE trigger above. This avoids the self-referencing
    -- subquery antipattern.
    true
  );

-- ---------------------------------------------------------------------------
-- Bug 2 (030): the backfill must encrypt global-template rows
-- (operator_id IS NULL) with the per-user key, not the operator key.
--
-- Older hosted projects can have 030 recorded as applied while the column is
-- still JSONB and the helper functions were never created (the history came
-- from an earlier version of the file). Restate the functions and convert the
-- column in place so this migration is safe on both fresh and drifted
-- databases.
-- ---------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE OR REPLACE FUNCTION medical_operator_key(p_operator_id UUID)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = public, extensions
AS $$
  SELECT md5(
    p_operator_id::text ||
    COALESCE(
      current_setting('app.medical_master_key', true),
      'benthyo-dev-master-key-do-not-use-in-prod'
    )
  )
$$;

CREATE OR REPLACE FUNCTION encrypt_medical_answers(
  p_operator_id UUID,
  p_answers     JSONB
)
RETURNS BYTEA
LANGUAGE sql
IMMUTABLE
SET search_path = public, extensions
AS $$
  SELECT pgp_sym_encrypt(
    p_answers::text,
    medical_operator_key(p_operator_id),
    'cipher-algo=aes256'
  )
$$;

CREATE OR REPLACE FUNCTION decrypt_medical_answers(
  p_operator_id UUID,
  p_ciphertext   BYTEA
)
RETURNS JSONB
LANGUAGE sql
IMMUTABLE
SET search_path = public, extensions
AS $$
  SELECT pgp_sym_decrypt(
    p_ciphertext,
    medical_operator_key(p_operator_id)
  )::jsonb
$$;

CREATE OR REPLACE FUNCTION encrypt_medical_answers_user(
  p_user_id    UUID,
  p_answers    JSONB
)
RETURNS BYTEA
LANGUAGE sql
IMMUTABLE
SET search_path = public, extensions
AS $$
  SELECT pgp_sym_encrypt(
    p_answers::text,
    md5(p_user_id::text || COALESCE(
      current_setting('app.medical_master_key', true),
      'benthyo-dev-master-key-do-not-use-in-prod'
    )),
    'cipher-algo=aes256'
  )
$$;

CREATE OR REPLACE FUNCTION decrypt_medical_answers_user(
  p_user_id     UUID,
  p_ciphertext  BYTEA
)
RETURNS JSONB
LANGUAGE sql
IMMUTABLE
SET search_path = public, extensions
AS $$
  SELECT pgp_sym_decrypt(
    p_ciphertext,
    md5(p_user_id::text || COALESCE(
      current_setting('app.medical_master_key', true),
      'benthyo-dev-master-key-do-not-use-in-prod'
    ))
  )::jsonb
$$;

DO $$
DECLARE
  v_type TEXT;
BEGIN
  SELECT data_type INTO v_type
  FROM information_schema.columns
  WHERE table_schema = 'public'
    AND table_name   = 'medical_form_submissions'
    AND column_name  = 'answers';

  IF v_type IS NULL THEN
    RETURN;  -- table not present, nothing to repair
  END IF;

  IF v_type = 'jsonb' THEN
    ALTER TABLE medical_form_submissions
      ALTER COLUMN answers TYPE BYTEA USING
        CASE
          WHEN answers IS NULL THEN NULL
          WHEN answers = '{}'::jsonb THEN NULL
          WHEN operator_id IS NOT NULL THEN encrypt_medical_answers(operator_id, answers)
          ELSE encrypt_medical_answers_user(user_id, answers)
        END;
    RAISE NOTICE 'medical_form_submissions.answers converted to BYTEA';
  END IF;

  -- If the column was already BYTEA, 030 did apply. Rows written with a NULL
  -- operator key hold NULL ciphertext (pgp_sym_encrypt with a NULL key) and
  -- cannot be recovered; there is nothing safe to rewrite here.
END;
$$;