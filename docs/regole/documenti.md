# Documenti e originali

[Regole comuni](../AGENT_RULES.md)

Per archiviazione, lettura da fonti collegate e recupero dei PDF si segue il [percorso dei documenti](../PERCORSO_DOCUMENTI.md).

## Riconoscere un documento

**Verbali e multe (titolare, 19/11/2026):** se un verbale è dell'azienda o personale lo decide la targa, non l'intestatario. Le targhe dei veicoli personali sono nella tabella `veicoli_personali`; le altre sono dell'azienda. Senza targa letta non si decide.

**Regola del titolare del 19/11/2026 (prevale):** è vietato classificare, spostare o rinominare un file leggendo solo il titolo. Il tipo si decide dal contenuto (testo, o immagine se il testo manca); senza lettura il file non si muove. Il nome del file si costruisce dal contenuto letto. Nessuna funzione di classificazione riceve `nome_file` (dal 19/11/2026 `riconosci_documenti` passa `null`). L'unica cosa che si conserva del vecchio nome è l'estensione (formato del file, per esempio `.xml.p7m`). Il nome originale resta in `drive_pdf.nome` e `drive_file.nome`.

- Un documento si riconosce dal contenuto.
- Nome del file, cartella e data di modifica non sono prove. Servono solo a ordinare il lavoro.
- Il nome del file non decide mai tipo, conto, collaboratore, periodo né fornitore, per nessun documento (titolare 06/11/2026). È ammesso solo come indizio per ordinare il lavoro o per proporre, mai per classificare o per scrivere.
- Se una classificazione guarda prima il nome o il percorso, e' un difetto da correggere.

## Acquisizione

- Usare il caricamento previsto per il tipo di documento e riutilizzare il lettore e la scrittura già in uso per quel dominio. Verificare che siano conservati l’originale, la provenienza e l’esito della lettura.
- La coda conserva gli esiti di lettura, acquisizione, errore, esclusione, duplicato e verifica. Ogni esito ha un motivo e il riferimento all’originale.
- I documenti fiscali personali restano fuori dall'archivio aziendale. L'esclusione richiede identità certa, ricavata dal contenuto integrale del documento. In caso di dubbio si conserva la prova e si verifica. I documenti HR seguono il proprio dominio.
- I file privati restano nei depositi autorizzati. Per i documenti rilevanti si consulta il contenuto, inclusa l’immagine quando un PDF è una scansione.
- Gli originali aziendali si preservano. Un inventario parziale o un collegamento guasto richiedono un riscontro prima di cambiare lo stato di disponibilità.

## Registro della posta

- La posta acquisita conserva l'esito di lettura e l'origine. Gli allegati hanno un esito distinto con la destinazione o il motivo di scarto.
- Bozze e posta inviata non sono fonti di acquisizione. Gli errori di lettura restano riprovabili.
- Il registro non è un lettore né un archivio di documenti: non cambia cosa si importa, non legge il corpo, non scrive in Gmail. Una riga per Message-ID, anche se il messaggio sta in più cartelle; un esito non torna mai più debole («entrata» resta entrata). Si scrive a lotti insieme ai cursori della posta. `seen_at` resta il segno di «già scaricato» del lettore dei mittenti attendibili: il registro non lo scrive e il reset del dizionario toglie solo `seen_at`, senza cancellare righe.
- Le cartelle private non espongono mittente, oggetto o nome allegato. Gli allegati effettivamente acquisiti conservano la provenienza con i permessi del documento.

