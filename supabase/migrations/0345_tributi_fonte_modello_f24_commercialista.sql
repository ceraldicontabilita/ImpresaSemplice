-- 0345: fonte originaria dei tributi che non hanno nessuna dichiarazione (19/11/2026, su indicazione del titolare).
-- Problema: per IMU, TARI, tassa vidimazione libri sociali (7085), DM10, ecc. non esiste un 770 o una dichiarazione che ne sia la fonte:
-- la fonte è il modello F24 mandato dalla commercialista (Marotta). La pagina diceva «Manca la fonte originaria» anche con il modello in archivio
-- (e chiedeva al titolare di cercarlo). Ora: per questi codici il modello F24 del commercialista, se c'è, è la fonte; se manca, l'esito lo dice
-- (il fascicolo mostra «Manca il modello F24 del commercialista»). Per i codici con 770, IRAP, IRES e IVA non cambia nulla.
-- La vista mantiene le stesse colonne e lo stesso ordine; cambia solo il testo di fonte_attesa per il caso «senza dichiarazione».
-- Nessuna parola di cancellazione.
create or replace function public.tributo_fonte_attesa(p_sezione text, p_codice text)
returns text language sql immutable set search_path = '' as $$
  select case
    when p_sezione = 'REGIONI' and p_codice ~ '^38(00|12|13)$' then 'dichiarazione IRAP'
    when p_sezione = 'REGIONI' and p_codice ~ '^38(01|02|03|04|05|06)$' then 'modello 770 / certificazione (addizionali)'
    when p_codice ~ '^(2001|2002|2003|2004|2005)$' then 'dichiarazione REDDITI SC (IRES)'
    when p_codice ~ '^60[0-9]{2}$' or p_codice in ('6099') then 'dichiarazione IVA o liquidazione periodica'
    when p_codice ~ '^(1001|1012|1013|1038|1040|1041|1045|1627)$' then 'modello 770 / certificazione'
    else 'modello F24 del commercialista'
  end
$$;

create or replace view public.tributi_fascicolo as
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
    (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text
      OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0)) AS dichiarazione_presente,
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
            WHEN NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text
                      OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0))
                 AND NOT (tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL AND CURRENT_DATE <= tributo_termine_fonte(v.sezione, v.codice, v.anno))
              THEN 'Manca la fonte originaria'::text
            WHEN v.pagato IS NULL THEN 'Manca la quietanza F24'::text
            WHEN NOT COALESCE(ec.tutte, false) THEN 'Manca la riga di estratto conto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato < (v.dovuto - 0.005) THEN 'Pagamento inferiore al dovuto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato > (v.dovuto + 0.005) AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'Pagamento maggiore: controllare il ravvedimento'::text
            WHEN v.stato = 'Pagato in ritardo'::text AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'In ritardo senza ravvedimento registrato'::text
            WHEN v.dovuto IS NULL THEN 'Manca il dovuto'::text
            WHEN NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text
                      OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0))
              THEN 'Corretto e pagato: dichiarazione non ancora dovuta'::text
            ELSE 'Corretto, controllato e pagato'::text
        END AS esito,
    tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_termine,
    NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text
         OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0))
      AND tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL AND CURRENT_DATE <= tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_non_ancora_dovuta
   FROM tributi_dovuto_versato v
     LEFT JOIN tributi_fascicoli fa ON fa.sezione = v.sezione AND fa.codice = v.codice AND fa.anno_k = COALESCE(v.anno, 0) AND fa.mese_k = COALESCE(v.mese, 0)
     LEFT JOIN LATERAL ( SELECT bool_and((EXISTS ( SELECT 1
                   FROM movimenti_banca m
                  WHERE m.importo = (- (f.totale_debito - f.totale_credito)) AND m.descrizione ~~* (('%DATA INCASSO '::text || to_char(f.data_versamento::timestamp with time zone, 'DD/MM/YYYY'::text)) || '%'::text)))) AS tutte
           FROM f24 f
          WHERE f.protocollo = ANY (v.protocolli)) ec ON true;
alter view public.tributi_fascicolo set (security_invoker = true);
