# Collaudi e lavori aperti

Aggiornato il 3 dicembre 2026. Per chiudere una riga servono l'esito del caso d'uso e il riferimento alla verifica. I dettagli delle modifiche pubblicate stanno nelle relative pull request.

| Area | Verifica da completare |
| --- | --- |
| Menu › Ordini | Collegamento alla consegna e storno tracciato prima della chiusura, con prove isolate superate e pagina autenticata verificata. Restano il collaudo con una consegna reale e la rettifica a giornata chiusa. [PR #418](https://github.com/ceraldicontabilita/ImpresaSemplice/pull/418) |
| B&B › Banco e consumazioni | Scarico per le quantità effettive di QR e asporto, con incassi già collegati. La pagina autenticata si apre. Per la prova con consumazioni reali servono offerte attive e prodotti associati alla scorta. [PR #418](https://github.com/ceraldicontabilita/ImpresaSemplice/pull/418) |
| Menu › Prodotti e allergeni | Riesaminate le 167 voci richieste con una matrice dei 14 allergeni, fonti e riscontri nel Ricettario. Aggiornate 15 proposte Menu. Restano da confrontare confezioni effettive, tracce, preparazioni variabili e fonti discordanti. Verificare che un cambio di ingredienti o ricetta richieda una nuova conferma. Registrate 10 conferme documentate nel lavoro operativo. Restano 248 schede visibili da confermare. |
| Lotti › Dizionario e associazioni | Restano 30 decisioni di inclusione o esclusione. Verificare su una nuova fattura la riapplicazione delle associazioni già confermate e le provenienze sulla ricetta. Per Cozzolino sono state verificate le chiavi Aglio, Origano e Pomodorini Sicilia. Il codice alfanumerico resta disponibile come lotto e il riferimento `L.FAT.` viene escluso dal nome del prodotto. Le quantità delle sei righe di magazzino interessate risultano uguali prima e dopo la migrazione. |
| Lotti › Produzione e confezioni | Applicati 8 fattori documentati su 14 lotti. Restano 17 referenze con almeno una conversione richiesta dalle ricette ancora da documentare. |
| Ricette › Valori nutrizionali | Per le 291 voci esaminate, 83 hanno una scheda o un riferimento e 41 una stima del Ricettario. Per completare le altre 167 servono le etichette delle referenze effettive o le dosi e la resa delle ricette. Per Aspritz servono composizione e dosi dell’infuso, referenza dello spumante e millilitri per calice. |
| HR › Fascicolo paghe | Il Partitario espone i bonifici per persona e data bancaria, compresi quelli con altra natura. Il saldo paghe usa i pagamenti stipendio. Nei movimenti senza beneficiario documentato serve la prova bancaria o la ricevuta per attribuire l’uscita alla persona. |
| HR › Presenze e consulente | Foglio e registro invii verificati nella sessione aziendale. Nessun invio registrato. Al primo prospetto reale verificare missioni, assenze, timbrature e rettifiche. |
| Noleggi | Su 36 costi, 30 collegati alla fattura esatta. Per 5 esiste la scheda contabile e per 1 manca l’originale. Pagina autenticata e prove Chromium verificate. [PR #418](https://github.com/ceraldicontabilita/ImpresaSemplice/pull/418) |
| Contabilità | Le 10 fatture estere attive hanno un riscontro. Restano preventivi e collegamenti storici senza prova conclusiva. Per il passaggio da Bilanci al libro giornale servono scritture Dare/Avere e riferimenti ai conti. |
| Fornitori › Preventivi e acconti | La scheda fornitore usa la fattura ricevuta e l’ID del soggetto per mostrare 14 pratiche di 7 fornitori. Restano 96 pratiche senza fattura collegata. Il controllo segnala 80 di queste con nome del fornitore non riconosciuto. Le 10 fatture estere hanno riscontro di pagamento e attendono un’anagrafica fiscale documentata. |
| Archivio documenti | Il 4 dicembre 2026 risultano 31.966 originali verificati su 31.978. Recuperati 199 dei 211 casi aperti: 154 XML, 44 PDF e un Excel, tutti riscontrati per SHA-256 e dimensione dopo rilettura da Storage. Restano 9 fatture XML con impronta diversa e 3 PDF non recuperati (770 ST 2018, scheda contabile del 23/02/2021, RISCONTRO_GIALLO_31-03-2026). I collegamenti operativi usano Storage, anche tramite ID storico. Prove sintetiche di apertura e scaricamento superate; resta la prova autenticata del titolare dopo il rilascio. Vedi [Percorso dei documenti](PERCORSO_DOCUMENTI.md). |
| Riscossione e calendario | Riscontrate con contabile e banca tutte le 18 rate del piano 812706. Restano 180 rate da riscontrare. Nel fascicolo le rate seguono la scadenza. La scelta manuale conserva autore e data della dichiarazione e resta distinta dalla prova di pagamento. |
| Fatture, banca, F24 e POS | Nessun residuo aperto fino a 1 euro. Verificato l’abbinamento all’RT sul caso con XML e causale disponibili. Salvaguardia Ritenute applicata sul database, con pagamenti parziali o tra mesi distinti da verificare. |
| Registro Protocollo | Superata la prova Chromium degli otto tipi di collegamento, delle prove valide e degli originali disponibili con dati simulati. Verifica del rilascio nella [PR #427](https://github.com/ceraldicontabilita/ImpresaSemplice/pull/427). |
| Archivio lotti e stampa | Prova di stampa inviata dalla sessione aziendale. Connessione HTTPS rifiutata dalla stampante configurata. Verificare nuovamente quando la Epson risponde. |
| Fornitori › Assegni, fatture e DDT | Recuperate e riconciliate le due fatture Kimbo di aprile e maggio con XML, riferimenti DDT e addebiti. Proseguire la verifica sui documenti senza originale recuperato e sugli assegni che richiedono una prova del beneficiario o del riparto. Nel 2026 gli addebiti 0208770633, 0208770634, 0208770635, 0208770636, 0208770504 e 0208770647 richiedono la copia dell’assegno o la matrice del carnet per identificare il beneficiario. |

La tabella Magazzino ora consente di confermare la giacenza reale direttamente per lotto. Nel prossimo collaudo operativo verificare inserimento in sequenza, storico e saldo dopo aggiornamento.

Le decisioni aziendali e i documenti da richiedere si verificano nei [promemoria](PROMEMORIA_APERTI.md).

Il Libro allergeni segnala le 165 voci ancora da verificare con «Può contenere allergeni · verifica aperta». La matrice dei 14 allergeni conserva gli esiti puntuali.

## Collaudo Tirocini e archivio allergeni

- HR › Assunzione e contratti › Tirocini. Verificare in sessione HR l’apertura degli originali e la creazione di un secondo fascicolo. Le firme si confermano dopo il controllo della copia. Le prove con dati personali restano nel gestionale.
- Archivio originali. Matrice Excel dei 14 allergeni caricata e scaricata. La copia recuperata coincide per dimensione e SHA-256 con quella caricata. Restano le verifiche di composizione sulle singole voci.

## Lotti, prelievi e libro ingredienti

- Magazzino › Preleva dal magazzino: l'associazione registra il prodotto per ID e i pezzi per barcode. Il prelievo usa la sessione operatore, il saldo e la chiave di ripetizione già previsti. La lettura ottica da telefono richiede la prova sul dispositivo. Verificare fisicamente i saldi prima di ammettere i prodotti precedentemente esclusi.
- Dizionario › Esclusi: descrizione XML e motivo o fonte delle decisioni attive. I riferimenti di lotto restano nei dati originari e il formato resta parte dell'identità del prodotto.
- Libro allergeni: bozza interna e controllo dell'assortimento prima dell'esposizione. Una composizione pubblica modificata o una modifica agli ingredienti richiede una nuova verifica. Il registro delle attività aperte comprende ancora prove di stampa, fonti delle preparazioni e dichiarazioni sulle tracce.

## Registro Protocollo · collaudi per pagina

| Pagina | Funzione pubblicata o già presente | Riscontro operativo e verifica aperta |
| --- | --- | --- |
| Scheda protocollo | Cerca un documento, consulta la provenienza e apri la copia verificata in Storage. Pratiche e prove riutilizza le viste che alimentano le altre sezioni. | Verificare in browser ciascun originale dell’intero percorso. |
| Verbali | Atto, esito esistente, pagamenti, prove di banca e PEC con numero collegato. | I casi con nessun pagamento trovato restano da riscontrare. Una proposta bancaria conserva la qualifica della fonte. |
| Cartelle e rate | Atto, estratto del portale, sgravio, ricevuta, piano e addebito legati ai rispettivi identificativi. | 20 cartelle chiuse senza ricevuta individuale. 180 rate ancora da associare. I due conteggi misurano fatti diversi. |
| F24 e fascicoli dei tributi | Il tipo di prova deriva dalla fonte letta del documento. L’esito del tributo proviene da tributi_fascicolo. | Confrontare le differenze nella vista Da verificare e recuperare gli originali assenti. |
| Pagamenti | Prove valide di prima nota e relativo estratto. | Le prove mancanti sono indicate separatamente dallo stato in contabilità. |
| Posta | Provenienza per identità del contenuto e collegamento ai documenti acquisiti. | Gli allegati privi di un documento censito restano da recuperare. |
| Da verificare | Il filtro opera sul registro selezionato e ne conserva lo stato. | La verifica documentale aperta non viene trasformata in una nuova scrittura contabile. |

## 02/12/2026 — Catalogo Menu unificato

- Menu › Catalogo riunisce prodotti Qromo, ricette vendibili e gestione prezzi. La Vetrina precedente apre il filtro «Prezzi mancanti» del Catalogo. Carta e QR e Ordini sono schede nella stessa sezione.
- Tutte le 776 righe di vendita dell'esportazione Qromo archiviata sono tracciate su 472 prodotti. I valori documentati per banco e tavolo coincidono con il gestionale. La console Qromo non era raggiungibile per un nuovo confronto.
- Il catalogo ha 604 schede e include tutte le 143 ricette vendibili, 58 delle quali sono varianti. Due sfogliatelle mignon riscontrate su nome e ingredienti usano ora le schede Qromo con le ricette collegate. Omonimi con prezzi, ingredienti o indicazioni dietetiche diverse conservano le loro schede.
- La spunta in Lotti resta la scelta per la carta. Verificate 314 voci pubbliche alle 12:00. Prezzi distinti per canale, salvati con lo storico comune. Collaudi desktop e mobile con Chromium e verifica sul database con rollback.

## Cassa pasticceria

- Scheda in Produzione con griglia touch, reparti, conto e tastierino. I pulsanti sono condivisi in `impostazioni` con controllo di versione. La scheda Stampante salva la destinazione comune separatamente. La cassa dipendente la rilegge prima della stampa, anche dai link già distribuiti. Verifica stampante invia una prova non fiscale senza svuotare il conto.
- Decisione del titolare del 02/12/2026: 21 pulsanti «Pasticceria», ordinati per prezzo. Dieci importi interi da 1 a 10 euro, dieci mezzi euro da 1,50 a 10,50 e l'importo 1,20. Questa indicazione sostituisce la trascrizione delle foto. Configurazione inserita una volta nel gestionale, senza listini precaricati nel codice.
- Test dedicati: condivisione tra browser, persistenza, conflitto tra postazioni, indisponibilità del database, importi e autorizzazioni, nessun reinserimento dopo svuotamento; quantità, totale, XML escapato, risposta positiva e connessione fallita, layout a 390/840/1280/1600 px. Prova fisica ancora necessaria sulla rete locale della stampante. La stampa produce un conto non fiscale e non registra incassi.
