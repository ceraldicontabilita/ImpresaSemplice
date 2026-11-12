-- Terzo giro di riconoscimento, confermato dal titolare il 12/11/2026 («ok» alla tabella dei gruppi):
-- costo del personale ed elenco netti, registri IVA e clienti, F23, bollette (ABC Napoli, luce), rateazioni e diffide
-- INPS, schede tecniche dei prodotti (per Lotti), offerte di noleggio, fatture MongoDB, credito d'imposta POS,
-- bollettini postali, 730 dei dipendenti. I documenti di Michele Ceraldi vanno in «File personali/Michele Ceraldi»
-- (regola nuova nella vista: «File personali - X» → «File personali/X»). Le fatture stampate dall'XML si trattano come
-- copie di cortesia: in «Copie da eliminare» solo se l'XML è già letto, altrimenti «CORTESIA SENZA XML».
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
    -- terzo giro, confermato dal titolare (12/11/2026)
    when p_testo ~ '^_{20}' and left(p_testo, 400) ~ 'C O S T O D E L P E R S O N A L' then 'Personale - prospetti paghe'
    when p_nome ~* 'elenco netti' and left(p_testo, 300) ~ 'Beneficiario' then 'Personale - prospetti paghe'
    when p_testo ~ '^R E G I S T R O D E G L I|^Pag\. \d+\s+Azienda --> CERALDI GROUP' then 'Contabilità - registri'
    when left(p_testo, 400) ~ 'AGENZIA DELLE ENTRATE Mod\. F23' then 'F24'
    when p_testo ~ '^SERVIZIO CLIENTI dal lunedì al venerdì' and left(p_testo, 300) ~ 'ABC Napoli' then 'Utenze'
    when p_testo ~ '^Pagina \d+\s+Servizio di Maggior Tutela' then 'Utenze'
    when p_testo ~ '^Rif: INPS\.' and left(p_testo, 500) ~* 'rateazione' then 'INPS - dilazioni'
    when p_testo ~ '^DOMANDA E ATTO DI IMPEGNO PER IL PAGAMENTO DILAZIONATO' then 'INPS - dilazioni'
    when left(p_testo, 200) ~ 'DIFFIDA AZIENDE DM' then 'INPS - comunicazioni'
    when p_testo ~ '^SCHEDA TECNICA\s+Cod\. articolo' then 'Lotti - schede tecniche'
    when p_testo ~ '^Offerta n° \d+' and left(p_testo, 600) ~* 'noleggio' then 'Auto e noleggio'
    when p_testo ~ '^MongoDB Limited' then 'Fatture estere'
    when left(p_testo, 200) ~ 'CredImpPos' then 'POS e pagamenti elettronici'
    when p_testo ~ '^Bollettino Postale\s+Dati ordinante' then 'Banca - bonifici e contabili'
    when p_testo ~ '^DICHIARAZIONE IMPOSTA SUL REDDITO DELLE PERSONE FISICHE' then 'Personale - dichiarazioni dei dipendenti'
    -- documenti di Michele Ceraldi (familiare): file personali
    when left(p_testo, 600) ~ 'COMMITTENTE: CERALDI MICHELE|^Comune di MONDRAGONE' then 'File personali - Michele Ceraldi'
    when left(p_testo, 400) ~ 'Visura (storica )?per immobile' then 'File personali - Michele Ceraldi'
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


