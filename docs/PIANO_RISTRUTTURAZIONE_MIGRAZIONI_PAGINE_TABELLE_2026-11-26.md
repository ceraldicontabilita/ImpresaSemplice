# Piano di ristrutturazione: migrazioni, tabelle e pagine

**Aggiornato:** 26/11/2026  
**Repository:** `ceraldicontabilita/ImpresaSemplice`  
**Database operativo:** Supabase `qswbzkfyphpzivjogthe`

## Scopo e regole

Riordinare lo schema e le pagine senza interrompere fatture, pagamenti, acquisti, HR, Lotti, Menu e B&B. Il lavoro procede per piccoli blocchi verificabili. Ogni modifica di struttura deve avere una migrazione versionata nel repository e una voce coerente nell’albero delle relazioni; ogni pagina deve dichiarare quali viste, funzioni, tabelle e permessi usa.

Regole non negoziabili:

- Le migrazioni già applicate non si riscrivono. Si confrontano repository e cronologia Supabase; le definizioni mancanti si recuperano dal database e si archiviano come storico verificato, senza riapplicarle.
- Un nuovo campo `*_id` si aggiunge all’albero delle relazioni e con chiave esterna nella stessa migrazione. Si usano ID e collegamenti ammessi; mai si uniscono dati nuovi per denominazione, codice fiscale o partita IVA.
- Prima di valorizzare un collegamento si misurano corrispondenze univoche, mancanti e ambigue. I casi non provati restano nulli e visibili in una lista di riconciliazione.
- Le colonne testuali storiche restano in lettura finché tutte le pagine, viste, RPC, importatori ed esportazioni non usano il nuovo collegamento e la verifica non dimostra parità dei risultati.
- DDL, backfill, viste, RLS/grant, funzioni e pagina vengono separati in passi compatibili. Nessun dato operativo viene cancellato o corretto per somiglianza.
- A ogni area si aggiorna questo piano, `docs/REGISTRO_RIORDINO.md`, `docs/HANDOFF.md` e, se cambia il modello, `docs/ALBERO_RELAZIONI.md`.

## Stato di partenza rilevato il 26/11/2026

- Le fonti storiche indicano **17 migrazioni applicate ma non versionate in `supabase/migrations/`**. Il numero va riconfermato contro la cronologia attuale prima di ricostruirle; la priorità è ripristinare la tracciabilità senza cambiare il database.
- `preventivi_pagamenti`: 110 righe, 75 con `fattura_id`; restano 35 righe da ricondurre a soggetto/fattura con prove documentali.
- `fatture_estere`: 32 righe con `id_iva`; nessuna delle 32 trova al momento un soggetto univoco confrontando identificativo normalizzato e paese con `soggetti`. Il formato dell’ID IVA estero e la copertura anagrafica vanno verificati prima di ogni backfill.
- `fatture_emesse`: 68 righe, 66 con `soggetto_id`; le 2 non mappate restano senza soggetto finché non emerge un identificativo verificabile.
- Il controllo live del 26/11 documenta il precedente errore di timeout nella pagina Costi acquistati come corretto e caricato live; non risulta ancora completato il censimento live di tutte le circa 190 viste/rotte.
- Il censimento del menu registra 126 schede e 108 link visibili. Una precedente stima di 7 pagine con permessi mancanti è datata: ripetere il controllo con i ruoli reali prima di correggere grant o RLS.
- L’audit Supabase e l’albero relazioni sono fonti di verità. Il documento `PAGINE_DA_REALIZZARE.md` contiene conteggi e stati del 21/11 e va trattato come inventario da riallineare, non come fotografia attuale.

## Piano di esecuzione e criteri di chiusura

### 0. Baseline e inventario delle migrazioni

1. Esportare l’elenco ordinato delle migrazioni Supabase e confrontarlo con ogni file in `supabase/migrations/`; rilevare file assenti, versioni duplicate, salti, divergenze e migrazioni locali non applicate.
2. Per le migrazioni applicate senza file, ricostruire SQL dal catalogo PostgreSQL, dai log di lavoro e dagli oggetti attuali; marcare chiaramente ciò che è ricostruito e non riproducibile, senza fingere che sia lo SQL storico originale.
3. Registrare per ogni migrazione: versione, nome, stato DB, file presente, oggetti toccati, dipendenze e rischio di ripetizione.
4. Non applicare migrazioni di recupero storico. Prima di una nuova migrazione, eseguire il confronto su branch e controllare che sia idempotente dove possibile.

**Chiusura:** una matrice completa DB/repository, ogni scarto spiegato e nessuna migrazione storica riapplicata.

