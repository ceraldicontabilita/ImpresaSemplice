-- 0517: «Calendario e scadenze» (scheletro, 20/11/2026): un solo elenco con le scadenze che chiedono un'azione, da quattro fonti già nel database.
--  • Tributi (tributi_dovuto_versato): tributi con scadenza non pagati («Da pagare» o «Scaduto da verificare»);
--  • Mutui (mutui_rate_elenco): rate ancora da pagare (nessuna quietanza, nessun addebito in banca);
--  • INPS (inps_dilazioni_rate_stato): rate delle dilazioni senza F24 trovato;
--  • Avvisi (avvisi): avvisi aperti con una scadenza (ravvedimenti, fatture estere da comunicare al commercialista).
-- Stato: «scaduta» (la data è passata) o «in arrivo». Solo lettura, nessun dato inventato. Nessun drop, nessuna cancellazione.
create or replace view public.calendario_scadenze with (security_invoker = true) as
select 'Tributi'::text as origine, t.scadenza,
  ('Tributo ' || t.codice || case when t.mese is not null then ' ' || lpad(t.mese::text, 2, '0') || '/' || t.anno else ' ' || t.anno end || ' (' || t.sezione || ')')::text as titolo,
  coalesce(t.residuo, t.dovuto)::numeric(14,2) as importo, t.stato as dettaglio,
  case when t.scadenza < current_date then 'scaduta' else 'in arrivo' end as stato, (t.scadenza - current_date) as giorni, 'tributi'::text as pagina
from public.tributi_dovuto_versato t
where t.natura = 'tributo' and t.scadenza is not null and t.stato in ('Da pagare', 'Scaduto da verificare')
union all
select 'Mutui', m.scadenza, ('Rata ' || m.rata_n || ' del mutuo'), m.importo::numeric(14,2), coalesce(m.stato_nel_piano, ''),
  case when m.scadenza < current_date then 'scaduta' else 'in arrivo' end, (m.scadenza - current_date), 'mutui'
from public.mutui_rate_elenco m
where m.quietanza_id is null and m.banca_id is null and m.data_addebito is null and m.scadenza is not null
union all
select 'INPS', r.scadenza, ('Rata ' || r.n || ' della dilazione ' || r.protocollo), r.totale::numeric(14,2), coalesce(r.nota, ''),
  case when r.scadenza < current_date then 'scaduta' else 'in arrivo' end, (r.scadenza - current_date), 'inps'
from public.inps_dilazioni_rate_stato r
where r.pagata_il is null and r.scadenza is not null
union all
select 'Avvisi', a.scadenza, left(a.testo, 160), null::numeric(14,2), ('per ' || a.per || ' · ' || a.tipo),
  case when a.scadenza < current_date then 'scaduta' else 'in arrivo' end, (a.scadenza - current_date), 'cartelle'
from public.avvisi a
where a.stato = 'aperto' and a.scadenza is not null;
