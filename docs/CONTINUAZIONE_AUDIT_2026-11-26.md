# Continuazione audit gestionale — 26/11/2026

## Scopo e stato reale

Questo file è il punto di ripresa per una nuova chat. Progetto di riferimento: repository `ceraldicontabilita/ImpresaSemplice`, database Supabase `qswbzkfyphpzivjogthe`. Le letture live sono state eseguite con sessione autorizzata. Non sono stati eseguiti salvataggi contabili, modifiche ai dati applicativi o correzioni live al sito in questo giro.

L’audit complessivo **non è concluso**. Il titolare chiede il censimento e la verifica di tutte le pagine (circa 190). Il report storico `docs/CONTROLLO_PAGINE_21_11_2026.md` riporta 127 schede menu e 8 pagine esterne (135 indirizzi complessivi); la scansione aggiornata del 26/11 visita il menu renderizzato e ha trovato 108 voci in ciascuno dei tre scenari di dati simulati. Questi conteggi non sono ancora riconciliati: prima di dichiarare copertura completa, costruire l’inventario dal menu attuale, contare anche schede interne, pannelli, pagine esterne, stati autorizzati e percorsi nascosti, e confrontarlo con le circa 190 viste richieste. Non considerare le 108 visite del test una verifica live autenticata.

## Regole permanenti sui corrispettivi

- Per il 2026 la chiusura dal 26 gennaio al 9 marzo è stata dichiarata dal titolare come periodo in cui l’attività era chiusa. La data di un XML non dimostra da sola la riapertura: verificare date fiscali e copertura del documento.
- Il titolare ricorda anche altre chiusure durante festività di Pasqua e Natale e, in estate, indicativamente dal 13 al 25 agosto. Le date puntuali per anno restano da documentare; non trasformare una ricorrenza indicativa in chiusura certa senza riscontro.
- Un corrispettivo assente in un giorno può essere compreso nella chiusura RT del giorno successivo se la chiusura serale non è stata eseguita. Prima di segnalarlo come mancante, confrontare XML RT originali dei giorni adiacenti, date fiscali, orari/progressivi e importi; fare lo stesso controllo sul POS quando disponibile. Attribuire i ricavi solo alle giornate dimostrate e non duplicarli. Se gli originali non consentono di determinare la copertura, lasciare l’elemento “da verificare”, non errore definitivo.
- La regola è già presente in `docs/AGENT_RULES.md`, sezione “Corrispettivi e ricavi”, e nel `docs/HANDOFF.md` del branch della correzione SQL.

## Verifica read-only del motivo dei giorni senza corrispettivi

Il database conferma la spiegazione del titolare: fra l’ultimo XML precedente la chiusura (25/01/2026, progressivo 2459, €1.211,60) e la ripresa dei documenti il 07/03/2026 (progressivo 2460, 0 documenti, €0) non risultano XML giornalieri con vendite. Il 09/03/2026 ci sono due XML: progressivo 2461 alle 06:46 UTC con 0 documenti/€0; progressivo 2462 alle 19:25 UTC (20:25 ora italiana), 411 documenti commerciali e €2.580,98; il 10/03 progressivo 2463 con 419 documenti e €2.047,90. I progressivi sono consecutivi nel periodo osservato. Quindi la mancanza dei giorni interni alla chiusura è spiegata dal fatto che l’esercizio era chiuso, non va trattata come corrispettivo omesso. Il documento serale del 09/03 è un’eccezione da confrontare con l’XML originale: potrebbe segnare la ripresa dell’attività oppure richiedere la regola di chiusura differita; non riclassificarlo automaticamente come giorno di apertura o attribuirlo a date precedenti senza leggere la copertura temporale dell’originale. Tutte le query eseguite sono state in sola lettura; nessuna riga è stata modificata.

## Audit live già svolto in questa sessione

