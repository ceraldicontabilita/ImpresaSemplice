-- Porta in Menu le ricette vendibili (non semilavorati, non nascoste, non varianti) come prodotti SENZA prezzo e NASCOSTI:
-- nessun prezzo o allergene viene inventato; la carta pubblica mostra solo prodotti con prezzo e visibilità «sempre».
create or replace function public.menu_importa_ricette() returns integer
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  insert into public.prodotti (nome, origine, ricetta_id, visibilita, sala, asporto, bb, allergeni_confermati)
  select r.nome, 'ricetta', r.id, 'nascosto', true, true, false, false
  from public.ricette r
  where not coalesce(r.semilavorato, false) and not coalesce(r.nascosta, false) and r.base_id is null
    and not exists (select 1 from public.prodotti p where p.ricetta_id = r.id);
  get diagnostics n = row_count; return n;
end $$;
revoke all on function public.menu_importa_ricette() from public, anon;
grant execute on function public.menu_importa_ricette() to authenticated, service_role;
select public.menu_importa_ricette();
