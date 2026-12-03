# Personale, cedolini e paghe

[Regole comuni](../AGENT_RULES.md)

## Anagrafica e accessi
- L'anagrafica canonica delle persone è una sola: `hr.app_dipendenti`. Non si crea una seconda anagrafica.
- Stati: `attivo`, `cessato`. Lotti legge una proiezione; l'ERP collega il pagamento.
- Cedolini, bonifici, prove e documenti personali risalgono sempre all'anagrafica canonica.
- Un importo o un cognome uguale non prova l'identità. Il nome normalizzato trova candidati, non dimostra nulla. Unica eccezione, i bonifici (titolare 06/11/2026): nome e cognome completi o codice fiscale di un collaboratore nella causale provano l'identità (vedi «Stipendio: pagamento e prova»).
- Casi incerti restano `DA_VERIFICARE` (`TO_VERIFY`). Mai fusioni automatiche. Il merge rifiuta CF assente o diverso e cedolini sovrapposti.
- Il predicato comune `e_in_forza` decide chi è operativo (turni, onomastici). Chi ha una fine rapporto documentata precedente a oggi non è in forza. Le revoche non valgono come cessazioni.
- Visibilità (`hr_hidden`) e "non in forza manuale" sono flag amministrativi distinti. Non filtrano cedolini, pagamenti o prove. Ogni modifica è reversibile e conserva prima e dopo.
- Profili HR inattivi senza identità certa restano inattivi. Il titolare riceve l'elenco completo e indica lui chi sono: si sistemano uno per uno, solo dopo la sua indicazione.
- Un solo PIN personale per persona. Il PIN personale HR identifica il dipendente e non apre sessioni amministrative.
- Un solo PIN amministratore centrale per Gestionale, HR, Lotti, Menu e B&B. Entrando da B&B o Lotti si usa il login del Gestionale, con ritorno alla sezione richiesta. Niente login admin paralleli.
- Del PIN si controlla solo la presenza: non si legge, non si espone, non si sostituisce quello esistente. Non si assegnano credenziali a identità ambigue né si riattivano rapporti cessati.

## Rapporti di lavoro: comunicazioni obbligatorie e periodi (titolare 06/11/2026)
- Lettore unico delle ricevute UNILAV «CO Campania» («Comunicazione Obbligatoria Unificato UniLav», tipo `comunicazione_unilav`, `administrative_document_parser.parse_unilav`) e del «Modulo Recesso Rapporto di Lavoro» (`dimissioni_telematiche`, `parse_dimissioni`). Si riconoscono dal contenuto. Dall'UNILAV si leggono codice fiscale del lavoratore (Sezione 2), codice fiscale del datore (Sezione 1), Codice comunicazione, Data invio e l'evento: «Inizio» (Data inizio, Data fine se a termine, Tipologia contrattuale, Ore settimanali medie, Qualifica), «Proroga» (Data fine proroga e Data inizio del rapporto prorogato nella sottosezione), «Trasformazione», «Cessazione». Dal recesso: codice fiscale del lavoratore e del datore, Data Inizio del rapporto, Data Decorrenza, Tipo Comunicazione, Codice Identificativo Modulo.
- Il datore scritto nel documento deve essere la società (`FISCAL_COMPANY_ID`, 04523831214); altrimenti l'evento non si applica. Un dato necessario mancante, un Tipo comunicazione non letto o diverso da «01» (rettifica, annullamento) o più eventi nella stessa ricevuta restano «da verificare» e non aprono né chiudono periodi.
- Il collaboratore si abbina solo dal codice fiscale scritto nel documento, mai dal nome del file o dall'oggetto della mail (il file «CO Campania proroga.pdf» della mail «UNILAV PROROGA + ASSUNZIONE …» era la proroga di un'altra lavoratrice). Senza una sola scheda HR con quel codice l'evento non si scrive.
- UNILAV e documenti di cessazione alimentano una sola cronologia del rapporto di lavoro, conservando fonte, date efficaci e rettifiche.
- L'assunzione apre un periodo. La proroga sposta la fine dello stesso rapporto. Le dimissioni chiudono il periodo il giorno prima della decorrenza. La data di cessazione UNILAV indica l'ultimo giorno. Una riassunzione dopo un intervallo apre un nuovo periodo.
- Cedolino dovuto: un mese senza alcun giorno di rapporto non è «mancante» ma «Cedolino non dovuto: non in forza», con il link alla comunicazione che lo prova. Un mese coperto anche in parte (per esempio assunzione il 13/12) è dovuto. Vale nel fascicolo (MiniHR) e nella posizione del collaboratore (`posizione_dipendente.mesi_non_dovuti`).
- La storia lavorativa delimita i mesi in cui si attendono cedolini. Le comunicazioni documentate prevalgono sugli altri indizi. Il dato senza prova resta da verificare.
  - mese fuori da ogni periodo: «Rapporto non attivo», nessun dovuto, nessun cedolino mancante, nessun avviso;
  - pagamento in un mese fuori rapporto: resta visibile come «pagamento fuori rapporto: da verificare» e non crea un dovuto;
  - mese dentro un periodo senza cedolino emesso: «Non documentato», mai «0,00 €»; il saldo progressivo è «provvisorio».