### 1. Censimento delle tabelle e dell’albero relazionale

1. Per ogni tabella, vista e funzione registrare area, scopo, chiave primaria, colonne, indici, FK, RLS, grant e dipendenze.
2. Confrontare lo schema reale con `docs/ALBERO_RELAZIONI.md` e con le tabelle di controllo `albero_tabelle`, `albero_relazioni`, `collegamenti_ammessi`.
3. Elencare riferimenti testuali usati come chiavi, join per nome, duplicati semantici e campi che mescolano identità e descrizione.
4. Non fondere tabelle solo perché hanno nomi simili: prima verificare uso, dati, dipendenze, RLS e ruolo nel flusso.

**Chiusura:** nessuna FK fuori dall’albero; `select * from albero_controllo() where gravita='errore'` restituisce zero righe.

### 2. Normalizzazione delle anagrafiche e dei collegamenti

Ordine di lavoro, un gruppo alla volta:

1. **Fornitori e fatture:** riconciliare i 35 `preventivi_pagamenti` senza `fattura_id`; distinguere pagamenti collegati a fattura, anticipi, acconti e casi senza documento. Aggiungere o valorizzare un riferimento al soggetto solo dopo aver definito il collegamento ammesso nell’albero.
2. **Fatture estere:** verificare se i 32 identificativi IVA includono il prefisso paese, come sono memorizzati `soggetti.paese` e `soggetti.partita_iva`, e se l’anagrafica include soggetti esteri. Correggere solo la regola di normalizzazione supportata dai dati; mantenere non associati i casi senza corrispondenza univoca. Nessun inserimento automatico di soggetti da fatture senza revisione della fonte.
3. **Fatture emesse:** lasciare i 2 `soggetto_id` mancanti se i documenti non identificano la controparte; verificare che nessuna pagina mostri un falso soggetto derivato da una stringa.
4. **Altri riferimenti testuali già censiti** (preventivi, fatture estere, HR, categorie e altre aree): ordinare per impatto sulle scritture e rischio, non per numero di colonne. Ogni conversione conserva testo originale, stato di riconciliazione e provenienza finché la fase di ritiro non è approvata.
5. Lavorare a lotti: aggiungi colonna nullable + FK, backfill dei soli match univoci, controllo conteggi, doppia lettura vecchia/nuova, poi aggiornamento dei flussi di scrittura.

**Chiusura:** conteggi di match/non-match/ambigui documentati; nessuna associazione non provata; pagine e funzioni usano l’ID per i nuovi dati.

### 3. Viste, funzioni e permessi

1. Per ogni pagina stabilire la fonte ufficiale: vista di lettura, RPC di scrittura e tabella sorgente. Evitare che la UI ricostruisca relazioni e regole contabili in JavaScript.
2. Verificare le viste con `security_invoker`, grant delle viste e delle funzioni, RLS delle tabelle sottostanti e ruolo effettivo `authenticated`; admin/service-role non dimostra l’accesso utente.
3. Per funzioni di scrittura, fissare controlli d’identità e autorizzazione, validazione input, gestione duplicati e ritorno leggibile. Per ordini e pagamenti, il vincolo critico deve essere ripetuto nel database.
4. Misurare le query lente con ruolo e percorso API che la pagina usa; applicare indici o riscritture solo dopo aver registrato piano, conteggi e risultato atteso.
5. Rendere espliciti gli stati caricamento, zero righe, errore e accesso negato; nessun “Carico…” permanente.

**Chiusura:** matrice pagina→vista/RPC→tabelle→permessi; prove con ruolo corretto per dati pieni, vuoti, errore e negazione prevista.

### 4. Ristrutturazione delle pagine

Inventario unico tratto dalle rotte reali, non dal solo menu. Per ogni pagina registrare: nome e rotta; area; ruolo; vista/RPC/tabelle; azioni; campi richiesti; regole; stati; pagina legacy di confronto; stato live e responsabile della prossima verifica.

Priorità:

1. pagine rotte o con accesso errato e flussi che bloccano contabilità o operatività;
2. fatture, fornitori, pagamenti, prima nota, corrispettivi/POS e F24;
3. HR, cedolini, persone e riconciliazioni;
4. Lotti, HACCP, ricette, conversioni, costi e confronto prezzi;
5. Menu e banco;
6. B&B e pagine informative/di servizio.

Per ciascun gruppo:
- confrontare vecchio e nuovo con lo stesso documento/persona/prodotto e periodo;
- tradurre ogni scarto in input, risultato atteso, gestione errore e criterio di accettazione;
- migrare una pagina alla volta, senza cambiare contemporaneamente schema, policy e logica di business;
- verificare navigazione diretta, filtri, ricerca, ritorno, dati lunghi e schermi fluidi secondo `CLAUDE.md`.

