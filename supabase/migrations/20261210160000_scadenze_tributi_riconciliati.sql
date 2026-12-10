-- Le scadenze «Tributi» non usano più lo stato grezzo dell'archivio F24: tolgono i tributi che la
-- riconciliazione (Cassetto F24, cartelle AdER, dichiarazioni) ha già chiuso. Restano solo quelli
-- senza prova (esito non_trovato / abbinamento_debole / nessuna riconciliazione).
create or replace view public.calendario_scadenze as
 SELECT 'Tributi'::text AS origine,
    t.scadenza,
    (((('Tributo '::text || t.codice) ||
        CASE
            WHEN t.mese IS NOT NULL THEN ((' '::text || lpad(t.mese::text, 2, '0'::text)) || '/'::text) || t.anno
            ELSE ' '::text || t.anno
        END) || ' ('::text) || t.sezione) || ')'::text AS titolo,
    COALESCE(t.residuo, t.dovuto)::numeric(14,2) AS importo,
    t.stato AS dettaglio,
        CASE
            WHEN t.scadenza < CURRENT_DATE THEN 'scaduta'::text
            ELSE 'in arrivo'::text
        END AS stato,
    t.scadenza - CURRENT_DATE AS giorni,
    'tributi'::text AS pagina
   FROM tributi_dovuto_versato t
  WHERE t.natura = 'tributo'::text AND t.scadenza IS NOT NULL AND (t.stato = ANY (ARRAY['Da pagare'::text, 'Scaduto da verificare'::text]))
    AND NOT EXISTS (
      SELECT 1 FROM tributi_pagina p
       WHERE p.sezione = t.sezione AND p.codice = t.codice AND p.anno IS NOT DISTINCT FROM t.anno AND p.mese IS NOT DISTINCT FROM t.mese
         AND (p.stato = 'Chiuso con cartella'
              OR coalesce(p.riconciliazione->>'esito','') IN ('pagato_con_cartella','pagato_con_altro_codice','pagato_con_altro_anno','pagato_in_ritardo','differenza_arrotondamento','non_dovuto_da_dichiarazione','pagato_secondo_dichiarazione','rettificato_da_dichiarazione')))
UNION ALL
 SELECT 'Mutui'::text AS origine,
    m.scadenza,
    ('Rata '::text || m.rata_n) || ' del mutuo'::text AS titolo,
    m.importo::numeric(14,2) AS importo,
    COALESCE(m.stato_nel_piano, ''::text) AS dettaglio,
        CASE
            WHEN m.scadenza < CURRENT_DATE THEN 'scaduta'::text
            ELSE 'in arrivo'::text
        END AS stato,
    m.scadenza - CURRENT_DATE AS giorni,
    'mutui'::text AS pagina
   FROM mutui_rate_elenco m
  WHERE m.quietanza_id IS NULL AND m.banca_id IS NULL AND m.data_addebito IS NULL AND m.scadenza IS NOT NULL
UNION ALL
 SELECT 'INPS'::text AS origine,
    r.scadenza,
    (('Rata '::text || r.n) || ' della dilazione '::text) || r.protocollo AS titolo,
    r.totale::numeric(14,2) AS importo,
    COALESCE(r.nota, ''::text) AS dettaglio,
        CASE
            WHEN r.scadenza < CURRENT_DATE THEN 'scaduta'::text
            ELSE 'in arrivo'::text
        END AS stato,
    r.scadenza - CURRENT_DATE AS giorni,
    'inps'::text AS pagina
   FROM inps_dilazioni_rate_stato r
  WHERE r.pagata_il IS NULL AND r.scadenza IS NOT NULL
UNION ALL
 SELECT 'Avvisi'::text AS origine,
    a.scadenza,
    "left"(a.testo, 160) AS titolo,
    NULL::numeric(14,2) AS importo,
    (('per '::text || a.per) || ' · '::text) || a.tipo AS dettaglio,
        CASE
            WHEN a.scadenza < CURRENT_DATE THEN 'scaduta'::text
            ELSE 'in arrivo'::text
        END AS stato,
    a.scadenza - CURRENT_DATE AS giorni,
    'cartelle'::text AS pagina
   FROM avvisi a
  WHERE a.stato = 'aperto'::text AND a.scadenza IS NOT NULL
UNION ALL
 SELECT g.origine, g.scadenza, g.titolo, g.importo, g.dettaglio, g.stato, g.giorni, g.pagina
   FROM scadenze_generate g
UNION ALL
 SELECT 'Riscossione'::text AS origine,
    r.scadenza,
    (('Rata '::text || r.n) || ' del piano '::text) || r.protocollo AS titolo,
    r.importo::numeric(14,2) AS importo,
    'Pagamento da riscontrare: nessuna prova ancora collegata alla rata. Non significa che sia da pagare.'::text || COALESCE(' '::text || NULLIF(r.nota, ''::text), ''::text) AS dettaglio,
        CASE
            WHEN r.scadenza < CURRENT_DATE THEN 'scaduta'::text
            ELSE 'in arrivo'::text
        END AS stato,
    r.scadenza - CURRENT_DATE AS giorni,
    'cartelle'::text AS pagina
   FROM riscossione_rate_stato r
  WHERE r.stato = 'da_associare'::text AND r.pagata_il IS NULL AND r.scadenza IS NOT NULL AND COALESCE(r.esito_manuale, ''::text) <> 'pagata'::text;