- Lettura della posta (titolare, 29/10/2026): si leggono solo i mittenti attendibili (Mittenti Email attivi, più famiglia e società di recupero). Il lettore con i cursori non filtra più per parole chiave nel testo: ogni allegato PDF di un mittente attendibile passa dallo smistatore unico (`upload_documento_automatico`), che lo riconosce dal contenuto. Il riconoscimento per parole del messaggio mandava interi messaggi nel tipo sbagliato (una «delega F24» nel testo faceva diventare F24 tutti gli allegati). Un allegato non riconosciuto va in Documenti › Import come «da classificare»; una fattura PDF italiana resta fuori (regola delle fatture estere).
- Storico completo della posta: finché il gestionale non è definitivo si leggono tutte le cartelle dal 2003 (`DATA_INIZIO_STORICO_COMPLETO`), tutti gli allegati dei mittenti attendibili (`tutti_i_tipi`). Lo avanzano i giri notturni (job `storico_posta_notturno`, ore 22–05 al minuto 20, 45 minuti al massimo ciascuno); il ciclo delle 07 gli dà al massimo 5 minuti. Un recupero fermo per errore riparte da solo al massimo 3 volte per notte, poi resta fermo con il suo errore. Quando tutte le cartelle sono lette senza errori e senza code (`storico_completo_tutti`), arriva un solo avviso Telegram e da lì il giro normale rilegge gli ultimi 2 giorni (`GIORNI_RILETTURA`) per recuperare un messaggio sfuggito; la dedup per contenuto evita le copie. Il cambio di versione del lettore (`VERSIONE_LETTORE_STORICO`) ripassa una volta gli UID già visitati.

## Duplicati

**Decisione del titolare del 04/12/2026, prevalente sulle precedenti regole di conservazione delle copie.** Gli allegati servono a controllare ciò che esiste e integrare solo ciò che manca. Deve restare una sola copia operativa per documento.

- Con SHA-256 uguale il file è identico: non caricare un secondo oggetto e non creare un secondo documento.
- Con byte diversi confrontare il contenuto integrale e l'identità documentale: soggetto, periodo, tipo, identificativi, valori, pagine e versione. Per una copia riformattata o estratta verificare anche il rendering. Nome, dimensione, data, stesso mese o stesso importo non bastano.
- Una copia confermata si scarta in ingresso. Se già censita, il titolare ne ha autorizzato l'eliminazione dal database e dal deposito operativo senza una nuova richiesta per ogni invio.
- Prima della rimozione verificare che il documento primario sia integro e accessibile, riallineare i riferimenti e usare i meccanismi protetti esistenti. Non eliminare fatti contabili, pagamenti, conferme o storico amministrativo. Conservare il riscontro della pulizia nei registri previsti, senza trattenere un'altra copia binaria.
- Una provenienza aggiuntiva si collega al documento primario; non crea una nuova copia. Non archiviare separatamente i pacchetti inviati quando tutti i componenti utili sono già presenti.
- Versione rettificativa, continuazione, documento aggiuntivo, disposizione e quietanza non sono duplicati per il solo fatto che riguardano lo stesso periodo o la stessa operazione. In caso di discordanza non cancellare e non sovrascrivere: verificare quale documento è valido.
- Cedolini: confrontare codice fiscale, competenza, tipo, tutte le pagine e contenuto. Integrare solo i mancanti; distinguere netto, TFR, mensilità aggiuntive, rettifiche e stampe di controllo.
- Liste ed estratti bancari con byte diversi si confrontano attraverso il motore canonico: acquisire soltanto le righe nuove e non duplicare i movimenti già presenti. Un file che contiene dati nuovi utili resta una fonte distinta; un documento integralmente ridondante segue la pulizia autorizzata.
- Una classificazione sbagliata si corregge sul documento esistente: non è motivo per reimportare o raddoppiare il fatto.

## Contenitori: ZIP e PDF

- Un contenitore ZIP o PDF puo' contenere piu' fatti legittimi. L'identita' del contenitore non accorpa i documenti interni.
- Per ogni componente utile conservare l'originale primario, l'impronta, le pagine o il percorso interno e l'esito. Uno ZIP ridondante non richiede una seconda registrazione o copia dopo il confronto.
- Una ristampa o una continuazione non raddoppia i valori. Due documenti distinti restano distinti.
- Due PDF dello stesso periodo non creano due movimenti economici.
- Una firma presente in una busta non e' una firma validata.