**Chiusura:** nessuna pagina resta senza stato noto; i difetti hanno una correzione o un motivo esplicito per attendere.

### 5. Ritiro delle strutture legacy

Ritirare colonne testuali, viste o funzioni obsolete solo dopo:
- nessuna lettura o scrittura nel codice, RPC, trigger, viste, report e automazioni;
- doppia lettura coerente per un ciclo operativo significativo;
- backup e rollback descritti;
- pagina aggiornata e albero allineato;
- migrazione separata, con controlli pre/post e senza perdita dei valori originali richiesti per audit.

Non introdurre cancellazioni o “pulizie” di righe come scorciatoia per far passare i vincoli.

### 6. Controlli finali e pubblicazione

Per ogni PR:
- migrazione SQL e versione nel repository allineate al DB;
- `albero_controllo()` senza errori;
- query di controllo con conteggi prima/dopo, nulli, duplicati e differenze;
- `bash strumenti/controlla.sh` per modifiche a sito (obbligatorio secondo regole repo) e CI verde;
- verifica live delle rotte toccate, con ruolo utente reale quando disponibile;
- aggiornamento di `docs/REGISTRO_RIORDINO.md`, `docs/HANDOFF.md`, `docs/ALBERO_RELAZIONI.md` e inventario pagine;
- rilascio a blocchi, con esito e rollback annotati.

## Prossimo blocco da eseguire

**Blocco 0 — riconciliazione repository/database delle migrazioni e degli oggetti**, poi **Blocco 1 — inventario effettivo delle FK e dei riferimenti testuali**. Solo dopo si apre la migrazione per il primo gruppo di riferimenti, partendo dai collegamenti documentati di `preventivi_pagamenti`; le fatture estere restano in sola analisi finché i 32 identificativi non hanno una regola verificabile.

## Verifica delle versioni del 26/11/2026

La cronologia del progetto contiene 737 migrazioni. Il repository contiene 799 file SQL sotto `supabase/migrations`, inclusi gli archivi e i file con numerazione locale. La differenza fra i due totali non misura le migrazioni mancanti. La cartella `recuperate_dal_database` conserva già 25 file SQL storici, inclusi LIPE, mappa documenti, catalogo tributi, atti riscossione e copie F24. Per `ottimizza_costi_acquistati` il contenuto SQL corrisponde alla versione applicata `20261126165141`. Corretto il prefisso locale `20261126170000` conservando il file identico. Le tre migrazioni Lotti V32 risultano già applicate a ImpresaSemplice. Le versioni 20261122104851, 20261122110005 e 20261122112113 coincidono con i file. I nomi registrati terminano rispettivamente con `collegamento_tabelle_esistenti`, `conversioni_native` e `supplemento_excel_ricette`.


## 26/11/2026 — Confezioni e codici articolo

Applicate le versioni 20261126184436 e 20261126184516. La vista magazzino espone le conversioni documentate della referenza per unità di acquisto. I due scarichi FIFO, il calcolo della disponibilità di produzione e il controllo scorte leggono gli stessi fattori. Sette righe della ciambella documentata restituiscono 120 pezzi e 2640 g per collo. L’importatore XML conserva tutti i codici articolo della riga con tipo, valore e ordine originali. Verificata l’estrazione su XML con namespace, due codici con zeri iniziali e una riga senza codice.


## 26/11/2026 — Controllo live delle 108 rotte di menu e correzione Posta

Aperte tutte le 108 rotte distinte dei menu ERP, HR, Lotti, Menu e B&B sul sito Render autenticato. La prima lettura è uno screening della navigazione e dei messaggi visibili. Alcuni pannelli mostravano ancora solo l’intestazione, quindi l’apertura non certifica i dati o le azioni interne. In due passaggi dell’area Posta è comparso «canceling statement due to statement timeout». Nella vista posta_da_leggere tre conteggi correlati leggevano gli allegati dello stesso messaggio. La migrazione 20261126185506 li esegue insieme usando un indice su messaggio e giudizio. La vista mantiene security_invoker. Lettura SQL di 500 messaggi ordinati per data e ID, 226,153 ms prima e 39,598 ms dopo in due misure singole. Riapertura live dopo la modifica: Posta in arrivo 18 mittenti attendibili, Posta da leggere 1499 messaggi mostrati, nessun timeout visibile sui due pannelli. Il controllo non identifica con certezza la causa di entrambi gli errori transitori. Rimangono il collaudo funzionale delle schede e dei ruoli e la riconciliazione delle migrazioni storiche.