- Per i rapporti di lavoro si verificano gli originali da consulente e PEC e la vista `rapporto_eventi`. Le comunicazioni storiche e i documenti già associati si rileggono attraverso il flusso documentale esistente.

## Automatismi HR e modalità "solo archivio PDF"
- Le decisioni di attivazione degli automatismi HR si verificano nella configurazione operativa e nella documentazione del flusso corrente.
- A modalità spenta funzionano, con le regole di questo capitolo: lettura dei cedolini, Saldi paghe, partitario e avvisi stipendi. Il TFR resta letto dal cedolino e non calcolato. Il gestionale non dispone pagamenti.
- Finché la modalità è attiva nel database, gli altri writer finanziari HR restano bloccati. Restano ammessi, solo per l'amministratore autenticato:
  - consultazione di documenti, partitario e saldi;
  - pagamenti manuali (`/api/minihr/employees/{UUID}/payments`);
  - restituzioni manuali (`/api/minihr/employees/{UUID}/refunds`).
- La modalità non cancella movimenti bancari reali né dati fiscali.
- Nel pannello ERP l'amministratore apre sempre paghe e fascicolo. Il fascicolo MiniHR legge i dati contabili e non li modifica.
- Il backup dei valori precedenti non si copia nel repository e non si espone alle API. Lo script di attivazione non si riesegue come migrazione generica.
- Originali, prove private e dati personali restano nelle fonti con accesso autorizzato. Il registro HR conserva collegamenti, metadati e audit.

## Cedolini: lettura
- Saldi paghe e partitario si aggiornano dai depositi canonici HR dopo ogni acquisizione validata, mostrando fonte e versione. Una nuova anagrafica univoca entra secondo il perimetro documentato anche senza busta, con importi non disponibili. La base revisionata conserva identità, esclusioni, conferme, quote manuali e convenzioni di apertura; una rettifica sostituisce una busta solo con collegamento e versione dimostrati. Non si introduce un secondo motore monetario né un ricalcolo del TFR.
- Un solo motore di lettura dei cedolini. Importatori, sincronizzazioni e frontend non duplicano deduplica, attribuzione e saldo.
- Il netto si legge solo dalla cella graficamente associata a `TOTALE NETTO`, `NETTO DEL MESE` o `NETTO IN BUSTA`.
- Competenze meno trattenute è un controllo, mai una fonte del netto.
- Dato mancante o illeggibile: `None`, mai zero. Uno zero verificato si mostra `€ 0,00`. Un netto zero verificato non richiede un pagamento fittizio.
- Un netto ripetuto su più pagine si conta una volta. Netti discordanti nello stesso documento restano `DA_VERIFICARE`.
- Stati del netto:
  - `NETTO_VERIFICATO_DA_CEDOLINO`
  - `NETTO_NON_PRESENTE_O_NON_LEGGIBILE`
  - `MULTIPLE_NETS_DA_VERIFICARE`
  - `ERRORE_PARSER`
- Solo `NETTO_VERIFICATO_DA_CEDOLINO` alimenta i flussi economici. Presenze, stampe di controllo, documenti ritirati e netti non verificati non entrano nei totali.
- Ogni valore verificato conserva fonte, pagina, etichetta o codice voce, metodo e versione del parser. OCR e letture ambigue richiedono verifica visiva.
- Non confondere: imponibile INPS e ritenute; imponibile IRPEF e imposta; retribuzione utile TFR e quota o fondo; valori mensili e progressivi; ore retribuite e presenze; lordo, netto e bonifico.
- Si distinguono: ordinario, tredicesima, quattordicesima, cedolino misto, fine rapporto/TFR, arretrati o conguaglio. La classificazione è provata dal contenuto.
- Una quota di tredicesima, quattordicesima, arretrati o TFR dentro una busta non crea un secondo cedolino né un secondo debito.
- Definitivo, rettificato, sostituito e stampa di controllo sono stati, non nuove mensilità. Una stampa di controllo non alimenta il dovuto definitivo. Un foglio di sole presenze non è un cedolino.
- Competenza, data di emissione e data di pagamento sono campi distinti. Un'eventuale riassunzione non sovrascrive il rapporto precedente.
- Cedolino presente, documento verificato e retribuzione pagata sono fatti distinti.
- Il prospetto paga serve a conoscere in anticipo costo e obblighi del personale. Il collegamento corretto è: periodo paghe → obblighi fiscali e previdenziali → F24 → banca. Non "cedolino → F24 pagato".
- Importare un prospetto non certifica un pagamento F24.

