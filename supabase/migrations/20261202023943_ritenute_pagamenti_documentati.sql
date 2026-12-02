-- Art. 25 DPR 600/1973: la trattenuta segue il compenso effettivamente corrisposto.
-- Codice 1040: https://www1.agenziaentrate.gov.it/servizi/codici/ricerca/SezioneErario.php?CT=1040
-- L'importo netto non identifica da solo il compenso imponibile di una singola rata.
create or replace view public.ritenute_fatture
with (security_invoker = true) as
with fatture_con_ritenuta as (
  select f.id as fattura_id, f.numero, f.data, s.denominazione as fornitore,
         s.partita_iva, f.imponibile, f.totale, f.ritenuta, f.netto_da_pagare, f.divisa
  from public.fatture f
  join public.soggetti s on s.id = f.soggetto_id
  where f.verso = 'ricevuta' and f.ritenuta > 0 and not coalesce(f.nota_credito, false)
), collegati as (
  select b.*
  from public.banca_collegamenti b
  join fatture_con_ritenuta f on f.fattura_id = b.fattura_id
  where b.annullato_il is null
), quote_movimenti as (
  select b.movimento_id, sum(b.importo) as totale,
         count(*) = count(distinct b.fattura_id) and bool_and(coalesce(b.importo > 0, false)) as coerenti
  from public.banca_collegamenti b
  where b.annullato_il is null and b.movimento_id in (select movimento_id from collegati)
  group by b.movimento_id
), quote_banca as (
  select b.fattura_id, coalesce(b.data_pagamento, m.data_contabile) as data, b.importo,
         coalesce(
           b.esito in ('automatico', 'titolare') and b.fonte = 'banca' and b.importo > 0
           and m.importo < 0 and q.totale <= -m.importo and q.coerenti
           and m.data_contabile is not null
           and (b.data_pagamento is null or
                date_trunc('month', b.data_pagamento) = date_trunc('month', m.data_contabile)),
           false
         ) as comprovata
  from collegati b
  left join public.movimenti_banca m on m.id = b.movimento_id
  left join quote_movimenti q on q.movimento_id = b.movimento_id
), quote_prima_nota as (
  select p.fattura_id, p.data, -p.importo as importo,
         p.registro = 'sumup' and p.importo < 0 and exists (
           select 1
           from public.movimenti_sumup m
           join public.prima_nota_prove prova on prova.prima_nota_id = p.id
           where m.codice = p.riferimento and m.data = p.data
             and m.importo = p.importo and prova.valido and prova.tipo = 'Pagamento dal conto SumUp'
             and not exists (
               select 1 from public.prima_nota altra
               where altra.id <> p.id and altra.registro = 'sumup'
                 and altra.riferimento = m.codice and altra.annullato_il is null
             )
         ) as comprovata
  from public.prima_nota p
  join fatture_con_ritenuta f on f.fattura_id = p.fattura_id
  where p.annullato_il is null
    and p.fonte is distinct from 'metodo del fornitore (anagrafica)'
    and not exists (
      select 1
      from collegati b
      where b.fattura_id = p.fattura_id and (
        b.movimento_id = p.movimento_id or exists (
          select 1 from public.banca_verifiche_documentali prova
          where prova.collegamento_id = b.id and prova.dichiarazione_sovrapposta_id = p.id
            and b.importo = -p.importo
        )
      )
    )
), altre_evidenze as (
  select c.fattura_id, null::date as data, c.importo, false as comprovata
  from public.fatture_compensate c
  join fatture_con_ritenuta f on f.fattura_id = c.fattura_id
  where c.valido
  union all
  select c.fattura_id, c.data, c.importo, false
  from public.pagamenti_carte_personali c
  join fatture_con_ritenuta f on f.fattura_id = c.fattura_id
  where c.annullato_il is null
  union all
  select af.fattura_id, a.data_addebito, af.importo, false
  from public.assegni_fatture af
  join fatture_con_ritenuta f on f.fattura_id = af.fattura_id
  join public.assegni a on a.id = af.assegno_id
  where coalesce(a.stato, '') not in ('annullato', 'stornato')
    and coalesce(a.stato_ciclo, '') not in ('annullato', 'stornato')
    and not exists (
      select 1 from collegati b
      where b.fattura_id = af.fattura_id and b.movimento_id = a.movimento_id
    )
), quote as (
  select * from quote_banca
  union all
  select * from quote_prima_nota
  union all
  select * from altre_evidenze
), riepilogo as (
  select fattura_id,
         sum(importo) filter (where comprovata and data <= oggi) as importo_documentato,
         count(*) filter (where not coalesce(comprovata, false) or data is null or data > oggi) as da_verificare,
         max(data) filter (where comprovata and data <= oggi) as ultima_data_documentata,
         array_agg(distinct date_trunc('month', data)::date order by date_trunc('month', data)::date)
           filter (where data <= oggi) as mesi_riscontro
  from quote
  cross join (select (now() at time zone 'Europe/Rome')::date as oggi) orologio
  group by fattura_id
), stati as (
  select f.*, r.importo_documentato, r.ultima_data_documentata, r.mesi_riscontro,
         case
           when r.fattura_id is null then 'senza_riscontro'
           when coalesce(f.divisa, 'EUR') <> 'EUR' or f.netto_da_pagare is null or f.netto_da_pagare <= 0
             then 'netto_da_verificare'
           when r.da_verificare > 0 or r.importo_documentato is null then 'prova_da_verificare'
           when round(r.importo_documentato, 2) < round(f.netto_da_pagare, 2) then 'pagamento_parziale'
           when round(r.importo_documentato, 2) > round(f.netto_da_pagare, 2) then 'importo_da_verificare'
           when cardinality(r.mesi_riscontro) > 1 then 'riparto_da_documentare'
           else 'saldo_documentato'
         end as stato_riscontro
  from fatture_con_ritenuta f
  left join riepilogo r on r.fattura_id = f.fattura_id
), saldi as (
  select *, case when stato_riscontro = 'saldo_documentato' then ultima_data_documentata end as pagata_il
  from stati
)
select fattura_id, numero, data, fornitore, partita_iva, imponibile, totale, ritenuta,
       netto_da_pagare, pagata_il, extract(year from pagata_il)::integer as anno_pagamento,
       extract(month from pagata_il)::integer as mese_pagamento,
       stato_riscontro, importo_documentato, ultima_data_documentata,
       coalesce(mesi_riscontro, array[]::date[]) as mesi_riscontro
