create or replace view public.f24_banca_movimenti_senza_f24 with (security_invoker = true) as
select m.id as movimento_id, m.data_contabile, abs(m.importo) as importo, m.descrizione
from public.movimenti_banca m
where m.importo < 0 and (m.descrizione ilike 'I24 AGENZIA%' or m.descrizione ilike 'F24 TELEMATICO%' or m.descrizione ilike '%Imposte e Tasse%')
  and not exists (select 1 from public.f24_movimenti x where x.movimento_id = m.id and x.attivo);
grant select on public.f24_banca_movimenti_senza_f24 to authenticated;
