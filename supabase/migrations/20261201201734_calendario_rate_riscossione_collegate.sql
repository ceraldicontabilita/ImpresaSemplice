-- Collega le rate documentate della riscossione al Calendario.
-- Nessuna nuova obbligazione, nessun pagamento dedotto dall'assenza di prove.
-- Identità rata: protocollo+n. Gli avvisi esistenti si conservano: stesso documento/data non prova stesso fatto.
create or replace view public.calendario_scadenze with (security_invoker=true) as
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
 SELECT g.origine,
    g.scadenza,
    g.titolo,
    g.importo,
    g.dettaglio,
    g.stato,
    g.giorni,
    g.pagina
   FROM scadenze_generate g
UNION ALL
SELECT 'Riscossione'::text AS origine,
       r.scadenza,
       ('Rata '||r.n||' del piano '||r.protocollo)::text AS titolo,
       r.importo::numeric(14,2) AS importo,
       ('Pagamento da riscontrare: nessuna prova ancora collegata alla rata. Non significa che sia da pagare.'
         ||coalesce(' '||nullif(r.nota,''),''))::text AS dettaglio,
       CASE WHEN r.scadenza<CURRENT_DATE THEN 'scaduta' ELSE 'in arrivo' END::text AS stato,
       r.scadenza-CURRENT_DATE AS giorni,
       'cartelle'::text AS pagina
FROM public.riscossione_rate_stato r
WHERE r.stato='da_associare' AND r.pagata_il IS NULL AND r.scadenza IS NOT NULL;

update public.fonti_dati
set viste='riscossione_rateizzi_elenco, riscossione_rate_stato, calendario_scadenze',
    associazione='Una rata si collega al pagamento solo dopo aver visto il documento: movimento di banca, F24 o ricevuta RAV. Le rate da_associare compaiono anche in Calendario come pagamento da riscontrare, senza dedurre un mancato pagamento. Gli avvisi restano distinti: non si deducono duplicati dal solo documento e dalla data.',
    aggiornato_il=now()
where chiave='rateizzi_riscossione';

-- Verifiche (lettura): reloptions deve conservare security_invoker=true.
-- select reloptions from pg_class where oid='public.calendario_scadenze'::regclass;
-- select origine,count(*) from public.calendario_scadenze group by origine;
-- select count(*) from public.riscossione_rate_stato where stato='da_associare' and pagata_il is null and scadenza is not null;

