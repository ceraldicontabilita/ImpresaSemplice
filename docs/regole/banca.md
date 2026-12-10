# Banca, pagamenti e riconciliazione

[Regole comuni](../AGENT_RULES.md)

### Fonti della Prima Nota — conferma del titolare, 27/11/2026

La Cassa prende gli incassi contanti dagli XML del registratore, con resi e annulli documentati. Banca e conto SumUp prendono i movimenti dai rispettivi estratti. La vendita POS si confronta con il corrispettivo elettronico; l’accredito si confronta con il conto destinatario. La prima vendita SumUp confermata dal titolare risale al 3 agosto 2026. Questo riferimento si applica alle vendite SumUp.

Per la scelta del metodo si applica la [regola dei fornitori](fatture.md#metodo-di-pagamento-del-fornitore).

## Modello: obbligazione, documento, pagamento, prova
- Quattro cose distinte, mai confuse: obbligazione (quanto devo, a chi, perche', quando), documento che la descrive, pagamento eseguito, prova del pagamento.
- Catena: obbligazione, documento, istruzione di pagamento, pagamento, eventuale intermediario, banca, riconciliazione.
- Prove di pagamento possibili: ricevuta pagoPA, quietanza F24, ricevuta PayPal o POS, ricevuta telematica, attestazione dell'ente.
- La prova finanziaria principale è un movimento bancario riscontrato in una fonte bancaria ufficiale.
- La quietanza F24 e' un'eccezione decisa dal titolare: vale come PAGATO anche senza addebito in banca, senza promemoria "banca da trovare".

- Lo stato di una fattura deriva dalla catena di prove, non e' un flag indipendente. Un flag "pagata" in contrasto con stato aperto o residuo positivo diventa `da_verificare`.
- Totale documento assente o illeggibile: residuo `null` e anomalia, mai zero inventato.

## Livelli di certezza del pagamento
- Non basta PAGATO / NON PAGATO. Livelli: PREVISTO, PREDISPOSTO, DOCUMENTATO, TROVATO IN BANCA, RICONCILIATO, PARZIALMENTE RICONCILIATO, DA VERIFICARE.
- DOCUMENTATO con ricevuta ma senza movimento: "documentato, non ancora riconciliato con la banca". Fa eccezione la quietanza F24, che vale PAGATO.
- Una scadenza prevista senza documento resta "prevista" fino a 30 giorni dopo la data attesa, poi viene segnalata.

## Ordine di ricerca del collegamento
- Il motore usa un solo ordine: 1) identificativo univoco (IUV, codice avviso, transaction ID, numero assegno, CRO/TRN, id F24, numero cartella, id rata o piano); 2) importo; 3) data; 4) soggetto; 5) causale; 6) relazioni gia' note (es. Nexi o PayPal verso un conto, numero assegno verso fornitore).
- Non si associa mai per solo importo: servono identita' e contesto.
- Importo al centesimo, nessuna tolleranza. Importi diversi non si collegano da soli. Le commissioni documentate si sommano a parte. Vale anche per i bonifici cumulativi: le fatture tornano al centesimo e le commissioni bancarie si sommano a parte.
- Scarto di date: fino a 3-4 giorni lavorativi per bonifici, F24 e POS. Weekend e festivi non contano (venerdi' festivo, accredito il lunedi'). La data compatibile non basta mai da sola.
- La riconciliazione puo' usare dati bancari dal 2021 senza farli entrare in contabilita'. Per gli stipendi il partitario dare/avere espone i cedolini dal 2011 e i bonifici dal 2018; «Solo da dicembre 2022» è solo un filtro ([partitario per persona](hr.md#partitario-dareavere)).

## Forza del collegamento
- FORTE: identificativo univoco piu' importo coerente.
- MOLTO FORTE: identificativo, importo, soggetto e documento tutti coerenti.
- PROBABILE: importo, data e causale simili, nessun identificativo certo. E' solo una proposta.
- AMBIGUA: piu' documenti possono corrispondere allo stesso movimento. Non riconciliare: mostrare "Da verificare" con i candidati.

## Non forzare la riconciliazione
- Mai "sembra il piu' probabile quindi e' pagato". Si dice: "candidato piu' probabile, prove insufficienti".
- Le proposte AI restano separate dalle prove documentali e non si applicano da sole.
- Una fattura e' riconciliata con la banca solo con prova coerente: importo al centesimo, identita' coerente.
- Una scelta manuale tra candidati non autorizza modifiche di importo o valuta.

- Il numero di un assegno va verificato con il contesto bancario. Conti diversi, contesto mancante o candidati multipli bloccano il riscontro. Gli zeri iniziali non autorizzano il confronto per suffisso.

## Movimenti bancari
- Riga canonica: riferimento esterno oppure fingerprint canonico. I doppioni tra export dello stesso conto convergono in una riga.
- Categorizzazione: un solo motore. Le regole apprese dal titolare prevalgono sulle generiche. Niente motori locali nelle pagine.
- Un movimento senza categoria resta in coda da classificare. Non si inventa una categoria.
- Gli estratti del conto storico BNL (chiuso) sono archivio per riconciliare assegni, F24, cartelle e bonifici. Non si proiettano in Prima Nota. La soglia d'arretrato per anno non si applica a questo formato.
- Il verso di una riga si legge dalla colonna dell'estratto, non dalla causale. Un estratto si rifiuta se saldo iniziale + entrate - uscite non uguaglia il saldo finale.

- All'arrivo dell'estratto, consolidare la riga già importata dalla lista bancaria mantenendo il riferimento e la causale più completa. Le differenze restano da chiarire.
- Avviso «manca l'estratto conto»: conta solo l'estratto ufficiale e la sua periodicità trimestrale. Manca quando, passati 20 giorni dalla fine del trimestre, l'ultimo movimento ufficiale del conto BPM non arriva all'ultimo mese di quel trimestre. Le liste movimenti non fanno scattare né azzerano l'avviso; l'ultima lista caricata è un indicatore separato (`ultima_lista_movimenti`).
- Giroconti fra conti propri (titolare, 06/11/2026). Quando entra o esce un giroconto (controparte dopo «FAVORE»/«BON.DA» = la società, o causale «Giroconto» senza altro soggetto; «Ceraldi Group» citata solo nella causale di un terzo e la divisione degli utili ai soci non lo sono) si cerca la gamba opposta sull'altro conto proprio entro 3 giorni. Se non c'è: si guarda se dell'altro conto c'è l'estratto (periodico o lista bancaria ufficiale) che copre quelle date; se c'è e contiene la gamba, si collegano le due gambe (SumUp con `registra_giroconto`), né costo né ricavo; se non c'è o non copre le date, dopo i 3 giorni nasce l'avviso «scarica l'estratto di <conto> che copre <date> e caricalo nel gestionale» (`GIROCONTO_ESTRATTO_ALTRO_CONTO`); se nessun conto del gestionale può esserne la provenienza, la riga resta da chiarire «giroconto: conto di provenienza non trovato» con la domanda al titolare (`GIROCONTO_CONTO_NON_TROVATO`). Più gambe possibili: da verificare, nessuna scelta. Gira anche ogni giorno (fase `giroconti`).
- Le carte Nexi e BNL Business restano distinte dall'addebito mensile sul conto. Non si sommano spese di una carta per quadrare l'altra.
- Un rendiconto POS (Nexi, Axepta, Worldline) non e' una spesa carta ne' un incasso bancario.
- La deduplica dei movimenti conserva la fonte originale. I riferimenti si spostano sulla riga canonica solo con corrispondenza provata. Una scrittura che diventerebbe un doppione resta da verificare.

## Bonifici
## Liste movimenti dell'home banking (titolare, 20/11/2026)
- La lista movimenti scaricata dall'home banking (CSV con virgola o con punto e virgola, PDF «Saldo e movimenti C/C - On line», zip con i PDF a parti: file «MovimentiCC_OnLine…») è un documento ufficiale della banca. I formati diversi dello stesso scarico sono la stessa cosa (un solo movimento).
- Vale come l'estratto conto: i pagamenti si riconciliano e le fatture si chiudono con certezza anche senza il PDF dell'estratto ufficiale. Niente più «pagata in modo provvisorio». L'estratto trimestrale è solo la rifinitura del gestionale.
- Il marcatore tecnico `estratti.provvisorio` serve a sostituire le righe della lista all'arrivo dell'estratto, senza duplicarle. Non cambia la forza della prova della lista ufficiale.
- Quando si acquisisce una lista movimenti ufficiale: si carica con `movimenti_online_carica` (solo righe nuove, quadratura col saldo contabile del file, controllo mese per mese su quanto già c'è) e poi si cercano i collegamenti con le fatture. Gli assegni nella forma della lista («prelievo assegno … num: NNN») sono letti da `assegni_banca` (migrazione 0507).

- Il PDF del bonifico e' una prova documentale. Non prova l'addebito: lo completa il movimento bancario ufficiale.
- La ricevuta «BONIFICO – RICEVUTA PER BENEFICIARIO» («REGISTRIAMO A VOSTRO CREDITO PER CONTO DI») è un bonifico in entrata quando l'IBAN del beneficiario è un conto della società (titolare, 06/11/2026). Si collega al movimento con importo al centesimo, data contabile vicina (3 giorni) e ordinante nella causale della banca (sulle entrate il «RIF. INTERNO» non compare nell'estratto), un solo candidato; mai il solo importo; un movimento ha una sola ricevuta. Se l'ordinante è la società è un giroconto (regola dei giroconti); se è un terzo è un incasso: la fattura emessa citata nella causale si propone (acconto se l'importo è minore del totale), non si applica da sola. Con IBAN non nostro e ordinante la società è la copia di un bonifico in uscita: resta da verificare. La ricevuta non rende ufficiale il movimento.
- La stampa PDF di una fattura non e' un bonifico.
- Parcella con ritenuta: si paga il netto dovuto.
- Bonifico cumulativo: la prova del totale vale con riferimento forte, conto, data e centesimi univoci. Non si inventano beneficiari o quote.

## PagoPA e PartenoPay
- Identificativo principale: IUV / codice avviso, mai importo + data. Si estraggono, se disponibili: ente creditore, debitore, causale, importo, scadenza, data pagamento, PSP, id transazione, ricevuta, commissioni.
- Catena: avviso, IUV, ricevuta, movimento bancario. Con ricevuta ma senza movimento: documentato, non riconciliato con la banca.
- PartenoPay non ha logica contabile propria: e' portale/origine del pagamento pagoPA, conservato come metadato. Si usa il motore pagoPA.

## PayPal
- PayPal e' un conto intermediario, non una banca e non un POS.
- Per ogni operazione: transaction ID, data, soggetto, lordo, commissione, netto, valuta, tipo, rimborso, storno, stato, documento collegato.
- Catena: operazioni PayPal, saldo PayPal, trasferimento aggregato, conto corrente. Non cercare vendita = accredito: un trasferimento puo' contenere piu' operazioni.
- Le commissioni si registrano a parte. Il rimborso o lo stato API non si deducono dalla presenza nel PDF.
- Lo stesso originale PayPal (stesso conto e periodo) conserva id, tipo e fonte primaria anche se cambia il nome della copia. Piu' estratti con la stessa identita' richiedono verifica.
- La scelta tra candidati e' dell'utente; non cambia importo o valuta.

## Nexi, Numia, SumUp e POS
- Sono acquirer/intermediari POS: non si riconcilia ogni vendita con l'estratto conto.
- Catena: corrispettivi, transazioni POS, chiusura/settlement, commissioni, accredito banca.
- Quadratura: accrediti bancari + commissioni documentate = transato POS, al centesimo. Non e' anomalo POS diverso da accredito prima di aver controllato commissioni, payout e aggregazioni.
- Supportare accrediti aggregati, di piu' giornate, divisi, ritardati, storni, chargeback e rimborsi.
- SumUp e conto BPM sono fonti distinte. Numia e' dismesso: non segnalarlo come fonte ferma oltre la sua ultima attivita'.
- Corrispettivo RT, chiusura POS e accredito sono tre fatti distinti. Il gestionale non salta passaggi.
- RT = POS al centesimo: giornata coerente, ma non ancora accreditata. Stato "POS verificato, accredito da riconciliare", non "incassato in banca". L'accredito mancante non e' per forza un'anomalia.
- Piu' terminali o circuiti nello stesso giorno: si conservano le componenti e la somma deve quadrare il totale RT.
- Il gestionale non inventa mai l'accredito: una chiusura POS non crea una riga bancaria. L'estratto puo' solo soddisfare un'attesa gia' esistente.
- La pagina Coerenza POS mostra tre anelli separati (RT, POS, BANCA), sempre con stato e motivo in testo, non solo colore.
- Accrediti POS, payout SumUp, accrediti PayPal, giroconti, trasferimenti interni, versamenti di contanti e rimborsi non sono ricavi. Il ricavo nasce dal corrispettivo.
- Chiusura Numia del giorno (titolare, 10/11/2026): è il totale dell'estratto Numia, cioè quello che entra in banca: lordo del foglio «Sintesi giornaliera commissioni» più gli accrediti American Express dello stesso giorno operativo (`NUMIA-AMEX DEL gg/mm/aa`), che l'estratto Numia non riporta. Verificato su 195 giornate (31/12/2025–04/09/2026): lordo più American Express è uguale agli accrediti in banca al centesimo. Non è la somma delle singole operazioni del terminale, che su 35 giornate del 2026 dava 779,50 euro in meno.
- Gli estratti POS conservano i totali giornalieri e il riferimento alla fonte. I totali del terminale si confrontano con la chiusura RT.
- In banca Numia accredita il lordo; le commissioni escono una volta al mese con un addebito a parte (`COMMISSIONI mm/aa NUMIA`) e la fattura Numia: non si sottraggono dalla chiusura del giorno.
- L'elettronico dell'XML non costruisce mai la chiusura POS: serve solo in Coerenza POS, per vedere se si è battuto più o meno del totale POS o se uno scontrino è stato battuto per cassa invece che per carta.
- Le singole operazioni del terminale non servono (titolare, 10/11/2026): al gestionale basta il totale del giorno.

## Assegni
- Gestione Assegni = pre-registrazione di un futuro movimento bancario. Catena: carnet, assegno, beneficiario, fattura/obbligo, movimento bancario, riconciliazione.
- Il numero assegno e' testo; gli zeri iniziali contano. La generazione del carnet (banca, conto, primo numero, quantita') non crea duplicati.
- Lo stato dell'assegno viene dal registro canonico e si legge allo stesso modo in tutte le pagine.
- Emissione: si registrano numero, carnet, conto, beneficiario, importo, data, causale, `fattura_id`. La fattura si identifica solo con il suo id canonico. Il foglio assegno precompila il residuo ed e' idempotente: una risposta persa consente il retry degli stessi dati senza cambiare numero.
- L'emissione crea un'attesa sul conto (numero, importo, data, beneficiario, obbligazione). L'assegno non crea un movimento dell'estratto.
- Collegato a una fattura, la dichiara pagata ma "in attesa di riscontro bancario". Il riscontro bancario completa la prova sulla stessa quota: non e' un nuovo pagamento ne' una seconda estinzione.
- All'import della fattura XML, l'assegno collegato prevale sul metodo del fornitore: resta `in_attesa_estratto_conto`, senza decisione richiesta, con una sola riga di attesa in Prima Nota Banca.
- Numero assegno, importo e fornitore del foglio assegno coincidono con la fattura e con l'estratto conto, senza ambiguità: la riconciliazione è automatica. Esempio: assegno intestato a un fornitore, fattura dello stesso fornitore, stesso numero e stesso importo in banca. Il titolare conferma solo i casi ambigui o non corrispondenti (per esempio fattura con sconto o arrotondamento rispetto all'importo versato). Numero uguale e importo diverso: `DA_VERIFICARE`, nessuna modifica automatica, si mostrano differenza e candidato.
- Assegno in banca non registrato: `ASSEGNO_BANCA_NON_REGISTRATO`, data di emissione sconosciuta. Non creare beneficiario o fattura. Se il numero e' ancora `DISPONIBILE` nel carnet, priorita' alta.
- Assegno `EMESSO` o `COLLEGATO` non transitato resta aperto e si segnala dopo 7 giorni, senza dichiararlo errore e senza inventare una data di addebito. I 7 giorni partono dalla consegna dell'assegno.
- Prima della riconciliazione i dati sono modificabili senza ricreare l'assegno, con storico (campo, vecchio e nuovo valore, data, utente, motivo). Cambiando la fattura collegata si ritira la dichiarazione precedente e si riapre la vecchia fattura: mai due fatture pagate per lo stesso assegno.
- Assegno `RICONCILIATO`: nessuna modifica silenziosa. Si storna la riconciliazione, si corregge, si riesegue, tutto tracciato. La prova bancaria non si cancella, si ritira il collegamento.
- Annullamento: il record e il numero restano nel carnet e non tornano disponibili. Motivi predefiniti piu' "altro" libero. Ritira i pagamenti non provati e riapre la fattura. Con prova bancaria l'annullamento semplice non e' ammesso.
- Piu' fatture su un assegno: servono le quote e la loro somma deve essere uguale all'importo al centesimo, altrimenti `DA_VERIFICARE`. Mai distribuire una differenza.
- Importo e vicinanza di date assegno-fattura generano solo proposte. Assegni disponibili, annullati o stornati non diventano mai incassati da soli.
- Modulo di emissione: numero assegno, fornitore, numero fattura, importo e data di consegna. Dopo l'inserimento il sistema cerca l'assegno nell'estratto conto, senza limite di tempo, finché non lo trova o il titolare lo annulla. L'avviso a 7 giorni dalla consegna non chiude la ricerca.
- Senza numero leggibile in banca, con importo identico e un solo candidato: il sistema propone e il titolare conferma.
- Un assegno su più fatture dello stesso fornitore: se la somma delle fatture aperte è uguale all'importo al centesimo, il sistema propone l'abbinamento anche se il numero fattura in causale è sbagliato. Se più combinazioni danno la stessa somma, le mostra tutte e sceglie il titolare. Se l'importo è diverso dalla somma, resta da verificare.
- Assegno annullato o sostituito: la fattura riappare tra quelle da pagare. Il titolare segna annullato il vecchio assegno e inserisce il nuovo con il numero corretto, così la riconciliazione resta precisa.
- Numerazione carnet con regole note (BPM): usare il motore esistente. Gli zeri persi si ricostruiscono solo se l'identita' e' deterministica; un frammento non si indovina.
- Writer unico: un solo servizio governa emissione, modifica, annullamento, collegamento, associazione banca, riconciliazione e storico. Nessun secondo matching per importo o data.
- La pagina evidenzia: stati, emessi non transitati, numeri mancanti, duplicati, assegni in banca non registrati, transitati ma `DISPONIBILE`, importi diversi dalla banca.

