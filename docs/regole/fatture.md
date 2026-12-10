# Fatture, fornitori e acquisti

[Regole comuni](../AGENT_RULES.md)

## Fatture ricevute
- Le fatture ricevute appartengono all'ERP.
- Campi canonici: `invoice_date`, `invoice_number`, `total_amount`.
- Non usare come fonte principale i campi storici derivati (`data_documento`, `totale`): possono mancare.
- Per cercare ID fattura storici usare gli helper canonici.
- Una fattura emessa dall'azienda (`cedente = FISCAL_COMPANY_ID`) non va mai nella collezione delle fatture fornitori.
- Il caricamento manuale non ripete scritture alla cieca. Una richiesta interrotta senza conferma resta "da verificare". Dopo una ricarica un job noto si segue con il suo ID, senza secondo invio.
- Il secondo import della stessa fattura non produce un secondo movimento né un secondo evento.
- `fattura.created` deve produrre i suoi effetti (partita, alert, audit, flussi a valle) in modo idempotente.

## Importi strutturati
- Si distinguono sempre tre casi: importo assente (`None`), zero esplicito, dato invalido (errore). Il motore è `parse_importo_documento` (modulo `numeri_italiani`).
- Conversione con Decimal, arrotondamento al centesimo (ROUND_HALF_UP).
- Formati ambigui (es. `1.234`) richiedono verifica.
- Un importo obbligatorio assente o invalido blocca il salvataggio. Le commissioni omesse restano sconosciute.
- L'IVA non esposta sull'originale resta vuota (`None`) anche dopo importazione e conferma. Mai inventare zero o aliquote (niente 22% presunto).
- `iva_detraibile` assente significa "non deciso", non zero. Una fattura senza classificazione IVA non passa come classificata. Il periodo è `periodo_iva_attribuito`.

## Fatture estere
- Le fatture estere (UE ed extra UE) ricevute da Gmail seguono il lettore PDF e la coda `/fatture-estere-verifica`, con fonte, originale e dati da confermare.
- Società di recupero crediti (titolare, 29/10/2026): i mittenti con tipo «recupero_crediti» in Mittenti Email (anche dentro una busta PEC) si leggono senza parole chiave e ogni allegato, o il messaggio stesso se la lettera è nel testo, si archivia come `sollecito_recupero_crediti` tramite `_archive_non_payment_document`: documento di supporto, `obligation_status` NON_APPLICABILE, mai prova di pagamento, fattura, bonifico o debito. Le spese di mora che chiedono non sono dovute. Servono solo alla riconciliazione, per spiegare un bonifico unico che paga più fatture. Li archivia solo il lettore con i cursori; la classificazione manuale per nome file non li cambia. Un sollecito può essere indirizzato a un amministratore o al conducente (Valerio, Vincenzo, Antonietta Ceraldi): se è inoltrato nel testo, vale come della società solo se nel testo compaiono l'indirizzo della società di recupero e «Ceraldi Group»; altrimenti, se viene dalla famiglia, resta «da decidere». Le email della famiglia si leggono per intero (anche senza allegati) solo per questo e per il registro.
- Dalla posta Gmail entrano solo le fatture estere (titolare, 29/10/2026). Una fattura PDF italiana arrivata per email è una copia di cortesia e non si salva: la fattura vera è l'XML dello SDI, che arriva per PEC. Restano ammessi i mittenti configurati come «fattura estera» e i file FatturaPA. Il registro della posta segna questi allegati come «fattura». Il messaggio conta come già letto: se in seguito il mittente viene configurato come «fattura estera», quella email non si rilegge da sola.
- Gli identificativi italiani possono essere "IT + 11 cifre" o solo 11 cifre. Un identificativo assente o illeggibile richiede verifica e non prova che il fornitore sia estero.
- Il ricalcolo storico senza riepilogo non stima il 22% per identificativi esteri o ignoti.
- Una fattura estera non espone IVA italiana. Se l'IVA c'è, la fattura segue le regole italiane.
- Le bolle doganali non sono gestite qui: si trattano con il commercialista. L'autofattura si emette su Aruba; il gestionale non la emette, ma ne controlla la presenza e i tempi (titolare, 08/12/2026: vedi le regole sulle fatture estere in [fisco](fisco.md#fatture-estere-impresasemplice-decisione-del-titolare-12112026)).

