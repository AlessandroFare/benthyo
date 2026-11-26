-- Migration 077: weather, exposure and gear on a dive log.
--
-- Migration 007 covered what happened under water (depth, time, gas, water
-- temperature, visibility, current). A full log also records what it was like
-- above water, what you were wearing and how much lead you carried, because
-- those are the numbers you reach for when planning the next dive at the same
-- site in the same season.
--
-- Gear is stored as an array of the diver's own gear_items ids rather than a
-- join table: it keeps the whole log in one row, so the offline cache and the
-- sync queue stay row-shaped. Ids whose gear item has since been deleted are
-- filtered out when the log is displayed.

CREATE TYPE sky_condition AS ENUM (
  'clear',
  'partly_cloudy',
  'overcast',
  'rain',
  'fog'
);

CREATE TYPE wind_strength AS ENUM (
  'none',
  'light',
  'moderate',
  'strong'
);

CREATE TYPE suit_type AS ENUM (
  'none',
  'shorty',
  'wetsuit_3mm',
  'wetsuit_5mm',
  'wetsuit_7mm',
  'semidry',
  'drysuit'
);

ALTER TABLE dive_logs
  ADD COLUMN IF NOT EXISTS air_temp_c      NUMERIC(4, 1)
    CHECK (air_temp_c BETWEEN -30 AND 60),
  ADD COLUMN IF NOT EXISTS sky             sky_condition,
  ADD COLUMN IF NOT EXISTS wind_strength   wind_strength,
  ADD COLUMN IF NOT EXISTS swell_m         NUMERIC(3, 1)
    CHECK (swell_m >= 0 AND swell_m <= 20),
  ADD COLUMN IF NOT EXISTS suit_type       suit_type,
  ADD COLUMN IF NOT EXISTS weight_kg       NUMERIC(4, 1)
    CHECK (weight_kg >= 0 AND weight_kg <= 40),
  ADD COLUMN IF NOT EXISTS gear_item_ids   UUID[] NOT NULL DEFAULT '{}';

COMMENT ON COLUMN dive_logs.air_temp_c IS
  'Air temperature at the surface, Celsius.';
COMMENT ON COLUMN dive_logs.swell_m IS
  'Significant swell height at the site, metres.';
COMMENT ON COLUMN dive_logs.weight_kg IS
  'Lead carried on this dive, kilograms.';
COMMENT ON COLUMN dive_logs.gear_item_ids IS
  'gear_items ids used on this dive; display filters out ids of deleted gear.';