- Navigati 58 indirizzi ERP, oltre ai gruppi HR, Lotti/HACCP, Protocollo, noleggi e B&B. HR: 13 percorsi; Lotti/HACCP: 19; noleggi: 3; B&B: 9. Il controllo ha verificato apertura/titolo/pannello e alcuni caricamenti, non ogni campo o scheda interna.
- Problemi da riprodurre e chiudere: `#/s1/cose-da-guardare` mostra un timeout Supabase e resta in caricamento; `#/s3/riconc` (Riconciliazione banca) è rimasta su “Carico…” durante il controllo; `#/s14/costiacq` (Costi acquistati) resta su “Carico…” benché la vista `prodotti_acquistati_costi` dia 28 righe via SQL. Per Costi acquistati non è ancora dimostrato se la causa sia API, RLS, rete o rendering: non applicare una correzione alla cieca.
- Protocollo apre intestazione e ricerca ma non carica una lista iniziale: va verificato con ricerca non personale e confronto con le fonti dati.
- In B&B sono stati osservati 3 alloggi, credito complessivo €0, 2 pagamenti da assegnare, camere attive a 0 e nessun ordine/QR del giorno. Sono rilievi da confrontare con configurazione e dati, non errori conclusivi.
- Il test di regressione `docs/strumenti/scansione_errori_pagine.js` ora raccoglie le voci dalla navigazione effettivamente renderizzata. CI ha verificato 5 aree e 108 voci in modalità dati pieni, vuoti e errore; nessuna eccezione JS o pagina saltata in quei test simulati. Il controllo non sostituisce l’audit live dei circa 190 elementi richiesti.

## Correzione SQL proposta e blocco CI

PR #337: https://github.com/ceraldicontabilita/ImpresaSemplice/pull/337 — branch `fix/guardare-statement-timeout-20261126`, commit `9653a9c0fe046c07a75d179a67d7570eea51438b`.

- Causa misurata: `privato.cose_da_guardare_interna()` legge tre volte `public.tributi_fascicolo`; la funzione impiega circa 2.519 ms e una singola scansione della vista circa 1.05 s.
- La migrazione `supabase/migrations/20261126170000_ottimizza_cose_da_guardare.sql` riduce la query a una aggregazione. Confronto read-only precedente: `stessi_risultati=true`.
- Primo run CI (45852081304): sintassi SQL/TypeScript e tre scenari della scansione superati; il controllo `node strumenti/costruisci_sito.js --controlla` ha segnalato solo `public/index.html` disallineato. Il resto dello script è proseguito: test funzionali specifici e impaginazione 390/1280 superati; il job complessivo è fallito. Causa: cache-busting `app.js?v=` obsoleto, non codice JS/CSS. Sul branch PR è stato aggiornato solo il parametro a `72f45e82` (SHA1 del `public/app.js` generato, coerente con il controllo che aveva confermato app.js e stile.css allineati). Secondo run CI 45853081498 era ancora in corso al momento dell’aggiornamento; verificare l’esito prima di proseguire.
- La migrazione **non è applicata** al database e la pagina live **non è ancora riverificata**. Non unire la PR né applicare la migrazione finché il disallineamento generato non è capito e la CI non ha un esito valido. Verificare quale valore cache-busting di `app.js?v=…` e `stile.css?v=…` debba essere prodotto da `strumenti/costruisci_sito.js`; ricompilare da `src/`, includere i file generati corretti, rilanciare `bash strumenti/controlla.sh`. Non sovrascrivere altre modifiche concorrenti e controllare il diff prima di committare.
- Dopo CI verde: rivedere diff e check, unire PR, applicare la migrazione a `qswbzkfyphpzivjogthe`, confrontare risultati e digest con il valore precedente `104f913315124e389c4e56766e1d345e` (e lunghezze cifre=4, voci=16, tributi=5), poi riaprire la pagina live e registrare esito/tempo. Aggiornare questo file e `docs/HANDOFF.md`.

