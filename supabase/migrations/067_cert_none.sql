-- 067_cert_none.sql
-- Snorkellers, freedivers and non-diving partners can finish profile setup
-- honestly: "Not certified" is a real answer, not a forced OW.

alter type public.cert_level add value if not exists 'none';
alter type public.cert_agency add value if not exists 'none';
