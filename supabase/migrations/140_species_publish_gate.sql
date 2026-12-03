-- 140_species_publish_gate.sql
--
-- `createSpeciesFromAi` upserts a species from any authenticated user's photo
-- identification with service-role privileges and no review step, so a bogus or
-- misspelled AI result entered the public catalogue (browse and search) at once.
--
-- Add `is_published`. AI-created rows start unpublished and are excluded from
-- the catalogue browse/search; they stay readable by id so the diver who just
-- identified the photo still sees the result. An enrichment/moderation pass
-- flips the flag when the row is real.

alter table public.species
  add column if not exists is_published boolean not null default true;

update public.species
set is_published = false
where is_published
  and metadata->>'source' = 'ai_identify';

comment on column public.species.is_published is
  'False for AI-created rows awaiting enrichment; hidden from the public catalogue browse/search, still readable by id.';