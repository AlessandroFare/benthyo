-- Prune the non-marine life the old hardcoded taxon ids imported.
--
-- Background: gbif/index.ts and inat-observations/index.ts carried numeric taxon
-- ids that pointed at whole wrong clades (see etl/shared/marine-taxa.ts):
-- GBIF Squamata, Arcellinida, Gloeophyllales and Solifugae; iNat Arachnida,
-- Insecta and a single moth. The ETLs recorded enough at insert time to find
-- those rows exactly:
--
--   * GBIF species carry metadata.taxon_group, the label of the group they came
--     from. 'Elasmobranchii', 'Cephalopoda', 'Echinodermata' and 'Crustacea'
--     were produced ONLY by the wrong keys (11592253, 760, 1065, 756). The
--     correct clades were never fetched, so no legitimate row shares a label.
--   * iNat species carry metadata.iconic_taxon. Insecta and Arachnida only came
--     from ids 47158 and 47119 and from the moth 505527.
--
-- Run this ONCE, in a quiet window. It is a large delete: it is the point (it
-- reclaims the disk and the IO the junk rows cost), but do not run it while an
-- import is writing.
--
-- sightings.species_id is ON DELETE RESTRICT, so the sightings go first;
-- species_dive_site_stats, user_life_list and the embeddings cascade.

BEGIN;

CREATE TEMP TABLE junk_species ON COMMIT DROP AS
SELECT id FROM public.species
WHERE (metadata->>'source' = 'gbif'
       AND metadata->>'taxon_group' IN ('Elasmobranchii', 'Cephalopoda', 'Echinodermata', 'Crustacea'))
   OR (metadata->>'source' = 'inat'
       AND metadata->>'iconic_taxon' IN ('Insecta', 'Arachnida'));

DO $$
DECLARE
  n_species   BIGINT;
  n_sightings BIGINT;
BEGIN
  SELECT count(*) INTO n_species FROM junk_species;
  SELECT count(*) INTO n_sightings FROM public.sightings
   WHERE species_id IN (SELECT id FROM junk_species);
  RAISE NOTICE 'pruning % non-marine species and % sightings', n_species, n_sightings;
END $$;

DELETE FROM public.sightings WHERE species_id IN (SELECT id FROM junk_species);
DELETE FROM public.species   WHERE id IN (SELECT id FROM junk_species);

COMMIT;