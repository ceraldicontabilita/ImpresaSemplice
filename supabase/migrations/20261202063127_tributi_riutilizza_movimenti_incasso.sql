create or replace view public.tributi_fascicolo with (security_invoker=true) as
with banca_incassi as materialized (
  select importo, descrizione from public.movimenti_banca where descrizione ilike '%DATA INCASSO %'
)
 SELECT v.sezione,
    v.codice,
    v.natura,
    v.anno,
    v.mese,
    v.stato,
    v.dovuto,
    v.pagato,
    v.residuo,
    v.compensato,
    v.sanzione,
    v.ravvedimento AS ravvedimento_rilevato,
    v.protocolli,
    v.fonte_dovuto,
    tributo_fonte_attesa(v.sezione, v.codice) AS fonte_attesa,
    v.pagato IS NOT NULL AS f24_presente,
    COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text OR tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista'::text AND COALESCE(v.modelli, 0::bigint) > 0 OR COALESCE(fo.ok, false) AS dichiarazione_presente,
    COALESCE(ec.tutte, false) AS estratto_presente,
    COALESCE(fa.fonte_stato, 'mancante'::text) AS fonte_stato,
    fa.via,
    fa.documento,
    fa.nota AS nota_fascicolo,
    COALESCE(fa.ravvedimento, false) AS ravvedimento_registrato,
    fa.sanzione AS ravv_sanzione,
    fa.interessi AS ravv_interessi,
    fa.ravvedimento_nota,
        CASE
            WHEN v.natura <> 'tributo'::text THEN 'Non è un tributo: nessun controllo di fonte'::text
            WHEN v.stato = 'Credito in compensazione'::text THEN 'Credito in compensazione'::text
            WHEN NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text OR tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista'::text AND COALESCE(v.modelli, 0::bigint) > 0 OR COALESCE(fo.ok, false)) AND NOT (tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL AND CURRENT_DATE <= tributo_termine_fonte(v.sezione, v.codice, v.anno)) THEN 'Manca la fonte originaria'::text
            WHEN v.pagato IS NULL THEN 'Manca la quietanza F24'::text
            WHEN NOT COALESCE(ec.tutte, false) THEN 'Manca la riga di estratto conto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato < (v.dovuto - 0.005) THEN 'Pagamento inferiore al dovuto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato > (v.dovuto + 0.005) AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'Pagamento maggiore: controllare il ravvedimento'::text
            WHEN v.stato = 'Pagato in ritardo'::text AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'In ritardo senza ravvedimento registrato'::text
            WHEN v.dovuto IS NULL THEN 'Manca il dovuto'::text
            WHEN NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text OR tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista'::text AND COALESCE(v.modelli, 0::bigint) > 0 OR COALESCE(fo.ok, false)) THEN 'Corretto e pagato: dichiarazione non ancora dovuta'::text
            ELSE 'Corretto, controllato e pagato'::text
        END AS esito,
    tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_termine,
    NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text OR tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista'::text AND COALESCE(v.modelli, 0::bigint) > 0 OR COALESCE(fo.ok, false)) AND tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL AND CURRENT_DATE <= tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_non_ancora_dovuta,
        CASE
            WHEN v.natura <> 'tributo'::text OR v.pagato IS NULL THEN NULL::text
            WHEN v.dovuto IS NULL THEN 'pagato senza dovuto'::text
            WHEN v.pagato < (v.dovuto - 0.005) THEN 'pagato meno del dovuto'::text
            WHEN v.pagato > (v.dovuto + 0.005) THEN
            CASE
                WHEN v.ravvedimento OR COALESCE(fa.ravvedimento, false) THEN 'pagato in più (ravvedimento)'::text
                WHEN v.dovuto_provvisorio THEN 'pagato in più: dovuto provvisorio'::text
                ELSE 'pagato in più'::text
            END
            ELSE 'torna'::text
        END AS controllo_importo,
    v.pagato - v.dovuto AS differenza
   FROM tributi_dovuto_versato v
     LEFT JOIN tributi_fascicoli fa ON fa.sezione = v.sezione AND fa.codice = v.codice AND fa.anno_k = COALESCE(v.anno, 0) AND fa.mese_k = COALESCE(v.mese, 0)
     LEFT JOIN LATERAL ( SELECT
                CASE tributo_fonte_attesa(v.sezione, v.codice)
                    WHEN 'dichiarazione IRAP'::text THEN (EXISTS ( SELECT 1
                       FROM dichiarazioni_presenti dp
                      WHERE dp.tipo = 'IRAP'::text AND dp.imposta = v.anno))
                    WHEN 'dichiarazione REDDITI SC (IRES)'::text THEN (EXISTS ( SELECT 1
                       FROM dichiarazioni_presenti dp
                      WHERE dp.tipo = 'REDDITI'::text AND dp.imposta = v.anno))
                    WHEN 'dichiarazione IVA o liquidazione periodica'::text THEN (EXISTS ( SELECT 1
                       FROM dichiarazioni_presenti dp
                      WHERE dp.tipo = 'IVA'::text AND dp.imposta = v.anno)) OR v.codice ~ '^60(0[1-9]|1[0-2])$'::text AND (EXISTS ( SELECT 1
                       FROM lipe_periodi lp
                      WHERE lp.anno = v.anno AND lp.mese = substr(v.codice, 3)::integer))
                    ELSE false
                END AS ok) fo ON true
     LEFT JOIN LATERAL ( SELECT bool_and((EXISTS ( SELECT 1
                   FROM f24_movimenti fm
                  WHERE fm.attivo AND (fm.f24_id = f.id OR (fm.f24_id IN ( SELECT cc.principale_id
                           FROM f24_copie cc
                          WHERE cc.f24_id = f.id))))) OR (EXISTS ( SELECT 1
                   FROM banca_incassi m
                  WHERE m.importo = (- (f.totale_debito - f.totale_credito)) AND m.descrizione ~~* (('%DATA INCASSO '::text || to_char(f.data_versamento::timestamp with time zone, 'DD/MM/YYYY'::text)) || '%'::text)))) AS tutte
           FROM f24 f
          WHERE f.protocollo = ANY (v.protocolli)) ec ON true;
