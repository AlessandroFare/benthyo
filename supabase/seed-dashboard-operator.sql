-- Link a Supabase Auth user to a seeded operator for the B2B dashboard.
--
-- 1. Create the user in Supabase Auth (app sign-up or Dashboard -> Users).
-- 2. Change the email below if it is not the demo account.
-- 3. Run in the Supabase SQL editor (or psql with DATABASE_URL).
--
-- Safe to re-run.

INSERT INTO public.operator_users (operator_id, user_id, role)
SELECT o.id, au.id, 'owner'
FROM public.operators o
JOIN auth.users au ON au.email = 'demo@benthyo.com'
WHERE o.slug = 'diving-center-ustica'
ON CONFLICT (operator_id, user_id) DO UPDATE SET role = EXCLUDED.role;