## Trasferimenti interni
- Versamento o prelievo contanti: uscita da un conto, entrata nell'altro, stesso `operation_id`, categoria `trasferimento_interno`. Non e' costo ne' ricavo.

## Abbinamenti uno-a-molti, molti-a-uno, molti-a-molti
- Un movimento puo' pagare piu' documenti (un bonifico su 3 fatture, un accredito Nexi con molte transazioni POS).
- Piu' movimenti possono pagare un'obbligazione (acconto + saldo, versamenti parziali). Per gli incassi delle fatture emesse vale la regola del capitolo 5 «Fatture emesse e ricavi» (titolare, 06/11/2026).
- Piu' pagamenti verso piu' documenti sono ammessi senza perdere le allocazioni.
- Tabella allocazioni: origine, destinazione, importo allocato, data, tipo relazione, livello di certezza, metodo, utente o algoritmo, timestamp.
- Bonifico su piu' fatture con importo che non torna: la ripartizione la propone il programma e la conferma il titolare.

## Conferme e doppi invii
- Registrare un pagamento richiede la conferma esplicita del servizio canonico. HTTP 200 da solo non basta.
- Se il server ha confermato ma l'aggiornamento della vista fallisce: mostrare "pagamento registrato", chiedere di aggiornare, senza riabilitare la registrazione.
- Una risposta persa resta "da verificare", mai da ripetere in automatico.
- Bloccare il doppio invio prima di attendere la risposta, anche nelle operazioni multiple.
- Il controllo dello stato usa sole letture, termina alla chiusura della vista, e dopo cinque minuti propone il controllo manuale.
- Una lettura partita prima di un nuovo filtro o salvataggio non sovrascrive la vista corrente.
- Distinguere simulazione isolata, test automatici e verifica live. Non registrare pagamenti reali per collaudare l'interfaccia.