## Cedolini a più fogli e mesi mancanti (titolare 06/11/2026)
- Caso: Cascella Giorgio, aprile 2025, cedolino a 3 fogli (netto 221,16 su un foglio, gli altri senza importo) più «LUL Controllo» e cedolino ufficiale da 221,16 ciascuno.
- Predicato unico `cedolini_rapporti.foglio_cedolino_contabile`, usato dalla vista mensile (`raggruppa_cedolini`), dalla posizione e dal partitario (`posizione_dipendente`), dal ponte HR (`contabilita_paghe`, `sincronizza_paghe_mensili`), dal fascicolo documentale (`contabilita_documentale`) e da MiniHR. Nessun altro punto decide da sé.
- Foglio con netto assente (non letto o non stampato): non è un cedolino da contare. Si esclude sempre dal dovuto, resta come documento con il motivo «foglio senza importo» e non rende «da verificare» il cedolino del mese. Netti discordanti non sono «senza importo»: restano `DA_VERIFICARE`.
- Foglio con netto 0: cedolino emesso, entra nel partitario con dovuto 0 (può essere una compensazione).
- Cedolino emesso: conta sempre, una volta sola. Fogli con la stessa impronta, stesso mese e collaboratore, valgono una volta; LUL di controllo (o stampa di controllo) e cedolino ufficiale con lo stesso netto valgono come uno: resta l'ufficiale. Con netti diversi decide `cedolini_versioni`.
- Mese senza cedolino emesso (anche con soli fogli senza importo): si guardano i periodi documentati (UNILAV, recesso, `periodi_documentati`). Fuori rapporto: «Cedolino non dovuto: non in forza». Dentro il rapporto: «documento mancante», da richiedere al consulente e controllare con UNILAV e documenti.

## Stipendio: pagamento e prova

**Regola del titolare del 2 dicembre 2026.** Il partitario espone tutti i bonifici intestati alla persona, per data bancaria. I cedolini non si associano ai singoli bonifici. Il saldo paghe considera i pagamenti classificati come stipendio. Gli altri bonifici e quelli con natura da verificare compaiono comunque nel partitario. L’identità del beneficiario deve risultare dalle fonti bancarie o da un’associazione documentata.
- Il cedolino determina il dovuto. L'addebito bancario prova il pagamento e la ricevuta documenta la disposizione. Entrambi possono descrivere la stessa operazione.
- L'identità deve essere certa. La data bancaria ordina i bonifici nel partitario. L'eventuale competenza dichiarata rimane un dato distinto.
- Per il beneficiario si verifica il codice fiscale o il nominativo completo nell'anagrafica e si conservano riferimenti alla fonte bancaria.

  - Solo il cognome, oppure cognome di un collaboratore con un nome diverso (es. «Vespa Antonio» con in anagrafica solo Vespa Vincenzo): nessuna associazione, va tra i bonifici da chiarire con il motivo e sceglie il titolare.
  - Nome e cognome che non sono in anagrafica, in un bonifico che dice stipendio, acconto o simili (o nel fascicolo di una persona): possibile errore, da chiarire con il motivo. Senza nessuna parola di paga un nome estraneo non è un collaboratore (fornitore, socio, privato).
  - Più collaboratori nella stessa causale, o omonimi in anagrafica: da chiarire.
- Finanziamenti, dividendi, utili e prestiti restano visibili nel partitario quando intestati alla persona. La loro natura li esclude dal saldo stipendi e si riscontrano nelle gestioni dedicate.
- La natura si verifica sui documenti e sulla causale bancaria. Le prove discordanti e le identità ambigue restano da chiarire. Una disposizione annullata e un addebito presente si segnalano come incoerenza. Ogni operazione si proietta una volta, con i riferimenti alle fonti.
- Una disposizione prenotata, revocata o non eseguita non prova il pagamento. La firma sulla busta non sostituisce la prova bancaria.
- Importo uguale, solo cognome o vicinanza di date non bastano. Una proposta non è un'associazione confermata.
- Disposizione e addebito della stessa operazione sono un solo pagamento, con un solo documento principale visibile. Le altre fonti restano come provenienza.

