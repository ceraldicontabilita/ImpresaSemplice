-- 0376: pagina «Avvisi e cartelle» (19/11/2026, richiesta del titolare: «Sì, parti con Avvisi e cartelle»).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- Solo letture: raggruppano in famiglie leggibili i documenti già letti dai PDF (Agenzia delle Entrate-Riscossione, INPS, Agenzia delle Entrate, tributi locali) e portano il link all'originale.
-- Nessun importo viene sommato o corretto: lo stesso atto può essere letto da più documenti (portale, PDF della cartella), per questo la pagina mostra ogni lettura con il suo documento.
create or replace view public.riscossione_elenco with (security_invoker = true) as
select r.*,
  case
    when r.sottotipo in ('cartella_pagamento', 'dettaglio_cartella', 'situazione_debitoria_portale', 'dettaglio_importi_portale', 'indice_raccolta_cartelle', 'lista_documenti_non_pagati', 'comunicazione_preventiva_iscrizione', 'atto_concessionario_locale', 'scheda_avviso_cartella_inps', 'intimazione_pagamento_ufficio') then 'Cartelle e avvisi'
    when r.sottotipo like 'rateizzazione%' or r.sottotipo = 'sospensione_legale' then 'Rateizzazioni'
    when r.sottotipo like 'definizione_agevolata%' or r.sottotipo in ('controllo_documenti_rottamazioni', 'prospetto_calcolo_interessi') then 'Rottamazioni'
    when r.sottotipo in ('accoglimento_rateazione_inps', 'istanza_dilazione_inps', 'piano_dilazione_inps', 'revoca_rateazione_inps', 'avviso_addebito_inps', 'lista_ruoli_inps') then 'INPS: dilazioni e avvisi'
    when r.sottotipo in ('comunicazione_irregolarita', 'comunicazione_sgravio', 'comunicazione_54bis_iva', 'comunicazione_anomalia_liquidazioni_iva', 'richiesta_assistenza_civis', 'elenco_richieste_assistenza', 'informativa_agenzia_entrate', 'attestazione_contributo_fondo_perduto', 'consegna_comunicazione_telematica', 'richiesta_informazioni_ader') then 'Agenzia delle Entrate'
    when r.sottotipo in ('ricorso_tributario', 'sentenza_commissione_tributaria', 'ricevuta_deposito_ricorso', 'invito_contributo_unificato') then 'Ricorsi e sentenze'
    when r.sottotipo in ('ricevuta_pagamento_ader', 'pagamento_cbill_banca') then 'Pagamenti'
    else 'Altro' end as famiglia,
  (select x.drive_id from public.documenti_posizioni x where x.documento_id = r.documento_id order by x.id limit 1) as drive_id
from public.letture_riscossione r;

create or replace view public.tributi_locali_elenco with (security_invoker = true) as
select t.*,
  case
    when t.tributo in ('TARI', 'TARES') then 'TARI e TARES'
    when t.tributo like 'canone occupazione%' then 'COSAP'
    when t.tributo = 'IMU' then 'IMU'
    when t.tributo in ('multa codice della strada', 'refezione scolastica') or t.sottotipo ~ 'pagopa|partenopay|mooney|cbill|accredito|bollettino|mav|ricevuta' then 'Pagamenti PagoPA e multe'
    else 'Altro' end as famiglia,
  (select x.drive_id from public.documenti_posizioni x where x.documento_id = t.documento_id order by x.id limit 1) as drive_id
from public.letture_tributi_locali t;