## Saldo della banca: fa fede l'estratto ufficiale (titolare 06/11/2026)

- Per il saldo certificato BPM vale l'ultimo estratto con saldo iniziale, movimenti e saldo finale quadrati al centesimo.
- La contabilità inizia il 01/01/2026. Il riporto del 2026 è il saldo iniziale del primo estratto ufficiale 2026, cioè il saldo al 31/12/2025. Il pregresso al 2026 è archivio e non entra nel calcolo di riporto e saldo.
- Dashboard e Situazione finanziaria usano gli stessi saldi (titolare 11/11/2026, Dashboard 2025 con cassa −270.638,47 e banca −1.419.530,68): Banca BPM = saldo e riporto dell'estratto ufficiale (`saldo_da_estratto`), entrate e uscite = movimenti BPM in Prima Nota; Cassa = riporto a mano, altrimenti calcolato solo dagli anni dal 2026 (`riporto_cassa_contabile`); prima del 2026 senza riporto a mano il saldo di cassa è «non disponibile» e la card mostra la differenza dell'anno.
- Il saldo attuale è il saldo finale dell'ultimo estratto ufficiale, con la sua data («Saldo da estratto ufficiale al gg/mm/aaaa») e il collegamento all'originale.
- Dopo la data dell'estratto, elencare a parte i movimenti successivi. La lista bancaria ufficiale può provare pagamenti anche per quei movimenti. Il valore certificato rimane quello alla data dell'estratto.
- Se manca l'estratto ufficiale si scrive «saldo non disponibile: carica l'estratto». Mai un saldo calcolato presentato come vero. Un trimestre mancante nella catena degli estratti si dice; due letture diverse dello stesso estratto non si scelgono a caso.
- La differenza fra il movimento di ogni estratto ufficiale e la Prima Nota Banca del suo periodo si mostra, anche quando manca il riporto annuale: dice cosa manca in Prima Nota (corrispettivi, accrediti POS, fatture). Non si corregge il saldo per farlo tornare.
- Il recupero dei saldi si verifica sugli originali, con anteprima prima della scrittura.

