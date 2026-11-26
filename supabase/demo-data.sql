-- Demo account content: profile, 16 dive logs across 6 seeded sites, 10 sightings.
--
-- Prerequisites
--   1. Migrations 001-068 and supabase/seed.sql applied.
--   2. An auth user with email demo@benthyo.com, auto-confirmed.
--      Dashboard -> Authentication -> Users -> Add user.
--
-- Run in the Supabase SQL editor. Re-running is safe: it stops once the demo
-- dives exist.
--
-- Photos are deliberately not seeded: sighting photos need real files in R2.
-- Add one from the app after the upload path has been verified.

DO $$
DECLARE
  v_email   text := 'demo@benthyo.com';
  v_uid     uuid;
  v_slugs   text[] := ARRAY[
    'ustica-secca-colobbara',
    'portofino-cristo-abissi',
    'elba-pomonte-wreck',
    'sardinia-tavolara-timi',
    'lampedusa-secchitello',
    'ischia-formiche'
  ];
  v_species text[] := ARRAY[
    'Epinephelus marginatus',
    'Thalassoma pavo',
    'Octopus vulgaris',
    'Muraena helena',
    'Scorpaena scrofa',
    'Palinurus elephas',
    'Dentex dentex',
    'Seriola dumerili',
    'Posidonia oceanica',
    'Pinna nobilis'
  ];
BEGIN
  SELECT u.id INTO v_uid
  FROM public.users u
  JOIN auth.users au ON au.id = u.id
  WHERE au.email = v_email;

  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'No auth user with email %. Create it in Supabase Auth first.', v_email;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.dive_logs
    WHERE user_id = v_uid AND client_request_id::text LIKE 'd0000000-%'
  ) THEN
    RAISE NOTICE 'Demo dives already exist for %. Nothing changed.', v_email;
    RETURN;
  END IF;

  UPDATE public.users
     SET username = CASE
           WHEN EXISTS (
             SELECT 1 FROM public.users
             WHERE username = 'benthyo_demo' AND id <> v_uid
           ) THEN username
           ELSE 'benthyo_demo'
         END,
         full_name = 'Giulia Ferraro',
         bio = 'Diving the Mediterranean since 2019. Ustica in June, Portofino when the water is cold.',
         certification_level = 'AOW',
         certification_agency = 'PADI',
         public_logbook = true
   WHERE id = v_uid;

  WITH d AS (
    SELECT n,
           CASE WHEN n IN (3, 7, 11) THEN 'freedive'::public.dive_type
                WHEN n IN (5, 13) THEN 'snorkel'::public.dive_type
                ELSE 'scuba'::public.dive_type END AS ty
    FROM generate_series(1, 16) AS n
  ),
  m AS (
    SELECT n, ty,
           CASE ty WHEN 'scuba'   THEN 18 + (n % 4) * 6
                   WHEN 'snorkel' THEN 3 + (n % 3) * 2
                   ELSE 12 + (n % 3) * 5 END AS depth,
           CASE ty WHEN 'scuba'   THEN 41 + (n % 5) * 6
                   WHEN 'snorkel' THEN 30 + (n % 4) * 5
                   ELSE 55 + (n % 4) * 10 END AS dur
    FROM d
  )
  INSERT INTO public.dive_logs (
    user_id, dive_site_id, dive_date, dive_number, entry_time, exit_time,
    max_depth_m, avg_depth_m, duration_min,
    water_temp_surface_c, water_temp_bottom_c, visibility_m, current_strength,
    tank_start_bar, tank_end_bar, tank_size_l, gas_mix,
    buddy_name, notes, rating, dive_type, client_request_id, synced_at
  )
  SELECT
    v_uid,
    (SELECT id FROM public.dive_sites WHERE slug = v_slugs[(n - 1) % 6 + 1]),
    CURRENT_DATE - (n * 21),
    n,
    (CURRENT_DATE - (n * 21))::timestamptz + interval '9 hours 30 minutes',
    (CURRENT_DATE - (n * 21))::timestamptz + interval '9 hours 30 minutes'
      + (dur || ' minutes')::interval,
    depth,
    round(depth::numeric * 0.6, 1),
    dur,
    16 + (n % 9),
    14 + (n % 7),
    10 + (n % 15),
    CASE n % 4 WHEN 0 THEN 'light'::public.current_strength
               WHEN 1 THEN 'none'::public.current_strength
               ELSE 'moderate'::public.current_strength END,
    CASE WHEN ty = 'scuba' THEN 200 ELSE NULL END,
    CASE WHEN ty = 'scuba' THEN 60 + (n % 4) * 10 ELSE NULL END,
    CASE WHEN ty = 'scuba' THEN CASE WHEN n % 3 = 0 THEN 15 ELSE 12 END ELSE NULL END,
    CASE WHEN ty = 'scuba' AND n % 5 = 0 THEN 'nitrox32'::public.gas_mix
         ELSE 'air'::public.gas_mix END,
    (ARRAY['Marco Rinaldi', 'Elena Costa', 'Luca Bianchi', 'Sofia Marino'])[n % 4 + 1],
    CASE n % 6
      WHEN 0 THEN 'Flat calm, good light on the wall. Lots of small life in the shallows.'
      WHEN 1 THEN 'Dropped on the pinnacle and worked our way up. Best visibility of the trip.'
      WHEN 2 THEN 'Short swim from shore, then the wreck appears out of the blue.'
      WHEN 3 THEN 'Thermocline at 18 m. Cold below, but the grouper were there.'
      WHEN 4 THEN 'Gentle drift along the wall. An octopus in the first crack.'
      ELSE 'Long safety stop in the blue. Current picked up on the way back.'
    END,
    4 + (n % 2),
    ty,
    ('d0000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid,
    (CURRENT_DATE - (n * 21))::timestamptz + interval '12 hours'
  FROM m;

  INSERT INTO public.sightings (
    user_id, dive_site_id, species_id, dive_log_id,
    observed_at, depth_m, water_temp_c, visibility_m, count,
    confidence_level, notes, client_request_id
  )
  SELECT
    v_uid,
    dl.dive_site_id,
    sp.id,
    dl.id,
    dl.entry_time + interval '20 minutes',
    round((dl.max_depth_m * 0.55)::numeric, 1),
    dl.water_temp_bottom_c,
    dl.visibility_m,
    1 + (n % 4),
    CASE WHEN n % 4 = 0 THEN 'likely'::public.confidence_level
         ELSE 'certain'::public.confidence_level END,
    (ARRAY[
      'Three adults under the ledge.',
      'A pair over the posidonia, stayed close.',
      'Hunting, changed colour when it saw us.',
      'Head out of the same hole as last year.',
      'Perfectly still on the sand.',
      'Two under the overhang. Left them alone.',
      'A small school circling the pinnacle.',
      'Passed in the blue, once.',
      'Healthy meadow at 8 m.',
      'One large shell, left undisturbed.'
    ])[n],
    ('d1000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
  FROM generate_series(1, 10) AS n
  JOIN public.dive_logs dl
    ON dl.user_id = v_uid
   AND dl.client_request_id =
       ('d0000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
  JOIN public.species sp ON sp.scientific_name = v_species[n];

  RAISE NOTICE 'Demo data created for %: 16 dives, 10 sightings.', v_email;
END;
$$;
