-- NON ANCORA APPLICATA (in attesa del permesso del titolare sul connettore).
-- Nuove regole di riconoscimento, scritte sui testi dei PDF letti dopo l'11/11 mattina.
-- Dopo l'applicazione: i documenti non riconosciuti si riguardano (guardato_il = null).
create or replace function public.classifica_testo(p_testo text, p_nome text)
returns text language sql immutable set search_path = '' as $$
  select case
    when p_testo is null or length(p_testo) < 30 then null
    when p_testo ~ 'Estratto conto DM\d+ \|' then 'INPS DM10'
    -- tipi trovati nei PDF letti dopo l'11/11 mattina (cedolini, ricevute Entratel, INPS, comunicazioni)
    when p_testo ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO \d|Autorizzazione numerazione unitaria' then 'Personale - cedolini (LUL)'
    when p_testo ~* 'NUMERO GIORNATE CIG' then 'Personale - prospetti paghe'
    when p_testo ~* 'Ricevuta Comunicazione Obbligatoria' then 'Personale - comunicazioni obbligatorie'
    when p_testo ~ '^QR Code valido dal' then 'Personale - presenze'
    when p_testo ~* 'Versamento unificato - F24' then 'F24 - ricevute Entratel'
    when p_testo ~* 'DETTAGLIO TICKET N.*INPS|Invito a regolarizzare|ISTITUTO NAZIONALE della PREVIDENZA SOCIALE ID Trasmissione' then 'INPS - comunicazioni'
    when p_testo ~* 'Regolarit. contributiva' then 'INPS - regolarità contributiva'
    when p_testo ~* 'Comunicazione iva|COMUNICAZIONE ANNUALE DATI IVA' then 'Dichiarazioni fiscali'
    when p_testo ~* 'Gestione Finanziaria Dettaglio movimento' then 'Banca - bonifici e contabili'
    when p_testo ~* 'satispay' then 'POS e pagamenti elettronici'
    -- bonifici disposti, esiti e contabili della banca (prima degli F24: il portale BPM scrive «Pagamenti Deleghe F24» anche sui bonifici)
    when p_testo ~* 'Esiti Pagamenti' and p_testo ~* 'Bonifico' then 'Banca - bonifici e contabili'
    when p_testo ~* 'Dettaglio Esito Pagamento|Elenco Disposizioni Bonifico|notifica bancaria' then 'Banca - bonifici e contabili'
    when p_testo ~* 'Lista Movimenti C/C|Saldo e movimenti C/C|Stampa Estratto Conto' then 'Banca - liste movimenti'
    when p_testo ~* 'MOVIMENTI CONTI ANTICIPI' then 'Banca - conto anticipi'
    -- dichiarazioni e cartelle prima degli F24 e della Camera di Commercio: le citano nel testo
    when p_testo ~* 'SERVIZIO TELEMATICO DI PRESENTAZIONE|Identificativo dichiarazione' then 'Dichiarazioni fiscali'
    when p_testo ~* 'Equitalia|Agenzia delle Entrate.Riscossione|sospensione cartella|portale autenticato AdER' then 'Riscossione e cartelle'
    when p_testo ~* 'F24' and p_testo ~* 'codice tributo|sezione erario|totale versato' then 'F24'
    -- POS e incassi elettronici (prima delle carte: gli estratti POS citano «carte di credito»)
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


update public.documenti set guardato_il = null where tipo = 'da_classificare' and esito_lettura = 'conservato' and categoria is null;