## Anomalie dati già rilevate, non correggere senza fonti originali

- Fatture estere: 32 senza relazione canonica al soggetto; 16 con P.IVA che corrisponde univocamente a un fornitore ma manca `soggetto_id`, 16 senza corrispondenza esatta.
- Preventivi: 110; 75 con fattura collegata e soggetto canonico, 35 senza; 2 nomi corrispondono univocamente a un soggetto e 33 richiedono risalita all’originale.
- Proposte di categoria: 817; una punta a un documento assente, FK non validata. Trovare l’originale prima di modificare/convalidare.
- Prima nota paghe importata da Excel: 2 righe senza `dipendente_id` e senza nome.
- Le 14 viste classificate ERROR dal linter Supabase vanno analizzate singolarmente per definizione, privilegi e ruoli che devono leggerle; non allargare i permessi su viste/tabelle contenenti segreti.

## Lettura advisory Supabase (26/11, read-only)

- Security advisor: 14 viste `security_definer_view` segnalate ERROR: `dipendenti_elenco`, `anagrafica_collaboratori`, `documenti_personali`, `rapporti_dettaglio`, `sistema_operazioni`, `sistema_tabelle`, `sistema_database`, `sistema_stato_dati`, `accessi_pin_errori_giorno`, `permessi_mensili_elenco`, `ferie_permessi_saldi`, `bonifici_dipendenti_da_associare`, `utenti_ammessi_elenco`, `impostazioni_leggibili`.
- Altri avvisi security: 25 tabelle con RLS ma senza policy, 20 funzioni con search_path mutabile, 145 funzioni SECURITY DEFINER eseguibili da anon e 245 da authenticated, un’estensione nello schema public e protezione password trapelate disattiva. Gli avvisi vanno classificati per uso previsto, dati esposti, privilegi e invocante. Non creare policy generiche e non concedere accesso a tabelle HR/impostazioni senza verifica di ruolo e colonne.
- Performance advisor: 133 FK senza indice, 7 tabelle senza chiave primaria, 15 indici segnalati come inutilizzati e connessioni DB in valore assoluto. Sono suggerimenti da valutare usando query effettive e carico, non un mandato di aggiungere/rimuovere indici in blocco.
- Una prima query sulle 14 viste ha confermato l’opzione `security_invoker=false` su 6 viste; le altre 8 hanno opzione predefinita (comportamento da confermare per la versione Postgres). Le viste leggibili dall’API e i grant effettivi vanno verificati con `pg_class.relacl` e test dei ruoli anonimo/autenticato prima di proporre modifiche. Il report esistente del 21/11 documenta già diverse schermate HR bloccate dalla mancanza di SELECT sulle tabelle base: la soluzione corretta può essere una vista ristretta con colonne necessarie e filtri di ruolo, non la riapertura della tabella intera.
- Nessun grant, policy o definizione vista è stato modificato.

## Sequenza di ripresa

1. Risolvere in branch il disallineamento `src/`/file generati senza toccare dati Supabase; ottenere CI verde per PR #337.
2. Completare la verifica della correzione SQL solo dopo il merge autorizzato dai check: migrazione, confronto output, pagina live.
3. Censire le voci reali in menu e sottoschede; riconciliare 108, 127, 135 e circa 190, segnando per ogni vista rotta/vuota/parziale, ruolo, fonte tabella/vista/RPC/Edge Function, riga-count, risultato atteso e prova live.
4. Continuare gruppi prioritari: ERP residuo e riconciliazione banca, poi Lotti, HR, Protocollo, noleggi e B&B; investigare e correggere una causa per volta, documentare le prove.
5. Per ogni modifica: riprodurre, identificare la fonte canonica, preparare modifica isolata, ricompilare da `src/`, eseguire i controlli esistenti, controllare diff, aggiornare il registro di audit e il passaggio di consegne su main. Nessuna operazione di scrittura di prova su dati contabili o di produzione.
