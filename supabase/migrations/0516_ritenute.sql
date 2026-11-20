-- 0516: pagina «Ritenute» (scheletro, 20/11/2026, scelta del titolare): ritenute d'acconto sulle fatture dei professionisti confrontate con i versamenti F24 (codice tributo 1040).
-- Regola: la ritenuta si versa entro il 16 del mese dopo il PAGAMENTO della fattura (non dopo la data della fattura): il mese è quello del pagamento.
-- Data di pagamento = la più vecchia tra il movimento di banca collegato (o la data del pagamento collegato) e la riga di prima nota della fattura. Senza pagamento trovato la ritenuta resta «da versare quando si paga».
-- ritenute_fatture: una riga per fattura con ritenuta. ritenute_mese: una riga per mese di pagamento, con il versamento F24 1040 letto dalla vista tributi_dovuto_versato.
-- Solo lettura, nessun dato inventato. Nessun drop, nessuna cancellazione.
create or replace view public.ritenute_fatture with (security_invoker = true) as
with r as (
  select f.id as fattura_id, f.numero, f.data, f.imponibile, f.totale, f.ritenuta, f.netto_da_pagare, s.denominazione as fornitore, s.partita_iva,
    (select min(coalesce(m.data_contabile, b.data_pagamento)) from public.banca_collegamenti b left join public.movimenti_banca m on m.id = b.movimento_id
      where b.fattura_id = f.id and b.annullato_il is null) as pagata_banca,
    (select min(p.data) from public.prima_nota p where p.fattura_id = f.id and p.annullato_il is null and p.data is not null) as pagata_prima_nota
  from public.fatture f join public.soggetti s on s.id = f.soggetto_id
  where f.verso = 'ricevuta' and coalesce(f.ritenuta, 0) > 0 and not coalesce(f.nota_credito, false)
)
select r.fattura_id, r.numero, r.data, r.fornitore, r.partita_iva, r.imponibile, r.totale, r.ritenuta, r.netto_da_pagare,
  least(r.pagata_banca, r.pagata_prima_nota) as pagata_il,
  extract(year from least(r.pagata_banca, r.pagata_prima_nota))::integer as anno_pagamento,
  extract(month from least(r.pagata_banca, r.pagata_prima_nota))::integer as mese_pagamento
from r;

create or replace view public.ritenute_mese with (security_invoker = true) as
with m as (
  select anno_pagamento as anno, mese_pagamento as mese, count(*)::integer as n_fatture, sum(ritenuta)::numeric(12,2) as ritenute_fatture,
    string_agg(fornitore || ' ' || numero, '; ' order by pagata_il) as fatture
  from public.ritenute_fatture where pagata_il is not null group by 1, 2
)
select m.anno, m.mese, m.n_fatture, m.ritenute_fatture, m.fatture,
  t.dovuto as dovuto_f24, t.pagato as versato_f24, t.scadenza, t.ultimo_versamento, t.stato as stato_f24, t.ravvedimento,
  case
    when t.pagato is null and coalesce(t.scadenza, public.scadenza_ritenuta(m.mese, m.anno, '1040')) < current_date then 'Da versare, scaduto'
    when t.pagato is null then 'Da versare'
    when abs(t.pagato - m.ritenute_fatture) <= 0.01 then 'Versato, torna'
    when t.ravvedimento and t.pagato > m.ritenute_fatture and t.pagato - m.ritenute_fatture <= m.ritenute_fatture * 0.1 then 'Versato con ravvedimento'
    else 'Versato, importo diverso'
  end as esito,
  (coalesce(t.pagato, 0) - m.ritenute_fatture)::numeric(12,2) as differenza
from m
left join public.tributi_dovuto_versato t on t.codice = '1040' and t.anno = m.anno and t.mese = m.mese;
