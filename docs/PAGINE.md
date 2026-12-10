# Schede delle pagine

Ogni pagina del gestionale ha una scheda: scopo, chi la usa, dati letti e scritti, scaletta operativa. Si scrive prima di cambiare la pagina ([piano](PROGETTO.md#piano-di-implementazione-lordine-in-cui-si-costruisce)). [Regole comuni](AGENT_RULES.md).

File generato da `strumenti/genera_schede_pagine.js`. Non si modifica a mano: si scrive in `docs/pagine/schede.json`.

| Area | Schede compilate | Pagine |
| --- | --- | --- |
| [ERP](#pagine-erp) | 68 | 68 |
| [HR](#pagine-hr) | 27 | 27 |
| [Lotti](#pagine-lotti) | 21 | 21 |
| [Menu](#pagine-menu) | 3 | 3 |
| [B&B](#pagine-bb) | 10 | 10 |

Totale: 129 schede compilate su 129 pagine.

## Pagine: ERP

### Pagine iniziali

#### Cose da guardare

Indirizzo: `#/s1/cose-da-guardare`

Scopo: Dire ogni mattina cosa serve al titolare: cosa caricare, cosa decidere, cosa controllare.

Chi la usa: Titolare

Legge: `cose_da_guardare()`, `da_caricare()`, `controllo_giornaliero_avanzamento()`

Scrive: nessuno

Scaletta operativa:
1. Apri «Da caricare»: ogni voce rossa dice cosa caricare (estratto conto, corrispettivi XML dal … al …, buste paga) e porta alla pagina giusta.
2. Carica il dato richiesto: la voce sparisce quando il dato c'è.
3. Apri «Serve a te»: prima le voci rosse (da fare), poi le gialle (da controllare).
4. Controlla «Tributi: la cifra torna?» e l'avanzamento delle verifiche.

#### Dashboard

Indirizzo: `#/s1/dashboard`

Scopo: Riepilogo dell'attività: ogni numero rimanda alla pagina che lo produce.

Chi la usa: Titolare

Scaletta operativa:
1. Guarda i numeri: fatture ricevute, chiusure di cassa, prima nota per registro, stato dei pagamenti.
2. Tocca una carta o una riga: si apre l'elenco dei documenti che la compongono (Fatture, Corrispettivi, Prima nota).
3. Per gli stati «Bonifico da collegare», «Metodo misto da decidere», «Fornitore senza metodo», «Cassa da verificare» usa «Collega i pagamenti».

#### Alert

Indirizzo: `#/s1/alert`

Scopo: Mostrare ciò che richiede un controllo o un intervento, leggendo dal database senza cambiare nulla.

Chi la usa: Titolare

Scaletta operativa:
1. Apri le voci dell'elenco.
2. Vai alla pagina indicata e risolvi lì: da qui non si modifica nulla.

#### Inserisci

Indirizzo: `#/s1/inserisci`

Scopo: Registrare a mano un'entrata o un'uscita, alla data del fatto, dal 01/01/2026 in poi.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il registro: Prima Nota Cassa, Prima Nota Banca, Mastercard, SumUp o Carte.
2. Scegli Entrata o Uscita, scrivi data (gg/mm/aaaa), importo, metodo, categoria e descrizione.
3. Premi «Salva».
4. Se hai sbagliato, premi «Annulla»: la riga non si cancella, resta annullata con la data.

#### Importa

Indirizzo: `#/s1/importa`

Scopo: Caricare fatture e corrispettivi in XML, P7M o ZIP e registrarli.

Chi la usa: Titolare

Legge: `fatture`, `corrispettivi`, `lotti_riepilogo_import()`

Scrive: `fatture`, `corrispettivi`, `soggetti`

Scaletta operativa:
1. Scegli i file (XML, P7M o ZIP) e premi «Importa file».
2. Leggi l'esito: Già presenti, Registrati, Scartati.
3. Se compaiono «Decidi i prodotti» o «Classifica fornitori», aprili e decidi.
4. I doppioni si scartano da soli; non si importano due volte.

### Fatture e documenti

#### Fatture

Indirizzo: `#/s2/fatture`

Scopo: Elenco delle fatture ricevute con fornitore, importo, stato di pagamento e originale.

Chi la usa: Titolare, commercialista

Legge: `fatture`, `soggetti`

Scrive: nessuno

Scaletta operativa:
1. Filtra per anno, fornitore o stato.
2. Apri la fattura: l'originale XML è in Storage.
3. Da qui vai al pagamento collegato o a «Da pagare» se è aperta.
4. Arrivando dalla Dashboard con uno stato di pagamento, l'elenco mostra solo quelle fatture 2026 con la spiegazione; «Mostra tutte le fatture» toglie il filtro.
5. «Archivio storico»: fatture ricevute 2019-2025 in sola lettura (anno e mese a scelta). Non sono da pagare, non si riconciliano e non vanno in prima nota; si aprono con righe, originale XML e volume d'affari del fornitore.

#### Fatture estere

Indirizzo: `#/s2/estere`

Scopo: Fatture di fornitori esteri arrivate per posta, con autofattura TD17/TD18 e pagamento.

Chi la usa: Titolare

Legge: `fatture_estere`, `fatture_estere_autofatture`

Scrive: `fatture_estere`

Scaletta operativa:
1. Controlla che il pagamento sia stato fatto con carta o PayPal aziendale, non con carta personale.
2. Il 2025 è escluso dalle autofatture.
3. Prepara la bozza di autofattura solo dopo il controllo del pagamento.
4. Collega il pagamento dall'estratto della carta, di PayPal o di SumUp.

#### Fatture emesse

Indirizzo: `#/s2/emesse`

Scopo: Elenco delle fatture elettroniche emesse dalla società, lette dai file originali (sola lettura).

Chi la usa: Titolare

Scaletta operativa:
1. Cerca la fattura.
2. Apri l'originale per controllare il dato.

#### Righe acquisti

Indirizzo: `#/s2/righeacquisti`

Scopo: Andamento prezzi: cosa è stato comprato, da chi, quando e a che prezzo (2019-2026).

Chi la usa: Titolare

Scaletta operativa:
1. Cerca per prodotto, fornitore o anno.
2. Tocca una riga: grafico e tabella del prezzo nel tempo, con variazione, minimo e massimo.
3. Se il prodotto ha un nome nostro, il confronto è tra tutti i fornitori.

#### Corrispettivi

Indirizzo: `#/s2/corrispettivi`

Scopo: Chiusure giornaliere del registratore, lette dagli XML dei corrispettivi.

Chi la usa: Titolare

Legge: `corrispettivi`

Scrive: `corrispettivi`

Scaletta operativa:
1. Se «Da caricare» segnala giorni mancanti, scarica gli XML dal portale Fatture e Corrispettivi per quel periodo.
2. Carica gli XML: ogni giorno entra una sola volta.
3. Un giorno di chiusura del locale resta senza corrispettivo: non si stima mai.

#### Fornitori

Indirizzo: `#/s2/fornitori`

Scopo: Anagrafica dei fornitori con metodo di pagamento e regole di magazzino e lotti.

Chi la usa: Titolare

Legge: `soggetti`, `lotti_fornitori`

Scrive: `soggetti`, `lotti_fornitori`

Scaletta operativa:
1. Fornitore nuovo: scegli «cassa o banca».
2. Se vende alimenti: scegli «entra in magazzino» e «entra nei lotti».
3. Spese, buste, cancelleria e spese varie non entrano mai nei lotti.
4. Nella scheda del fornitore: volume d'affari per anno; tocca un anno per l'andamento dei prezzi.

#### Listini fornitori

Indirizzo: `#/s2/listini`

Scopo: Confrontare i prezzi indicativi dei listini dei fornitori (IVA esclusa). Non sono prezzi pagati: il prezzo pagato è quello della fattura.

Chi la usa: Titolare

Scaletta operativa:
1. Filtra per fornitore, categoria o nome nostro.
2. Scegli «Collegamenti da confermare» per i prodotti da collegare al nome nostro.
3. Attiva «Confronta i fornitori» per vedere solo i prodotti presenti in più listini.
4. Conferma i prezzi con i listini originali prima di usarli.

#### Archivio

Indirizzo: `#/s2/archivio`

Scopo: Trovare qualunque documento conservato. Il tipo è quello letto dentro il file, non dal titolo.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca nel nome del file o nel testo letto dai PDF (almeno 4 lettere, al massimo 300 risultati).
2. Apri l'originale.
3. Una cella vuota vuol dire che il dato non c'è.

#### Atti amministrativi

Indirizzo: `#/s2/atti`

Scopo: Seguire gli atti amministrativi aperti e chiusi.

Chi la usa: Titolare

Scaletta operativa:
1. Filtra per stato («Da seguire» o «Chiusi») e per tipo.
2. Apri l'atto e segui la pratica.

#### Scheda protocollo

Indirizzo: `#/s2/protocollo`

Scopo: Vedere il percorso di un singolo documento: da dove arriva, come è stato letto, dove è archiviato e a cosa è collegato (sola lettura).

Chi la usa: Titolare

Scaletta operativa:
1. Cerca il documento per nome.
2. Leggi il percorso e i collegamenti (verbali, cartelle, rate, F24, fascicoli dei tributi, prima nota, posta).
3. Usa «Da verificare» per i documenti con collegamenti incerti.

#### Posta in arrivo

Indirizzo: `#/s2/posta`

Scopo: Mostrare i mittenti da cui arrivano documenti importanti. La posta si legge solo da questi mittenti, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Controlla l'elenco dei mittenti.
2. Premi «Leggi la posta adesso» se non vuoi aspettare la lettura automatica (ogni 5 minuti).

#### Posta da leggere

Indirizzo: `#/s2/posta-parole`

Scopo: Leggere i messaggi di qualunque mittente che contengono una parola chiave (tirocinio, F24, verbale, cartella, disdetta…).

Chi la usa: Titolare

Scaletta operativa:
1. Apri i messaggi trovati: nessun messaggio viene spostato o cancellato.
2. Gli allegati vanno in «00 DA LEGGERE» e il sistema li giudica dal contenuto: «da elaborare» o «da cestinare».
3. Niente si cancella da solo.

### Cassa, banca e pagamenti

#### Prima nota

Indirizzo: `#/s3/registrazioni`

Scopo: Prima nota di cassa e banca: ogni fatto alla sua data.

Chi la usa: Titolare, commercialista

Legge: `prima_nota`

Scrive: `prima_nota`

Scaletta operativa:
1. Scegli cassa o banca e il mese.
2. Controlla le registrazioni automatiche: la data è quella del fatto.
3. Le differenze di cassa o banca si spiegano, non si cancellano.

#### Verifica prima nota

Indirizzo: `#/s3/verificapn`

Scopo: Controllare la prima nota dal 2026: possibili doppioni e registrazioni senza fattura né movimento bancario (sola lettura).

Chi la usa: Titolare

Scaletta operativa:
1. Apri i possibili doppioni e confronta le righe.
2. Apri le registrazioni senza fattura né banca e cerca il documento che le spiega.
3. Correggi nella Prima nota, non da qui.

#### Conti

Indirizzo: `#/s3/conti`

Scopo: Elenco dei conti e degli estratti caricati, con controllo dei saldi.

Chi la usa: Titolare

Scaletta operativa:
1. Un estratto entra solo se saldo iniziale più movimenti fa il saldo finale, al centesimo.
2. Se compare «Salto di saldo», manca un estratto o qualcosa non torna: cerca l'estratto mancante e caricalo.

#### Da collegare

Indirizzo: `#/s3/collegare`

Scopo: Collegare i movimenti di banca ai documenti che li spiegano.

Chi la usa: Titolare

Legge: `movimenti_banca`, `banca_collegamenti`, `documenti_candidati()`

Scrive: `banca_collegamenti`

Scaletta operativa:
1. Apri un movimento senza spiegazione.
2. Guarda i candidati: importo al centesimo, fornitore e data compatibile.
3. Conferma solo se il candidato è uno; con più candidati scegli tu.
4. Se non c'è nessun documento, manca un documento: si chiede, non si inventa.

#### Riconciliazione banca

Indirizzo: `#/s3/riconc`

Scopo: Mostrare i movimenti di banca dal 2026 senza spiegazione, per tipo. Avvisa quanti movimenti restano senza motivo da oltre 30 e 90 giorni e da quando (idea del ritardo di riconciliazione di Dolibarr). Controlla la quadratura di ogni estratto (saldo iniziale + movimenti = saldo finale, e il saldo iniziale è il finale del precedente).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il tipo di movimento.
2. Apri il movimento e collegalo al documento in «Da collegare».

#### Cassa

Indirizzo: `#/s3/cassa`

Scopo: Vedere la cassa del mese dagli XML del registratore: venduto, chiusure, contanti e POS.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il mese.
2. Controlla le chiusure segnate «venduto oltre i pagamenti» o «pagamenti oltre il venduto»: confrontale con lo scontrino di chiusura cartaceo.
3. «Torna con annulli e resi» vuol dire che la differenza è esattamente l'importo annullato o reso, IVA compresa.

#### Coerenza POS

Indirizzo: `#/s3/coerenza`

Scopo: Confrontare per mese l'elettronico degli XML con i POS e il credito verso SumUp.

Chi la usa: Titolare

Scaletta operativa:
1. Apri i giorni «da verificare»: il confronto usa l'elettronico complessivo dell'XML.
2. Ogni scarto al centesimo richiede la verifica dell'originale.
3. Per SumUp, il codice della transazione collega la vendita al payout (riferimento PID e importo complessivo).

#### Assegni

Indirizzo: `#/s3/assegni`

Scopo: Gestire gli assegni passati in banca dal 2026 e quelli da compilare.

Chi la usa: Titolare

Scaletta operativa:
1. Guarda «Assegni da riconciliare» e collegali alla fattura che pagano.
2. Controlla «Compilati, non ancora in banca» e i numeri che mancano nella serie.
3. Crea un nuovo carnet o registra un singolo assegno.
4. Un assegno annullato non compare tra i numeri mancanti.

#### Carnet

Indirizzo: `#/s3/carnet`

Scopo: Elenco dei carnet di assegni dei conti dell'azienda.

Chi la usa: Titolare

Scaletta operativa:
1. Apri il carnet.
2. Ricorda: un assegno compilato o fotografato prova l'emissione, non l'addebito; la banca è l'unica prova.
3. I numeri non si cancellano e non si riusano.

#### Registro assegni

Indirizzo: `#/s3/registro-assegni`

Scopo: Registro di tutti gli assegni, dal modulo libero a quello riconciliato in banca.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca l'assegno.
2. «Rilevato da banca» vuol dire che c'è solo l'addebito: foto, beneficiario e fattura vanno recuperati, non sono inventati.

#### Da pagare

Indirizzo: `#/s3/pagare`

Scopo: Fatture aperte da pagare, con scadenza e metodo.

Chi la usa: Titolare

Legge: `fatture`, `banca_collegamenti`

Scrive: nessuno

Scaletta operativa:
1. Ordina per scadenza.
2. Paga in banca o in cassa: il pagamento si collega quando entra nell'estratto.
3. La fattura si chiude solo con il pagamento riscontrato.

#### Previsione di cassa

Indirizzo: `#/s3/previsione`

Scopo: Previsione di cassa: le uscite note (fatture da pagare, rate dei mutui, tributi) ordinate per scadenza, con il saldo che resterebbe partendo dal saldo dell'ultimo estratto di banca (modificabile).

Chi la usa: Titolare

Legge: `previsione_cassa`, `fatture_scadenze`, `calendario_scadenze`

Scrive: nessuno

Scaletta operativa:
1. Scrivi il saldo del conto di oggi.
2. Leggi le uscite per scadenza e il saldo dopo ciascuna.
3. Tocca una riga per aprire la fattura, il mutuo o i tributi.

#### Partita doppia

Indirizzo: `#/s3/partita-doppia`

Scopo: Partita doppia: piano dei conti, scritture dare/avere generate dalle fatture ricevute e dai pagamenti (prima nota e banca) dal 2026, bilancio di verifica e confronto dei debiti verso fornitori con «Da pagare».

Chi la usa: Titolare

Legge: `bilancio_verifica`, `scritture_squadrate`, `partita_doppia_debiti`, `scritture_righe_elenco`

Scrive: `scritture_genera`

Scaletta operativa:
1. Guarda i conti e i totali dare/avere.
2. Tocca un conto per vedere le scritture che lo compongono.
3. Tocca una scrittura per aprire la fattura.
4. Tocca «Differenze con Da pagare» per vedere dove il gestionale e le scritture non coincidono.

#### Carte personali

Indirizzo: `#/s3/cartepers`

Scopo: Gestire le fatture pagate da una persona con la propria carta, che la società deve rimborsare.

Chi la usa: Titolare

Scaletta operativa:
1. Controlla i pagamenti da rimborsare.
2. Il rimborso è un'uscita della Prima nota cassa «rimborso carte personali»: il sistema la aggancia da solo ogni 15 minuti.
3. Spesa pagata dalla società per un socio: se non è chiaro, chiedi al titolare se è prestito personale.

#### Estratti

Indirizzo: `#/s3/estratti-tutti`

Scopo: Estratti conto di banca, carte, PayPal e SumUp, dal più recente al più vecchio.

Chi la usa: Titolare

Legge: `movimenti_banca`, `estratti`, `estratti_elenco`

Scrive: `movimenti_banca`

Scaletta operativa:
1. Carica l'estratto conto bancario (Saldo e movimenti C/C, PDF) quando «Da caricare» lo chiede.
2. Controlla che il mese sia coperto fino all'ultimo giorno.
3. Apri un movimento: il collegamento porta alla riga evidenziata.

#### Pacchetto commercialista

Indirizzo: `#/s3/pacchetto`

Scopo: Preparare il pacchetto mensile per il commercialista.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il mese.
2. Il pacchetto contiene estratti, Prima nota cassa, assegni con fatture, bonifici emessi, fatture estere, ritenute da pagare e F24 pagati.
3. Scarica ogni elenco in Excel (CSV) o «Scarica tutto» in un file ZIP.
4. Il sistema non spedisce nulla: l'invio lo fai tu.

#### Riconciliazione: stipendi

Indirizzo: `#/s3/riconc-stipendi`

Scopo: Vedere quanto resta da riconciliare tra cedolini e pagamenti degli stipendi.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi il quadro per anno: il «dovuto» viene dai cedolini, il «pagato» dai pagamenti approvati nel partitario.
2. Chiarisci i pagamenti senza prova (bonifico in banca, ricevuta o foglio).
3. I saldi per persona stanno nel Fascicolo paghe.

#### Riconciliazione: documenti

Indirizzo: `#/s3/riconc-documenti`

Scopo: Vedere quanti documenti e pagamenti sono collegati, quali documenti mancano e quali ricevute di bonifico non si trovano in banca (sola lettura).

Chi la usa: Titolare

Scaletta operativa:
1. Guarda i totali dei collegamenti.
2. Apri i documenti attesi e non trovati.
3. Per collegare vai in «Da collegare»: da qui non si collega.

#### Bonifici

Indirizzo: `#/s3/bonifici`

Scopo: Elenco dei bonifici e delle operazioni bancarie letti dai PDF della banca.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca il bonifico.
2. «Trovato in banca» vuol dire che il codice MB della ricevuta compare tra i movimenti dell'estratto.
3. Per le fatture da pagare usa «Da pagare»: da qui non si dispone nessun pagamento.

#### Distinta bonifici

Indirizzo: `#/s3/distinta-bonifici`

Scopo: Distinte dei bonifici letti dai PDF della banca (stessa vista dei Bonifici).

Chi la usa: Titolare

Scaletta operativa:
1. Apri la distinta e controlla le righe.
2. Da qui non si dispone nessun pagamento.

#### PagoPA

Indirizzo: `#/s3/pagopa`

Scopo: Elenco dei pagamenti PagoPA (multe, cartelle e altro) letti dalle ricevute.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca il pagamento.
2. Più documenti dello stesso pagamento si contano una volta.
3. I pagamenti di persone (es. mensa scolastica) sono segnati e non entrano nei totali dell'azienda.

#### PayPal

Indirizzo: `#/s3/paypal`

Scopo: Cercare una transazione PayPal e verificarne provvista, estratto e fatture collegate.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca la transazione.
2. Apri il dettaglio e controlla provvista, estratto e fattura collegata.
3. Per i pagamenti PagoPA la ricevuta è tra i documenti PagoPA.

#### Regole banca

Indirizzo: `#/s3/regole-banca`

Scopo: Vedere come il gestionale spiega i movimenti della banca e quali restano da insegnare.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi le prime sette regole fisse.
2. Aggiungi una regola tua: prima di salvare vedi quanti movimenti spiegherebbe.
3. Una regola sbagliata si annulla, non si cancella.

### Contabilità e prospetti

#### Bilancio

Indirizzo: `#/s4/bilancio`

Scopo: Consultare il bilancio di verifica «a quattro sezioni» stampato dallo studio, letto dai PDF.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli l'anno.
2. Ricorda: una stampa è accettata solo se la somma dei conti principali coincide con i totali del documento.
3. Le cifre sono quelle dello studio, non ricalcolate: sono bozze di verifica, non il bilancio depositato.

#### Piano dei conti

Indirizzo: `#/s4/piano-dei-conti`

Scopo: Elenco dei conti usati dallo studio, ricavato dalle stampe del bilancio 2017–2025.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli l'impianto dei conti (lo studio lo ha cambiato nel 2021).
2. Per ogni conto guarda ultimo saldo e anni in cui compare.

#### Finanziaria

Indirizzo: `#/s4/finanziaria`

Scopo: Mostrare la disponibilità contabile dal 2026 per registro. Non è il saldo bancario in tempo reale.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi i saldi per registro.
2. Le entrate di vendita non sono ancora tutte in prima nota: i saldi possono risultare negativi.

#### Controllo mensile

Indirizzo: `#/s4/controllomese`

Scopo: Confrontare mese per mese corrispettivi, POS e movimenti bancari (sola lettura).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il mese.
2. Apri le differenze e cerca il documento che le spiega.

#### Dividendi ai soci

Indirizzo: `#/s4/dividendi`

Scopo: Mostrare i movimenti tra società e soci: finanziamenti, rimborsi, prestiti personali e distribuzione di utili.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi le cifre prese dai movimenti: nessuna quota è stimata.
2. Se la natura non è chiara, chiedi al titolare.

#### Analitiche

Indirizzo: `#/s4/analitiche`

Scopo: Analisi di vendite, acquisti, prezzi, spreco e ricette più vendute.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli la scheda: Vendite e acquisti, Prezzi, Acquisti, Spreco, Ricette più vendute.
2. Per la classifica delle ricette i dati vengono da «Banco e vendite».

#### Previsioni

Indirizzo: `#/s4/previsioni` (pagina ancora senza pannello)

Scopo: Budget, utile obiettivo, acquisti previsti e dati ISA.

Chi la usa: Titolare

Scaletta operativa:
1. Nessun dato: nei documenti letti non ci sono budget, utile obiettivo né dati ISA.
2. Non si inventano previsioni: servono i documenti del consulente.

#### Mutui e finanziamenti

Indirizzo: `#/s4/beni`

Scopo: Seguire i mutui letti dai PDF della banca: piani di ammortamento, quietanze e rendiconti.

Chi la usa: Titolare

Scaletta operativa:
1. Apri il mutuo.
2. Ogni rata è confrontata con l'addebito trovato nell'estratto conto.
3. Una cella vuota vuol dire che il documento non lo scrive. Non ci sono i cespiti: nessun documento letto li elenca.

### Tributi e cartelle

#### Tributi

Indirizzo: `#/s5/tributi`

Scopo: Tributi per periodo: dovuto, pagato e se la cifra torna.

Chi la usa: Titolare, commercialista

Legge: `tributi_fascicolo`

Scrive: nessuno

Scaletta operativa:
1. Apri i tributi con la cifra che non torna.
2. Cerca la quietanza F24 o il ravvedimento che spiega la differenza.
3. Un periodo mancante si segnala come non pagato solo dopo aver cercato compensazioni.

#### Avvisi e cartelle

Indirizzo: `#/s5/avvisi`

Scopo: Avvisi e cartelle esattoriali con le rate dei piani di rateizzazione.

Chi la usa: Titolare

Legge: `riscossione_rateizzi_elenco`

Scrive: `riscossione_rate`

Scaletta operativa:
1. Controlla prima i tributi che la cartella contiene: già pagati o da pagare.
2. Le rate nascono solo dal piano di rateizzazione o dalla lettera di accoglimento.
3. Collega il pagamento alla rata con numero cartella, codice avviso o IUV.

#### PagoPA

Indirizzo: `#/s5/pagopa`

Scopo: Elenco dei pagamenti PagoPA (stessa vista di Cassa, banca e pagamenti › PagoPA).

Chi la usa: Titolare

Scaletta operativa:
1. Cerca il pagamento.
2. Più documenti dello stesso pagamento si contano una volta.

### Altre pagine fiscali

#### F24

Indirizzo: `#/s6/f24`

Scopo: Modelli F24 letti dalla posta, con quietanza e addebito in banca.

Chi la usa: Titolare, commercialista

Legge: `f24_unici`, `f24_movimenti`

Scrive: `f24_movimenti`

Scaletta operativa:
1. Controlla gli F24 senza movimento di banca: usa «Cerca il movimento di banca».
2. La quietanza chiude il tributo; l'addebito si collega alla riga dell'estratto.
3. Ogni F24 senza quietanza ha un avviso 5 giorni prima della scadenza.

#### 770 e dichiarazioni

Indirizzo: `#/s6/770`

Scopo: Controllare per ogni rigo del 770 il versamento F24 vero: conta la data della quietanza, non quella scritta nel 770.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli «Solo da guardare» o «Tutti i righi».
2. «Non versato»: ritenute dichiarate senza versamento.
3. «In ritardo senza ravvedimento»: pagato dopo la scadenza senza la X del ravvedimento.
4. «F24 non ancora scaricato»: l'anno non è ancora tra gli F24 letti.

#### IVA

Indirizzo: `#/s6/iva`

Scopo: Leggere l'IVA dalle comunicazioni LIPE e dalle dichiarazioni in archivio, mese per mese.

Chi la usa: Titolare

Scaletta operativa:
1. Apri il mese: righi VP, credito riportato e F24 di versamento.
2. Nessun importo è ricalcolato dalle fatture: ogni cifra viene dal documento, con il link all'originale nelle note.

#### INPS

Indirizzo: `#/s6/inps`

Scopo: Consultare i contributi INPS letti dai documenti: versato per anno, diffide, inviti a regolarizzare e altre comunicazioni.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli l'anno.
2. Apri la riga: l'originale si apre su Drive.

#### Ritenute

Indirizzo: `#/s6/ritenute`

Scopo: Confrontare le ritenute d'acconto sulle fatture dei professionisti con i versamenti F24 (codice 1040).

Chi la usa: Titolare

Scaletta operativa:
1. Il mese è quello del pagamento registrato della fattura.
2. Apri il dettaglio del mese per vedere i protocolli delle quietanze.
3. La scadenza riporta la sua fonte.

#### Calendario e scadenze

Indirizzo: `#/s6/calendario`

Scopo: Un solo elenco delle scadenze che chiedono un'azione e il calendario fiscale dei prossimi 12 mesi.

Chi la usa: Titolare

Scaletta operativa:
1. Guarda le scadenze: tributi non pagati, rate dei mutui, rate delle dilazioni INPS, avvisi aperti.
2. «Scaduta» vuol dire che la data è passata e il pagamento non risulta: può mancare il documento, non è detto che non sia pagata.

### Vecchie voci fiscali

#### Vecchie voci fiscali

Indirizzo: `#/s7/vecchie-voci-fiscali` (pagina ancora senza pannello)

Scopo: Portare nella struttura nuova le voci fiscali del vecchio gestionale.

Chi la usa: Titolare

Scaletta operativa:
1. Nessun dato: il vecchio gestionale non è collegato a questo database.
2. Serve l'esportazione del vecchio gestionale: finché non c'è non si mostra nulla.

### Noleggi e veicoli

#### Fascicoli noleggio

Indirizzo: `#/s8/fascicoli-noleggio`

Scopo: Vedere i veicoli dei verbali letti con tutti i documenti che citano la targa.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca la targa.
2. Leggi contratti, lettere del noleggiatore, assicurazioni e cartelle.
3. Noleggiatore, modello, durata e canone compaiono solo se il documento li riporta.

#### Auto e conducenti

Indirizzo: `#/s8/auto-e-conducenti`

Scopo: Associare il conducente a ogni auto con verbali.

Chi la usa: Titolare

Scaletta operativa:
1. Apri l'auto.
2. I documenti dicono a chi è intestato il verbale, non chi guidava: scrivi tu il conducente, con periodo e fonte.
3. Nessun nome è inventato.

#### Verbali dei noleggi

Indirizzo: `#/s8/verbali-dei-noleggi`

Scopo: Seguire i verbali (multe) dei veicoli a noleggio: importi a 5 giorni, a 60 giorni e a ruolo, pagamenti e esito.

Chi la usa: Titolare

Scaletta operativa:
1. Apri il verbale.
2. Controlla il pagamento trovato in banca o nelle quietanze.
3. «Nessun pagamento trovato» non vuol dire non pagato: vuol dire che manca la quietanza in archivio.

#### Costi dei noleggi

Indirizzo: `#/s8/costi-dei-noleggi`

Scopo: Vedere i costi legati ai veicoli a noleggio dai documenti che citano la targa.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca la targa.
2. Leggi i documenti collegati: i costi compaiono solo se il documento li riporta.

### Controlli, consulente e assistenza

#### Controlli e consulente

Indirizzo: `#/s9/controlli-e-consulente`

Scopo: Raccogliere le verifiche di coerenza, i documenti da chiedere e le domande aperte per il titolare.

Chi la usa: Titolare

Scaletta operativa:
1. Tocca una riga per la spiegazione e il collegamento alla scheda.
2. «Da guardare» non vuol dire sbagliato: vuol dire che nei documenti non c'è la prova.
3. Rispondi alle domande aperte.

### Impostazioni e integrazioni

#### Utenti e accessi

Indirizzo: `#/s10/utenti`

Scopo: Mostrare chi può entrare nel gestionale e i PIN dei collaboratori.

Chi la usa: Titolare

Scaletta operativa:
1. Controlla gli accessi.
2. I PIN non si vedono mai: qui c'è solo se sono impostati e da quando.

#### Collegamenti

Indirizzo: `#/s10/collegamenti`

Scopo: Mostrare lo stato di Drive, posta e aggiornamenti dei conti.

Chi la usa: Titolare

Scaletta operativa:
1. Controlla quanti file e messaggi sono stati letti e quando è stato l'ultimo controllo.
2. Sola lettura: non si vedono chiavi o password.

#### Sistema

Indirizzo: `#/s10/sistema`

Scopo: Mostrare lo stato del sistema: controlli sui dati, letture, operazioni automatiche, dimensione del database e la Mappa: quali pagine usano quali tabelle e come le tabelle sono legate.

Chi la usa: Titolare

Legge: `mappa_tabelle`, `mappa_pagine_elenco`, `mappa_tabella_pagine`, `mappa_collegamenti`

Scrive: `mappa_pagine_scrivi()`

Scaletta operativa:
1. Controlla nome, orario e ultimo esito di ogni operazione.
2. Non si vede mai il comando.
3. Apri «Mappa»: le cifre dicono quante tabelle nessuna pagina mostra e quante non hanno collegamenti. Cerca una tabella per vedere da quali pagine si arriva e a quali tabelle è legata.
4. Dopo una modifica al codice, «Aggiorna la mappa dal codice» carica nel database la mappa nuova.

#### Da dove arrivano i dati

Indirizzo: `#/s10/fonti-dati`

Scopo: Spiegare la regola di ogni dato: da dove arriva, dove finisce, come si legge e come si associa.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca il dato.
2. Leggi la fonte: si legge sempre dal contenuto, mai dal titolo.
3. Una pagina che cerca un dato legge solo le fonti scritte qui.

#### Mittenti email attendibili

Indirizzo: `#/s10/mittenti`

Scopo: Elenco dei mittenti email attendibili da cui la posta si legge da sola.

Chi la usa: Titolare

Scaletta operativa:
1. Controlla per ogni indirizzo il tipo di documento e dove finisce.
2. «Non attivo» = l'indirizzo è nell'elenco ma la lettura è spenta.
3. Per aggiungere o spegnere un mittente, chiedilo in chat: la pagina è di sola lettura.

## Pagine: HR

### Collaboratori e paghe: persone

#### Anagrafica

Indirizzo: `#/s11/anagrafica`

Scopo: Gestire persone, contratti e PIN dei collaboratori.

Chi la usa: Titolare

Scaletta operativa:
1. Nome, contratto e date si leggono dai cedolini e dalle comunicazioni obbligatorie (UNILAV): ciò che manca resta vuoto e si scrive a mano.
2. Per un nuovo collaboratore premi «+ Nuovo collaboratore».
3. «Nuovo PIN» crea il PIN e lo mostra una sola volta: non si conserva in chiaro.
4. Dopo l'inserimento sul tablet si apre una sessione di 3 minuti.

#### Documenti personali

Indirizzo: `#/s11/documenti-personali`

Scopo: Trovare i documenti di ogni collaboratore, raggruppati per tipo, con il link all'originale su Drive.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli la persona o cerca nei documenti.
2. Il legame con la persona si legge dentro il documento (codice fiscale), mai dal titolo.
3. I documenti di più persone (Libro unico, prospetti) compaiono per ognuna; quelli senza codice fiscale stanno sotto «Documenti senza persona».

#### Assunzione e contratti

Indirizzo: `#/s11/contratti`

Scopo: Vedere il rapporto di lavoro di ogni collaboratore: livello, mansione, CNEL, paga, CCNL, date.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi i dati dall'ultimo cedolino e dal contratto archiviato; dato mancante = «—».
2. «Genera contratto» compila un modello con i dati della persona: è una bozza.
3. Fai controllare la bozza al consulente del lavoro prima della firma.

#### Foglio presenze

Indirizzo: `#/s11/presenze`

Scopo: Tenere il foglio presenze: una voce per persona e giorno.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il mese.
2. Tocca la cella per scrivere la voce: una cella vuota vuol dire «non indicato».
3. Usa «Foglio dello studio» e «Confronto» per leggere le stampe di controllo dello studio paghe.

#### Turni

Indirizzo: `#/s11/turni`

Scopo: Decidere i turni della settimana.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli i turni nella scheda «Turni configurati».
2. Tocca una cella per assegnarli.
3. «Genera settimana» copia i turni di un'altra settimana (prima mostra quanti sono).
4. La sostituzione si indica nella cella: chi lavora e chi sostituisce.

#### Ferie e permessi

Indirizzo: `#/s11/ferie`

Scopo: Gestire ferie e permessi: calendario, richieste e nuova richiesta.

Chi la usa: Titolare

Scaletta operativa:
1. Apri le richieste da approvare o rifiutare.
2. Una richiesta approvata scrive i giorni anche nel Foglio presenze (riposo, chiusura e festività restano come erano).
3. Il riepilogo dell'anno conta le voci del Foglio presenze.

#### Timbrature

Indirizzo: `#/s11/timbrature`

Scopo: Vedere le timbrature del giorno, le ore del mese e le sedi con il raggio ammesso.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il giorno.
2. Una timbratura fuori dal raggio della sede è segnata «fuori raggio».
3. Per correggere, scrivi o annulla una timbratura.

#### Missioni

Indirizzo: `#/s11/missioni`

Scopo: Registrare le missioni dei collaboratori: dove, quando, perché e spese.

Chi la usa: Titolare

Scaletta operativa:
1. Scrivi la missione.
2. Alla fine segnala «conclusa» o «annullata».

### Collaboratori e paghe: retribuzioni

#### Fascicolo paghe

Indirizzo: `#/s12/fascicolo-paghe`

Scopo: Vedere per ogni persona i bonifici per data bancaria, il dovuto dai cedolini e il saldo paghe.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli persona e periodo (o «Tutto il periodo», o «Solo da dicembre 2022»).
2. Il dovuto viene dai cedolini; il saldo usa i pagamenti registrati come stipendio.
3. Associa i bonifici a persone ancora da associare.

#### Paghe (netti)

Indirizzo: `#/s12/cedolini`

Scopo: Buste paga dei collaboratori, lette dalla posta dello studio.

Chi la usa: Titolare

Legge: `cedolini`, `partitario_stipendi`

Scrive: `cedolini`

Scaletta operativa:
1. Se «Da caricare» segnala buste mancanti, aspetta la posta dello studio o caricale qui.
2. Controlla le stampe di controllo: la versione definitiva le sostituisce.
3. Il bonifico a un collaboratore si associa alla sua posizione dal fascicolo paghe.

#### 13ª e 14ª

Indirizzo: `#/s12/tredicesima`

Scopo: Leggere 13ª e 14ª mensilità come sono scritte nei cedolini dello studio.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli anno e persona.
2. Le voci sono «13ma Mensilita'» (Z50000) e «14ma Mensilita'» (Z50022), più i cedolini di tredicesima dove ci sono.
3. Se in un mese la voce non c'è, il mese non ha importo.

#### TFR

Indirizzo: `#/s12/tfr`

Scopo: Leggere il TFR dal blocco «T.F.R.» in fondo ai cedolini.

Chi la usa: Titolare

Scaletta operativa:
1. Guarda fondo al 31/12, rivalutazione, imposta, quota dell'anno e anticipi.
2. Il «maturato» è una stima (fondo + rivalutazione − imposta + quota anno − anticipi): la cifra ufficiale la dà il consulente.

#### Calcola F24

Indirizzo: `#/s12/calcola-f24`

Scopo: Stimare l'F24 delle ritenute dai cedolini di un mese e confrontarlo con quello del consulente (scade il 16 del mese dopo).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il mese dei cedolini.
2. Leggi i codici 1001, 1075, 3802, 3848 e 3847.
3. I contributi INPS (DM10) non si stimano: nel cedolino c'è solo la quota del lavoratore.

### Portale collaboratori

#### Portale collaboratori

Indirizzo: `#/s13/portale-collaboratori`

Scopo: Gestire il portale dei collaboratori: ognuno con il suo PIN vede turni, timbrature, cedolini e documenti, e chiede ferie o permessi.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi l'indirizzo da dare ai collaboratori.
2. Controlla chi può entrare e cosa arriva dal portale.
3. I PIN si creano in Anagrafica.

### Collaboratori e paghe: archivio salari e controlli

#### Pannello di controllo

Indirizzo: `#/s22/pannello-hr`

Scopo: Quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri il quadro.
2. Passa da una vista all'altra con le schede del menu «archivio salari e controlli».

#### Diagnostica

Indirizzo: `#/s22/diagnostica-hr`

Scopo: Vista «Diagnostica» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Impostazioni

Indirizzo: `#/s22/impostazioni-hr`

Scopo: Vista «Impostazioni» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Riepilogo salari

Indirizzo: `#/s22/riepilogo-salari`

Scopo: Vista «Riepilogo salari» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Da controllare

Indirizzo: `#/s22/da-controllare`

Scopo: Vista «Da controllare» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Documenti azienda

Indirizzo: `#/s22/documenti-azienda`

Scopo: Vista «Documenti azienda» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Verifica estratti

Indirizzo: `#/s22/verifica-estratti`

Scopo: Vista «Verifica estratti» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Rapporti finanziari

Indirizzo: `#/s22/rapporti-finanziari`

Scopo: Vista «Rapporti finanziari» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Consulente

Indirizzo: `#/s22/consulente`

Scopo: Vista «Consulente» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Riconciliazione pagamenti

Indirizzo: `#/s22/riconciliazione-pagamenti`

Scopo: Vista «Riconciliazione pagamenti» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Prove bancarie

Indirizzo: `#/s22/prove-bancarie`

Scopo: Vista «Prove bancarie» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Acquisizioni bancarie

Indirizzo: `#/s22/acquisizioni-bancarie`

Scopo: Vista «Acquisizioni bancarie» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

#### Riconciliazione estratti

Indirizzo: `#/s22/riconciliazione-estratti`

Scopo: Vista «Riconciliazione estratti» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

## Pagine: Lotti

### HACCP e Lotti: produzione, scorte, acquisti

#### Fornitori e dizionario

Indirizzo: `#/s14/associa`

Scopo: Decidere a quale nome nostro corrisponde ogni prodotto in fattura.

Chi la usa: Titolare

Legge: `articoli_fornitore`, `nomi_nostri`, `lotti_fornitori`

Scrive: `articoli_fornitore`, `nomi_nostri`

Scaletta operativa:
1. Scegli «da decidere» per vedere solo i prodotti in attesa.
2. Associa a un nome nostro esistente o creane uno nuovo.
3. Scarta spese, buste, cancelleria e spese varie: non entrano nei lotti.
4. In coda entrano solo righe da fatture dal 2026 di fornitori classificati come merce.
5. Dizionario: «Sposta» su un prodotto, poi «Metti qui» sulla card di arrivo (da computer basta trascinare la riga). «Unisci in un altro nome» sposta tutti i prodotti e toglie il vecchio nome se nessuna ricetta lo usa.

#### Magazzino

Indirizzo: `#/s14/magazzino`

Scopo: Giacenza per lotto, con scadenze.

Chi la usa: Laboratorio, titolare

Legge: `lotti`

Scrive: nessuno

Scaletta operativa:
1. Controlla i lotti in scadenza entro 7 giorni.
2. Lotto scaduto con giacenza: propone lo smaltimento, non si chiude da solo.
3. Merce comprata da oltre 60 giorni mai scaricata: rispondi se è ancora in magazzino.

#### Carico merci

Indirizzo: `#/s14/ricezione`

Scopo: Ricevere la merce in consegna e crearne i lotti.

Chi la usa: Laboratorio

Legge: `fatture`, `ordini`, `ordini_righe`

Scrive: `lotti`

Scaletta operativa:
1. Apri la consegna o la fattura del fornitore.
2. Controlla righe e quantità, scrivi il lotto del fornitore se c'è.
3. Conferma: ogni riga alimentare crea il suo lotto.

#### Ricettario

Indirizzo: `#/s14/ricette`

Scopo: Ricettario: tutte le ricette per reparto, con basi, varianti e presenza nel Menu.

Chi la usa: Titolare

Scaletta operativa:
1. Filtra per reparto (Rosticceria, Pasticceria, Gelateria), «Nel Menu», «Basi e preparazioni interne» o «Con varianti».
2. Apri la ricetta per leggerla o modificarla (le ricette si creano e modificano dal titolare).
3. Per mostrarla nella carta usa «Mostra nel Menu».

#### Costi acquistati

Indirizzo: `#/s14/costiacq`

Scopo: Vedere il costo di un pezzo dei prodotti Acquaviva e Vandemoortele e il margine al banco.

Chi la usa: Titolare

Scaletta operativa:
1. Il costo di un pezzo è l'ultimo prezzo di fattura al kg × i grammi del pezzo.
2. Filtra «Solo quelli collegati al banco (con margine)» o «Prezzo da controllare».
3. Il margine è sul prezzo al banco e non è l'utile netto (mancano personale, affitto, imposte).
4. Gli abbinamenti ai prodotti del banco sono da confermare.

#### Produzione

Indirizzo: `#/s14/produzione`

Scopo: Produrre una ricetta e generare i lotti dei prodotti finiti.

Chi la usa: Laboratorio (tablet), titolare

Legge: `ricette`, `ricette_ingredienti`, `lotti`

Scrive: `produzioni`, `produzioni_ingredienti`, `lotti`

Scaletta operativa:
1. Scegli la ricetta (create e modificate solo dal titolare).
2. Conferma la quantità: lo scarico consuma prima il lotto più vecchio (FIFO).
3. Stampa l'etichetta del lotto prodotto.

#### Banco e vendite

Indirizzo: `#/s14/banco`

Scopo: Registrare ciò che si manda al banco e quanto si vende: la differenza è lo scarto.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il giorno.
2. Le produzioni «al banco» compaiono da sole; il resto (dalle riserve) si registra con «Manda al banco».
3. Scegli il lotto disponibile in riserve, quantità e unità.
4. A fine giornata registra i venduti: da qui nascono classifica e scarto medio in Analitiche.

#### Cassa pasticceria

Indirizzo: `#/s14/cassa-pasticceria`

Scopo: Conto non fiscale: scegliere i prodotti e stampare il riepilogo.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli i prodotti.
2. Stampa il riepilogo.
3. Non è uno scontrino fiscale.

#### Ordini

Indirizzo: `#/s14/ordini`

Scopo: Ordinare merce ai fornitori: catalogo, carrello, lavagna richieste, confronto prezzi e ordini inviati.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto dal catalogo ricavato dalle fatture: il prezzo è quello dell'ultima fattura.
2. Aggiungi al carrello.
3. Dal carrello invia l'ordine (diviso per fornitore).
4. Le richieste dei reparti stanno nella «Lavagna richieste».

#### Lavagna magazzino

Indirizzo: `#/s14/lavagna`

Scopo: Lavagna del magazzino: segnare cosa serve ai reparti.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto (nome nostro), quantità e unità.
2. Premi «Aggiungi alla lavagna»: è un promemoria senza scarico.

#### Richieste da ordinare

Indirizzo: `#/s14/richieste`

Scopo: Richieste di merce dei reparti da ordinare.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi le richieste.
2. Mettile nel carrello (cerca il prodotto) oppure segnale evase.

#### Cataloghi fornitori

Indirizzo: `#/s14/cataloghi`

Scopo: Cataloghi dei fornitori di merce con gli articoli e le associazioni.

Chi la usa: Titolare

Legge: `cataloghi_fornitori_articoli`, `cataloghi_fornitori_riepilogo`

Scrive: nessuno

Scaletta operativa:
1. Apri un fornitore e controlla gli articoli associati.
2. Correggi un'associazione sbagliata dalla pagina «Associa».

#### Confronto prezzi

Indirizzo: `#/s14/comparatore`

Scopo: Confrontare i prezzi dei prodotti tra fornitori.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca un prodotto normalizzato (almeno 3 lettere).
2. Confronta i prezzi e scegli il fornitore.

#### Scorte minime

Indirizzo: `#/s14/scorte`

Scopo: Impostare la scorta minima per prodotto e cosa ordinare quando scende sotto.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto (nome nostro), la misura (peso, volume o pezzi) e la scorta minima.
2. Scegli l'articolo da ordinare.
3. Sotto soglia l'articolo entra nel carrello con la quantità preimpostata.
4. L'amministratore conferma o modifica e invia l'ordine.

### HACCP e Lotti: registri e controlli

#### Libro allergeni

Indirizzo: `#/s15/allergeni`

Scopo: Libro degli allergeni: ingredienti, allergeni e tracce dei prodotti del Menu.

Chi la usa: Titolare

Scaletta operativa:
1. Pieno = confermato; tratteggiato = proposto dagli ingredienti, da confermare.
2. «Nessun allergene» compare solo se confermato: un dato mancante non vuol dire «nessun allergene».
3. Si conferma in Menu › Prodotti.
4. Scegli «Bozza interna» o «Libro da esporre».

#### HACCP

Indirizzo: `#/s15/haccp`

Scopo: Registri e controlli HACCP del laboratorio.

Chi la usa: Laboratorio, titolare

Legge: `haccp_registri`, `haccp_registrazioni`, `haccp_anomalie`

Scrive: `haccp_registrazioni`

Scaletta operativa:
1. Compila il controllo del giorno.
2. Le anomalie restano visibili e non si nascondono.

#### Lotti e archivio

Indirizzo: `#/s15/archivio`

Scopo: Cercare un lotto prodotto o un lotto di un fornitore e vederne scadenza e usi.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca per codice lotto (P…), ricetta, ingrediente, fornitore o numero fattura.
2. Filtra «Scadono entro 3 giorni», «Scaduti», «Scadenza da definire» o «Annullati».
3. Per un lotto fornitore vedi chi lo ha usato (richiamo).
4. Controlla i lotti con origine in XML da verificare.

#### Smaltimenti

Indirizzo: `#/s15/smaltimenti`

Scopo: Registrare i prodotti buttati (scaduti, sbagliati, rovinati).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto e il motivo.
2. Il prodotto esce dal magazzino e si calcola il valore perso (quantità × prezzo di fattura).
3. Lo spreco compare in Analitiche.
4. Un errore si annulla con il motivo e il prodotto torna in magazzino.

#### Etichette

Indirizzo: `#/s15/etichette`

Scopo: Stampare le etichette dei lotti prodotti.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il lotto: compaiono solo produzioni registrate.
2. La prima volta è «stampa», le volte dopo «ristampa»: ogni stampa si registra.
3. Si stampa dalla finestra di stampa del dispositivo, scegliendo la stampante delle etichette.

### HACCP e Lotti: impostazioni

#### Impostazioni HACCP

Indirizzo: `#/s16/impostazioni-haccp`

Scopo: Vedere cosa c'è già e cosa manca per far funzionare HACCP, scorte e ricette (sola lettura).

Chi la usa: Titolare

Scaletta operativa:
1. Leggi l'elenco.
2. Ogni voce rimanda alla pagina dove si sistema.

### Home operativa dei reparti: tablet

#### Home reparti

Indirizzo: `#/s17/home-reparti`

Scopo: Home operativa dei reparti sul tablet.

Chi la usa: Laboratorio (tablet)

Scaletta operativa:
1. Apri la pagina dal tablet del reparto.
2. I passi di questa pagina vanno ancora descritti: il codice non li dichiara.

## Pagine: Menu

### Menu

#### Catalogo

Indirizzo: `#/s18/prodotti`

Scopo: Catalogo del Menu: prodotti Qromo e ricette vendibili di Lotti.

Chi la usa: Titolare

Scaletta operativa:
1. Filtra «Prezzi mancanti», «In vendita da completare», «Da revisionare · Qromo» o «Fuori carta».
2. Completa prezzi banco e sala.
3. Per aggiungere una ricetta alla carta usa «Mostra nel Menu» in Lotti.
4. Gli allergeni si confermano qui.

#### Carta e QR

Indirizzo: `#/s18/carta`

Scopo: Gestire la carta dei clienti e il QR.

Chi la usa: Titolare

Scaletta operativa:
1. Controlla i prodotti in carta ora e quelli non pubblicati.
2. La carta si aggiorna da sola: compaiono i prodotti visibili nel loro orario (ora italiana) con almeno un prezzo deciso.
3. Apri, copia o stampa la carta e il QR.
4. Gli allergeni si vedono solo se confermati.

#### Ordini del locale

Indirizzo: `#/s18/ordini-locale`

Scopo: Gestire gli ordini del locale (banco e sala).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il giorno.
2. Crea un ordine alla cassa.
3. Fallo avanzare: in corso → pronto → consegnato.
4. Segna come ha pagato o annulla con il motivo: ogni passaggio resta nello storico.

## Pagine: B&B

### Colazioni B&B: area del titolare

#### Strutture

Indirizzo: `#/s19/strutture`

Scopo: Gestire le strutture del B&B, i crediti e i pagamenti SumUp da assegnare.

Chi la usa: Titolare

Scaletta operativa:
1. Crea un nuovo albergatore: compare il link d'invito da mandare per WhatsApp o posta.
2. L'albergatore sceglie il suo PIN: tu non lo vedi mai.
3. Assegna i pagamenti da link senza struttura riconoscibile.
4. Il nome è quello dei link di pagamento: «Ricarica colazioni – nome».

#### Camere

Indirizzo: `#/s19/camere`

Scopo: Gestire le camere di ogni struttura.

Chi la usa: Titolare

Scaletta operativa:
1. Aggiungi la camera.
2. Una camera non si cancella: si disattiva.
3. L'albergatore le trova come suggerimento quando crea i QR.

#### Offerte

Indirizzo: `#/s19/offerte`

Scopo: Definire per ogni menu i prodotti e le bevande che l'albergatore può combinare.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli i prodotti del menu.
2. Si propongono solo le combinazioni che non superano l'importo, ai prezzi banco del Menu.
3. Compaiono solo prodotti segnati per i B&B con prezzo banco deciso.

#### Ordini del giorno

Indirizzo: `#/s19/ordini-del-giorno`

Scopo: Vedere cosa hanno scelto gli ospiti, struttura per struttura, e cosa preparare.

Chi la usa: Titolare

Scaletta operativa:
1. Guarda gli ordini asporto del giorno e i pezzi da preparare.
2. I QR non hanno un giorno: valgono finché non si usano.

#### Ricariche

Indirizzo: `#/s19/ricariche`

Scopo: Controllare le ricariche da verificare, in attesa e i rimborsi da fare.

Chi la usa: Titolare

Scaletta operativa:
1. Apri i bonifici non ancora arrivati, i pagamenti non riconosciuti o con importo diverso e i rimborsi falliti.
2. Il resto sta nella scheda di ogni struttura.

#### Incassi

Indirizzo: `#/s19/incassi`

Scopo: Vedere gli incassi del B&B: ricariche accreditate, rimborsi e consumi dei QR.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi i totali dai movimenti del credito (ora italiana).
2. La ricarica è un incasso del bar; il consumo è il credito speso al banco.
3. Fattura o scontrino della ricarica: in attesa della risposta della commercialista.

#### Banco

Indirizzo: `#/s19/banco`

Scopo: Leggere i QR al banco e scalare il credito dell'albergo.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi il QR con la fotocamera.
2. Ogni QR si legge una sola volta: uno già usato o annullato non scala nulla.
3. Per il tablet imposta il PIN del banco (6 cifre) e apri la pagina banco.html.

#### Impostazioni

Indirizzo: `#/s19/impostazioni-bb`

Scopo: Regole del servizio colazioni.

Chi la usa: Titolare

Scaletta operativa:
1. Modifica le regole.
2. I QR già creati e gli ordini già fatti non cambiano.

### Colazioni B&B: area dell'albergatore

#### Area dell'albergatore

Indirizzo: `#/s20/area-albergatore`

Scopo: Controllare cosa vede e usa ogni albergatore.

Chi la usa: Titolare

Scaletta operativa:
1. L'area si apre dal link personale (albergatore.html) con il PIN scelto da lui.
2. Controlla accessi, telefoni collegati, QR e ordini di ogni struttura.

### Colazioni B&B: pagine pubbliche e dell'ospite

#### Pagine dell'ospite

Indirizzo: `#/s21/pagine-ospite`

Scopo: Pagine pubbliche del servizio colazioni per l'ospite.

Chi la usa: Titolare

Scaletta operativa:
1. L'ospite apre il link del suo buono da telefono, senza account.
2. Mostra il QR al banco; a colazione fatta vede il ringraziamento e, se impostato, il link per la recensione.
3. Controlla indirizzi, recensioni e ultimi buoni.