from saldi;

create or replace view public.ritenute_mese
with (security_invoker = true) as
with mesi_fattura as (
  select f.*, mese_rif,
         stato_riscontro = 'saldo_documentato' as attribuita
  from public.ritenute_fatture f
  cross join lateral unnest(f.mesi_riscontro) m(mese_rif)
), mesi as (
  select extract(year from mese_rif)::integer as anno, extract(month from mese_rif)::integer as mese,
         (count(*) filter (where attribuita))::integer as n_fatture,
         sum(ritenuta) filter (where attribuita) as ritenute_fatture,
         string_agg(fornitore || ' ' || numero, '; ' order by pagata_il, fattura_id)
           filter (where attribuita) as fatture,
         (count(*) filter (where not attribuita))::integer as n_fatture_da_verificare
  from mesi_fattura
  group by mese_rif
), riscontro as (
  select m.*, t.dovuto as dovuto_f24, t.ultimo_versamento, t.stato as stato_f24,
         t.ravvedimento, coalesce(t.quietanze, 0) as n_quietanze, t.protocolli,
         coalesce(t.scadenza, public.scadenza_ritenuta(m.mese, m.anno, '1040')) as scadenza,
         case when t.scadenza is null then 'Regola del gestionale per il 1040'
              else 'Prospetto Tributi 1040' end as fonte_scadenza,
         case when t.quietanze > 0 then t.pagato end as versato_f24
  from mesi m
  left join public.tributi_dovuto_versato t
    on t.codice = '1040' and t.anno = m.anno and t.mese = m.mese
)
select anno, mese, n_fatture, ritenute_fatture::numeric(12,2), fatture, dovuto_f24, versato_f24,
       scadenza, ultimo_versamento, stato_f24, ravvedimento,
       case when n_fatture_da_verificare > 0 then 'Attribuzione ritenute da verificare'
            when versato_f24 is null then 'Versamento da verificare'
            when abs(versato_f24 - ritenute_fatture) <= 0.01 then 'Versato, torna'
            when ravvedimento and versato_f24 > ritenute_fatture
                 and versato_f24 - ritenute_fatture <= ritenute_fatture * 0.1 then 'Versato con ravvedimento'
            else 'Versato, importo diverso'
       end as esito,
       (case when n_fatture_da_verificare = 0 then versato_f24 - ritenute_fatture end)::numeric(12,2) as differenza,
       fonte_scadenza, n_quietanze, protocolli, n_fatture_da_verificare
from riscontro;

-- Il resoconto originale conferma il pagamento gi� dichiarato. Il riferimento
-- identifica il movimento esatto, e la prova collega la riga al documento.
with candidati as (
  select p.id, p.riferimento, m.codice, d.id as documento_id
  from public.prima_nota p
  join public.fatture f on f.id = p.fattura_id
  join public.soggetti s on s.id = f.soggetto_id
  join public.movimenti_sumup m on m.codice = 'COB6W75EKM' and m.data = p.data and m.importo = p.importo
  join public.documenti d on d.sha256 = '6cb34f300f634d2447b83c107b22d19b9877e698053d791c299e74f130926fec'
  join public.documenti_testo t on t.documento_id = d.id
  where f.numero = 'FPR 122/26' and f.data = date '2026-10-08' and f.verso = 'ricevuta'
    and f.netto_da_pagare = 1122.24 and f.ritenuta = 210 and s.denominazione = 'FULVIO FERRANTINI'
    and p.registro = 'sumup' and p.esito = 'dichiarato' and p.annullato_il is null
    and p.data = date '2026-10-09' and p.importo = -1122.24
    and (p.riferimento is null or p.riferimento = m.codice)
    and not exists (
      select 1 from public.prima_nota altra
      where altra.id <> p.id and altra.registro = 'sumup'
        and altra.riferimento = m.codice and altra.annullato_il is null
    )
    and position(m.codice in upper(t.testo)) > 0
    and lower(regexp_replace(t.testo, '[[:space:]]', '', 'g')) like '%fulvioferrantinifattura122/26%'
), candidato_unico as (
  select * from candidati where (select count(*) from candidati) = 1
), aggiornato as (
  update public.prima_nota p set riferimento = c.codice
  from candidato_unico c
  where p.id = c.id and p.riferimento is null and p.annullato_il is null
  returning p.id
)
insert into public.prima_nota_prove (prima_nota_id, documento_id, tipo, valido)
select c.id, c.documento_id, 'Pagamento dal conto SumUp', true
from candidato_unico c
where c.riferimento = c.codice or exists (select 1 from aggiornato a where a.id = c.id)
on conflict (prima_nota_id, documento_id) do nothing;
