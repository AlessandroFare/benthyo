-- 153_operator_media.sql
--
-- Photos for a dive centre, kept OUT of the public catalogue.
--
-- The operator columns are publicly readable (policy operators_select_active),
-- so a Google Maps photo stored in operators.metadata would be public through
-- the API even if the app never rendered it. This table has its own RLS:
-- only members of that operator (and the service role) can read it. The
-- Google Maps ETL fills it for the claim flow; nothing here reaches an
-- anonymous visitor.

create table if not exists public.operator_media (
  id          uuid primary key default gen_random_uuid(),
  operator_id uuid not null references public.operators(id) on delete cascade,
  url         text not null,
  source      text not null default 'apify_google_maps',
  licence     text,
  position    smallint not null default 0,
  created_at  timestamptz not null default now(),
  unique (operator_id, url)
);

create index if not exists idx_operator_media_operator
  on public.operator_media (operator_id, position);

alter table public.operator_media enable row level security;

drop policy if exists operator_media_select_members on public.operator_media;
create policy operator_media_select_members on public.operator_media
  for select using (
    exists (
      select 1
      from public.operator_users m
      where m.operator_id = operator_media.operator_id
        and m.user_id = auth.uid()
    )
  );

-- No anon grant: the public catalogue cannot read these rows.
grant select on public.operator_media to authenticated;
grant all on public.operator_media to service_role;

comment on table public.operator_media is
  'Centre photos for the claim/operator area. Not publicly readable; Google Maps photos stay out of the catalogue.';
comment on column public.operator_media.source is
  'Where the file came from; apify_google_maps for scraped Maps photos.';