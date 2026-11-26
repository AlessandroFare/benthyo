-- 073_fix_touch_conversation.sql
-- The AFTER INSERT trigger on buddy_messages updates
-- buddy_conversations.last_message_at. There is no UPDATE policy on
-- buddy_conversations (participants may not edit the row directly), so when the
-- message is inserted by a client the UPDATE silently matched zero rows and the
-- conversation ordering in the messages list never advanced. Running the
-- trigger as its owner lets it maintain the timestamp without opening the row
-- to client writes.

create or replace function public.touch_buddy_conversation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.buddy_conversations
  set last_message_at = new.created_at
  where id = new.conversation_id;
  return new;
end;
$$;
