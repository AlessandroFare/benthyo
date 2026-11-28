-- 099_critter_groups.sql
--
-- Marine-life taxonomy. Every species carries one curated group ("Sharks",
-- "Corals & Anemones", ...) so a diver can browse the catalogue by group and
-- filter dive sites by what has actually been sighted there.
--
-- The group is derived from the taxon (class + order) by ONE function, used by
-- both the backfill and a trigger, so a species inserted later by the ETL is
-- tagged without anyone remembering to do it. A curated correction is never
-- overwritten: the trigger only fills a NULL.
--
-- The site filter is a function (`filtered_dive_sites`), not a denormalised
-- column: an indexed EXISTS into the sighting aggregates is fast enough for a
-- single group and there is nothing to keep in sync.

-- ---------------------------------------------------------------- groups

create table if not exists public.critter_groups (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  name_it text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

comment on table public.critter_groups is
  'Curated marine-life groups divers filter and browse by. Fixed shipping data.';

insert into public.critter_groups (slug, name, name_it, sort_order) values
  ('fish', 'Fish', 'Pesci', 10),
  ('sharks', 'Sharks', 'Squali', 20),
  ('rays', 'Rays', 'Razze', 30),
  ('corals', 'Corals & Anemones', 'Coralli e anemoni', 40),
  ('soft-corals', 'Soft Corals & Sea Fans', 'Gorgonie e coralli molli', 50),
  ('jellyfish', 'Jellyfish & Comb Jellies', 'Meduse e ctenofori', 60),
  ('crustaceans', 'Crustaceans', 'Crostacei', 70),
  ('molluscs', 'Molluscs', 'Molluschi', 80),
  ('echinoderms', 'Echinoderms', 'Echinodermi', 90),
  ('sponges', 'Sponges', 'Spugne', 100),
  ('worms', 'Worms', 'Vermi', 110),
  ('turtles', 'Turtles & Reptiles', 'Tartarughe e rettili', 120),
  ('marine-mammals', 'Marine Mammals', 'Mammiferi marini', 130),
  ('sea-birds', 'Sea Birds', 'Uccelli marini', 140),
  ('algae', 'Algae & Plants', 'Alghe e piante', 150),
  ('other', 'Other', 'Altro', 999)
on conflict (slug) do update
  set name = excluded.name,
      name_it = excluded.name_it,
      sort_order = excluded.sort_order;

alter table public.critter_groups enable row level security;
drop policy if exists critter_groups_select_all on public.critter_groups;
create policy critter_groups_select_all on public.critter_groups
  for select using (true);
grant select on public.critter_groups to anon, authenticated;

-- ---------------------------------------------------------------- species tag

alter table public.species
  add column if not exists critter_group_id uuid
  references public.critter_groups(id) on delete set null;

create index if not exists idx_species_critter_group
  on public.species (critter_group_id);

-- class + order -> group slug. Kept here alone so the backfill and the trigger
-- can never disagree. Orders are only consulted where a class must be split
-- (Elasmobranchii is sharks or rays).
create or replace function public.species_critter_group_slug(
  p_class text,
  p_order text
) returns text
language sql immutable
as $$
  select case
    when p_class = 'Elasmobranchii' then
      case
        when p_order in ('Myliobatiformes','Rajiformes','Rhinopristiformes',
                         'Torpediniformes','Pristiformes')
          then 'rays'
        else 'sharks'
      end
    when p_class in ('Teleostei','Chondrostei','Actinopteri','Actinopterygii',
                     'Holocephali','Myxini','Petromyzontida')
      then 'fish'
    when p_class in ('Hexacorallia','Anthozoa') then 'corals'
    when p_class = 'Octocorallia' then 'soft-corals'
    when p_class in ('Hydrozoa','Scyphozoa','Cubozoa','Staurozoa','Nuda','Tentaculata')
      then 'jellyfish'
    when p_class in ('Malacostraca','Maxillopoda','Branchiopoda','Ostracoda',
                     'Copepoda','Thecostraca','Hexanauplia')
      then 'crustaceans'
    when p_class in ('Bivalvia','Gastropoda','Cephalopoda','Scaphopoda','Polyplacophora')
      then 'molluscs'
    when p_class in ('Asteroidea','Echinoidea','Holothuroidea','Ophiuroidea','Crinoidea')
      then 'echinoderms'
    when p_class in ('Demospongiae','Calcarea','Hexactinellida','Homoscleromorpha')
      then 'sponges'
    when p_class in ('Polychaeta','Clitellata','Sipuncula','Echiura','Nemertea',
                     'Priapulida','Oligochaeta','Acoela','Turbellaria','Rhabditophora')
      then 'worms'
    when p_class in ('Reptilia','Crocodylia') then 'turtles'
    when p_class = 'Mammalia' then 'marine-mammals'
    when p_class = 'Aves' then 'sea-birds'
    when p_class in ('Ulvophyceae','Florideophyceae','Phaeophyceae',
                     'Bacillariophyceae','Chlorophyceae','Dinophyceae','Magnoliopsida')
      then 'algae'
    else 'other'
  end
$$;

create or replace function public.set_species_critter_group()
returns trigger
language plpgsql
as $$
begin
  if new.critter_group_id is null then
    select g.id into new.critter_group_id
    from public.critter_groups g
    where g.slug = public.species_critter_group_slug(new.class_name, new.order_name);
  end if;
  return new;
end
$$;

drop trigger if exists trg_species_critter_group on public.species;
create trigger trg_species_critter_group
  before insert or update of class_name, order_name on public.species
  for each row execute function public.set_species_critter_group();

-- Backfill every existing row (only when untagged, so a re-run is a no-op).
update public.species s
set critter_group_id = g.id
from public.critter_groups g
where s.critter_group_id is null
  and g.slug = public.species_critter_group_slug(s.class_name, s.order_name);

-- ---------------------------------------------------------------- site filter

-- Superseded by `filtered_dive_sites` below; kept dropped so an environment
-- that ran the first cut of this migration ends up identical.
drop function if exists public.dive_site_ids_for_critter_group(uuid);

-- The map's filtered site list, with the marine-life group joined in.
--
-- A group cannot be a plain PostgREST filter: narrowing through the embedded
-- `species_dive_site_stats` resource drags every sighted species of every
-- matched site into the response and, on the smaller groups, makes the
-- planner time out. Doing it here is one indexed EXISTS, so the group composes
-- with every other filter and the result is exact.
--
-- Mirrors `fetchFiltered` in the app; keep the two in step.
create or replace function public.filtered_dive_sites(
  p_country text default null,
  p_region text default null,
  p_difficulty text default null,
  p_site_type text default null,
  p_access_type text default null,
  p_min_depth int default null,
  p_max_depth int default null,
  p_verified_only boolean default false,
  p_query text default null,
  p_critter_group uuid default null,
  p_sort text default 'name',
  p_limit int default 8000
) returns setof public.dive_sites
language sql
stable
set search_path = public
as $$
  select d.*
  from public.dive_sites d
  where d.site_status = 'dive_site'
    and (p_country is null or d.country_code = p_country)
    and (p_region is null or p_region = '' or d.region ilike '%' || p_region || '%')
    and (p_difficulty is null or d.difficulty = p_difficulty::site_difficulty)
    and (p_site_type is null or d.site_type = p_site_type::site_type)
    and (p_access_type is null or d.access_type = p_access_type::access_type)
    and (p_min_depth is null or d.depth_max >= p_min_depth)
    and (p_max_depth is null or d.depth_min <= p_max_depth)
    and (not p_verified_only or d.verified)
    and (p_query is null or p_query = ''
         or d.name ilike '%' || p_query || '%'
         or d.region ilike '%' || p_query || '%')
    and (p_critter_group is null or exists (
           select 1
           from public.species_dive_site_stats st
           join public.species s on s.id = st.species_id
           where st.dive_site_id = d.id
             and st.sighting_count > 0
             and s.deleted_at is null
             and s.critter_group_id = p_critter_group))
  order by
    -- One branch is non-null, so this is ordering by the chosen column. The
    -- tokens are `DiveSiteSort.dbColumn`, the same strings the REST path sorts by.
    case when p_sort = 'name' then d.name end asc nulls last,
    case when p_sort = 'country_code' then d.country_code end asc nulls last,
    case when p_sort = 'depth_max' then d.depth_max end desc nulls last,
    case when p_sort = 'difficulty' then d.difficulty end desc nulls last,
    d.id
  limit greatest(p_limit, 1)
$$;

grant execute on function public.filtered_dive_sites(
  text, text, text, text, text, int, int, boolean, text, uuid, text, int
) to anon, authenticated;

-- How many curated sites each group appears at. Backs the filter sheet's
-- count; wreck-registry rows are excluded, so the number is the curated sites
-- that carry the group (the map still caps how many rows it fetches).
create or replace view public.critter_group_site_counts as
select s.critter_group_id,
       count(distinct st.dive_site_id)::int as site_count
from public.species_dive_site_stats st
join public.species s
  on s.id = st.species_id and s.deleted_at is null
join public.dive_sites d
  on d.id = st.dive_site_id
 and d.site_status = 'dive_site'
 and d.deleted_at is null
where st.sighting_count > 0
  and s.critter_group_id is not null
group by s.critter_group_id;

grant select on public.critter_group_site_counts to anon, authenticated;