## Anteprima e importazione

- L'anteprima non scrive nessun fatto operativo.
- L'importazione rispetta autorizzazioni, blocchi e modalita' attive.
- Il riepilogo distingue: nuovi, gia' presenti, aggiornati, esclusi (con motivo), da verificare, errori.
- Un lotto parziale conserva i risultati riusciti e riprende i mancanti con chiavi idempotenti. Non risulta mai completato per intero.
- Aprire o ricaricare una pagina esegue soltanto letture. Per le modifiche seguire la regola di salvataggio dell'[interfaccia](interfaccia.md#semplicità-duso).
- I riallineamenti all'avvio restano spenti salvo scelta esplicita.
- Per caricamenti lunghi, salvare la ricezione e lo stato dell’elaborazione in modo durevole. Un processo interrotto rimane riprendibile per i soli file mancanti. L’esito deve sopravvivere al cambio pagina e alla ricarica.
- Una verifica di sola lettura non certifica che il salvataggio funzioni.

## Esito dell’acquisizione

- Distinguere lettura in corso, esito non disponibile, import sospeso e riepilogo conclusivo. Un errore resta visibile con il suo motivo. Il riepilogo appartiene al giro che lo ha prodotto.
- In caso di timeout o esito incerto, verificare lo stato e l’impronta dell’invio prima di riprovare. Le richieste di stato hanno un limite di tempo.

## Originali

- Per aprire un originale esiste un solo servizio canonico.
- Sono vietati nuovi endpoint alternativi. Quelli storici restano solo come alias compatibili.
- Gli originali non si cancellano per effetto automatico di un cambio di collegamento.
- Le rimozioni richiedono riscontro sull'originale e perimetro preciso. Per le copie ridondanti vale l'autorizzazione del titolare del 04/12/2026; per altri originali serve una conferma specifica.
- Un collegamento rotto si ripristina sullo stesso originale, verificando l’impronta e conservando la provenienza e l’audit. Finché il file non si apre resta «da recuperare».
- Il recupero storico conserva originali e associazioni verificate. Gli eventuali ricalcoli contabili richiedono il flusso previsto e una verifica dedicata.
- Per un fatto contabile serve la fonte prevista dal dominio. Un foglio di riepilogo o un file esportato è di consultazione, salvo i lettori dedicati già approvati per quella fonte.
- Gli originali XML in chiaro si scaricano come XML.

## Riletture

- Una rilettura corregge solo i campi riscontrati sullo stesso originale.
- Prima di scrivere si fa il confronto completo prima/dopo e si registra l'audit.
- Si conservano ID, quote e conferme esistenti.
- Un nuovo parser aggiorna anche il numero di righe dello stesso estratto, senza duplicare le operazioni.
- Le nuove prove si aggiungono alle fonti primarie, con pagina e riga. Non le azzerano.
- Una riga ambigua puo' restare nel registro dell'originale, con candidato e motivo. Non crea una seconda operazione.
- Prima di creare un documento HR si cercano gli originali in tutte le categorie.
- Un documento sostitutivo non e' scelto solo perche' piu' recente.
- Un documento gia' pagato o contabilizzato si cambia con una rettifica tracciata, mai con una sovrascrittura silenziosa.

## Documenti distinti

- Ricevuta dell'ordinante, accredito al beneficiario, disposizione e fattura sono quattro documenti diversi.
- Una ricevuta di acquisizione telematica e l'esito bancario hanno stati distinti. Annullamenti e rifiuti sono prove datate e non riscrivono quietanze gia' confermate.
- Un insoluto dichiarato da un creditore e' una dichiarazione datata. Non e' il saldo riconciliato.
- Il fascicolo del fornitore collega lettere, email, fatture, ricevute e righe bancarie, ognuna con la sua fonte.
- La conferma di una lettura non e' una prova di pagamento.

## Provenienza e disponibilità

