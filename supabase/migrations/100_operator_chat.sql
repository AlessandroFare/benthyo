-- Migration 100: Operator <-> diver chat.
--
-- Reuses the buddy DM tables on purpose: the GDPR export function already
-- aggregates buddy_conversations and buddy_messages, so diver<->centre
-- messages are covered without redefining that function (migrations 046/051
-- select the whole row with to_jsonb).
--
-- An operator thread is a buddy_conversations row with operator_id set and
-- participant_b NULL: participant_a is the diver, the centre side is whichever
-- member of that operator answers. Both CHECK constraints on the table
-- (a <> b, a < b) evaluate to NULL when participant_b IS NULL, so they still
-- pass without a change.
--
-- Membership is checked exactly like the other operator policies (role in
-- operator_users, no accepted_at gate): the invite flow and the demo seed both
-- leave accepted_at NULL, so gating on it would hide the centre's own data.

ALTER TABLE buddy_conversations
  ALTER COLUMN participant_b DROP NOT NULL;

ALTER TABLE buddy_conversations
  ADD COLUMN operator_id UUID REFERENCES operators(id) ON DELETE CASCADE;

-- One thread per diver per centre.
CREATE UNIQUE INDEX ux_buddy_conversations_operator_user
  ON buddy_conversations (operator_id, participant_a)
  WHERE operator_id IS NOT NULL;

CREATE INDEX idx_buddy_conversations_operator
  ON buddy_conversations (operator_id, last_message_at DESC NULLS LAST)
  WHERE operator_id IS NOT NULL;

-- Members of the centre can see their centre's threads and start one.
CREATE POLICY buddy_conversations_operator_staff ON buddy_conversations
  FOR SELECT USING (
    operator_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM operator_users ou
      WHERE ou.operator_id = buddy_conversations.operator_id
        AND ou.user_id = auth.uid()
    )
  );

CREATE POLICY buddy_conversations_operator_insert ON buddy_conversations
  FOR INSERT WITH CHECK (
    operator_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM operator_users ou
      WHERE ou.operator_id = buddy_conversations.operator_id
        AND ou.user_id = auth.uid()
    )
  );

-- Members of the centre can read and send in their centre's threads.
CREATE POLICY buddy_messages_operator_staff ON buddy_messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM buddy_conversations c
      WHERE c.id = conversation_id
        AND c.operator_id IS NOT NULL
        AND EXISTS (
          SELECT 1 FROM operator_users ou
          WHERE ou.operator_id = c.operator_id
            AND ou.user_id = auth.uid()
        )
    )
  );

CREATE POLICY buddy_messages_operator_insert ON buddy_messages
  FOR INSERT WITH CHECK (
    sender_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM buddy_conversations c
      WHERE c.id = conversation_id
        AND c.operator_id IS NOT NULL
        AND EXISTS (
          SELECT 1 FROM operator_users ou
          WHERE ou.operator_id = c.operator_id
            AND ou.user_id = auth.uid()
        )
    )
  );

-- The dashboard list is live: the diver starting a thread must appear without
-- a manual refresh. INSERT events need the filter columns in the payload.
ALTER PUBLICATION supabase_realtime ADD TABLE buddy_conversations;
ALTER TABLE buddy_conversations REPLICA IDENTITY FULL;