## Prima Nota Cassa e Banca

- Una pagina di Prima Nota non e' la copia dell'estratto conto.
- Prima Nota Cassa: oltre a pagamenti fornitori in contanti e incassi giornalieri contiene, con registrazione manuale, versamenti in banca, prelievi dalla banca, spese minute e contanti ai dipendenti.
- Prima Nota Banca: le righe dell'estratto senza documento (commissioni, bolli, interessi) le classifica il programma se sono chiare; le altre vanno in una lista da classificare. Si mostra il saldo del gestionale contro quello dell'estratto ufficiale, con la differenza.
- Il saldo della cassa scende solo con le uscite: pagamenti in contanti e versamenti in banca. I contanti dei corrispettivi restano in cassa finché non escono.
- Riporto al 01/01 di Cassa e Banca: per la Banca BPM vale la sezione «Saldo della banca» (saldo iniziale dell'estratto ufficiale). Per il resto, un solo valore per anno (`prima_nota_saldi_iniziali`), letto da Prima Nota, Dashboard e tutti i saldi. Se il titolare lo inserisce a mano sostituisce quello calcolato dai movimenti degli anni precedenti; ogni modifica e il ritorno al calcolato restano nello storico con autore e data. Le pagine dicono sempre se il riporto è calcolato o inserito a mano. Nella Dashboard i saldi di Cassa, Banca BPM e Mastercard SumUp sono dell'intero anno globale, riporto compreso.
- Addebiti diretti o rate prelevati dalla banca senza fattura (SDD, RID, carta) vanno in una lista da classificare, in attesa della fattura o della decisione del titolare.
- Un giroconto tra due conti del titolare è un solo movimento collegato (esce da un conto, entra nell'altro): non è costo né ricavo.
- Registrazione manuale e dato automatico: una riga scritta a mano (versamento, prelievo, chiusura serale) è una dichiarazione, non una prova. Quando arriva la riga della banca (lettura automatica) o l'XML dei corrispettivi con importo, direzione e data coincidenti, il dato automatico sostituisce quello manuale: una sola riga valida, e della dichiarazione restano autore e data nello storico. Se i candidati sono più d'uno o i dati non coincidono, non si sovrascrive nulla: si mostra una proposta. I dati di prova (sandbox) non entrano mai in contabilità.
- Data delle registrazioni manuali in Prima Nota Cassa e Banca: si compila da sola con la data di oggi, per evitare errori. Si può cambiare solo indicando il motivo, che resta nello storico. L'abbinamento con estratto conto e lettura automatica tollera comunque una finestra di giorni, ma mai da solo.

- Doppi pagamenti (fattura, cedolino, F24, verbale pagati due volte): segnalarli e ricordare di chiedere il rimborso; se il rimborso si trova, chiudere la segnalazione e confermare lo storno.
- Corrispettivi: stesso numero progressivo di chiusura = duplicato; numero diverso = si inseriscono tutti, anche nello stesso giorno.
- Le fatture dichiarate nel rapporto «Fatture ricevute 2026» del titolare contano come pagate (`pagata_dichiarata`) (migrazioni `0083`-`0090`).
## Controllo di ogni mattina e carte personali (titolare, 20/11/2026)
- **Controllo di ogni mattina** (migrazione `0514`): ogni giorno alle 05:30 UTC (06:30 d'inverno, 07:30 d'estate) il lavoro `controllo-mattina` scrive in `controllo_mattina_giorni` quante fatture fornitori sono «ancora da pagare» e quanti «addebiti diretti non ancora scaduti» ci sono. La vista `controllo_mattina` è sempre aggiornata e alimenta la pagina «Cosa devo fare oggi». Tre tipi: `ancora_da_pagare` (da pagare, da decidere, pagate in parte); `addebito_diretto_atteso` (fornitore che di solito paga con addebito diretto, almeno 2 fatture già collegate a un addebito SDD in banca, esclusi PayPal e Nexi; fattura di 45 giorni o meno: si aspetta l'addebito); `addebito_diretto_in_ritardo` (stessa cosa, ma oltre 45 giorni: da controllare in banca).
- **Carte personali** (migrazione `0515`): chi paga una fattura con la propria carta ha un pagamento in `pagamenti_carte_personali`; la fattura risulta «pagata_carta_personale» e la società deve rimborsare. Il rimborso è un'uscita della Prima nota cassa (dal contante prelevato) con categoria «rimborso carte personali» (o nota «rimborso … carte personali»). Il lavoro `carte-personali-rimborsi` (ogni 15 minuti, `carte_personali_abbina_rimborsi()`) la aggancia ai pagamenti da rimborsare: prima quello dello stesso importo, poi i più vecchi; se non si capisce a chi va il rimborso, non aggancia. Pagina «Carte personali» (`#/s3/cartepers`) con elenco, rimborsi di cassa e due moduli. Non cancellare mai: i pagamenti si annullano con `annullato_il` e motivo.
- Primo caso: Cromo ET2070 (424,56 €, 20/03/2026), pagata per errore con la carta personale di Valerio: da rimborsare.
- **Data dei rimborsi di carte personali (titolare, 20/11/2026, migrazione `0521`)**: il rimborso si mette il giorno dopo il pagamento se in cassa c'è disponibilità, altrimenti il primo giorno successivo in cui c'è. Disponibilità di cassa a fine giornata = contanti dei corrispettivi (`corrispettivi.pagato_contanti`) + movimenti della Prima nota cassa − contanti versati in banca («vers. contanti» sul conto BPM 5462), dal 01/01/2026 (funzione `cassa_prima_data_disponibile`). Se non si indica la data, `rimborso_carte_personali_registra` la calcola così; senza disponibilità fino a oggi si ferma e chiede una data. Attenzione: il saldo di cassa calcolato così è negativo da maggio (versamenti in banca e pagamenti dichiarati in contanti superano gli incassi), quindi oggi non c'è disponibilità: serve registrare le entrate di contanti o i prelievi.
- **Corrispettivi: giorni senza file (titolare, 20/11/2026, `0524`, precisazione 26/11/2026)**: un giorno senza XML del corrispettivo nell’archivio o con «nessuna attività» può essere una chiusura cassa NON inviata: il corrispettivo del giorno dopo comprende anche quel giorno e il suo importo è più alto del normale. Non è un buco di incassi e non va riempito. Chiusure vere registrate: 26/01–09/03/2026 (dichiarazione del titolare, con l’XML serale 09/03 da attribuire sull’originale) e 15–22/08/2026. Le vendite XML del 13–14 e 24–25 agosto sono compatibili con la chiusura puntuale 15–22; il ricordo generale 13–25 è indicativo, non deve sovrascrivere queste date più precise.
- **Saldo di cassa iniziale e giornaliero (titolare, 20/11/2026, migrazione `0525`)**: il saldo di cassa al 01/01/2026 è 3.500 € ed è MODIFICABILE dalla pagina Cassa (tabella `cassa_riporti`, funzione `cassa_riporto_imposta`: il vecchio valore si annulla e resta nello storico). Saldo giornaliero = riporto + contanti dei corrispettivi + movimenti della Prima nota cassa − contanti versati in banca (vista `cassa_saldo_giornaliero`). 08/03/2026 (domenica) e 05/04/2026 (Pasqua): chiusi (titolare).

## Estratti: sempre il PDF (titolare, 20/11/2026, migrazioni `0529`, `0530`)
- Quando viene chiesto un estratto, fornire il PDF originale o il collegamento alla copia autorizzata. Un riepilogo si può allegare come supporto.
- Nella sezione Estratti si verifica per conto e mese che «Apri» e «Scarica» recuperino il PDF. Si apre prima la copia verificata in Storage. Per gli originali ancora da recuperare resta il collegamento storico.
- Un PDF nuovo si legge dal contenuto, si importa attraverso la procedura del conto e si collega all’originale archiviato. Il percorso dipende dal canale supportato.

## PayPal e SumUp: si scaricano dalle API (titolare, 20/11/2026, migrazioni `0531`, `0532`)
- Per PayPal e SumUp non si chiedono estratti al titolare: i movimenti arrivano dalle API (`paypal-sync`, `sumup-sync`, ogni ora). Il collegamento PayPal della sessione (`list_transactions`, massimo 31 giorni) serve per controllare che i dati del database siano completi.
- I PDF ufficiali PayPal si scaricano dal portale. Se mancano, un riepilogo mensile dai dati API conserva la dicitura «riepilogo da API» e la propria provenienza.

- Se nella posta della società non c'è nessuna fattura di un fornitore (OpenAI), nel file si scrive «senza fattura, non arriva per email».

## Estratto conto PayPal generato dai dati contabili (titolare, 20/11/2026, migrazioni `0534`, `0535`)
- Nella pagina Estratti il pulsante «Genera estratto conto PayPal» crea il documento del mese scelto con la funzione `paypal_estratto_mese(anno, mese)`: movimenti PayPal + addebito sul conto BPM + fattura pagata (italiana: `banca_collegamenti` del movimento che ha caricato PayPal; estera: `fatture_estere.paypal_id`) + rimborsi + motivo se manca la fattura.
- La logica sta nel database, non nel browser e non negli script: se cambia (nuove regole di collegamento, nuovi motivi) si modifica la funzione con una migrazione e il documento cambia da solo. Pagamento e caricamento dal conto si accoppiano per data, valuta e importo, in ordine di orario.
- Non è il PDF ufficiale PayPal: il documento lo dice sempre in alto.

## Estratto PayPal: riferimenti e confronto con l'ufficiale (titolare, 20/11/2026, migrazioni `0536`–`0538`)
- Gli estratti ufficiali PayPal si acquisiscono dal PDF attraverso il lettore previsto, conservando testo estratto, originale e provenienza.
- Il documento generato dal gestionale riporta sempre i riferimenti scritti nei PDF ufficiali (tabella `paypal_conto`: codice conto commerciante, ID PayPal, intestatario, gestore, sede, R.C.S.) e il mandato SEPA (SDD) dell'addebito sulla banca, e se esiste l'estratto ufficiale del mese lo confronta (numero di movimenti e saldi): se non coincide lo scrive.
- Dove le API PayPal e l'estratto ufficiale differiscono vale l'estratto ufficiale: va caricato e i movimenti mancanti entrano da lì (caso agosto 2026: 2 trasferimenti).

## Elenchi di pagamenti: sempre la «Natura» (titolare, 20/11/2026)
- In ogni elenco di pagamenti dato al titolare, ogni riga dice la **natura**: stipendio (anche acconto), finanziamento soci, prestito, rimborso, pagamento fornitore, abbonamento, tributo, spese carta… Per i bonifici a persone (soci, dipendenti) è obbligatoria e si scrive da dove arriva (partitario stipendi, `finanziamenti_soci`, `prima_nota`); se non è certa si scrive «da confermare» e si chiede.
- Un bonifico che compare in banca e non nell'elenco del titolare si aggiunge comunque, segnato «non nel tuo elenco».

## Riconciliazione PayPal (titolare, 20/11/2026, migrazioni `0539`, `0540`)
- Quando arrivano estratti PayPal ufficiali: (1) leggere il testo e confrontare movimento per movimento (id, data, importo, valuta) con `paypal_movimenti`; (2) caricarli se il periodo non c'è già; (3) controllare che ogni caricamento dal conto sia agganciato a un addebito SDD della banca (`movimento_banca_id`); (4) collegare ai pagamenti le fatture con la regola prudente: importo uguale al centesimo, fornitore uguale al beneficiario, fattura da 5 giorni prima a 30 dopo, una sola possibilità, pagamento passato dalla banca, niente note di credito. Il resto va in un elenco «da verificare»; non si collega a occhio.
- Pagamenti PayPal pagati con la carta collegata (`finanziamento = 'carta'`) non hanno un movimento banca: si chiudono con l'estratto della carta.
- Se due PDF dello stesso mese hanno date diverse per lo stesso movimento, si controlla con l'estratto della carta o della banca e si corregge la data (caso Aruba 17/09/2025).
