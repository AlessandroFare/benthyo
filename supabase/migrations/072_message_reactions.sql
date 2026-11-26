-- 072_message_reactions.sql
-- Emoji reactions on buddy messages (the ScubaSpot chat panels show them).
-- A reaction is one emoji from one user on one message; tapping the same emoji
-- again removes it. Reads are scoped to the conversation's participants, the
-- same rule buddy_messages uses, so realtime only streams reactions the caller
-- is allowed to see.

create table if not exists public.buddy_message_reactions (
  message_id uuid not null references public.buddy_messages(id) on delete cascade,
  user_id    uuid not null references public.users(id) on delete cascade,
  emoji      text not null check (char_length(emoji) between 1 and 8),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id, emoji)
);

create index if not exists buddy_message_reactions_message_idx
  on public.buddy_message_reactions (message_id);

alter table public.buddy_message_reactions enable row level security;

drop policy if exists buddy_message_reactions_participant on public.buddy_message_reactions;
create policy buddy_message_reactions_participant
  on public.buddy_message_reactions for select
  using (
    exists (
      select 1
      from public.buddy_messages m
      join public.buddy_conversations c on c.id = m.conversation_id
      where m.id = message_id
        and (c.participant_a = auth.uid() or c.participant_b = auth.uid())
    )
  );

drop policy if exists buddy_message_reactions_own_insert on public.buddy_message_reactions;
create policy buddy_message_reactions_own_insert
  on public.buddy_message_reactions for insert
  with check (
    auth.uid() = user_id
    and exists (
      select 1
      from public.buddy_messages m
      join public.buddy_conversations c on c.id = m.conversation_id
      where m.id = message_id
        and (c.participant_a = auth.uid() or c.participant_b = auth.uid())
    )
  );

drop policy if exists buddy_message_reactions_own_delete on public.buddy_message_reactions;
create policy buddy_message_reactions_own_delete
  on public.buddy_message_reactions for delete
  using (auth.uid() = user_id);

-- Stream reactions to both participants.
do $$
begin
  alter publication supabase_realtime add table public.buddy_message_reactions;
exception
  when duplicate_object then null;
end $$;