create or replace view public.drive_da_spostare as
with azienda as (
  select codice_fiscale as cf from public.f24 where fonte like 'quietanza%' and codice_fiscale is not null
  group by codice_fiscale order by count(*) desc limit 1
), f as (
  select 'xml'::text as coda, drive_id, nome, esito, tentativi_spostamento, spostato_il, spostato_in, titolo
  from public.drive_file where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf'::text, x.drive_id, x.nome, x.esito, x.tentativi_spostamento, x.spostato_il, x.spostato_in, x.titolo
  from public.drive_pdf x
  where x.stato = 'fatto' and x.tentativi_spostamento < 3
    and (x.spostato_il is null or x.titolo is not null
         or x.drive_id in (select p.drive_id from public.documenti_posizioni p join public.documenti doc on doc.id = p.documento_id
                           where doc.esito_lettura = 'conservato' and public.titolo_anomalia(doc.motivo) is not null))
), d as (
  select f.coda, f.drive_id, f.nome, f.esito, f.tentativi_spostamento, f.spostato_il, f.spostato_in, f.titolo as titolo_messo,
         doc.id as documento_id, doc.tipo, doc.esito_lettura, doc.categoria, doc.anno_riferimento, doc.motivo,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale,
         case when doc.esito_lettura = 'conservato' then public.titolo_anomalia(doc.motivo) end as anomalia
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
), dest as (
  select d.coda, d.drive_id, d.nome, d.documento_id, d.tentativi_spostamento, d.spostato_il,
    case
      when d.spostato_il is not null then d.spostato_in   -- già al suo posto: resta lì, cambia solo il nome
      when d.esito = any (array['copia', 'gia_presente']) or not d.originale then 'Copie da eliminare/Copie identiche'
      when d.esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
      -- da eliminare per decisione del titolare (12/11/2026): file metadato delle fatture e copie di cortesia già lette come XML
      when d.esito_lettura = 'conservato' and d.motivo ~ 'tipo: (metadatiFattura|FileMetadati)\)' then 'Copie da eliminare/File metadato'
      when d.esito_lettura = 'conservato' and d.categoria = 'Copia di cortesia' then 'Copie da eliminare/Fatture di cortesia'
      -- regola generale: una categoria «Da eliminare - X» porta il file in «Copie da eliminare/X»
      when d.esito_lettura = 'conservato' and d.categoria like 'Da eliminare - %' then 'Copie da eliminare/' || substr(d.categoria, 16)
      -- documenti di familiari: una categoria «File personali - X» porta il file in «File personali/X»
      when d.esito_lettura = 'conservato' and d.categoria like 'File personali - %' then 'File personali/' || substr(d.categoria, 18)
      when d.esito_lettura = 'letto' and d.tipo = 'fattura_xml' then (
        select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::integer
        from public.fatture fa where fa.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'corrispettivo_xml' then (
        select 'Corrispettivi/' || extract(year from c.data)::integer from public.corrispettivi c where c.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'estratto_conto' then (
        select (('Estratti conto/' || min(co.banca)) || ' ') || right(min(co.iban), 4)
        from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'f24' and d.categoria = 'F24 - modelli'
           and not exists (select 1 from public.f24_modelli m where m.documento_id = d.documento_id and m.codice_fiscale = (select cf from azienda)) then
        'File personali/F24 modelli/' || coalesce(d.anno_riferimento::text, 'senza anno')
      when d.esito_lettura = 'letto' and d.tipo = 'f24' and d.categoria = 'F24 - modelli' then
        'F24/Modelli/' || coalesce(d.anno_riferimento::text, 'senza anno')
      -- quietanze e copie di sportello di altri contribuenti (familiari): file personali
      when d.esito_lettura = 'letto' and d.tipo = 'f24'
           and exists (select 1 from public.f24 x where x.documento_id = d.documento_id and x.codice_fiscale <> (select cf from azienda)) then (
        select 'File personali/F24 quietanze/' || extract(year from min(x.data_versamento))::integer from public.f24 x where x.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'f24' then (
        select 'F24/' || extract(year from min(x.data_versamento))::integer from public.f24 x where x.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'cedolino' then (
        select 'Personale/Cedolini/' || min(c.anno) from public.cedolini c where c.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'dichiarazione_770' then 'Dichiarazioni/770/' || d.anno_riferimento
      when d.tipo = 'cedolino_pregresso' then 'Copie da eliminare/Cedolini precedenti al 2023'
      when d.esito_lettura = 'conservato' and d.tipo = 'estratto_conto' then 'Conservati da classificare/Estratti che non quadrano'
      when d.esito_lettura = 'conservato' and d.tipo = 'corrispettivo_xml' then 'Conservati da classificare/Corrispettivi non letti'
      when d.esito_lettura = 'conservato' and d.coda = 'xml' then 'Conservati da classificare/XML'
      when d.esito_lettura = 'conservato' and d.categoria = 'altro' then 'Conservati da classificare/PDF'
      when d.esito_lettura = 'conservato' and d.categoria is not null then ('Documenti/' || d.categoria) || coalesce('/' || d.anno_riferimento, '')
      else null
    end as destinazione,
    -- nome che il file deve avere: con il motivo davanti se non è stato letto, altrimenti il suo nome
    case when d.coda = 'pdf' and d.originale and not (d.esito = any (array['copia', 'gia_presente']))
              and coalesce(d.anomalia || ' - ', '') || d.nome <> coalesce(d.titolo_messo, d.nome)
         then coalesce(d.anomalia || ' - ', '') || d.nome end as titolo
  from d
)
select coda, drive_id, nome, documento_id, destinazione, tentativi_spostamento, titolo
from dest
where (spostato_il is null and destinazione is not null) or titolo is not null;

create or replace function public.riconosci_cortesia() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  with c as (
    select d.id, exists (select 1 from public.documenti f where f.tipo = 'fattura_xml' and f.esito_lettura = 'letto'
                         and f.nome_file = substring(d.nome_file from '^(.+?\.xml(?:\.p7m)?)')) as xml_letto
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.esito_lettura = 'conservato' and d.tipo = 'da_classificare'
      and (d.categoria is null or d.categoria = 'Fatture - copie di cortesia senza XML')
      and (d.motivo like 'conservato con testo%' or d.motivo like 'copia di cortesia:%')
      and (left(t.testo, 8000) ~* 'copia analogica|(fattura|copia) di cortesia|privo di valenza fiscale'
           -- fatture stampate dall'XML (foglio di stile del Sistema di Interscambio)
           or t.testo ~ '^Cedente/prestatore \(fornitore\)\s+Cessionario/committente|^FATTURA ELETTRONICA\s+Versione FP')
  ), u as (
    update public.documenti d set
      categoria = case when c.xml_letto then 'Copia di cortesia' else 'Fatture - copie di cortesia senza XML' end,
      motivo = case when c.xml_letto then 'copia di cortesia: la fattura XML è già letta, da eliminare' else 'copia di cortesia: fattura XML non trovata nel gestionale' end
    from c where c.id = d.id and d.categoria is distinct from (case when c.xml_letto then 'Copia di cortesia' else 'Fatture - copie di cortesia senza XML' end)
    returning d.id
  )
  select count(*) into n from u;
  -- scansioni senza testo (immagini trasformate in PDF): da eliminare per decisione del titolare (12/11/2026)
  update public.documenti set categoria = 'Da eliminare - Scansioni senza testo'
  where esito_lettura = 'conservato' and tipo = 'da_classificare' and motivo like 'PDF senza testo%'
    and categoria is distinct from 'Da eliminare - Scansioni senza testo';
  -- i file già messi altrove tornano da spostare
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p join public.documenti d on d.id = p.documento_id
  where p.drive_id = f.drive_id and (d.categoria = 'Copia di cortesia' or d.categoria like 'Da eliminare - %')
    and f.spostato_il is not null and f.spostato_in not like 'Copie da eliminare/%';
  return n;
end $$;

select public.riconosci_cortesia();
-- I documenti ancora senza categoria si riguardano con le regole nuove (li riprende il giro «riconosci-documenti»).
update public.documenti set guardato_il = null where tipo = 'da_classificare' and esito_lettura = 'conservato' and categoria is null;
