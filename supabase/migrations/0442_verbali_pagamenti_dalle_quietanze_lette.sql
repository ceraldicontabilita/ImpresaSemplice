-- 0442: verbali, pagamenti letti dalle quietanze (19/11/2026).
-- Causa: la tabella verbali_pagamenti è stata riempita una sola volta (0169). Le quietanze PagoPA lette dopo
-- (verbali_letti, 0288) non arrivavano al controllo: il verbale B25121382028 (GW980EP) risultava «nessun pagamento
-- trovato» ma ha 5 documenti che provano il pagamento di 34,90 € il 15/05/2025 (eseguito, notificato il 13/05/2025).
-- Ora il controllo unisce le due fonti. Nessun dato cancellato. Colonne della vista invariate.

create or replace view public.verbali_esito with (security_invoker = true) as
 WITH pg AS (
         SELECT x.numero, x.data_pagamento, x.importo, min(x.doc) AS doc
           FROM ( SELECT p.numero, p.data_pagamento, p.importo, (p.documento_id)::text AS doc
                    FROM verbali_pagamenti p
                   WHERE p.data_pagamento IS NOT NULL AND p.importo IS NOT NULL
                  UNION ALL
                  SELECT l.numero_verbale, l.data_pagamento, l.importo_pagato, (l.documento_id)::text
                    FROM verbali_letti l
                   WHERE l.esito_pagamento = 'eseguito' AND l.data_pagamento IS NOT NULL AND l.importo_pagato IS NOT NULL
                     AND l.numero_verbale IS NOT NULL) x
          GROUP BY x.numero, x.data_pagamento, x.importo
        ), s AS (
         SELECT pg.numero,
            count(*) AS n_pagamenti,
            sum(pg.importo) AS pagato,
            min(pg.data_pagamento) AS prima_data,
            max(pg.data_pagamento) AS ultima_data
           FROM pg
          GROUP BY pg.numero
        ), c AS (
         SELECT v.numero, v.targa, v.data_violazione, v.data_notifica, v.importo_5gg, v.importo_60gg, v.importo_ruolo,
            v.documento_id, v.calcolato_il, s.n_pagamenti, s.pagato, s.prima_data, s.ultima_data,
            (s.ultima_data - v.data_notifica) AS giorni
           FROM (verbali_controllo v
             LEFT JOIN s ON ((s.numero = v.numero)))
        )
 SELECT numero, targa, data_violazione, data_notifica, importo_5gg, importo_60gg, importo_ruolo, n_pagamenti, pagato,
    prima_data, ultima_data, giorni,
        CASE
            WHEN (n_pagamenti IS NULL) THEN 'nessun pagamento trovato'::text
            WHEN (data_notifica IS NULL) THEN 'data di notifica non trovata'::text
            WHEN ((giorni <= 5) AND (pagato >= importo_5gg)) THEN 'ok: pagato entro 5 giorni'::text
            WHEN (giorni <= 5) THEN 'importo troppo basso'::text
            WHEN ((giorni <= 60) AND (pagato >= importo_60gg)) THEN 'ok: pagato entro 60 giorni, importo corretto'::text
            WHEN ((giorni <= 60) AND (pagato >= importo_5gg)) THEN 'ritardo con importo ridotto: differenza da pagare'::text
            WHEN (giorni <= 60) THEN 'importo troppo basso'::text
            WHEN (pagato >= importo_ruolo) THEN 'ok: pagato oltre 60 giorni, importo corretto'::text
            ELSE 'oltre 60 giorni, importo insufficiente'::text
        END AS esito,
        CASE
            WHEN ((n_pagamenti IS NULL) OR (data_notifica IS NULL)) THEN NULL::numeric
            WHEN (giorni <= 5) THEN GREATEST((importo_5gg - pagato), (0)::numeric)
            WHEN (giorni <= 60) THEN GREATEST((importo_60gg - pagato), (0)::numeric)
            ELSE GREATEST((importo_ruolo - pagato), (0)::numeric)
        END AS differenza,
    documento_id
   FROM c;

-- Elenco dei verbali ancora senza pagamento, con il motivo detto in modo onesto.
create or replace view public.verbali_senza_pagamento with (security_invoker = true) as
select e.numero, e.targa, e.data_violazione, e.data_notifica, e.importo_5gg, e.importo_60gg, e.importo_ruolo,
       e.ente, e.intestatario, e.drive_id, e.documento_id,
       (vp.targa is not null) as veicolo_personale,
       case
         when vp.targa is not null then 'veicolo personale: la multa è da girare al titolare, non all''azienda'
         when e.data_notifica is null then 'senza data di notifica: non si può dire se è nei termini'
         else 'nessuna quietanza, ricevuta o bonifico con questo numero di verbale'
       end as motivo
from public.verbali_elenco e
left join public.veicoli_personali vp on vp.targa = e.targa
where e.esito = 'nessun pagamento trovato';

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Verbali: 29 senza pagamento trovato (19/11/2026)',
$t$Ho ricontrollato i 30 verbali senza pagamento. Uno era pagato: B25121382028 (GW980EP), 34,90 € il 15/05/2025, cinque documenti PagoPA. Era sfuggito perché il controllo non leggeva le quietanze nuove. Ora le legge. Restano 29.
Per nessuno dei 29 c'è una quietanza, una ricevuta o un bonifico con il numero del verbale. Ho controllato anche gli estratti conto: i bonifici al Comune di Napoli con lo stesso importo (34,90, 40,40, 47,50) citano altri verbali, quindi non li ho assegnati.
Resta un solo dubbio: un bollettino di 37,00 € del 10/03/2021 (riferimento 660002020094419453) potrebbe riguardare uno dei 6 verbali del 2020 di GA304TA, ma sono tutti da 37,00 €: non posso scegliere quale. Non l'ho collegato.
Due targhe sono personali (DW730ZF: 9 verbali del 2020-2022 senza data di notifica; DW203YV: 1 del 2025): la multa non è dell'azienda.
Domanda: i verbali del 2020 e 2021 (GA304TA, GA308TA, FR788JG) e quello di Cellole (GE911SC, 2022) sono stati pagati in altro modo, per esempio con un bollettino postale a mano o dall'autista? Se li ha pagati l'autista, serve la sua ricevuta. Senza prova resta scritto «nessun pagamento trovato», non «non pagato».$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Verbali: 29 senza pagamento%');