- Un estratto con "beneficiari vari" prova un addebito, non un destinatario. Serve il dettaglio nominativo della distinta. Non attribuire righe per ordine, nome file o solo importo e data.
- Bonifici dubbi non aumentano il pagato. Una fonte mancante non vale zero.
- Si confrontano importi in Decimal al centesimo, senza tolleranze. Differenze ed eccedenze restano visibili.
- Commissioni, fatture, giroconti, rimborsi spese, TFR, prestiti, dividendi, utili e finanziamenti non diventano stipendi ordinari. Le causali originali prevalgono sull'etichetta di un file.
- La data di valuta non determina la competenza.
- La conferma di un pagamento e la disponibilità della sua prova sono fatti separati. Una conferma dell'utente non crea operazioni né tocca la prima nota.
- Un accredito INPS diretto al lavoratore (es. CIG) non compare nel partitario, non è pagato della società e non prova il pagamento del netto dovuto.

## Scadenza dello stipendio
- Lo stipendio si paga entro il 10 del mese successivo alla competenza.
- È in ritardo dall'11, anche se il 10 cade di sabato, domenica o festivo. La regola è letterale.
- Dovuto e pagato si leggono dai Saldi paghe (`payroll_audit.readout`), coprendo i cedolini dal più vecchio, senza compensare persone diverse.
- I bonifici da chiarire non contano come pagati e restano indicati.
- Un solo avviso `CED_NON_PAGATO` per persona, aggiornato e chiuso dal ciclo giornaliero. Si chiude solo con posizione completa e senza ritardi.
- Una fonte non leggibile non chiude nulla. Un avviso ignorato non rinasce.
- Il testo dell'avviso non contiene nomi né importi. Il riquadro "In evidenza" è riservato all'amministratore, in sola lettura, e una fonte assente resta dichiarata, non diventa zero.

## Acconti e recupero in busta
- Sono due fatti: l'acconto versato e il recupero dichiarato nel cedolino.
- L'acconto versato conserva dipendente, importo, data, natura, periodo e prova. Se la competenza è ignota, resta da attribuire.
- Un bonifico già importato si classifica come acconto, non si ricrea a mano.
- Il recupero si legge solo da una voce esplicita e verificata del cedolino. Una differenza aritmetica non prova un acconto.
- Si conservano separati `netto_stampato`, `acconto_recuperato`, `dovuto_periodo`.
- Se il netto stampato è già ridotto dal recupero:
  - dovuto = netto stampato + acconto recuperato verificato;
  - pagato = pagamenti verificati attribuiti, contati una volta (acconto compreso);
  - saldo = dovuto − pagato; residuo = max(saldo, 0); eccedenza = max(−saldo, 0).
- Esempio: netto 900, recupero 300, dovuto 1.200. Acconto 300 più saldo 900 chiudono il periodo. Non si sottrae di nuovo l'acconto.
- Se il cedolino non recupera l'acconto, il dovuto è il netto stampato e l'acconto verificato è un pagamento.
- Mai sommare l'acconto in più moduli (posizione dipendente, deposito HR) né quando un dato storico contiene già il totale.

## TFR e altri anticipi
- Acconto stipendio, anticipo TFR, prestito e anticipo spese sono cose distinte.
- Se un'anticipazione TFR è già nel netto della busta, non si aggiunge a dovuto o pagamenti. La componente TFR si conserva a parte.
- Il TFR ha un registro unico e si legge dal cedolino o dal prospetto paga. Correzioni e anticipi conservano fonte e motivazione.
- Compensi, TFR e varianti fuori saldo sono visibili e dichiarati "fuori salari". L'esclusione non è un dovuto ordinario a zero.

## Partitario dare/avere
- Il partitario espone i cedolini dal 2011 e i bonifici censiti dal 2018. «Solo da dicembre 2022» è un filtro. Il dovuto dei periodi senza copertura bancaria resta visibile e distinto dal residuo.

- DARE: dovuto da buste, tredicesima, quattordicesima, conciliazioni non bonus.
- AVERE del saldo paghe: i soli pagamenti classificati come retribuzione. Il partitario rende consultabili tutti i bonifici intestati alla persona.
- Il dato principale di ogni mese è il saldo progressivo cumulativo: saldo precedente + tutti gli acconti e pagamenti del mese − cedolini dovuti del mese (pagato − dovuto). Più acconti si sommano tutti. Il movimento netto del mese è solo dettaglio.
- Segno del saldo progressivo (decisione del titolare, 27/10/2026): positivo = pagato in più (anticipo); negativo = il dipendente deve ancora avere. Esempi: gennaio 2023 dovuto 3418, pagato 3500 → +82; febbraio 2023 dovuto 1206, pagato 978 → −146. Il rosso indica il negativo (il dipendente deve ancora avere). Vale per l'Archivio completo salari, la prima nota salari (`saldo_progressivo`), il partitario e ogni export.
- Il partitario mantiene il riporto cronologico prima del periodo filtrato.
- Dovuto ignoto: `Da verificare` e progressivo `Incompleto`. Pagamento senza cedolino: dovuto `Da verificare`, mai zero certo. Profilo senza dati è distinto da residuo registrato zero.
- Pagamenti incerti restano visibili e rendono il progressivo incompleto, anche dopo i filtri.
- I residui positivi si sommano per persona, senza compensare l'eccedenza di altri. Il residuo si mostra sugli importi registrati; l'incompletezza è un avviso a parte.
- Cedolini mancanti, copertura per mese e presenze:
  - si distinguono: cedolino verificato, netto mancante, netto zero verificato, sole presenze, sola stampa di controllo, documento mancante nel rapporto, periodo fuori rapporto;
  - nessun mese inventato prima dell'assunzione o dopo la cessazione; un mese senza giorni di rapporto è «Cedolino non dovuto: non in forza» (sezione «Rapporti di lavoro»);
  - cedolini e presenze usano stessa anagrafica e rapporto; le differenze di ore si segnalano, non si correggono.
