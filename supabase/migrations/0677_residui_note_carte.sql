-- Il residuo comprende tutte le quote già documentate, anche quelle parziali.
create or replace view public.fatture_pagamento_controllo with (security_invoker=true) as
 WITH f AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            s.denominazione,
            s.partita_iva,
            f.totale,
            COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
            COALESCE(( SELECT sum(b.importo) AS sum
                   FROM banca_collegamenti b
                  WHERE b.fattura_id = f.id AND b.annullato_il IS NULL), 0::numeric) AS collegato,
            COALESCE(( SELECT sum(- p.importo) AS sum
                   FROM prima_nota p
                  WHERE p.fattura_id = f.id AND p.annullato_il IS NULL AND p.esito = 'dichiarato'::text), 0::numeric) AS dichiarato,
            COALESCE(( SELECT sum(c.importo) AS sum
                   FROM fatture_compensate c
                  WHERE c.fattura_id = f.id AND c.valido), 0::numeric) AS compensato,
            COALESCE(( SELECT sum(cp.importo) AS sum
                   FROM pagamenti_carte_personali cp
                  WHERE cp.fattura_id = f.id AND cp.annullato_il IS NULL), 0::numeric) AS carte_personali
           FROM fatture f
             JOIN soggetti s ON s.id = f.soggetto_id
          WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-01-01'::date AND NOT COALESCE(f.nota_credito, false)
        ), x AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            f.denominazione,
            f.partita_iva,
            f.totale,
            f.dovuto,
            f.collegato,
            f.dichiarato,
            f.compensato,
            f.carte_personali,
            COALESCE(( SELECT a.metodo
                   FROM fornitori_anagrafica a
                  WHERE a.soggetto_id = f.soggetto_id AND a.metodo IS NOT NULL
                 LIMIT 1), ( SELECT a.metodo
                   FROM fornitori_anagrafica a
                  WHERE a.partita_iva = f.partita_iva AND a.metodo IS NOT NULL
                  ORDER BY a.chiave
                 LIMIT 1), ( SELECT a.metodo
                   FROM fornitori_anagrafica a
                  WHERE a.partita_iva IS NULL AND a.metodo IS NOT NULL AND chiave_nome(a.nome) = chiave_nome(f.denominazione)
                  ORDER BY a.chiave
                 LIMIT 1)) AS metodo
           FROM f
        )
 SELECT id,
    numero,
    data,
    soggetto_id,
    denominazione,
    partita_iva,
    totale,
    dovuto,
    collegato,
    metodo,
        CASE
            WHEN collegato >= (dovuto - 0.005) THEN 'pagata_in_banca'::text
            WHEN (collegato + dichiarato) >= (dovuto - 0.005) AND dichiarato > 0::numeric THEN 'pagata_dichiarata'::text
            WHEN compensato > 0::numeric AND (collegato + dichiarato + compensato) >= (dovuto - 0.005) THEN 'compensata_nota_credito'::text
            WHEN carte_personali > 0::numeric AND (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.005) THEN 'pagata_carta_personale'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.105) AND (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_differenza_minima'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_in_parte'::text
            WHEN metodo = 'non si paga'::text THEN 'non_da_pagare'::text
            WHEN metodo = 'cassa'::text AND (EXISTS ( SELECT 1
               FROM fatture_contanti_app ca
              WHERE ca.fattura_id = x.id)) THEN 'pagata_contanti'::text
            WHEN metodo = 'cassa'::text THEN 'cassa_da_verificare'::text
            WHEN metodo IS NULL THEN 'senza_metodo'::text
            WHEN metodo = 'misto'::text THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato,
    compensato,
    carte_personali
   FROM x;

create or replace view public.fatture_da_collegare_dettaglio with (security_invoker=true) as
 WITH u AS (
         SELECT max(movimenti_banca.data_contabile) AS ultimo
           FROM movimenti_banca
        ), d AS (
         SELECT c.id AS fattura_id,
            c.numero,
            c.data,
            c.soggetto_id,
            c.denominazione,
            c.stato,
            c.metodo,
            c.dovuto,
            c.collegato,
            c.dichiarato,
            round(c.dovuto - c.collegato - c.dichiarato - c.compensato - c.carte_personali, 2) AS resta
           FROM fatture_pagamento_controllo c
          WHERE c.stato = ANY (ARRAY['banca_da_collegare'::text, 'misto_da_decidere'::text, 'pagata_in_parte'::text, 'senza_metodo'::text, 'cassa_da_verificare'::text])
        ), r AS (
         SELECT d.fattura_id,
            d.numero,
            d.data,
            d.soggetto_id,
            d.denominazione,
            d.stato,
            d.metodo,
            d.dovuto,
            d.collegato,
            d.dichiarato,
            d.resta,
            ( SELECT count(*) AS count
                   FROM movimenti_banca m
                  WHERE m.importo < 0::numeric AND abs((- m.importo) - d.resta) < 0.02 AND m.data_contabile >= (d.data - 10)) AS n_banca,
            ( SELECT count(*) AS count
                   FROM assegni a
                  WHERE a.importo IS NOT NULL AND abs(a.importo - d.resta) < 0.02) AS n_assegni,
            ( SELECT count(*) AS count
                   FROM movimenti_sumup s
                  WHERE s.importo < 0::numeric AND abs((- s.importo) - d.resta) < 0.02 AND s.data >= (d.data - 10)) AS n_sumup,
            ( SELECT count(*) AS count
                   FROM paypal_movimenti p
                  WHERE p.netto < 0::numeric AND abs((- p.netto) - d.resta) < 0.02 AND p.data >= (d.data - 10)) AS n_paypal,
            ( SELECT count(*) AS count
                   FROM fatture nc
                  WHERE nc.soggetto_id = d.soggetto_id AND (COALESCE(nc.nota_credito, false) OR (nc.tipo_documento = ANY (ARRAY['TD04'::text, 'TD08'::text]))) AND nc.data >= '2026-01-01'::date) AS n_note_credito
           FROM d
        )
 SELECT r.fattura_id,
    r.numero,
    r.data,
    r.soggetto_id,
    r.denominazione,
    r.stato,
    r.metodo,
    r.dovuto,
    r.collegato,
    r.dichiarato,
    r.resta,
    NULL::date AS scadenza,
    NULL::text AS modalita,
    NULL::text AS modalita_nome,
    u.ultimo AS ultimo_movimento_banca,
        CASE
            WHEN r.stato = 'pagata_in_parte'::text THEN 'parziale'::text
            WHEN r.stato = 'cassa_da_verificare'::text THEN 'contanti_da_verificare'::text
            WHEN r.data >= u.ultimo THEN 'recente'::text
            WHEN r.stato = 'banca_da_collegare'::text THEN 'banca_non_trovato'::text
            WHEN r.stato = 'misto_da_decidere'::text THEN 'metodo_misto'::text
            ELSE 'senza_metodo'::text
        END AS classe,
        CASE
            WHEN r.stato = 'pagata_in_parte'::text THEN ('Residuo da giustificare: '::text || replace(r.resta::text, '.'::text, ','::text)) || ' €. Già detratti i pagamenti e le note di credito registrati.'::text
            WHEN r.stato = 'cassa_da_verificare'::text THEN 'Il fornitore è «cassa» nell''anagrafica, ma nell''app di Valerio questa fattura non risulta pagata in contanti (non c''è, o è un altro metodo). Se l''hai pagata in cassa, confermala qui sotto.'::text
            WHEN r.data >= u.ultimo THEN ('Fattura recente (non è anteriore all''ultimo movimento in banca, del '::text || to_char(u.ultimo::timestamp with time zone, 'DD/MM/YYYY'::text)) || '): il pagamento può non essere ancora arrivato.'::text
            ELSE (((((((((((((('Metodo del fornitore (anagrafica): '::text || COALESCE(r.metodo, 'non scritto'::text)) || '. Cercato un pagamento da '::text) || replace(r.resta::text, '.'::text, ','::text)) || ' €: banca '::text) || r.n_banca) || ', assegni '::text) || r.n_assegni) || ', SumUp '::text) || r.n_sumup) || ', PayPal '::text) || r.n_paypal) || '. Note di credito di questo fornitore nel 2026: '::text) || r.n_note_credito) || '. '::text) ||
            CASE
                WHEN r.metodo IS NULL THEN 'Il metodo del fornitore non è scritto: si imposta nell''anagrafica fornitori.'::text
                WHEN r.metodo = 'misto'::text THEN 'Il fornitore è «misto»: si decide fattura per fattura.'::text
                WHEN (r.n_banca + r.n_assegni + r.n_sumup + r.n_paypal) = 0 THEN 'Nessun pagamento trovato.'::text
                ELSE 'Ci sono movimenti con lo stesso importo: da controllare e collegare.'::text
            END
        END AS perche
   FROM r
     CROSS JOIN u;
