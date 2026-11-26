-- Migration 079: a dive centre's feed posts, published by its team.
--
-- `social_feed_posts` attributed every post to a single user, so a centre could
-- not post as itself. `operator_id` now names the page while `user_id` stays the
-- team member who pressed Post, so the feed can read "Diving Center Ustica ·
-- via Giulia Ferraro" and a centre's page can list its own updates.

ALTER TABLE social_feed_posts
  ADD COLUMN IF NOT EXISTS operator_id UUID REFERENCES operators(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_social_feed_posts_operator
  ON social_feed_posts (operator_id, created_at DESC)
  WHERE operator_id IS NOT NULL;

-- A post is always written by its author. A page post additionally needs the
-- author to belong to that centre, so nobody can post under someone else's name.
DROP POLICY IF EXISTS social_feed_insert ON social_feed_posts;
CREATE POLICY social_feed_insert ON social_feed_posts
  FOR INSERT WITH CHECK (
    auth.uid() = user_id
    AND (operator_id IS NULL OR is_operator_member(operator_id))
  );

-- The author removes their own post; a centre's owner/admin may also remove one
-- made on the page's behalf, whoever on the team wrote it.
DROP POLICY IF EXISTS social_feed_delete ON social_feed_posts;
CREATE POLICY social_feed_delete ON social_feed_posts
  FOR DELETE USING (
    auth.uid() = user_id
    OR (operator_id IS NOT NULL AND is_operator_admin(operator_id))
  );

COMMENT ON COLUMN social_feed_posts.operator_id IS
  'Set when the post is published as a dive centre; user_id is the team member who posted it.';