- Ogni riga del partitario apre gli originali collegati e può aprire un pagamento manuale.

## Contanti, pagamenti manuali e restituzioni
- Un pagamento in contanti a un dipendente vale come pagato solo se lo registra l'amministratore. Autore e data della registrazione restano conservati. Senza registrazione dell'amministratore non conta.
- Il contante a un dipendente si registra una volta sola: la registrazione dell'amministratore crea insieme il pagamento nel partitario HR e l'uscita in Prima Nota Cassa, collegati dallo stesso identificativo. Non si inserisce una seconda volta da nessuna delle due parti.
- Non vale come regolare solo perché registrato a mano o perché il dipendente è cessato.
- Il pagamento manuale ha importo, data effettiva e modalità scelti esplicitamente. La data può seguire la cessazione e differire dal mese d'origine, che resta provenienza e non diventa competenza.
- Registrazioni manuali: transazione idempotente, controllo dell'identità fiscale, identificativi distinti. Non modificano i cedolini. Toccano la prima nota solo per il contante, come detto sopra.
- Le restituzioni sono movimenti negativi del pagato: non riducono il dovuto, non creano cedolini e non duplicano bonifici esistenti.
- Una restituzione dopo la cessazione non crea una paga mancante. Senza importo o data resta un caso da integrare, mai una transazione a zero. Data nota solo al mese resta mensile.
- Pagato in eccedenza (titolare 06/11/2026): l'eccedenza sull'intero rapporto si mostra in una card «Pagato in eccedenza» della pagina salari HR, accanto a «Resta da pagare», che mostra il residuo col segno meno quando i pagamenti sono minori del dovuto (stesso segno del saldo del partitario: negativo = debito verso il dipendente). Se il collaboratore è cessato e la restituisce in contanti, la restituzione in contanti registrata dall'amministratore (con conferma esplicita) crea insieme la restituzione nel partitario HR e l'entrata in Prima Nota Cassa (categoria Stipendi), collegate dallo stesso identificativo, una sola volta; se la Cassa non risponde la completa la fase del mattino. Serve il giorno; si può registrare anche una parte dell'eccedenza.
- Restituzioni manuali in contanti non generano una prova bancaria mancante. Una restituzione di stipendio non è un rimborso di finanziamento o di fornitore.
- Un socio non anticipa stipendi. Può solo fare un finanziamento infruttifero alla società, da rimborsare, registrato a parte come finanziamento soci. Lo stipendio resta un pagamento dell'azienda. L'uscita non passa dal conto aziendale per quel titolo. Il finanziamento si registra come debito verso soci.
- Pagamenti dei soci dipendenti: prestito o stipendio (titolare 07/11/2026). Nelle schede salari dei collaboratori che sono anche soci (oggi Ceraldi Vincenzo e Ceraldi Valerio; si riconosce chi è nell'elenco unico `finanziamenti_soci.SOCI`, mai per nomi scritti nel codice) ogni pagamento ha un comando con due scelte, «Includi nei prestiti» e «Escludi dagli stipendi», annullabile.
  - «Includi nei prestiti»: il pagamento entra nella scheda del prestito del socio con il motore esistente (`finanziamenti_soci`, movimento con `hr_payment_id`, tipo rimborso perché è un'uscita della società verso il socio) ed esce dagli stipendi: non conta più nel pagato salari. «Escludi dagli stipendi»: esce dal pagato salari senza entrare in nessuna scheda.
  - Il writer canonico registra motivazione e autore e protegge dai doppi invii.
  - Se la causale dice «prestito», «prest infrut», «finanziamento» o simili, il pagamento si propone già come prestito (`destinationSuggestion`) ma non cambia nulla finché l'amministratore non conferma: ciò che dice la causale vale, e lo conferma una persona. Esempio: Ceraldi Valerio, 12.950,00 € del 25/07/2023, causale «prest infrut», è un prestito.
  - Nell'interfaccia il comando sta su ogni pagamento, nella scheda salari e nella scheda del prestito, con bottoni da 44 px e conferma dentro la pagina. Il pagamento spostato porta la dicitura «spostato nei prestiti» e si apre con un tocco dall'una all'altra scheda.
- La coda "Documenti da cercare" è separata dalla conferma: un pagamento confermato resta conteggiato anche senza prova.

## Presenze: griglia e fogli del consulente
- Decisione del titolare (06/11/2026): nella griglia di `/hr/dipendenti/presenze` ogni collaboratore ha due righe. «Ore lavorate»: ore ordinarie e straordinarie. «Altre voci»: i codici della legenda con le loro ore (es. «PN 2:00»). Il pennello e la selezione multipla lavorano sulla riga «Altre voci».
- Le ore si salvano in minuti interi (`ore_ordinarie_min`, `ore_straordinarie_min`, `voci` [{codice, minuti}]) e si mostrano HH:MM. Nei fogli Zucchetti «4,40» sono 4 ore e 40 minuti, non 4,4. Un valore illeggibile resta `None` e il giorno non si scrive.
- La legenda delle presenze è unica. PN indica il permesso non retribuito.
- Un aggiornamento di una cella è un merge per campo: le voci non cancellano le ore lavorate e viceversa. Per togliere un valore lo si manda esplicitamente vuoto.
- La legenda dice per ogni codice la `durata`. I codici di assenza dell'intero giorno (`giornata`: F, FE, M, MA, MO, AS, AI, AH, X, RS, CH, FNL), salvati o dipinti, azzerano ore ordinarie e straordinarie del giorno, salvo che la stessa richiesta mandi delle ore. I codici parziali (`parziale`: PN, PE, R, RL) si aggiungono alle voci e non toccano le ore lavorate.
- Ogni giorno ha una `fonte`: `manuale` o `foglio_consulente`. Il batch scrive sempre `manuale`. `foglio_consulente` lo scrive solo l'importazione dei fogli (`POST /dipendenti-cloud/presenze/importa-foglio`, solo amministratore).
- L'importazione legge i fogli presenze di LUL Controllo e Libro unico con il lettore unico (`cedolini_motore.leggi_fogli_presenze`); le pagine cedolino si ignorano. Il collaboratore si abbina solo per codice fiscale: senza scheda o con più schede con lo stesso codice fiscale non si scrive niente. Parte in anteprima (`dry_run`), che conta senza scrivere. Il secondo giro con lo stesso foglio dà `nuovi = 0`.
- Si scrive solo nei giorni vuoti. Il dato già salvato vince, sia manuale sia da un foglio importato prima: il giorno non si tocca e la differenza col nuovo foglio si registra sulla riga (`differenza_foglio`) e si mostra nella pagina come avviso. Le sole differenze si possono confermare. La differenza si chiude quando il dato salvato coincide col foglio. Per il confronto valgono anche le ore del formato di prima (`ore_lavorate` decimali positive, in minuti).
- Negli allegati per il consulente (PDF, CSV, stampa, riepilogo) un giorno lavorato con voci parziali resta «P» e porta le voci con le ore (es. «P PN 2:00»); il riepilogo somma le ore delle voci parziali a parte.
- Il primo aggiornamento manuale di un giorno che esiste solo nel Libro Unico storico (`presenze`) prende dallo storico i campi che la richiesta non manda.
- Anche un giorno che esiste solo nel Libro Unico storico (`presenze`) è già valorizzato: l'importazione non lo copre con una riga nuova e la discordanza si registra su una riga «solo nota», che non nasconde lo storico.
- È lavorato il giorno con ore ordinarie o straordinarie positive: «solo straordinario + PN 2:00» ha codice «P» e PN nel dettaglio.
- Un foglio la cui somma dei giorni non torna con i totali stampati non si scrive. Si confrontano le ore («hm», in minuti) e, a parte, i giorni («gg», numero di giorni con quel codice). Due fogli dello stesso codice fiscale e mese nello stesso PDF che dicono cose diverse su un giorno lasciano quel giorno da verificare.
- Il caricamento dei documenti HR non scrive presenze: per i fogli presenze restituisce solo l'anteprima.
- La griglia presenze resta una griglia a ogni larghezza (`data-card="no"`): scorre dentro il suo contenitore, la pagina no. Chi non è in forza nel mese non compare nella griglia ma è elencato sotto, con l'ultimo giorno di lavoro e il campo da cui viene.

## Foglio presenze compilato dal contratto (titolare 06/11/2026)
- Il foglio presenze parte dall'orario contrattuale e dai turni. Le eccezioni registrano assenze e permessi con la loro causale.
- L'orario contrattuale conserva la validità dei periodi. Le variazioni documentate non cambiano retroattivamente i periodi precedenti.
- Senza orario valido in una data il foglio dice «orario non impostato» e quel giorno non si compila.
- Per ogni giorno fino a oggi (ora di Roma) e dentro il rapporto: se ci sono turni assegnati valgono i turni; altrimenti l'orario del contratto. Giorno di riposo = RS; festività = FNL; feriale a zero ore = niente. Un turno di assenza (Ferie, Malattia) non si scrive: si segnala.
- Non si sovrascrive mai un giorno già scritto da altri: manuale, assenza, certificato, timbratura, foglio del consulente, Libro Unico storico, ferie o permessi approvati o in attesa. Un'assenza registrata non è un conflitto; ore o codici diversi dal piano sì. Il confronto usa una sola normalizzazione dei codici (`presenze_legenda.codice_del_giorno`: «presente» senza codice = P, FE = F).
- Ogni giro confronta tutto il mese con il piano corrente. Le righe ancora automatiche si riallineano con lo storico (`storico_scritture`). Chi possiede la riga lo dice una sola funzione, `presenze_scrittura.riga_automatica_riallineabile` (`fonte = contratto`); ogni altro writer che scrive i dati del giorno, anche su una riga «solo nota», imposta la propria fonte (manuale, timbratura, certificato, foglio_consulente). Nel perimetro del mese entrano anche i collaboratori non più visibili che hanno righe automatiche, per portarle a «solo nota». I minuti si leggono con una sola funzione, `presenze_legenda.minuti_ordinari` (anche il formato di prima con `ore_lavorate`). Le righe automatiche che non valgono più (ferie approvate, fuori rapporto, orario tolto) diventano «solo nota», non si cancellano. Due orari attivi sovrapposti nello stesso giorno non si scelgono: il giorno resta com'è ed è segnalato (`OrarioAmbiguo`). Un certificato di malattia sostituisce una riga automatica. Una riga compilata cambiata a mano diventa `manuale` e non si tocca più. Il secondo giro senza cambi non scrive niente.
- «In forza quel giorno» si decide in un solo punto, `rapporto_presenze.periodi_del_rapporto` e `in_forza_il`: periodi documentati (UNILAV, recesso), con i buchi fra due assunzioni; senza eventi, le date della scheda. Lo usano batch, importazione dei fogli e compilazione.
- Un giorno, una riga, un solo punto di scrittura: ogni writer di `presenze_cloud` (batch e PUT manuali, timbratura, certificati, fogli del consulente, compilazione, consolidamento turni) scrive il giorno solo con `presenze_scrittura.scrivi_giorno`. La funzione rilegge la riga dentro il lock del giorno, il writer decide lì il possesso (`riga_automatica_riallineabile`), poi scrive tutte le componenti (ordinarie, straordinarie, codici), toglie «solo nota» e l'annullamento, imposta la fonte e aggiunge lo storico (`storico_scritture`); se non può, il risultato è un conflitto. Note e differenze che non cambiano il giorno passano da `annota_giorno`. Un test rifiuta ogni altra scrittura di `presenze_cloud` nel codice. La riga nuova ha id `presenza-<collaboratore>-<data>`, che la chiave primaria rende unico fra le istanze. L'indice unico (dipendente_id, data) è solo proposto (`database/presenze_cloud_un_giorno_per_collaboratore.sql`, con l'anteprima dei doppioni): si applica con l'OK del titolare.
- La timbratura ripartisce la durata reale fra ordinario (fino alle ore del contratto quel giorno) e straordinario. Senza orario valido, tutto ordinario con `ripartizione_da_verificare`. Un riposo (RS) o una festività (FNL) ancora automatici sono il piano, non un'assenza: la timbratura li sostituisce con il lavoro reale; quelli scritti dal titolare restano e la timbratura va in conflitto.
- Il tipo delle ore (`tipo_ore` feriale, domenicale, festivo, e `festivita`) lo deriva dalla data `scrivi_giorno` (`tipo_ore_del_giorno`, calendario `festivita_hr`), per ogni writer e solo per i giorni lavorati.
- Il perimetro della compilazione parte dai periodi del rapporto documentati (UNILAV): una riassunzione documentata riapre il mese anche se la scheda porta ancora la cessazione di prima. Senza comunicazioni decide la scheda.
- Gli orari contrattuali di un collaboratore si verificano e si salvano sotto un blocco valido fra istanze (`presenze_scrittura.blocco_fra_istanze`), in creazione e in modifica.
- Ore ordinarie al massimo quelle del contratto per quel giorno, il resto dei turni è straordinario. Un giorno lavorato di domenica o festivo porta `tipo_ore` «domenicale» o «festivo». Le percentuali di maggiorazione si leggono dalle buste paga: non si inventano.
- Festività HR: una sola funzione, `calendario_lavorativo.festivita_hr`: nazionali, Pasqua, lunedì dell'Angelo e santo patrono. I locali sono a Napoli: patrono San Gennaro, 19 settembre (`PATRONO_HR`). Per HR il sabato è feriale. `e_festivo` resta il calendario fiscale (sabato non lavorativo, niente patrono).
- La timbratura salva l'istante in UTC (`ts`, per l'ordinamento) e mostra giorno e ora di Roma; non cancella un'assenza già registrata: la timbratura resta e la riga porta il conflitto (`conflitti_timbratura`).

## Costo del personale e stima F24
- Il costo del personale mostra solo il documentato, dichiarato "parziale" se mancano mesi o componenti (INAIL, TFR, altro). Nessuna stima inventata.
- Il servizio comune del conto economico espone lordo, contributi INPS documentati e mesi coperti, mancanti, ambigui. Dashboard, Bilancio e Budget usano solo le quote documentate.
- Il parser `prospetti_contabili` legge `Contr.Azienda` dai riepiloghi originali, separato dalla quota del dipendente e dal saldo F24. Una sezione illeggibile non vale zero.
- La stima F24 da presenze è una simulazione separata da cedolini, F24 canonici, debiti e pagamenti. Non scrive nei saldi.
- Le presenze operative vengono dalla sezione HR Presenze. Si verificano i collegamenti con turni, assenze, timbrature, missioni e riepilogo del consulente.
- HR legge solo PDF (cedolini, libro unico, bonifici, estratti): niente import di presenze, anagrafiche, pagamenti, prima nota o importi tabellari da Excel o CSV.
- Aliquota INPS totale 38,17%: stima provvisoria, modificabile, mai certificata. Quota aziendale = totale ipotizzato − quota lavoratore, solo se manca il valore documentato. Il valore documentato prevale. Gestione separata ha regole proprie.
- Le quote lavoratore effettive stampate prevalgono sui ricalcoli. Una rettifica manuale prevale sui fatti documentali.
- I mesi senza dati mensili restano in attesa, senza riportare imponibili dal mese precedente. Nessuna addizionale dedotta dal luogo di lavoro.
- Il risultato non è un F24 pronto. Il confronto con il consulente controlla ogni codice, periodo e identificativo, senza compensare errori fra codici.

## Pagine e storico
- La pagina "Salari e pagamenti" è il libro paghe: cedolini, pagamenti e prove per mese, sul motore MiniHR canonico. Nessuna persona è scelta in automatico. La vista di gestione è `?vista=gestione`.
- Le schede con identità verificata possono condividere il filtro. Nomi equivalenti senza identità certa restano gruppi da verificare, con tutti gli ID. Non si fondono persone dal solo nome.
- I link tra fascicolo, cedolini e saldi mantengono lo stesso collaboratore.
- Lo storico delle buste dal 2005 è solo consultazione. I suoi importi entrano nei dati solo con ok esplicito del titolare.
- Il portale conserva tutto lo storico documentale. Il limite del 2023 vale solo per saldi e contabilità.
- Gli attestati si collegano solo se effettivi. Un'iscrizione al corso non prova la frequenza. Per i PDF si usa il lettore condiviso ERP/HR.
- Ogni associazione, rettifica o revoca conserva autore, data, motivo, valore precedente e fonti. Le conferme manuali non vengono riassegnate da processi automatici.
- Un flusso è completo solo dopo verifica di fonti, identità, periodo, importi, idempotenza, assenza di doppio conteggio e residui al centesimo. HTTP 200 o import riuscito non bastano.

- **Prima di chiedere al titolare (19/11/2026)**: se due documenti della stessa persona non tornano (ore, paga, fogli doppi), controlla prima nei dati già letti se è cambiato il rapporto: assunzione, cessazione, trasformazione, orario. La domanda si fa solo se i dati non bastano.

## La natura di un pagamento si legge dal documento, mai da una regola (titolare, 20/11/2026, migrazione `0544`)
- «Natura» (stipendio, acconto, finanziamento, prestito, rimborso) si scrive solo se è **letta in un documento**: ricevuta della banca (campo CAUSALE), estratto ufficiale, lista movimenti, disposizione. Le regole del sistema («bonifico senza causale: probabile acconto», migrazione 0186) e i nomi delle notifiche Gmail «Info Bonifico» **non sono una fonte**: dicono chi, non perché.
- Nelle ricevute «ADDEBITO RIEPILOGATIVO / BENEFICIARI DIVERSI» la causale è vuota: si cerca la **ricevuta per beneficiario** (nome `AAAA-MM-GG_MB0T….pdf` o `MB0B….pdf`) o la disposizione del giorno. Se la causale non c'è o è solo il nome della persona: scrivere «DA CONFERMARE» e metterlo in `promemoria_titolare`.
- Un dato mancante o letto male si corregge recuperando il documento o il lettore. Non si presume la natura di un bonifico.
