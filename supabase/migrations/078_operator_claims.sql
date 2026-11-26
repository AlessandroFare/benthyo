-- Migration 078: dive centres claimed by the people who actually run them.
--
-- The directory lists centres that nobody has signed up for yet (operator_users
-- has no row for them). The person who runs one asks to manage it; the claim is
-- held here and grants nothing until a moderator approves it, so an unowned
-- listing cannot be taken over on request alone.
--
-- Moderators are `users.taxonomy_expert`, the same role site_submissions (076)
-- and marketplace listings (026) use.

CREATE TYPE operator_claim_status AS ENUM ('open', 'approved', 'rejected');

CREATE TABLE operator_claims (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  operator_id  UUID NOT NULL REFERENCES operators(id) ON DELETE CASCADE,
  claimant_id  UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  -- How the claimant is connected to the centre: Owner, Manager, Instructor...
  role_title   TEXT NOT NULL,
  -- Contact details as given on the claim, so a moderator can ring or write.
  full_name    TEXT,
  email        TEXT,
  phone        TEXT,
  -- What a moderator can check against: registration number, a website login,
  -- a booking confirmation. The whole reason the claim is queued, not granted.
  evidence     TEXT,
  status       operator_claim_status NOT NULL DEFAULT 'open',
  reviewer_id  UUID REFERENCES users(id) ON DELETE SET NULL,
  reviewed_at  TIMESTAMPTZ,
  review_note  TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_operator_claims_operator
  ON operator_claims (operator_id, created_at DESC);
CREATE INDEX idx_operator_claims_open
  ON operator_claims (status) WHERE status = 'open';
-- One open claim per person per centre; a rejected claim may be filed again.
CREATE UNIQUE INDEX idx_operator_claims_open_unique
  ON operator_claims (operator_id, claimant_id) WHERE status = 'open';

CREATE TRIGGER trg_operator_claims_updated_at
  BEFORE UPDATE ON operator_claims
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

ALTER TABLE operator_claims ENABLE ROW LEVEL SECURITY;

-- A claimant reads their own claims; moderators read every row.
CREATE POLICY operator_claims_select ON operator_claims
  FOR SELECT USING (
    claimant_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = auth.uid() AND u.taxonomy_expert = true
    )
    OR is_app_admin()
  );

-- A diver may only file their own claim, and only as open.
CREATE POLICY operator_claims_insert ON operator_claims
  FOR INSERT WITH CHECK (
    claimant_id = auth.uid() AND status = 'open'
  );

-- Only moderators resolve a claim. Granting membership itself happens in the
-- API with the service role, because a moderator is not a member of the centre.
CREATE POLICY operator_claims_review ON operator_claims
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = auth.uid() AND u.taxonomy_expert = true
    )
    OR is_app_admin()
  ) WITH CHECK (
    EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = auth.uid() AND u.taxonomy_expert = true
    )
    OR is_app_admin()
  );

COMMENT ON TABLE operator_claims IS
  'Requests to manage a listed dive centre; an approved claim becomes an operator_users owner membership.';
COMMENT ON COLUMN operator_claims.evidence IS
  'Something a moderator can check: registration number, website access, booking reference.';