- Conservare l’impronta e i riferimenti verificati per ogni copia o collocazione. Un controllo incompleto lascia la disponibilità da verificare.
- La dismissione di un lettore o collegamento si valuta dopo la verifica delle copie, delle aperture dal gestionale e dei servizi che lo usano.

## Controlli HR da conservare

- Le comunicazioni UNILAV, i recessi e le risoluzioni si leggono dal contenuto e aggiornano la posizione verificata della persona. Prima di chiedere chiarimenti, cercare in `rapporto_eventi`, nella posta acquisita e nei documenti personali autorizzati. Un mese fuori rapporto resta «non in forza».
- Il saldo paghe è per persona. I bonifici provati si collegano alla posizione del dipendente, comprese le distinte riconosciute tramite riferimento bancario. Si tengono separati il netto stampato, gli acconti recuperati con prova e i pagamenti riscontrati.
- Per 13ª e 14ª si verifica come sono documentate nel periodo. Le quote incluse nel netto e i cedolini o pagamenti separati si distinguono usando le voci presenti negli originali, compreso il caso della 14ª di luglio 2025.

## Fascicoli, copie e versioni

- Un fascicolo si divide per identita', rapporto, periodo e documento. Si tengono tutte le pagine dello stesso cedolino.
- Un eventuale PDF individuale contiene tutte e sole le pagine attribuite con certezza. Si conserva nel deposito privato usato dal flusso paghe con impronta stabile e riuso idempotente.
- Il riferimento primario punta al PDF individuale. Non basta tagliare le pagine al momento del download.
- Il fascicolo collettivo resta come originale amministrativo, senza dipendente associato. La sua impronta non identifica una singola busta.
- Si conservano SHA-256 del documento, impronta del fascicolo sorgente, pagine di origine e riferimento all’originale.
- Una pagina senza codice fiscale richiede una prova positiva di continuazione. Identita' in conflitto restano non associate, per verifica.
- Un netto ripetuto su piu' pagine si conta una volta. Netti discordanti nello stesso documento vanno a `DA_VERIFICARE`.
- Stesso dipendente, periodo e tipo non bastano come chiave: possono esistere documenti aggiuntivi legittimi.
- Si distinguono: copia, continuazione, documento aggiuntivo, versione sostitutiva.
- Una copia esce dalla vista contabile solo con prova per entrambi i documenti: stessa identita' e competenza, stesso testo e rendering, impronte verificate, collegamento al primario. Un flag di duplicato da solo non basta; per una copia provata si applica la pulizia autorizzata nella sezione Duplicati.
- Sostituire un collegamento multipagina con il PDF individuale aggiorna la fonte dello stesso record. Non crea un secondo cedolino.
- Le CU sono documenti annuali. Si archiviano per percipiente, anno fiscale, anno modello e sostituto. Non generano cedolini ne' pagamenti.
- Non si sostituiscono fonti definitive con stampe di controllo.
- Un riepilogo HTML salvato e' una fonte privata inerte. Non si reimporta annullando esclusioni, associazioni o conferme successive.

## Altre regole di lettura

- Il conto intestatario fa parte dell'identita' di un'operazione bancaria. Data, valuta e verso vengono dalle colonne dell'originale. La causale non inverte il segno.
- In un F24 due righe uguali in posizioni diverse sono occorrenze distinte. La copia integrale del modello e' una sola fonte economica.
- La data e il SIA di una ricevuta bancaria si leggono dalle loro celle, non dalla causale.

## Controlli sugli originali storici

- Per un F24, intestazione di scarico, data, ABI e CAB letti dal documento concorrono a riconoscere una quietanza anche in assenza del protocollo. Distinguere la quietanza dal modello predisposto.
- Prima di un eventuale riordino, riscontrare almeno un esemplare accessibile per ogni gruppo di copie. Le vecchie cartelle e gli esiti del riordino sono nel [registro storico](../REGISTRO_RIORDINO.md).
