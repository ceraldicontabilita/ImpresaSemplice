# Collaudi e lavori aperti

Aggiornato il 4 dicembre 2026. Per chiudere una riga servono l'esito del caso d'uso e il riferimento alla verifica. I dettagli delle modifiche pubblicate stanno nelle relative pull request.

## Ripresa del lavoro — decisioni del titolare del 4 dicembre 2026

- Gli allegati servono a confrontare il patrimonio esistente e integrare soltanto ciò che manca. Una sola copia operativa per documento. Scartare i duplicati in ingresso; eliminare le copie ridondanti già censite dopo riscontro e riallineamento dei riferimenti al documento primario. Il titolare ha autorizzato questa pulizia: non chiedere di nuovo il permesso per la stessa operazione. La regola completa è in [Documenti e originali](regole/documenti.md#duplicati).
- Per i cedolini leggere ogni pagina e confrontare codice fiscale, competenza, tipo e contenuto. Aggiungere solo i documenti mancanti. Stesso mese e stesso importo non dimostrano una copia: distinguere continuazioni, TFR, mensilità aggiuntive e rettifiche.
- I preventivi sono esclusi dalle priorità: non riprendere l'analisi delle 96 pratiche o degli 80 fornitori collegati.
- I sei assegni 2026 devono soltanto risultare in evidenza come da associare. Li registra il titolare; non riproporre la registrazione.
- Nel fascicolo rate è autorizzato l'intervento già richiesto. Le rate seguono la scadenza; la spunta manuale «pagata / da pagare» la mette il titolare. L'assenza di una ricevuta non autorizza a inventare pagamenti.
- Collegare dichiarazioni, pagamenti, quietanze e tributi del periodo indipendentemente dallo ZIP di provenienza. Evidenziare dichiarato senza pagamento riscontrato, ritardi e ravvedimenti solo con prove sufficienti. Per i 15 periodi LIPE gennaio–settembre 2017 e gennaio–giugno 2022 verificare le rettificative sostitutive e la ricevuta accettata prima di confrontare gli importi.
- Storage `archivio-originali` è il deposito operativo. Drive serve soltanto a recuperare originali pregressi mancanti. Non creare un archivio parallelo dei pacchetti inviati.
- Sono autorizzati classificazione degli allegati e recupero/ricollegamento degli originali. Per interventi nuovi fuori da questo perimetro resta la conferma preventiva del titolare. Non inviare comunicazioni e non disporre pagamenti.

## Struttura dati: evitare lavori già superati

Il [riscontro del 3 dicembre](ALBERO_RELAZIONI.md#2-riscontro-del-3-dicembre-2026) riporta zero errori strutturali: chiavi persona già compilate in partitario e registri HR indicati, fatture emesse con soggetto e 10 fatture estere ricondotte a tre soggetti. La vecchia lista dei 9 legami per testo non è il perimetro corrente. Prima di proporre altre migrazioni rileggere `albero_controllo()`. Restano due identità da verificare nei pagamenti HR e un riferimento orfano storico; i preventivi restano esclusi dalle priorità del titolare.

## Punto esatto della lavorazione documentale

**Originali e pulsanti.** La [PR #465](https://github.com/ceraldicontabilita/ImpresaSemplice/pull/465), ramo `codex/originali-supabase-20261204`, è stata integrata in `main` dopo CI verde il 04/12/2026 alle 07:29 Europe/Rome: commit `05c30a2cb76d0de5812929f883ba84ff46f783dc` (head verificata `f22f1ebc614dbe53bbe81bbbb907fbafc3283115`). Render ha pubblicato quel commit alle 07:30: deploy `dep-dc95rpom7kps73fi1ih0`, stato `live`. Le Edge Functions `archivia-originali-drive` v14 e `fattura-xml` v17 sono già pubblicate. Dei 211 casi iniziali ne sono stati recuperati 199: 154 XML, 44 PDF e un Excel, con verifica SHA-256, dimensione e rilettura da Storage. Il perimetro iniziale misurato era 31.966 verificati su 31.978. La fotografia della PR #466 contava 31.966 verificati e 33 da verificare, inclusi 21 provvisori. Dopo il confronto e la pulizia descritti sotto, il registro contiene **31.984 originali verificati e 12 da verificare, su 31.996**. Le 21 registrazioni provvisorie sono risolte; restano soltanto i 12 casi del recupero iniziale. `albero_controllo()` restituisce zero errori strutturali. Restano 9 XML con impronta discordante e 3 PDF (quadro ST 770/2018, scheda contabile del 23/02/2021, RISCONTRO_GIALLO_31-03-2026). Le prove sintetiche Apri/Scarica sono superate; il collaudo autenticato dalle pagine operative resta aperto. Il rilascio della PR è quindi concluso; non ripetere recupero e caricamenti già verificati. L'attività pianificata precedente deve riconoscere la PR già integrata.

**Classificazioni eseguite.** Su 188 impronte distinte confrontate, 160 documenti erano già censiti. Corrette 41 classificazioni effettive; il registro contiene anche una correzione annullata e spiegata, quindi non scambiare il numero delle revisioni per il numero delle modifiche attive. Tra le correzioni: quadri 770 e dichiarazioni fiscali, avvisi AdE e scansioni UniEmens non destinati allo scarto. Nessun pagamento o fatto contabile nuovo è stato creato.

**Acquisizioni provvisorie: confronto concluso.** Il perimetro delle 21 registrazioni della PR #466 è chiuso: **18 originali recuperati e verificati in Storage, 3 registrazioni ridondanti eliminate**. Le sette registrazioni ZIP erano già state eliminate. Nessun vecchio payload dei 28 elementi va rieseguito.

I 18 file sono stati riletti dalle fonti locali e confrontati per SHA-256 e dimensione prima del recupero con `archivia-originali-drive` v14. Le richieste `net.http_post` 18742–18759 hanno restituito `stato=verificato`: la funzione ha riletto i byte da Storage e verificato impronta e dimensione. Restano distinti due dettagli bancari, un'esportazione di corrispondenza PEC di tre pagine, due PDF fiscali del 2025 senza XML corrispondente riscontrato, due export SdI con insiemi diversi di 10 e 3 righe, un foglio di consultazione, una lista bancaria e nove bozze/prospetti con contenuti o versioni diversi. Le bozze non provano un invio; i prospetti e gli export non provano il saldo o il pagamento. Nessuna fattura, cedolino, pagamento o scrittura contabile è stata creata.

La pulizia ha riguardato soltanto tre registrazioni senza oggetto Storage e senza riferimenti attivi: la bozza PDF di due pagine identica al TXT dopo esclusione delle sole intestazioni e della paginazione; una copia analogica di fattura confrontata con l'XML primario verificato, comprese righe, valori, contratti, ordine e pagamento; il README contenente soltanto indice e istruzioni del pacchetto. Il rendering dei PDF è stato controllato. Identificativi, impronte, dimensioni e motivi delle rimozioni sono conservati in `categorie_correzioni` sui due documenti primari, senza seconda copia binaria. La transazione ha verificato chiavi esterne, relazioni dell'albero e `collegamenti`; il secondo passaggio non ha rimosso o aggiunto altro. I 18 riscontri conservano classificazione precedente ed esito nel medesimo registro. Non confondere numero di righe di audit e numero di correzioni attive.

**Foglio di stile.** Lo XSL nello ZIP AssoSoftware coincide byte per byte con `public/FoglioStileAssoSoftware.xsl` (SHA-256 `c5e472dee99b6795057a475ed1bfeafd1c5d2eed6f84d21aa4b41982af913601`). Serve a visualizzare le fatture XML. La classificazione del documento esistente è stata corretta; non va eliminato come file inutile. Nessuna seconda copia dello ZIP è necessaria.

**Cedolini: ZIP locale confrontato, nessuna nuova busta registrata.** È stato trovato sul PC `Documents/MINISITO/10_CEDOLINI_PAGA_2018-2026.zip`, di 58.495.939 byte, SHA-256 `d7accfe6a0ddedb491a0b7d39619c5e72fda08e012c6eeca1c0d484de6e77f9b`. Contiene **1.827 file e 1.827 impronte distinte**. Tutti corrispondono nel database a documenti con la stessa impronta e dimensione e originale verificato in Storage: nessun file di questo ZIP locale da importare. Non è stato ricaricato il contenitore.

Le due cartelle esaminate in precedenza contengono 2.958 file e 2.880 impronte: comprendono tutte le 1.827 impronte dello ZIP e altre 1.053. Le **121 impronte non censite del precedente confronto sono tutte esterne allo ZIP locale**, non una sua coda residua. Sono 118 PDF e tre fogli di calcolo. I riscontri precedenti su testo, competenza e dicitura «14a MENS. 2022» non bastano a eliminarli o acquisirli: restano un perimetro locale separato, con continuazioni, stampe di controllo e versioni da distinguere. Non eseguire un import indiscriminato né associare cedolini a bonifici.

Lo ZIP locale ha nome e dimensione dell'allegato indicato nella PR #466, ma l'identità byte per byte con l'allegato ChatGPT non è stata verificata: la materializzazione dell'allegato non è riuscita. L'esito di 1.827 su 1.827 riguarda il file locale identificato dall'impronta sopra; non certifica un allegato remoto non letto.

**Altri allegati e riscontri.**

- `Nuova cartella.zip`: l'origine esatta non è stata identificata. Il titolare non la conosce. Non ripetere la domanda; non attribuire allo ZIP una cartella scelta per somiglianza del nome e non dichiararne conclusa la lettura.
- Noleggi/Leasys: completato il riscontro dei 21 provvisori come descritto sopra. Una copia PDF è stata eliminata dopo confronto con l'XML verificato; altri due PDF del 2025 restano perché in questa verifica non è stato riscontrato il corrispondente XML. Il foglio con differenza matematica è classificato come prospetto di consultazione, non come estratto ufficiale del creditore. Le diverse versioni delle bozze e le attribuzioni a contratti diversi non certificano un saldo. Una scheda del creditore o lo stato «non pagata» in un export non prevalgono sulla banca.
- Panarella: letti modelli F24, quietanze e una scansione UniEmens di sei pagine per marzo–agosto 2022. La ricevuta UniEmens attesta la denuncia, non il pagamento.
- MetroNapoli: letti i sei PDF di bonifico e la sentenza 8657/2021 con correzione e formula esecutiva. Cinque bonifici risultano eseguiti; uno, Generali del 17/10/2025, risulta soltanto autorizzato. Riguardano la prima sentenza: tenere distinto l'appello. Non creare altri pagamenti senza confronto con quelli già registrati.
- AdE: il PDF completo CV62023-002564552460100 e le due scansioni parziali riguardano lo stesso avviso IRES; non sono tre debiti. Le comunicazioni di compliance IVA e gli avvisi successivi dello stesso periodo non si sommano come obblighi separati. La ricevuta «1040_GIUNGNO_2026» prova l'esito bancario di un invio F24, ma non contiene il dettaglio degli importi per tributo.
- Letti sei XML LIPE. Un XML riporta `Trimestre=5`: conservare il codice originale e verificarne il significato nel modello, senza inventare un quinto trimestre.

**Ordine per riprendere.** Il confronto dei 21 provvisori è concluso. Non ripetere i 18 recuperi né ricreare le tre registrazioni eliminate. Lo ZIP locale dei cedolini non richiede import; il confronto con l'allegato remoto resta non dimostrato e i 121 file aggiuntivi appartengono a un altro perimetro. Proseguire con le associazioni dichiarazione/F24/quietanza/banca, verificando prima rettificative e ricevute accettate dei 15 periodi LIPE indicati sopra. Restano i 12 originali iniziali da recuperare e il collaudo autenticato Apri/Scarica dalle pagine operative: il tentativo del 04/12/2026 è stato impedito dalla disconnessione dell'ambiente del PC, senza accesso a una pagina. Per eliminare una copia già collegata individuare prima l'originale primario accessibile e riallineare i riferimenti senza cancellare fatti contabili.

I file di lavoro `work/cedolini-*.json`, `work/classificazione-allegati-20261204.json` e `work/classifica-nuovi-*.json` sono intermedi locali di confronto, non registri operativi né allegati da pubblicare nel repository. Se non più disponibili, ricostruire il confronto dai documenti e dal database. Non introdurre parser o archivi concorrenti.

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
| Contabilità | Le 10 fatture estere attive hanno un riscontro. Restano collegamenti storici senza prova conclusiva. Per il passaggio da Bilanci al libro giornale servono scritture Dare/Avere e riferimenti ai conti. |
| Archivio documenti | Recuperati 199 dei 211 casi iniziali. Restano 9 XML discordanti e 3 PDF. PR #465 integrata e pubblicata su Render il 04/12/2026; collaudo autenticato Apri/Scarica aperto. Risolti i 21 provvisori successivi: 18 originali verificati e 3 registrazioni ridondanti eliminate. Totale Storage 31.984 verificati e 12 da verificare. Vedi il punto di ripresa sopra e il [Percorso dei documenti](PERCORSO_DOCUMENTI.md). |
| Riscossione e calendario | Riscontrate con contabile e banca tutte le 18 rate del piano 812706. Restano 180 rate da riscontrare. Nel fascicolo le rate seguono la scadenza. La scelta manuale conserva autore e data della dichiarazione e resta distinta dalla prova di pagamento. |
| Fatture, banca, F24 e POS | Nessun residuo aperto fino a 1 euro. Verificato l’abbinamento all’RT sul caso con XML e causale disponibili. Salvaguardia Ritenute applicata sul database, con pagamenti parziali o tra mesi distinti da verificare. |
| Registro Protocollo | Superata la prova Chromium degli otto tipi di collegamento, delle prove valide e degli originali disponibili con dati simulati. Verifica del rilascio nella [PR #427](https://github.com/ceraldicontabilita/ImpresaSemplice/pull/427). |
| Archivio lotti e stampa | Prova di stampa inviata dalla sessione aziendale. Connessione HTTPS rifiutata dalla stampante configurata. Verificare nuovamente quando la Epson risponde. |
| Fornitori › Assegni, fatture e DDT | Recuperate e riconciliate le due fatture Kimbo di aprile e maggio con XML, riferimenti DDT e addebiti. Proseguire la verifica sui documenti senza originale recuperato e sugli assegni che richiedono una prova del beneficiario o del riparto. Nel 2026 gli addebiti 0208770633, 0208770634, 0208770635, 0208770636, 0208770504 e 0208770647 restano da associare. Tenerli soltanto in evidenza: la registrazione è affidata al titolare. |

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
