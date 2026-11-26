-- 069_public_logbook_default_off.sql
-- A diver's logbook is private until they choose otherwise. The column and
-- the RLS policy from 019/025 stay as they are; only the default for new
-- profiles changes, so existing rows keep their current setting.

alter table public.users
  alter column public_logbook set default false;