## Fattura e pagamento sono fatti distinti
- Fattura: dare costo (e IVA se applicabile), avere debito fornitore.
- Pagamento: dare debito fornitore, avere banca/cassa. Il pagamento non genera di nuovo il costo. Vale lo stesso per stipendi, F24, contributi, ritenute.
- La conferma della lettura di una fattura non è prova di pagamento. Anche il metodo del fornitore non prova un pagamento.
- Il collegamento al pagamento riusa i motori canonici (bonifico, estratto conto, PayPal, carta). Fonti e quote restano distinte, per non contare due volte l'operazione carta e l'addebito cumulativo.
- Disposto, dichiarato, documentato e riscontrato in banca sono fasi dello stesso pagamento: non si sommano. La banca arricchisce il pagamento esistente, non ne crea un secondo.

## Stato pagamento (un solo motore)
- La domanda "è pagata?" ha un solo motore logico. Non leggere i campi storici concorrenti (`stato`, `stato_pagamento`, `payment_status`, `pagato`, `paid`): passare dagli helper canonici.
- Non aggiungere nuovi campi di stato. Obiettivo: persistenza coerente e viste derivate.
- Saldo documentato = dovuto rettificato meno pagamenti validi attribuiti (al netto degli storni). Residuo = massimo tra saldo e zero. Eccedenze e crediti restano separati e spiegati.
- Con dovuto ignoto, saldo e residuo restano ignoti.
- Disposizioni e dichiarazioni non provate non riducono il residuo documentato; la posizione dichiarata resta etichettata.
- Le quote attive non superano il pagamento disponibile né il dovuto. Per una nuova quota verificare prima il residuo. Per una rettifica escludere la quota sostituita e conservare lo storico. Anticipi ed eccedenze hanno posizioni distinte.

## Metodo di pagamento del fornitore
- Per una fattura ricevuta vale il metodo scelto dal titolare nella scheda del fornitore. La scheda esatta prevale anche quando il metodo è vuoto. Per soggetti duplicati si usa una sola scheda con identità fiscale documentata. Nome, modalità di pagamento, scadenza e IBAN dell'XML conservano valore informativo.
- Una fattura senza metodo resta da decidere. Il debito e le prove restano visibili e l'automatismo non registra movimenti di cassa.
- «Cassa» si applica alle nuove fatture secondo la regola del titolare del 22 novembre. «Banca» attende il pagamento tracciato, «misto» richiede la decisione sulla quota e «non si paga» chiude la coda.

- Il pagamento tracciato si riscontra con movimento e prova compatibili. Una dichiarazione resta distinguibile dal riscontro.
- Un assegno emesso resta da riscontrare in banca con il numero integrale e il contesto del conto.
- Le note di credito TD04/TD08 non generano entrate di cassa automatiche.
- Le prove già collegate e le registrazioni storiche conservano la provenienza. Il cambio di metodo opera sulle nuove fatture. Quando il backup storico indica «pagata» con metodo letto dall'XML o di origine sconosciuta, occorre una prova autonoma.

- Una scheda storica identificata dalla P.IVA si aggiorna, non si ricrea. Salvare la scheda senza cambiare il metodo non modifica le fatture. La propagazione parte solo se la scelta cambia.
- I riepiloghi fatture della scheda si calcolano dagli originali attivi: mai salvarli con l'anagrafica.
- Il recupero da copie vecchie richiede identità fiscale univoca, backup, controllo di concorrenza e audit, e non sostituisce mai una scelta attuale.

## Scadenze
- Le fatture fornitore non hanno scadenza operativa automatica. Decide il titolare quando pagare.
- Non inventare scadenze: né +30 giorni, né data XML, né condizioni commerciali trasformate in agenda.
- F24 e stipendi mantengono le loro scadenze reali.

## Partite aperte
- Il pregresso senza partita aperta si recupera con il recupero canonico. Mai creare partite a mano con SQL.

## Note di credito
- TD04/TD08 non sono costo: invertono la scrittura e diminuiscono costo, IVA a credito e debito. L'eventuale rimborso chiude la nota di credito.
- Le note di credito storiche col segno sbagliato si correggono **tutte insieme**, con anteprima dell'elenco completo e conferma una sola volta.
- La correzione è uno storno con scritture corrette, mai una cancellazione.
- Nel calcolo del saldo seguono il proprio segno, senza forzarle nel caso a debito.

