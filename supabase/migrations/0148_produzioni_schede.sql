create or replace view public.produzioni_schede with (security_invoker = true) as
select p.id as produzione_id, public.produzione_schede(p.id) as schede from public.produzioni p where p.stato = 'registrata';
grant select on public.produzioni_schede to authenticated;
revoke all on public.produzioni_schede from anon;