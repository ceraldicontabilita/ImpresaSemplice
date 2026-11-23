-- 0649: il legame F24 ↔ banca riconosce anche i movimenti «19 Imposte e Tasse» (F24 pagati allo sportello, 2017-2020; la banca scrive solo la categoria).
-- Stessa regola di 0648: importo uguale al saldo dell'F24 (senza doppi), data uguale (o entro 5 giorni se unica), coppia unica da entrambi i lati.
create or replace function public.f24_collega_banca() returns integer
language plpgsql security definer set search_path = public as $fn$
declare v_n integer;
begin
  with mv as (
    select m.id, abs(m.importo) s,
           coalesce(to_date(substring(m.descrizione from 'DATA INCASSO (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'), m.data_valuta, m.data_contabile) d
    from public.movimenti_banca m
    where m.importo < 0 and (m.descrizione ilike 'I24 AGENZIA%' or m.descrizione ilike 'F24 TELEMATICO%' or m.descrizione ilike '%Imposte e Tasse%')
      and not exists (select 1 from public.f24_movimenti x where x.movimento_id = m.id and x.attivo)),
  fx as (
    select f.id, f.saldo s, f.data_versamento d from public.f24_unici f
    where f.saldo > 0 and not exists (select 1 from public.f24_movimenti x where x.f24_id = f.id and x.attivo)),
  cand as (select fx.id f_id, mv.id m_id, (fx.d = mv.d) esatto from fx join mv on mv.s = fx.s and fx.d between mv.d - 5 and mv.d + 5),
  ex as (select f_id, m_id from cand where esatto),
  okx as (select f_id, m_id from ex
          where f_id in (select f_id from ex group by 1 having count(*) = 1) and m_id in (select m_id from ex group by 1 having count(*) = 1)),
  rest as (select f_id, m_id from cand where f_id not in (select f_id from okx) and m_id not in (select m_id from okx)),
  okn as (select f_id, m_id from rest
          where f_id in (select f_id from rest group by 1 having count(*) = 1) and m_id in (select m_id from rest group by 1 having count(*) = 1)),
  ins as (
    insert into public.f24_movimenti (f24_id, movimento_id, certezza, fonte)
    select f_id, m_id, 'alta', 'stesso importo e stessa data di incasso, coppia unica' from okx
    union all select f_id, m_id, 'media', 'stesso importo, data entro 5 giorni, coppia unica' from okn
    returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $fn$;
revoke all on function public.f24_collega_banca() from public, anon, authenticated;
select public.f24_collega_banca();
