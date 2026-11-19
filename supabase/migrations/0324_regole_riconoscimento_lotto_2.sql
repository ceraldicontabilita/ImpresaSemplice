-- 0324: regole del motore di riconoscimento (lotto 2): Personale (comunicazioni obbligatorie, contratti), Auto e noleggio,
-- Copia di cortesia, INPS regolarita contributiva, Ordini e preventivi. 18/11/2026.
-- In piu: parse_data_flex legge anche gli anni a due cifre («14/09/18») e le date inglesi «March 16, 2026».
-- Solo inserimenti di regole e una funzione di lettura delle date. Nessuna parola di cancellazione.

create or replace function public.parse_data_flex(t text) returns date language plpgsql immutable set search_path = '' as $$
declare m text[];
  mesi_it text[] := array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'];
  mesi_en text[] := array['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];
begin
  if t is null then return null; end if;
  m := regexp_match(t, '(\d{4})-(\d{2})-(\d{2})');
  if m is not null then return make_date(m[1]::int, m[2]::int, m[3]::int); end if;
  m := regexp_match(t, '(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})');
  if m is not null then return make_date(m[3]::int, m[2]::int, m[1]::int); end if;
  m := regexp_match(lower(t), '(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]* (\d{1,2}), (\d{4})');
  if m is not null then return make_date(m[3]::int, array_position(mesi_en, m[1]), m[2]::int); end if;
  m := regexp_match(lower(t), '(\d{1,2}) (gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre) (\d{4})');
  if m is not null then return make_date(m[3]::int, array_position(mesi_it, m[2]), m[1]::int); end if;
  m := regexp_match(lower(t), '(\d{1,2}) (jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]* (\d{4})');
  if m is not null then return make_date(m[3]::int, array_position(mesi_en, m[2]), m[1]::int); end if;
  m := regexp_match(t, '(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2})(?!\d)');
  if m is not null then return make_date(2000 + m[3]::int, m[2]::int, m[1]::int); end if;
  return null;
exception when others then return null;
end $$;

insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
select v.* from (values
 -- Personale - comunicazioni obbligatorie
 ('Personale - comunicazioni obbligatorie', 10, $r$Ricevuta Comunicazione Obbligatoria Online Comunicazione Obbligatoria Unificato UniLav$r$,
   'UniLav: ricevuta di comunicazione obbligatoria', $r$Data invio (\d{2}/\d{2}/\d{4})$r$, null, $r$Numero Protocollo (\d+)$r$, null, $r$Codice comunicazione (\d+)$r$),
 ('Personale - comunicazioni obbligatorie', 20, $r$Mod\. C2/storico$r$,
   'scheda storica del lavoratore (Centro per l''impiego, Mod. C2/storico)', $r$lì (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 -- Personale - contratti
 ('Personale - contratti', 10, $r$^Modulo Recesso Rapporto di Lavoro$r$, 'modulo di recesso dal rapporto di lavoro (comunicazione telematica)', null, null, null, null, null),
 ('Personale - contratti', 20, $r$^ ?CONTRATTO DI LAVORO SUBORDINATO A TEMPO DETERMINATO$r$, 'contratto di lavoro a tempo determinato', null, null, null, null, null),
 ('Personale - contratti', 21, $r$^ ?CONTRATTO DI LAVORO SUBORDINATO A TEMPO INDETERMINATO$r$, 'contratto di lavoro a tempo indeterminato', null, null, null, null, null),
 ('Personale - contratti', 22, $r$^CONTRATTO INDIVIDUALE DI LAVORO FULL-TIME A TEMPO INDETERMINATO$r$, 'contratto di lavoro a tempo indeterminato (full-time)', null, null, null, null, null),
 ('Personale - contratti', 23, $r$^ ?MODELLO DI CONTRATTO DI LAVORO SUBORDINATO$r$, 'modello di contratto di lavoro subordinato', null, null, null, null, null),
 ('Personale - contratti', 30, $r$Oggetto: Nuova distribuzione orario di lavoro$r$, 'lettera di variazione dell''orario di lavoro (part-time)', null, null, null, null, null),
 ('Personale - contratti', 40, $r$^PROGETTO FORMATIVO INDIVIDUALE$r$, 'tirocinio: progetto formativo individuale', null, null, $r$Convenzione n\. (\d+)$r$, null, null),
 ('Personale - contratti', 50, $r$BILANCIO ABBREVIATO D.ESERCIZIO Data chiusura esercizio \d{2}/\d{2}/\d{4}$r$, 'bilancio abbreviato (documento della Camera di Commercio)', $r$Data chiusura esercizio (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 -- Auto e noleggio
 ('Auto e noleggio', 10, $r$RICEVUTA DELL.AVVENUTA PRESENTAZIONE VIA TELEMATICA ALL.UFFICIO REGISTRO IMPRESE$r$, 'Registro Imprese: ricevuta di presentazione di una pratica', $r$(\d{2}/\d{2}/\d{4}) RICEVUTA$r$, null, $r$^N\. (PRA/\d+/\d{4}/\w+)$r$, null, null),
 ('Auto e noleggio', 20, $r$VERBALE DI RESTITUZIONE E STATO D.USO$r$, 'noleggio: verbale di restituzione e stato d''uso del veicolo', $r$^DATA E ORA (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 ('Auto e noleggio', 30, $r$^Offerta n° \d+ / \d+ Ragione Sociale$r$, 'noleggio: offerta o proposta di noleggio a lungo termine', $r$Data validità (\d{2}/\d{2}/\d{4})$r$, $r$Canone ([0-9.,]+) €/mese$r$, $r$Offerta n° (\d+ / \d+)$r$, $r$durata (\d+ mesi)$r$, null),
 ('Auto e noleggio', 40, $r$dettaglio dei documenti addebitati tramite RID$r$, 'noleggio: dettaglio dei documenti addebitati (LeasePlan)', $r$Data Valuta (\d{2}/\d{2}/\d{2})$r$, null, $r$Riferimento JDE (\d+)$r$, null, null),
 ('Auto e noleggio', 50, $r$FATTURA NOLEGGIO LUNGO TERMINE$r$, 'noleggio: fattura di noleggio a lungo termine (LeasePlan)', $r$LUNGO TERMINE \d+ (\d{2}/\d{2}/\d{2})$r$, null, $r$LUNGO TERMINE (\d+) \d{2}/\d{2}/\d{2}$r$, null, null),
 ('Auto e noleggio', 60, $r$APPENDICE INTEGRATIVA ALLE CONDIZIONI GENERALI DI NOLEGGIO$r$, 'noleggio: appendice alle condizioni generali (Leasys)', null, null, null, null, null),
 ('Auto e noleggio', 70, $r$ricordiamo la scadenza contrattuale$r$, 'noleggio: avviso di scadenza contrattuale del veicolo', $r$Scadenza: (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 -- Copia di cortesia
 ('Copia di cortesia', 10, $r$Receipt Invoice number \w+ .*Anthropic, PBC$r$, 'ricevuta di pagamento Anthropic (abbonamento)', $r$Date paid (\w+ \d{1,2}, \d{4})$r$, null, $r$Invoice number (\w+)$r$, null, null),
 ('Copia di cortesia', 20, $r$timasascensori\.it$r$, 'fattura (copia di cortesia): manutenzione ascensore', null, null, null, null, null),
 ('Copia di cortesia', 30, $r$^CONTO CLIENTE |Situazione CONTABILE del cliente$r$, 'estratto conto del fornitore (copia di cortesia)', null, null, null, null, null),
 ('Copia di cortesia', 40, $r$^FATTURA nr\. \w+ del \d{2}/\d{2}/\d{4} Data ricezione$r$, 'fattura (copia di cortesia, emessa tramite un soggetto terzo)', $r$^FATTURA nr\. \w+ del (\d{2}/\d{2}/\d{4})$r$, null, $r$^FATTURA nr\. (\w+) del$r$, null, null),
 ('Copia di cortesia', 50, $r$^nr\. FPR \d+/\d+ del \d{2}/\d{2}/\d{4}$r$, 'fattura (copia di cortesia) di un forfettario', $r$^nr\. FPR \d+/\d+ del (\d{2}/\d{2}/\d{4})$r$, null, $r$^nr\. (FPR \d+/\d+)$r$, null, null),
 ('Copia di cortesia', 60, $r$Cedente/prestatore \(fornitore\) Cessionario/committente \(cliente\)$r$, 'fattura (prospetto della fattura elettronica)', null, null, null, null, null),
 ('Copia di cortesia', 70, $r$Scheda contabile Impresa Ordinaria$r$, 'scheda contabile (registro)', null, null, null, null, null),
 -- INPS - regolarita contributiva
 ('INPS - regolarità contributiva', 10, $r$^Regolarità contributiva - \d{2}/\d{4} CERALDI$r$, 'INPS: scheda di regolarità contributiva ricostruita (archivio locale)', null, null, null, $r$^Regolarità contributiva - (\d{2}/\d{4})$r$, null),
 ('INPS - regolarità contributiva', 20, $r$^Durc On Line Numero Protocollo \w+_\d+ .*RISULTA REGOLARE$r$, 'DURC online: regolare', $r$Data richiesta (\d{2}/\d{2}/\d{4})$r$, null, $r$Numero Protocollo (\w+_\d+)$r$, null, $r$Scadenza validità (\d{2}/\d{2}/\d{4})$r$),
 ('INPS - regolarità contributiva', 25, $r$^Durc On Line Numero Protocollo \w+_\d+$r$, 'DURC online', $r$Data richiesta (\d{2}/\d{2}/\d{4})$r$, null, $r$Numero Protocollo (\w+_\d+)$r$, null, $r$Scadenza validità (\d{2}/\d{2}/\d{4})$r$),
 ('INPS - regolarità contributiva', 30, $r$PERMESSO UTILIZZO TEMPORANEO SPAZI EMERGENZA COVID$r$, 'permesso SUAP per l''occupazione temporanea di spazi (emergenza Covid)', null, null, null, null, null),
 ('INPS - regolarità contributiva', 40, $r$^INPS-CPC Situazione Contributiva Azienda$r$, 'INPS: situazione contributiva dell''azienda (Cassetto previdenziale)', null, null, null, null, null),
 ('INPS - regolarità contributiva', 50, $r$Mod\.CILA$r$, 'CILA (Comune di Napoli)', null, null, null, null, null),
 ('INPS - regolarità contributiva', 60, $r$^DICHIARAZIONE DELL.ORGANICO MEDIO ANNUO E DOCUMENTO UNICO DI REGOLARIT$r$, 'DURC: dichiarazione dell''organico medio annuo', null, null, null, null, null),
 ('INPS - regolarità contributiva', 70, $r$^Domanda di occupazione di suolo temporanea$r$, 'domanda di occupazione di suolo temporanea', null, null, null, null, null),
 -- Ordini e preventivi
 ('Ordini e preventivi', 10, $r$DERATTIZZAZIONI - DISINFESTAZIONI - DISINFEZIONI$r$, 'preventivo o ordine: disinfestazione (Anthirat)', null, null, null, null, null),
 ('Ordini e preventivi', 20, $r$CONFERMA D.ORDINE N\. \d+$r$, 'conferma d''ordine', $r$Data dell.ordine : (\d{2}\.\d{2}\.\d{4})$r$, null, $r$CONFERMA D.ORDINE N\. (\d+)$r$, null, null),
 ('Ordini e preventivi', 30, $r$gastrodomus\.it OR\. del \d{2}/\d{2}/\d{4}$r$, 'ordine online (Gastrodomus)', $r$OR\. del (\d{2}/\d{2}/\d{4})$r$, null, $r$#(\w+) -$r$, null, null),
 ('Ordini e preventivi', 40, $r$^MASTER FROST S\.R\.L\..*PREVENTIVO nr\. \d+/\d+ del \d{2}/\d{2}/\d{4}$r$, 'preventivo (Master Frost)', $r$PREVENTIVO nr\. \d+/\d+ del (\d{2}/\d{2}/\d{4})$r$, null, $r$PREVENTIVO nr\. (\d+/\d+)$r$, null, null),
 ('Ordini e preventivi', 50, $r$^Today Service S\.r\.l\..*Preventivo N°$r$, 'preventivo (Today Service)', $r$Preventivo N° \S+ del (\d{2}/\d{2}/\d{4})$r$, null, $r$Preventivo N° (\S+)$r$, null, null),
 ('Ordini e preventivi', 60, $r$^Geat Elevators SRL$r$, 'preventivo o ordine (Geat Elevators, ascensori)', null, null, null, null, null),
 ('Ordini e preventivi', 70, $r$^ORDINE DI ACQUISTO N° Data Ragione sociale$r$, 'ordine di acquisto (modulo)', null, null, null, null, null),
 ('Ordini e preventivi', 80, $r$^Contratto di servizi per Ceraldi Group Srl Gentile Cliente$r$, 'offerta di contratto di servizi', null, null, null, null, null),
 ('Ordini e preventivi', 90, $r$^CLIENTE / CLIENT: CERALDI GROUP S\.R\.L\.$r$, 'preventivo (modulo bilingue)', null, null, null, null, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);
