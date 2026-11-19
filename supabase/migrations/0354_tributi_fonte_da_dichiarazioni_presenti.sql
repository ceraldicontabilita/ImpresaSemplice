-- 0354: le dichiarazioni che il gestionale ha già contano come «fonte originaria» dei tributi (19/11/2026, richiesta del titolare: il gestionale deve sapere cosa ha).
-- Prima «Manca la fonte originaria» compariva anche con la dichiarazione già in archivio (IRAP 2020-2024, IVA 2021-2025, REDDITI/UNICO 2003-2024: tutte lette e classificate dal contenuto).
-- Vista dichiarazioni_presenti: per tipo (IRAP, IVA, REDDITI) e anno d'imposta, quanti documenti ci sono. L'anno si legge dentro il PDF («Periodo d'imposta 2020»; se manca,
-- dal nome del modello nel testo: «MODELLO IVA 2024» è l'imposta 2023, «SOCIETÀ DI CAPITALI 2021» è l'imposta 2020).
-- La vista tributi_fascicolo considera presente la fonte di un tributo di anno X se esiste: IRAP → dichiarazione IRAP dell'imposta X; IRES (2001-2005) → REDDITI dell'imposta X;
-- IVA (6001-6013) → dichiarazione IVA dell'imposta X, oppure per i codici mensili 6001-6012 una LIPE di quel mese (tabella lipe_periodi). Stesse colonne e stesso ordine di prima.
-- Nessuna parola di cancellazione.
create or replace view public.dichiarazioni_presenti with (security_invoker = true) as
with t as (
  select d.id,
    case when d.sottotipo ilike '%IRAP%' then 'IRAP' when d.sottotipo ilike '%IVA%' then 'IVA' else 'REDDITI' end as tipo,
    regexp_replace(x.testo, '\s+', ' ', 'g') as tx
  from public.documenti d join public.documenti_testo x on x.documento_id = d.id
  where d.sottotipo in ('dichiarazione IRAP (copia dal cassetto fiscale)', 'dichiarazione IVA annuale (copia dal cassetto fiscale)',
                        'dichiarazione Redditi/UNICO società di capitali (copia dal cassetto fiscale)')
)
select tipo,
  coalesce((regexp_match(tx, 'Periodo d.imposta\s*(20[0-9]{2})', 'i'))[1]::int,
           (regexp_match(tx, '(?:MODELLO IVA|SOCIET. DI CAPITALI)\s*(20[0-9]{2})', 'i'))[1]::int - 1) as imposta,
  count(*) as documenti
from t group by 1, 2;
grant select on public.dichiarazioni_presenti to authenticated;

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
      OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0) OR COALESCE(fo.ok, false)) AS dichiarazione_presente,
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
                      OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0) OR COALESCE(fo.ok, false))
                 AND NOT (tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL AND CURRENT_DATE <= tributo_termine_fonte(v.sezione, v.codice, v.anno))
              THEN 'Manca la fonte originaria'::text
            WHEN v.pagato IS NULL THEN 'Manca la quietanza F24'::text
            WHEN NOT COALESCE(ec.tutte, false) THEN 'Manca la riga di estratto conto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato < (v.dovuto - 0.005) THEN 'Pagamento inferiore al dovuto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato > (v.dovuto + 0.005) AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'Pagamento maggiore: controllare il ravvedimento'::text
            WHEN v.stato = 'Pagato in ritardo'::text AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'In ritardo senza ravvedimento registrato'::text
            WHEN v.dovuto IS NULL THEN 'Manca il dovuto'::text
            WHEN NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text
                      OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0) OR COALESCE(fo.ok, false))
              THEN 'Corretto e pagato: dichiarazione non ancora dovuta'::text
            ELSE 'Corretto, controllato e pagato'::text
        END AS esito,
    tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_termine,
    NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text
         OR (tributo_fonte_attesa(v.sezione, v.codice) = 'modello F24 del commercialista' AND COALESCE(v.modelli, 0) > 0) OR COALESCE(fo.ok, false))
      AND tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL AND CURRENT_DATE <= tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_non_ancora_dovuta
   FROM tributi_dovuto_versato v
     LEFT JOIN tributi_fascicoli fa ON fa.sezione = v.sezione AND fa.codice = v.codice AND fa.anno_k = COALESCE(v.anno, 0) AND fa.mese_k = COALESCE(v.mese, 0)
     LEFT JOIN LATERAL ( SELECT CASE tributo_fonte_attesa(v.sezione, v.codice)
          WHEN 'dichiarazione IRAP' THEN EXISTS (SELECT 1 FROM dichiarazioni_presenti dp WHERE dp.tipo = 'IRAP' AND dp.imposta = v.anno)
          WHEN 'dichiarazione REDDITI SC (IRES)' THEN EXISTS (SELECT 1 FROM dichiarazioni_presenti dp WHERE dp.tipo = 'REDDITI' AND dp.imposta = v.anno)
          WHEN 'dichiarazione IVA o liquidazione periodica' THEN EXISTS (SELECT 1 FROM dichiarazioni_presenti dp WHERE dp.tipo = 'IVA' AND dp.imposta = v.anno)
               OR (v.codice ~ '^60(0[1-9]|1[0-2])$' AND EXISTS (SELECT 1 FROM lipe_periodi lp WHERE lp.anno = v.anno AND lp.mese = substr(v.codice, 3)::integer))
          ELSE false END AS ok) fo ON true
     LEFT JOIN LATERAL ( SELECT bool_and((EXISTS ( SELECT 1
                   FROM movimenti_banca m
                  WHERE m.importo = (- (f.totale_debito - f.totale_credito)) AND m.descrizione ~~* (('%DATA INCASSO '::text || to_char(f.data_versamento::timestamp with time zone, 'DD/MM/YYYY'::text)) || '%'::text)))) AS tutte
           FROM f24 f
          WHERE f.protocollo = ANY (v.protocolli)) ec ON true;
alter view public.tributi_fascicolo set (security_invoker = true);