## Identità fornitore
- Ordine di identità: P.IVA valida, poi CF, poi id esterno verificato.
- Un cambio di ragione sociale non crea un nuovo fornitore.
- **Stesso nome con P.IVA diversa = soggetti diversi. Mai unirli**, nemmeno per somiglianza di categoria, formato o prezzo.
- Doppioni certi e probabili sono gestiti dal motore canonico. La fusione è soft e mantiene lo storico.
- La P.IVA registrata prevale sugli alias.

## Memoria fiscale fornitori e IVA
- `profilo_fiscale` dell'anagrafica è la fonte operativa. Il file versionato dei profili è solo una sorgente per l'import esplicito. Anteprima e applicazione non creano fornitori, non cambiano pagamenti, non riclassificano lo storico.
- Nessun ATECO è "verificato" senza fonte ufficiale riferita a quella società.
- Il classificatore consulta prima identità fiscale e anagrafica, poi le righe. Attività del venditore non prova uso, inerenza o pro rata dell'acquirente. Fonti secondarie, identità ambigue o contraddizioni non autorizzano una percentuale.
- Aliquota esposta, percentuale di detrazione IVA, deducibilità del costo e ammortamento sono dati distinti. Il 70% dell'art. 164 (auto promiscue) riguarda i costi, non è IVA70. Nessun IVA50 fisso sulla telefonia. Uso del veicolo e quota telefonia vanno documentati.
- Le condizioni si confermano sulla fattura con fonte, periodo di validità e audit. Le regole condizionali verificate valgono per il 2026.
- La valutazione ha percentuale esplicita 0..1; l'incertezza è `None`/`DA_VERIFICARE`, mai zero inventato. Liquidazioni confermate e IVA utilizzata restano protette.
- Keyword corte: evitare falsi positivi (es. `TRE` dentro `EXTREME`).
- **IVA non detraibile:** il programma applica una **regola propria di detraibilità** (percentuali, tipo di bene, ecc.) sulla nostra contabilità e la **confronta con la scelta del commercialista**. Non lo sostituisce: segnala le differenze, così il titolare può dire chi ha sbagliato.
- Detraibilità IVA su acquisti (regola propria del programma, da confrontare con il commercialista; fonti da verificare su normativa vigente):
  - Autoveicoli stradali a motore: 40% (art. 19-bis1, lett. c e d, DPR 633/72) se non usati esclusivamente nell'attività. Detrazione piena per i veicoli usati solo come strumento dell'attività (agenti e rappresentanti di commercio, imprese che vendono, noleggiano o danno in leasing veicoli, e simili).
  - Telefonia: telefonia fissa e mobile a uso esclusivo aziendale 100%. Mobile a uso promiscuo: fonti discordanti. Alcune tabelle professionali indicano il 50%, altre sostengono che il limite fisso sia stato abrogato nel 2008 e che valga l'uso professionale documentato. Da confermare con il commercialista: fino ad allora il programma segnala e non applica una percentuale.
  - Spese di rappresentanza: IVA indetraibile (lett. h); omaggi sotto 50 euro di valore esclusi dal divieto.
  - Omaggi di valore unitario fino a 50 euro: IVA detraibile al 100%. Oltre 50 euro: indetraibile. Trasferte di dipendenti e collaboratori (alberghi e ristoranti con fattura e inerenza documentata): 100%.
  - Pro-rata: per chi ha sia operazioni imponibili sia esenti, la detrazione segue la percentuale di pro-rata (operazioni con diritto a detrazione sul volume d'affari). Acquisti per operazioni esenti o per uso privato: detrazione nulla.
  - Alberghi e ristoranti: dal 1 settembre 2008 non c'è più l'indetraibilità specifica. Vale la regola generale dell'art. 19: spesa inerente e documentata da fattura. Una fonte del 2024 richiede la fattura elettronica del ristoratore: da verificare.
  - Dove il programma e il commercialista divergono si mostra il caso: decide il titolare.
- Deducibilità del costo (imposte sul reddito, distinta dalla detrazione IVA): riferimento indicativo da confermare con il commercialista, da fonte secondaria. Deducibili al 100%: affitti della sede, personale e contributi, materie prime e merci, pubblicità, consulenze, utenze, software, beni strumentali sotto 516,46 euro. Parziali: telefonia 80%, alberghi e ristoranti 75%, autovetture 20% (autocarri 100%), spese di rappresentanza entro limiti sui ricavi. Indeducibili: spese personali dei soci, sanzioni e multe, costi privi di documentazione idonea. Il gestionale registra e segnala: la deduzione la decide il commercialista.

## Righe acquisti
- Le righe acquisti si leggono dall'archivio delle fatture. Le classificazioni si registrano nel dominio che le gestisce.
- Classificazione non confermata = `DA_VERIFICARE`. L'AI produce proposte, mai scritture contabili.

## Ordini
- Ogni reparto chiede merce da "Richiedi merce"; la richiesta conserva chi l'ha inserita.
- La Lavagna è consegna dalla scorta interna, non un ordine al fornitore.
- Il Carrello ordini raccoglie le richieste da valutare. Restano riservati al titolare, anche lato server: conferma ordine, quantità definitiva, scelta/invio al fornitore.
- Ogni riga conserva: autore, prodotto, quantità, unità, fornitore (se scelto), prezzo, aliquota IVA, imponibile, IVA, totale. I valori si ricalcolano a ogni variazione. Mai totali incoerenti.
- Nessun invio o acquisto automatico. Le righe ripetute con prezzo "da verificare" non si inviano.
- Lo storico ordini somma solo stati inviati/ricevuti; bozze e annullati non sono spesa. La voce si chiama "imponibile ordinato noto". Importi mancanti non diventano zero. IVA mancante resta da verificare.
- Si trasferiscono le logiche del minisito Ordini, mai i suoi dati, credenziali o cache. Non riattivare un'app ordini parallela. Tutte le API ordini richiedono amministratore.

## Confronto prezzi
- Il confronto fornitori usa una sola fonte e l'identità fiscale canonica. Catalogo e ordini leggono lo stesso confronto.
- Un prezzo pagato deriva solo dalle righe delle fatture XML attive. Catalogo e listino non sono acquisti. Il listino si mostra sempre come "listino" con data della fonte.
- Ordini → Compra → «Già acquistati» e la sua ricerca coprono TUTTE le righe delle fatture XML ricevute dal 1° gennaio dell'anno corrente a oggi (non solo l'ultima fattura) e NIENTE degli anni precedenti: il prezzo può essere cambiato e il fornitore può non esistere più. Una riga di fattura dell'anno non riconosciuta da un prodotto del catalogo compare comunque (voce `fattura:<chiave>`). Non aggiungere sezioni «acquistati in passato». Regola dell'utente, 27/10/2026.
- Il costo storico è il netto effettivo `prezzo_totale / quantita`. Si conserva il codice articolo del fornitore. Nessuna conversione implicita di valuta.
- Storico prezzi d'acquisto (titolare, 09/12/2026): lotti e magazzino restano solo 2026, ma l'andamento dei prezzi legge tutte le fatture ricevute. Le fatture XML anteriori al 2026 già archiviate in Storage si leggono solo per le righe di prezzo nel registro `prezzi_acquisto_storico` (funzione `storico-prezzi`, coda `storico_prezzi_coda`, esiti in `prezzi_storico_letture`). Il registro non crea fatture, soggetti, lotti, giacenze, pagamenti o scritture. La vista `prezzi_acquisto_righe` unisce le righe delle fatture registrate (2026) e lo storico, con costo netto e nome nostro dal dizionario. «Già acquistati» e il riordino continuano a usare solo l'anno corrente.
- Elenco AdE delle fatture ricevute (titolare, 09/12/2026): l'export CSV della Consultazione "Fatture ricevute" entra in `cassetto_fatture_ricevute` (una riga per identificativo SdI) solo tramite `cassetto_ricevute_importa`, chiamata dalla funzione `cassetto-ricevute` (righe dirette o CSV caricato con link firmato in `archivio-originali/import-ade/`). `cassetto_ricevute_collega()` abbina per partita IVA + numero + data, solo se il risultato è unico: stato `registrata` (in `fatture`), `solo_storico` (XML letto per i prezzi) o `mancante`. Si rilancia dopo ogni giro dello storico. Non crea fatture né soggetti.
- Il confronto è per pezzo/confezione coerente (non kg o litro se l'unità commerciale è il cartone). Il prezzo vale come cartone se l'unità è cartone o se la confezione dichiara N pezzi compatibili. Mai dividere senza confezione determinabile. Confezione ignota: nessun falso "migliore".
- **Decisione:** il programma sceglie il prezzo più basso **solo se formato e unità coincidono**. Se differiscono (es. 1 kg contro 10 kg, oltre **3 volte** tra minimo e massimo per pezzo), l'anomalia è dichiarata, **decide il titolare** e l'ordine resta fermo.
- Sconto occasionale: non è permanente. Il netto pagato resta nello storico. Per prevedere un riacquisto si usa il prezzo prima dello sconto (se documentato) e si segnala lo sconto da riconfermare. Senza prezzo pre-sconto non si inventa un prezzo futuro. Il titolare può confermare lo sconto solo per quell'ordine (`prezzo_fonte=sconto_confermato_per_ordine`), senza cambiare listino o previsioni. Aggiornare i prezzi non cancella omaggio o sconto confermato.
- Acquisti del periodo: tutte le fatture attive con data documento XML dall'1 gennaio dell'anno corrente. Data di ricezione e di importazione non sostituiscono la data documento. Anni precedenti archiviati, non acquisti correnti.
- Nel dettaglio fornitore: imponibile, aliquota, IVA, totale e unità separati. IVA assente = da verificare. Zero dichiarato in XML = zero.
- Le associazioni di nomi possono includere fornitori mai acquistati: si conservano per le fatture future. Mostrare la fonte reale e la fattura apribile.

## Omaggi e sconti
- Esiste una pagina unica **"Omaggi ricevuti"**.
- **Acquaviva:** ogni 10 cartoni pagati matura 1 cartone omaggio a scelta. Il saldo è cumulativo su tutti gli anni, non scade se la scelta è rinviata. Il calcolo di quando riceverlo e quanti colli ordinare per recuperare il pregresso esiste ed è collegato al modulo ordini: propone un prodotto in omaggio oltre i 10 colli ordinati.
- La **visualizzazione** segue `annoGlobale`: fatture, maturati e ricevuti dell'anno, riporto separato, saldo del periodo. Il registro cumulativo non cambia e il filtro non cancella crediti. Date mancanti sono "da verificare".
- Il "10+1" vale solo per Acquaviva. Per gli altri fornitori gli omaggi si registrano a mano.
- Acquisti, richieste in ordini aperti e omaggi ricevuti sono stati diversi. Una prenotazione non è una consegna. Le bozze annullate liberano la prenotazione.
- Riga omaggio: prodotto identificabile, quantità e cartoni documentati, netto zero (anche sconto 100%). Una riduzione parziale di prezzo non è un omaggio. La nota "+1 CARTONE IN OMAGGIO" non prova la consegna. Unità vuote o senza conversione certa non diventano cartoni. Note di credito e dati dubbi si segnalano, non si compensano a intuito.
- Nel carrello l'omaggio ha flag separato, prezzo zero, codice e unità conservati (bozza, messaggio, PDF) e non aumenta il totale. Il controllo prima dell'invio blocca omaggi oltre il saldo proiettato. Un omaggio consegnato in parte lascia solo il residuo.
- Sconto di prezzo e cartone omaggio sono fenomeni distinti: uno sconto parziale non consuma né crea cartoni.

## Richieste merce
- Il collaboratore può chiedere un ingrediente generico senza scegliere il fornitore. Il programma propone prodotti realmente presenti nelle fatture XML; sceglie il titolare nel carrello.
- Una richiesta specifica conserva tutte le caratteristiche (marca, percentuale, formato, confezione). Percentuali diverse o assenti non identificano lo stesso articolo.
- Se non esiste un prodotto identico, il programma propone **alternative simili, ben etichettate come tali**, da confermare prima dell'ordine. La richiesta originale non viene modificata.
- La scelta del titolare conserva codice, descrizione e prezzo XML. Cambiando fornitore a mano si azzerano prezzo, IVA e codice della proposta precedente. Se l'unità cambia, la quantità riparte da 1 e va verificata.
- Questa ricerca non si estende ad abbinamenti ricette, giacenze o riconciliazioni.

## Prodotti generali e catalogo
- Finestra d'ordine di un fornitore: la ricerca trova prima gli articoli acquistati in fattura, poi quelli del suo catalogo mai acquistati e, con almeno tre lettere, anche gli altri cataloghi (MEPA, SAIMA). Aggiungere un articolo di un altro catalogo lo mette nel carrello ordini del suo fornitore, con il confronto prezzi di sempre; senza prezzo resta «da concordare».
- Il catalogo non è prova di acquisto: non crea acquisti, prezzi pagati, saldi o fornitori acquistati e non riscrive codici o prove delle fatture.
- EAN bottiglia ed EAN imballo hanno etichette distinte. Vuoti o trattini non diventano zero. Le quantità per pallet non sono pezzi per cartone.
- L'arricchimento richiede identità univoca di prodotto e formato, oppure GTIN verificato. Dati di imballo non passano tra formati discordanti.
- Schede mancanti o illeggibili restano "da verificare", senza inventare campi.

## Fatture emesse e ricavi
- La fonte ordinaria dei ricavi sono i corrispettivi RT. Catena: vendita, corrispettivo, eventuale fattura emessa. Una vendita reale = un solo ricavo.
- Fattura emessa dopo scontrino: si conserva e si collega al corrispettivo; non aumenta ricavi, IVA né crediti cliente.
- **Fattura emessa senza scontrino:** vale la regola della sezione «Corrispettivi e ricavi» del capitolo fisco (lettura della dicitura nell'XML e flag «già nei corrispettivi sì/no» del titolare, 06/11/2026). Non si decide mai dal solo importo.
- Import (titolare, 06/11/2026): una FatturaPA con cedente la nostra P.IVA è emessa, da ogni ingresso, anche dagli ZIP «ExportFattureInviate» del portale; tutti gli anni, non solo quello attivo. Doppione = stesso XML (sha256) oppure stessi numero e data con cliente e totale coerenti: `nuovi = 0`. Stessi numero e data con cliente o totale diversi: conflitto da verificare, nulla si sovrascrive.
- Un incasso bancario può essere collegato a una fattura citata con riferimenti sufficienti. L'importo al centesimo distingue saldo, acconto e differenza. Le differenze prive di causale o riferimenti sufficienti restano da verificare. Ricavo, IVA e incasso sono fatti distinti.
- Fattura citata ma mancante (titolare, 06/11/2026): se la causale cita una fattura emessa (con serie, anno o data) che non è nel gestionale, non si inventa nulla: il movimento resta non riconciliato e compare il promemoria `INC_FATTURA_EMESSA_MANCANTE` «Scarica le fatture emesse dal portale (Fatture e Corrispettivi / SDI) e caricale: manca la fattura n … del …». Si chiude quando la fattura è caricata e l'incasso collegato. Le causali di rimborso o storno non aprono promemoria.
- Le fatture emesse si archiviano con storico. Con incassi registrati serve prima lo storno delle quote e delle scritture dipendenti.
- Il writer canonico verifica residuo e riferimenti dopo aver riletto la fattura. Ogni movimento, quota e riga di Prima Nota si conta una volta. Le modifiche concorrenti non sovrascrivono un esito confermato. Storni e ricalcolo usano lo stesso percorso.
- Il foglio corrispettivi distingue le fatture comprese nella chiusura RT da quelle autonome. L'incasso segue il metodo confermato dal titolare e la prova prevista per Cassa, POS o Banca. Se manca la chiusura RT, si mostra la fattura con il dato RT mancante. Per correggere una registrazione di incasso si usa lo storno dalla fattura.

- Tutte le fatture e tutti i corrispettivi devono entrare, anche del 2024 e prima, come dati storici (statistiche e confronti, non cassa, banca o pagato/non pagato). Le italiane arrivano da PEC/XML, dalla posta solo le estere.
## Fatture estere e italiane (titolare, 20/11/2026)
- Il paese fiscale del fornitore viene dalla partita IVA letta nel documento. La decisione sull'identità usa il soggetto fiscale canonico.
- Il backup delle fatture del titolare (`backup_fatture_ceraldi_*.json`) si usa per i dati mancanti (numero assegno, pagamenti di gruppo); il collegamento si fa solo se l'importo coincide al centesimo con il movimento in banca.

## Archivio storico delle fatture (titolare, 10/12/2026)
- Le fatture ricevute prima del 2026 (2019-2025, da Cassetto fiscale e XML in archivio) si consultano in Fatture › Archivio storico, in sola lettura. Non sono da pagare, non si riconciliano, non entrano in prima nota cassa o banca, IVA o avvisi: la contabilità parte dal 2026.
- Servono per l’andamento dei prezzi (Righe acquisti) e per il volume d’affari per fornitore e per anno (scheda fornitore), anche per capire se una fattura manca in un anno.
- Fonti: `cassetto_fatture_ricevute` (testate), `prezzi_acquisto_storico` (righe), viste `fatture_archivio`, `fatture_archivio_mesi`, `fornitori_volume_anni`, `prezzi_acquisto_righe` (storico + 2026). Il lettore delle fatture registrate resta dal 2026.
