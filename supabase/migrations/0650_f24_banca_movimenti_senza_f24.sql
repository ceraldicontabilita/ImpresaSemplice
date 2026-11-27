-- 0650: elenco dei pagamenti in banca all'Agenzia delle entrate senza un F24 collegato (pagina F24, riquadro «Pagamenti in banca senza F24»).
-- Sono i movimenti «I24 AGENZIA ENTRATE», «F24 TELEMATICO» e «19 Imposte e Tasse» che nessun F24 letto spiega: F24 mancante o ancora da collegare a mano.
create or replace view public.f24_banca_movimenti_senza_f24 with (security_invoker = true) as
select m.id as movimento_id, m.data_contabile, abs(m.importo) as importo, m.descrizione
from public.movimenti_banca m
where m.importo < 0 and (m.descrizione ilike 'I24 AGENZIA%' or m.descrizione ilike 'F24 TELEMATICO%' or m.descrizione ilike '%Imposte e Tasse%')
  and not exists (select 1 from public.f24_movimenti x where x.movimento_id = m.id and x.attivo);
grant select on public.f24_banca_movimenti_senza_f24 to authenticated;
