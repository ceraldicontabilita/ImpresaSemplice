-- 0326: regole del motore di riconoscimento (lotto 3): Acquisti online, Assicurazioni, Autorizzazioni e permessi, Camera di Commercio,
-- Contabilita (registri e schede), Edilizia e lavori, Fatture estere, Lotti - schede tecniche. 18/11/2026.
-- Regola globale per il testo illeggibile (caratteri di controllo). Solo inserimenti. Nessuna parola di cancellazione.

insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, numero_re, periodo_re, extra_re)
select v.* from (values
 -- Acquisti online - ricevute
 ('Acquisti online - ricevute', 10, $r$OpenAI Ireland Limited$r$, 'fattura OpenAI (abbonamento)', $r$Date of issue (\w+ \d{1,2}, \d{4})$r$, $r$Invoice number (\w+)$r$, null, null),
 ('Acquisti online - ricevute', 20, $r$^RIF\. ORDINE n\. \S+ ORDINE ID:$r$, 'ordine online (conferma)', $r$DATA ORDINE: (\d{2}/\d{2}/\d{4})$r$, $r$RIF\. ORDINE n\. (\S+)$r$, null, null),
 ('Acquisti online - ricevute', 30, $r$^Fattura Pagato Numero di riferimento del pagamento$r$, 'fattura di un acquisto online (marketplace)', null, $r$riferimento del pagamento (\w+)$r$, null, null),
 ('Acquisti online - ricevute', 40, $r$DISTINTA D.ACQUISTO$r$, 'distinta d''acquisto online', $r$^(\d{2}/\d{2}/\d{4})$r$, $r$DISTINTA D.ACQUISTO \d{2}/\d{2}/\d{4} #(\w+)$r$, null, null),
 ('Acquisti online - ricevute', 50, $r$^Conferma dell.ordine #\d+$r$, 'conferma d''ordine online', null, $r$^Conferma dell.ordine #(\d+)$r$, null, null),
 ('Acquisti online - ricevute', 60, $r$SOSTA LUNGA|DETTAGLI PRENOTAZIONE NUMERO|Numero targa$r$, 'prenotazione di un parcheggio (ricevuta)', null, null, null, null),
 ('Acquisti online - ricevute', 70, $r$Fattura Numero fattura \w+ Data di emissione$r$, 'fattura di un servizio digitale', null, $r$Numero fattura (\w+)$r$, null, null),
 ('Acquisti online - ricevute', 900, $r$(?i)ordine|fattura|acquisto|prenotazione|consegna$r$, 'ricevuta o conferma di un acquisto online', null, null, null, null),
 -- Assicurazioni
 ('Assicurazioni', 10, $r$^APPENDICE$r$, 'assicurazione: appendice alla polizza', null, $r$PROPOSTA N\. (\d+)$r$, null, null),
 ('Assicurazioni', 20, $r$Scheda Riepilogativa \(mod\. DCOM\)$r$, 'assicurazione: scheda riepilogativa della polizza', null, $r$Polizza n\. (\d+)$r$, null, null),
 ('Assicurazioni', 30, $r$Elenco delle regole di comportamento del distributore$r$, 'assicurazione: regole di comportamento del distributore (IVASS)', null, null, null, null),
 ('Assicurazioni', 40, $r$^Genertel spa$r$, 'assicurazione: documento Genertel', null, null, null, null),
 ('Assicurazioni', 50, $r$Logo Zurich|ZIE_\d+|Zurich$r$, 'assicurazione: documento Zurich', null, null, null, null),
 ('Assicurazioni', 60, $r$BERNINI|Generali Italia|generali\.com$r$, 'assicurazione: documento Generali (agenzia di Napoli Bernini)', null, $r$Polizza n\. (\d+)$r$, null, null),
 ('Assicurazioni', 900, $r$(?i)polizza|assicura|sinistro|premio$r$, 'assicurazione: documento della polizza', null, $r$Polizza n\. (\d+)$r$, null, null),
 -- Autorizzazioni e permessi
 ('Autorizzazioni e permessi', 10, $r$Distinta del modello di rie$r$, 'SUAP: distinta del modello di riepilogo', null, null, null, null),
 ('Autorizzazioni e permessi', 20, $r$Relazione Tecnica Descrittiva$r$, 'relazione tecnica (pratica edilizia o autorizzazione)', null, null, null, null),
 ('Autorizzazioni e permessi', 30, $r$Sportello Unico per le Attivita. Produttive Ricevuta$r$, 'SUAP: ricevuta di presentazione', null, null, null, null),
 ('Autorizzazioni e permessi', 40, $r$Permesso temporaneo di occupazione di suolo$r$, 'permesso temporaneo di occupazione di suolo (Comune di Napoli)', null, null, null, null),
 ('Autorizzazioni e permessi', 50, $r$^SIAE .*OGGETTO: Diritti Connessi$r$, 'SIAE: richiesta di diritti connessi (musica)', null, null, null, null),
 ('Autorizzazioni e permessi', 60, $r$suap@pec$r$, 'PEC dello SUAP (stampa)', null, null, null, null),
 ('Autorizzazioni e permessi', 70, $r$Allegato A Programma 100|DICHIARAZIONE SOSTITUTIVA DELL.ATTO DI NOTORIET$r$, 'dichiarazione sostitutiva (programma 100)', null, null, null, null),
 ('Autorizzazioni e permessi', 80, $r$Rilascio concessione quadrimestrale per occupazione di suolo$r$, 'domanda di concessione per l''occupazione di suolo', null, null, null, null),
 ('Autorizzazioni e permessi', 90, $r$ID PRATICA: \d+-\d+-\d+ richiesta adempimenti$r$, 'SUAP: richiesta di adempimenti (pratica)', null, $r$ID PRATICA: (\S+)$r$, null, null),
 ('Autorizzazioni e permessi', 900, $r$(?i)suap|sportello unico|comune di napoli|autorizzazione|permesso$r$, 'pratica o comunicazione SUAP o del Comune', null, null, null, null),
 -- Camera di Commercio
 ('Camera di Commercio', 10, $r$BILANCIO ABBREVIATO D.ESERCIZIO Data chiusura esercizio$r$, 'bilancio abbreviato d''esercizio', $r$Data chiusura esercizio (\d{2}/\d{2}/\d{4})$r$, null, null, null),
 ('Camera di Commercio', 20, $r$RICEVUTA DI ACCETTAZIONE DI COMUNICAZIONE UNICA$r$, 'ComUnica: ricevuta di accettazione della comunicazione unica', $r$Stampata il: (\d{2}/\d{2}/\d{4})$r$, null, null, null),
 ('Camera di Commercio', 30, $r$DISTINTA BOLLO VIRTUALE$r$, 'distinta di bollo virtuale (Registro Imprese)', null, $r$Pratica (\w+)$r$, null, null),
 ('Camera di Commercio', 40, $r$Comunicazione unica per la nascita d.impresa$r$, 'ComUnica: comunicazione unica (nascita d''impresa)', null, null, null, null),
 ('Camera di Commercio', 50, $r$Procedimento Autorizzazione per occupazione di suolo pubblico$r$, 'domanda di occupazione di suolo pubblico (SUAP)', null, $r$Pratica n° (\S+)$r$, null, null),
 ('Camera di Commercio', 60, $r$Bilancio di esercizio al \d{2}-\d{2}-\d{4}$r$, 'bilancio d''esercizio (prospetto)', $r$Bilancio di esercizio al (\d{2}-\d{2}-\d{4})$r$, null, null, null),
 ('Camera di Commercio', 70, $r$XBRLCOMPILER$r$, 'bilancio in formato XBRL', null, null, null, null),
 ('Camera di Commercio', 80, $r$RICEVUTA DELL.AVVENUTA PRESENTAZIONE VIA TELEMATICA ALL.UFFICIO REGISTRO IMPRESE$r$, 'Registro Imprese: ricevuta di presentazione di una pratica', $r$(\d{2}/\d{2}/\d{4}) RICEVUTA$r$, $r$^N\. (PRA/\d+/\d{4}/\w+)$r$, null, null),
 ('Camera di Commercio', 90, $r$UFFICIO REGISTRO DELLE IMPRESE - Modello di dichiaraz$r$, 'Registro Imprese: modello di dichiarazione', $r$^PROT\. N\. \d+ (\d{2}/\d{2}/\d{4})$r$, $r$^PROT\. N\. (\d+)$r$, null, null),
 ('Camera di Commercio', 900, $r$(?i)registro (delle )?imprese|camera di commercio|CCIAA$r$, 'documento del Registro Imprese o della Camera di Commercio', null, null, null, null),
 -- Contabilita - registri
 ('Contabilità - registri', 10, $r$^REGISTRO DEI CORRISPETTIVI|PRIMA NOTA DEI CORRISPETTIVI$r$, 'registro dei corrispettivi', null, null, null, null),
 ('Contabilità - registri', 20, $r$^R E G I S T R O D E G L I A C Q U I S T I$r$, 'registro IVA degli acquisti', null, null, $r$A C Q U I S T I ([A-Z]+ \d{4})$r$, null),
 ('Contabilità - registri', 30, $r$^REGISTRO CORRISPETTIVI ANNO \d{4}$r$, 'registro dei corrispettivi', null, null, $r$ANNO (\d{4} [A-Z]+)$r$, null),
 ('Contabilità - registri', 40, $r$PRIMA NOTA CASSA Periodo:$r$, 'prima nota cassa', null, null, $r$Periodo: (\w+ \d{4})$r$, null),
 ('Contabilità - registri', 50, $r$^Pag\. 1 Azienda --> CERALDI GROUP SRL$r$, 'registro IVA (stampa del gestionale contabile)', null, null, null, null),
 ('Contabilità - registri', 900, $r$(?i)registro|corrispettivi|prima nota$r$, 'registro contabile', null, null, null, null),
 -- Contabilita - schede contabili
 ('Contabilità - schede contabili', 10, $r$SCHEDA CONTABILE dal \d{2}/\d{2}/\d{2} al \d{2}/\d{2}/\d{2}$r$, 'scheda contabile (conto del partitario)', null, null, $r$SCHEDA CONTABILE (dal \d{2}/\d{2}/\d{2} al \d{2}/\d{2}/\d{2})$r$, null),
 ('Contabilità - schede contabili', 20, $r$Scheda contabile Impresa Ordinaria \d{4}$r$, 'scheda contabile (impresa ordinaria)', null, null, $r$Scheda contabile Impresa Ordinaria (\d{4})$r$, null),
 ('Contabilità - schede contabili', 30, $r$BILANCIO 4 SEZIONI$r$, 'bilancio di verifica a quattro sezioni', $r$Data di stampa (\d{2}/\d{2}/\d{4})$r$, null, null, null),
 ('Contabilità - schede contabili', 40, $r$^Numilia - Entrate/Uscite$r$, 'Numilia: prima nota di entrate e uscite (esportazione)', $r$Data Esportazione: (\d{2}-\d{2}-\d{4})$r$, null, null, null),
 ('Contabilità - schede contabili', 50, $r$P A R T I T A R I O|PARTITARIO dal$r$, 'partitario (stampa dei conti)', null, null, $r$PARTITARIO (dal \d{2}/\d{2}/\d{2} al \d{2}/\d{2}/\d{2})$r$, null),
 ('Contabilità - schede contabili', 60, $r$Stampa fornitori movimentati$r$, 'stampa dei fornitori movimentati', $r$Data di stampa (\d{1,2}/\d{2}/\d{4})$r$, null, null, null),
 ('Contabilità - schede contabili', 900, $r$(?i)scheda contabile|partitario|bilancio|situazi|conto$r$, 'stampa contabile del gestionale', null, null, null, null),
 -- Edilizia e lavori
 ('Edilizia e lavori', 10, $r$^arch\. ROSA SPINIELLO$r$, 'documento dello studio di architettura', null, null, null, null),
 ('Edilizia e lavori', 20, $r$^CONDOMINIO:$r$, 'condominio: documento dell''amministratore', null, null, null, null),
 ('Edilizia e lavori', 30, $r$DICHIARAZIONE SOSTITUTIVA DELL.ATTO DI NOTORIET$r$, 'dichiarazione sostitutiva dell''atto di notorietà', null, null, null, null),
 ('Edilizia e lavori', 40, $r$^Comunicazione fine lavori$r$, 'comunicazione di fine lavori', null, $r$Comunicazione fine lavori (\S+)$r$, null, null),
 ('Edilizia e lavori', 50, $r$^CONFERIMENTO INCARICO PROFESSIONALE$r$, 'conferimento di incarico professionale', null, null, null, null),
 ('Edilizia e lavori', 60, $r$^DICHIARAZIONE DI INIZIO LAVORI$r$, 'dichiarazione di inizio lavori', null, null, null, null),
 ('Edilizia e lavori', 70, $r$INCARICO PER LA SOTTOSCRIZIONE DIGITALE E LA PRESENTAZIONE TELEMATICA$r$, 'incarico per la presentazione telematica allo SUAP', null, null, null, null),
 ('Edilizia e lavori', 80, $r$DICHIARAZIONE DI PAGAMENTO \(legge regionale$r$, 'dichiarazione di pagamento (sportello unico edilizia)', null, null, null, null),
 ('Edilizia e lavori', 90, $r$PIANO TERRA$r$, 'planimetria con misure (testo OCR)', null, null, null, null),
 ('Edilizia e lavori', 900, $r$(?i)lavori|edilizi|cantiere|architett|ing\.|comune di napoli|catast|NCEU$r$, 'documento di lavori o pratiche edilizie', null, null, null, null),
 -- Fatture estere
 ('Fatture estere', 10, $r$Invoice Invoice number \w+ Date of issue .*Anthropic, PBC$r$, 'fattura estera Anthropic (abbonamento)', $r$Date of issue (\w+ \d{1,2}, \d{4})$r$, $r$Invoice number (\w+)$r$, null, null),
 ('Fatture estere', 20, $r$Invoice Invoice number \w+ Date of issue .*OpenAI Ireland Limited$r$, 'fattura estera OpenAI (abbonamento)', $r$Date of issue (\w+ \d{1,2}, \d{4})$r$, $r$Invoice number (\w+)$r$, null, null),
 ('Fatture estere', 30, $r$Invoice Invoice number \w+ Date of issue .*Replit$r$, 'fattura estera Replit (abbonamento)', $r$Date of issue (\w+ \d{1,2}, \d{4})$r$, $r$Invoice number (\w+)$r$, null, null),
 ('Fatture estere', 40, $r$^GGM Gastro International GmbH$r$, 'fattura estera GGM Gastro International', null, null, null, null),
 ('Fatture estere', 50, $r$FATURE TATIMORE SHITJE SALES INVOICE$r$, 'fattura estera (Albania)', $r$faturës: (\d{2}-\d{2}-\d{4})$r$, null, null, null),
 ('Fatture estere', 60, $r$Fattura LampadaDiretta\.it Fattura N°: \d+$r$, 'fattura LampadaDiretta.it (FatturaPA)', $r$Data: (\d{1,2}\.\d{1,2}\.\d{4})$r$, $r$Fattura N°: (\d+)$r$, null, null),
 ('Fatture estere', 70, $r$National Pen|ALEXI SRL$r$, 'fattura National Pen (rappresentante fiscale)', null, null, null, null),
 ('Fatture estere', 900, $r$(?i)invoice|fattura|factura|facture$r$, 'fattura di un fornitore estero', null, null, null, null),
 -- Lotti - schede tecniche
 ('Lotti - schede tecniche', 10, $r$(?i)scheda tecnic|caratterisitche tecniche|prodotto ottenuto con materie prime|ingredienti|allergen|valori nutrizional|shelf life|modalità di conservazione$r$, 'scheda tecnica di un prodotto', null, null, null, $r$Codice EAN: (\d+)$r$),
 ('Lotti - schede tecniche', 900, $r$VANDEMOORTELE|CSM Bakery|PRE GEL|Pregel|FB s\.r\.l\.|I\.F\.S\. & Partners$r$, 'scheda tecnica di un prodotto (fornitore)', null, null, null, null),
 -- globale: testo illeggibile
 ('*', 990, $r$^.{0,10}[\u0001-\u0008\u000e-\u001f]$r$, 'testo illeggibile (da leggere come immagine)', null, null, null, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, numero_re, periodo_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);
