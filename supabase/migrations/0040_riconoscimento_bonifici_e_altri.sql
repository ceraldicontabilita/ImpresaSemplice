-- Riconoscimento: regole nuove scritte sulle intestazioni dei 6.587 documenti ancora senza categoria (censimento del
-- 12/11/2026). Ogni regola guarda l'inizio del testo, non una parola qualunque: bonifici e contabili della banca,
-- pagoPA, mutui, liquidazioni IVA, ricevute delle dichiarazioni, certificazioni uniche, prospetti paghe, sanzioni
-- amministrative, comunicazioni INPS, F24 pagati dalla banca. Le regole di prima restano uguali, dopo le nuove.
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
