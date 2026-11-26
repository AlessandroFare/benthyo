-- Migration 076: Diver-submitted dive sites, reviewed before publication.
--
-- A submission is held in its own table and never touches dive_sites until a
-- moderator approves it, so nothing unreviewed is ever publicly visible and
-- no SECURITY DEFINER RPC (site_public_card, nearby_dive_sites) can leak it.
--
-- Moderators are `users.taxonomy_expert`, the same role migration 026 already
-- uses for marketplace listing approval.

CREATE TYPE site_submission_status AS ENUM ('open', 'approved', 'rejected');

CREATE TABLE site_submissions (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  submitter_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  country_code    CHAR(2) NOT NULL,
  region          TEXT,
  description     TEXT,
  location        GEOGRAPHY(POINT, 4326) NOT NULL,
  depth_min       NUMERIC(5, 1) NOT NULL CHECK (depth_min >= 0),
  depth_max       NUMERIC(5, 1) NOT NULL CHECK (depth_max >= 0),
  difficulty      site_difficulty NOT NULL,
  site_type       site_type NOT NULL,
  access_type     access_type NOT NULL,
  -- Where the diver saw it: chart plotter name, harbour, boat brief.
  notes           TEXT,
  photo_url       TEXT,
  status          site_submission_status NOT NULL DEFAULT 'open',
  reviewer_id     UUID REFERENCES users(id) ON DELETE SET NULL,
  reviewed_at     TIMESTAMPTZ,
  review_note     TEXT,
  -- Set on approval so the submitter can open the live site.
  created_site_id UUID REFERENCES dive_sites(id) ON DELETE SET NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT site_submissions_depth_order CHECK (depth_min <= depth_max)
);

CREATE INDEX idx_site_submissions_submitter
  ON site_submissions (submitter_id, created_at DESC);
CREATE INDEX idx_site_submissions_open
  ON site_submissions (status) WHERE status = 'open';

CREATE TRIGGER trg_site_submissions_updated_at
  BEFORE UPDATE ON site_submissions
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

ALTER TABLE site_submissions ENABLE ROW LEVEL SECURITY;

-- A diver reads their own submissions; moderators read every row.
CREATE POLICY site_submissions_select ON site_submissions
  FOR SELECT USING (
    submitter_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = auth.uid() AND u.taxonomy_expert = true
    )
    OR is_app_admin()
  );

-- A diver may only file their own submission, and only as open.
CREATE POLICY site_submissions_insert ON site_submissions
  FOR INSERT WITH CHECK (
    submitter_id = auth.uid() AND status = 'open'
  );

-- Only moderators resolve a submission.
CREATE POLICY site_submissions_review ON site_submissions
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

COMMENT ON TABLE site_submissions IS
  'Diver-proposed dive sites awaiting moderator review; approved rows are copied into dive_sites.';
COMMENT ON COLUMN site_submissions.notes IS
  'Submitter context: how the site is known, what the coordinates mark.';
