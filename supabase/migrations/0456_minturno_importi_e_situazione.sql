-- 0456: Minturno S792714 e S792724 (GE911SC, 18/03/2022, eccesso di velocità, Polizia Municipale): importi letti dal testo del verbale
--   (il lettore non riconosceva «scontata del 30% della somma di Euro … + Euro 9,90 spese»).
--   S792714: 29,40 + 9,90 = 39,30 entro 5 giorni; 42,00 + 9,90 = 51,90 entro 60 giorni; 86,50 + 9,90 = 96,40 massimo.
--   S792724: 121,10 + 9,90 = 131,00; 173,00 + 9,90 = 182,90; 347,00 + 9,90 = 356,90 (e obbligo di comunicare i dati del conducente: sanzione 291-1.166 € se omessa).
--   Poi la vista verbali_altri mostra gli importi nella «situazione». Nessun drop, nessuna cancellazione.
update public.verbali_letti set importo_5gg = 39.30, importo_60gg = 51.90, importo_ruolo = 96.40
 where numero_verbale = 'S792714' and sottotipo = 'verbale di accertamento' and importo_5gg is null;
update public.verbali_letti set importo_5gg = 131.00, importo_60gg = 182.90, importo_ruolo = 356.90
 where numero_verbale = 'S792724' and sottotipo = 'verbale di accertamento' and importo_5gg is null;

create or replace view public.verbali_altri with (security_invoker = true) as
with cov as (select * from public.verbali_copertura where not in_verbali_controllo),
xl as (select x.*, case when x.targa = 'QW980EP' then 'GW980EP' else x.targa end as targa_ok
         from public.import_noleggi_verbali x
        where x.numero is not null and not exists (select 1 from public.verbali_controllo v where v.numero = x.numero)),
nums as (select numero_verbale as numero from cov union select numero from xl),
pay as (select l.numero_verbale as numero, max(l.data_pagamento) as pagato_il, max(l.importo_pagato) as importo,
               bool_or(l.sottotipo ilike 'quietanza bancaria%') as da_banca
          from public.verbali_letti l
         where l.data_pagamento is not null and l.importo_pagato is not null and (l.sottotipo ilike 'quietanza%' or l.esito_pagamento is distinct from 'presa in carico')
         group by l.numero_verbale),
pp as (select p.verbale, regexp_replace(coalesce(p.oggetto, ''), '\s', '', 'g') as oggetto_norm, p.data_pagamento, p.importo, p.totale from public.pagopa_pagamenti_elenco p)
select n.numero,
       coalesce(c.targa, x.targa_ok) as targa,
       (vp.targa is not null) as veicolo_personale,
       coalesce(c.data_violazione, x.data_infrazione) as data_infrazione,
       x.importo as importo_nel_file,
       coalesce(c.n_documenti, 0) as n_documenti,
       array_to_string(c.sottotipi, '; ') as documenti,
       coalesce(y.pagato_il, ppp.data_pagamento, x.data_pagamento) as pagato_il,
       coalesce(y.importo, ppp.importo, coalesce(x.importo_pagato, x.importo)) as importo_pagato,
       case when y.numero is not null and y.da_banca then 'ricevuta della banca letta'
            when y.numero is not null then 'ricevuta PagoPA letta'
            when ppp.data_pagamento is not null then 'ricevuta PagoPA letta'
            when x.data_pagamento is not null then 'solo vecchio gestionale (non provato)'
            else null end as prova,
       (x.numero is not null) as nel_vecchio_gestionale,
       x.driver as driver_nel_file,
       exists (select 1 from public.movimenti_banca m
                where m.importo < 0 and m.data_contabile between coalesce(y.pagato_il, ppp.data_pagamento, x.data_pagamento) - 4 and coalesce(y.pagato_il, ppp.data_pagamento, x.data_pagamento) + 4
                  and (-m.importo = coalesce(y.importo, ppp.importo, x.importo_pagato, x.importo) or -m.importo = ppp.totale)) as movimento_in_banca,
       case
         when coalesce(y.pagato_il, ppp.data_pagamento, x.data_pagamento) is not null then null
         when vp.targa is not null then 'veicolo personale: non è dell''azienda'
         when array_to_string(c.sottotipi, ';') ~ 'contestazione|PEC con verbale' then 'sanzione non stradale (ASIA Napoli o Comune, al bar): contestata con PEC o in autotutela dall''avvocato; nessuna risposta nei documenti. Non si paga finché non c''è l''esito'
         when c.sottotipi = array['sollecito di pagamento (avviso del Comune)'] then 'sollecito intestato ad Antonietta Ceraldi, targa non letta: veicolo personale o dell''azienda? (domanda aperta)'
         when array_to_string(c.sottotipi, ';') ~ 'avviso di pagamento PagoPA' and c.sottotipi <@ array['avviso di pagamento PagoPA del verbale'] then 'avviso PagoPA senza pagamento trovato; la targa non è tra i noleggi né tra i veicoli personali: da chiarire se è dell''azienda'
         when array_to_string(c.sottotipi, ';') ~ 'verbale di accertamento' then 'verbale e notifica letti: importo entro 5 giorni '
              || coalesce((select replace(i.importo_5gg::text, '.', ',') from public.verbali_letti i where i.numero_verbale = n.numero and i.sottotipo = 'verbale di accertamento' limit 1), 'non letto')
              || ' €, entro 60 giorni '
              || coalesce((select replace(i.importo_60gg::text, '.', ',') from public.verbali_letti i where i.numero_verbale = n.numero and i.sottotipo = 'verbale di accertamento' limit 1), 'non letto')
              || ' €. In banca non c''è nessun pagamento con questi importi'
         else null end as situazione
from nums n
left join cov c on c.numero_verbale = n.numero
left join xl x on x.numero = n.numero
left join pay y on y.numero = n.numero
left join lateral (select * from pp where pp.verbale = n.numero or (pp.verbale is null and pp.oggetto_norm like '%' || n.numero || '%') order by pp.data_pagamento desc limit 1) ppp on true
left join public.veicoli_personali vp on vp.targa = coalesce(c.targa, x.targa_ok);
