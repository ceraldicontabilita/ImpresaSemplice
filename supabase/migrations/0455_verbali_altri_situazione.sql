-- 0455: «Altri verbali» senza pagamento: situazione per ognuno + correzione (20/11/2026).
-- Le ricevute «Dettaglio Esito Pagamento» della banca (Esito ordinante: Sì) erano contate come «presa in carico»: ora valgono come pagamento (A23112723745 e A23112737651: due bonifici da 18,20 € del 18/12/2023, movimenti 6969 e 6970).
-- Nessun drop, nessuna cancellazione.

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
         when array_to_string(c.sottotipi, ';') ~ 'verbale di accertamento' then 'verbale e notifica letti: in banca non c''è nessun pagamento con gli importi del verbale'
         else null end as situazione
from nums n
left join cov c on c.numero_verbale = n.numero
left join xl x on x.numero = n.numero
left join pay y on y.numero = n.numero
left join lateral (select * from pp where pp.verbale = n.numero or (pp.verbale is null and pp.oggetto_norm like '%' || n.numero || '%') order by pp.data_pagamento desc limit 1) ppp on true
left join public.veicoli_personali vp on vp.targa = coalesce(c.targa, x.targa_ok);
