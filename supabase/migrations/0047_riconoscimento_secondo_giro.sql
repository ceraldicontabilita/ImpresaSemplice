-- Riconoscimento, secondo giro (12/11/2026): regole sulle intestazioni dei gruppi più grandi rimasti senza categoria
-- (bonifici e contabili, pagoPA, multe, CU, comunicazioni INPS, DURC, dilazioni INPS, TFR, riepiloghi paghe,
-- Camera di Commercio, elenchi versamenti del Cassetto fiscale, avvisi AdE, ABC Napoli, PayPal, acquisti online,
-- interessi di mora dei fornitori, sonde del congelatore, auto, schede contabili). Le regole di prima restano uguali.
create or replace function public.classifica_testo(p_testo text, p_nome text)
returns text language sql immutable set search_path = '' as $$
  select case
    when p_testo is null or length(p_testo) < 30 then null
    -- cedolini e prospetti paghe: li tratta il lettore dei cedolini, qui non si toccano
    when p_testo ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO \d|Autorizzazione numerazione unitaria|NUMERO GIORNATE CIG' then null
    -- intestazioni certe (12/11/2026)
    when p_testo ~ '^BONIFICO:?\s+RICEVUTA PER' then 'Banca - bonifici e contabili'
    when p_testo ~ '^DATA \d\d/\d\d/\d{4}\s+RIF\. INTERNO' then 'Banca - bonifici e contabili'
    when p_testo ~ '^DATA \d\d/\d\d/\d{4} UFFICIO SERVIZI VARI' then 'Banca - bonifici e contabili'
    when p_testo ~ '^Bonifico Singolo|^Distinta Stipendi|^COD\. DIPENDENZA DEL C/C' then 'Banca - bonifici e contabili'
    when p_testo ~ '^CBILL - pagoPA|^Da: Partenopay' then 'PagoPA'
    when p_testo ~ '^Filiale \S.{0,40}Finanziamento n\.' then 'Finanziamenti e mutui'
    when left(p_testo, 300) ~ 'COMUNICAZIONE LIQUIDAZIONI' then 'Dichiarazioni fiscali'
    when left(p_testo, 300) ~ 'Dati RIEPILOGATIVI della RICEVUTA' then 'Dichiarazioni fiscali'
    when left(p_testo, 400) ~ 'CERTIFICAZIONE DI CUI ALL.{0,3}ART' then 'Personale - certificazioni uniche'
    when p_testo ~ '^Prospetto riepilogativo elaborazione paghe' then 'Personale - prospetti paghe'
    when p_testo ~ '^FERRANTINI FULVIO STAMPATO IL' and left(p_testo, 400) ~ 'PROSPETTO CONTABILE' then 'Personale - prospetti paghe'
    when left(p_testo, 200) ~ 'Sanzioni\s+Amministrative' then 'Verbali e sanzioni'
    when p_testo ~ '^Avvisi e cartelle \|' then 'Riscossione e cartelle'
    when p_testo ~ '^Sede di NAPOLI \(codice:\d+\)|^SEDE DI NAPOLI\s+VIA ALCIDE DE GASPERI' then 'INPS - comunicazioni'
    when p_testo ~ '^B\d{16} \d{7} [\d.,]+\s+\d{5} \d{5}' then 'F24'
    -- intestazioni certe, secondo giro (12/11/2026)
    when p_testo ~ '^Gestione Finanziaria\s+Dettaglio movimento|^Dettaglio disposizione: Bonifico' then 'Banca - bonifici e contabili'
    when p_testo ~ '^\d\d/\d\d/\d{4}\s+DATA UFFICIO SERVIZI VARI' or left(p_testo, 120) ~ 'COD\. DIPENDENZA DEL C/C' then 'Banca - bonifici e contabili'
    when p_testo ~ '^Da: noreply-checkout@ricevute\.pagopa\.it|^ATTESTAZIONE DI PAGAMENTO|^AVVISO DI PAGAMENTO\s+ENTE CREDITORE' then 'PagoPA'
    when p_testo ~ '^AVVISO DI PAGAMENTO\s+VIOLAZIONE CDS' then 'Verbali e sanzioni'
    when p_testo ~ '^\d{6}/\d{7}\s+Codice fiscale del percipiente' then 'Personale - certificazioni uniche'
    when left(p_testo, 300) ~ 'ISTITUTO NAZIONALE della PREVIDENZA SOCIALE\s+ID Trasmissione' then 'INPS - comunicazioni'
    when p_testo ~ '^Durc On Line' then 'INPS - regolarità contributiva'
    when p_testo ~ '^_{20}' and left(p_testo, 300) ~ 'D I L A Z I O N E' then 'INPS - dilazioni'
    when left(p_testo, 300) ~ 'TABULATO ACCANTONAMENTO TRATTAMENTO DI FINE RAPPORTO' then 'Personale - TFR'
    when p_testo ~ '^R ?I ?E ?P ?I ?L ?O ?G ?O +P ?A ?G ?H ?E' then 'Personale - prospetti paghe'
    when p_testo ~ '^Ricevuta COMUNICA' then 'Camera di Commercio'
    when left(p_testo, 400) ~ 'Versamenti effettuati a partire dal' then 'F24 - elenchi del Cassetto fiscale'
    when p_testo ~ '^Richiesta di assistenza per comunicazioni/avvisi' then 'Avvisi bonari e comunicazioni AdE'
    when p_testo ~ '^ABC Napoli azienda speciale' then 'Utenze'
    when p_testo ~ '^Merchant Account ID: .{0,40}PayPal ID' then 'POS e pagamenti elettronici'
    when p_testo ~ '^Fattura\s+Pagato\s+Numero di riferimento del pagamento' then 'Acquisti online - ricevute'
    when p_testo ~ '^Calcolo Interessi di Mora' then 'Fornitori - solleciti e interessi'
    when p_testo ~ '^Rapporto Sonde' then 'HACCP - temperature'
    when p_testo ~ '^N\. PRA/' or left(p_testo, 200) ~ 'VERBALE DI RESTITUZIONE' then 'Auto e noleggio'
    when left(p_testo, 200) ~ 'SCHEDA CONTABILE dal|^Att\.contabile Impresa ordinaria' then 'Contabilità - schede contabili'
    -- regole di prima
    when p_testo ~ 'Estratto conto DM\d+ \|' then 'INPS DM10'
    when p_testo ~* 'Ricevuta Comunicazione Obbligatoria' then 'Personale - comunicazioni obbligatorie'
    when p_testo ~ '^QR Code valido dal' then 'Personale - presenze'
    when p_testo ~* 'Versamento unificato - F24' then 'F24 - ricevute Entratel'
    when p_testo ~* 'DETTAGLIO TICKET N.*INPS|Invito a regolarizzare|ISTITUTO NAZIONALE della PREVIDENZA SOCIALE ID Trasmissione' then 'INPS - comunicazioni'
    when p_testo ~* 'Regolarit. contributiva' then 'INPS - regolarità contributiva'
    when p_testo ~* 'Comunicazione iva|COMUNICAZIONE ANNUALE DATI IVA' then 'Dichiarazioni fiscali'
    when p_testo ~* 'Gestione Finanziaria Dettaglio movimento' then 'Banca - bonifici e contabili'
    when p_testo ~* 'satispay' then 'POS e pagamenti elettronici'
    when p_testo ~* 'Esiti Pagamenti' and p_testo ~* 'Bonifico' then 'Banca - bonifici e contabili'
    when p_testo ~* 'Dettaglio Esito Pagamento|Elenco Disposizioni Bonifico|notifica bancaria' then 'Banca - bonifici e contabili'
    when p_testo ~* 'Lista Movimenti C/C|Saldo e movimenti C/C|Stampa Estratto Conto' then 'Banca - liste movimenti'
    when p_testo ~* 'MOVIMENTI CONTI ANTICIPI' then 'Banca - conto anticipi'
    when p_testo ~* 'SERVIZIO TELEMATICO DI PRESENTAZIONE|Identificativo dichiarazione' then 'Dichiarazioni fiscali'
    when p_testo ~* 'Equitalia|Agenzia delle Entrate.Riscossione|sospensione cartella|portale autenticato AdER' then 'Riscossione e cartelle'
    when p_testo ~* 'F24' and p_testo ~* 'codice tributo|sezione erario|totale versato' then 'F24'
    when p_testo ~* 'Servizio Esercenti|Worldline|Axepta|POSitivity' then 'POS e pagamenti elettronici'
    when p_testo ~* 'Codice conto commerciante|ID PayPal|SumUp' then 'POS e pagamenti elettronici'
    when p_testo ~ '^Milano, \d{1,2} \w+ \d{4} CERALDI' and p_testo ~* 'nexi' then 'Carte di credito'
    when p_testo ~* 'CARTE DI CREDITO' and p_testo ~ 'BNL' then 'Carte di credito'
    when p_testo ~* 'SERVIZIO CLIENTI NEXI' then 'POS e pagamenti elettronici'
    when p_testo ~* 'Rendiconto al .{0,40}Finanziamento|piano d.ammortamento' then 'Finanziamenti e mutui'
    when p_testo ~* 'Ricevuta email PagoPA' then 'PagoPA'
    when p_testo ~* 'Camera di Commercio' then 'Camera di Commercio'
    when p_testo ~* 'CONTRATTO DI LAVORO|Recesso Rapporto di Lavoro' then 'Personale - contratti'
    when p_testo ~* 'ANTHIRAT CONTROL|Ayvens|ALD Automotive|Europa ?Factor' then 'Fornitori - estratti conto'
    when p_testo ~* 'Posta Certificata' then 'PEC e comunicazioni'
  end
$$;

-- I documenti ancora senza categoria si riguardano con le regole nuove (li riprende il giro «riconosci-documenti»).
update public.documenti set guardato_il = null where tipo = 'da_classificare' and esito_lettura = 'conservato' and categoria is null;
