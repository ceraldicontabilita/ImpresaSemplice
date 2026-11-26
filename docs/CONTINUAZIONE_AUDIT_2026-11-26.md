# Continuazione audit gestionale — 26/11/2026

## Scopo e stato reale

Questo file è il punto di ripresa per una nuova chat. Progetto di riferimento: repository `ceraldicontabilita/ImpresaSemplice`, database Supabase `qswbzkfyphpzivjogthe`. Le letture live sono state eseguite con sessione autorizzata. Non sono stati eseguiti salvataggi contabili, modifiche ai dati applicativi o correzioni live al sito in questo giro.

L’audit complessivo **non è concluso**. Il titolare chiede il censimento e la verifica di tutte le pagine (circa 190). Il report storico `docs/CONTROLLO_PAGINE_21_11_2026.md` riporta 127 schede menu e 8 pagine esterne (135 indirizzi complessivi); la scansione aggiornata del 26/11 visita il menu renderizzato e ha trovato 108 voci in ciascuno dei tre scenari di dati simulati. Questi conteggi non sono ancora riconciliati: prima di dichiarare copertura completa, costruire l’inventario dal menu attuale, contare anche schede interne, pannelli, pagine esterne, stati autorizzati e percorsi nascosti, e confrontarlo con le circa 190 viste richieste. Non considerare le 108 visite del test una verifica live autenticata.

## Regole permanenti sui corrispettivi

- Per il 2026 la chiusura dal 26 gennaio al 9 marzo è stata dichiarata dal titolare come periodo in cui l’attività era chiusa. La data di un XML non dimostra da sola la riapertura: verificare date fiscali e copertura del documento. Un controllo successivo ha trovato il 09/03 due XML: progressivo 2461 alle 06:46 UTC con 0 documenti e progressivo 2462 alle 19:25 UTC (20:25 ora italiana), 411 documenti e €2.580,98; il 10/03 progressivo 2463 con 419 documenti e €2.047,90. Il documento serale del 09/03 è un’eccezione da attribuire sull’XML originale, non assumere automaticamente che tutto il giorno sia stato chiuso.
- Il titolare ricorda anche altre chiusure durante festività di Pasqua e Natale e, in estate, indicativamente dal 13 al 25 agosto. Le date puntuali per anno restano da documentare; non trasformare una ricorrenza indicativa in chiusura certa senza riscontro.
- Un corrispettivo assente in un giorno può essere compreso nella chiusura RT del giorno successivo se la chiusura serale non è stata eseguita. Prima di segnalarlo come mancante, confrontare XML RT originali dei giorni adiacenti, date fiscali, orari/progressivi e importi; fare lo stesso controllo sul POS quando disponibile. Attribuire i ricavi solo alle giornate dimostrate e non duplicarli. Se gli originali non consentono di determinare la copertura, lasciare l’elemento “da verificare”, non errore definitivo.
- La regola è già presente in `docs/AGENT_RULES.md`, sezione “Corrispettivi e ricavi”, e nel `docs/HANDOFF.md` del branch della correzione SQL.

## Verifica read-only del motivo dei giorni senza corrispettivi

Il database conferma la spiegazione del titolare: fra l’ultimo XML precedente la chiusura (25/01/2026, progressivo 2459, €1.211,60) e la ripresa dei documenti il 07/03/2026 (progressivo 2460, 0 documenti, €0) non risultano XML giornalieri con vendite. Il 09/03/2026 ci sono due XML: progressivo 2461 alle 06:46 UTC con 0 documenti/€0; progressivo 2462 alle 19:25 UTC (20:25 ora italiana), 411 documenti commerciali e €2.580,98; il 10/03 progressivo 2463 con 419 documenti e €2.047,90. I progressivi sono consecutivi nel periodo osservato. Quindi la mancanza dei giorni interni alla chiusura è spiegata dal fatto che l’esercizio era chiuso, non va trattata come corrispettivo omesso. Il documento serale del 09/03 è un’eccezione da confrontare con l’XML originale: potrebbe segnare la ripresa dell’attività oppure richiedere la regola di chiusura differita; non riclassificarlo automaticamente come giorno di apertura o attribuirlo a date precedenti senza leggere la copertura temporale dell’originale. Tutte le query eseguite sono state in sola lettura; nessuna riga è stata modificata.

## Audit live già svolto in questa sessione

- Navigati 58 indirizzi ERP, oltre ai gruppi HR, Lotti/HACCP, Protocollo, noleggi e B&B. HR: 13 percorsi; Lotti/HACCP: 19; noleggi: 3; B&B: 9. Il controllo ha verificato apertura/titolo/pannello e alcuni caricamenti, non ogni campo o scheda interna.
- Problemi da riprodurre e chiudere: `#/s1/cose-da-guardare` mostra un timeout Supabase e resta in caricamento; `#/s3/riconc` (Riconciliazione banca) mostrava inizialmente “Carico…”, ma al controllo successivo ha caricato i dati: 2.032 movimenti, 1.675 spiegati e 357 da chiarire; `#/s14/costiacq` (Costi acquistati) resta su “Carico…” benché la vista `prodotti_acquistati_costi` dia 28 righe via SQL. Il 26/11 la pagina è stata riaperta e resta su “Carico…” anche al controllo successivo; la console non mostra errori JavaScript. Non è ancora dimostrato se la causa sia API, RLS, rete o rendering: non applicare una correzione alla cieca.
- Protocollo apre intestazione e ricerca ma non carica una lista iniziale: va verificato con ricerca non personale e confronto con le fonti dati.
- In B&B sono stati osservati 3 alloggi, credito complessivo €0, 2 pagamenti da assegnare, camere attive a 0 e nessun ordine/QR del giorno. Sono rilievi da confrontare con configurazione e dati, non errori conclusivi.
- Il test di regressione `docs/strumenti/scansione_errori_pagine.js` ora raccoglie le voci dalla navigazione effettivamente renderizzata. CI ha verificato 5 aree e 108 voci in modalità dati pieni, vuoti e errore; nessuna eccezione JS o pagina saltata in quei test simulati. Il controllo non sostituisce l’audit live dei circa 190 elementi richiesti.

## Correzione SQL proposta, merge e verifica post-migrazione

PR #337: https://github.com/ceraldicontabilita/ImpresaSemplice/pull/337 — merge squash nel main, commit `628dbbdfa437b948ca2de7f40242aab99428c42b`.

- Causa misurata: `privato.cose_da_guardare_interna()` leggeva tre volte `public.tributi_fascicolo`; funzione ~2.519 ms e scansione singola ~1.05 s.
- CI: primo run `45852081304` fallito perché `public/index.html` aveva cache-busting vecchio, mentre `public/app.js` e `public/stile.css` erano allineati. Aggiornato il parametro `app.js?v=72f45e82` nel branch. Run `45853081498` completato con successo: sintassi SQL/TypeScript, test regressione specifici, navigazione simulata di 108 schede in scenari pieni/vuoti/errore e impaginazione 390/1280 superati. La PR è stata unita.
- Migrazione applicata al database `qswbzkfyphpzivjogthe` tramite Supabase. Il ledger ha registrato `20261126155457 ottimizza_cose_da_guardare`; il file è stato rinominato su main in `supabase/migrations/20261126155457_ottimizza_cose_da_guardare.sql` per allineare versione e ledger. Il vecchio nome `20261126170000...` è stato rimosso.
- Chiamata read-only successiva a `privato.cose_da_guardare_interna()`: MD5 `780dede1ea0634f4edc0fd8898f53abd`, array cifre=4, voci=7, tributi=5. Prima del rilascio era stato annotato MD5 `104f913315124e389c4e56766e1d345e`, cifre=4, voci=16, tributi=5. Il risultato attuale contiene 7 voci. **Non attribuire la differenza alla migrazione senza prova**: il confronto `stessi_risultati=true` della PR confrontava l’aggregazione sostitutiva con le vecchie scansioni, ma il digest pre-rilascio è di un momento precedente e i dati possono essere cambiati. Confrontare le query equivalenti sullo stesso snapshot o ricostruire la versione precedente in sola lettura, poi controllare l’output live della pagina. La pagina live non è ancora stata riaperta dopo il rilascio.
- **Verifica live post-migrazione (26/11):** aperta `#/s1/cose-da-guardare` su ImpresaSemplice autenticato. Al primo caricamento appariva “Carico…”; al controllo successivo il pannello è arrivato e lo spinner è sparito, senza errore timeout. Valori live coerenti con la query SQL: 742 F24, 234 collegati alla banca, 600 tributi “la cifra torna”, 87 promemoria aperti; 7 voci d’azione e 5 categorie tributi. La schermata è stata lasciata aperta per revisione. Il miglioramento visibile è confermato, ma la differenza rispetto al digest precedente (16 voci) resta da spiegare confrontando dati e risultato sullo stesso snapshot.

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

1. **Completato:** risolto il cache-busting generato, CI verde, PR #337 unita, migrazione applicata e file SQL allineato al ledger remoto.
2. **Parzialmente completato:** pagina live Cose da guardare caricata dopo la migrazione e timeout non più osservato; resta il confronto storico delle 9 voci di differenza rispetto al digest precedente e il tempo misurato con una prova ripetibile.
3. Censire le voci reali in menu e sottoschede; riconciliare 108, 127, 135 e circa 190, segnando per ogni vista rotta/vuota/parziale, ruolo, fonte tabella/vista/RPC/Edge Function, riga-count, risultato atteso e prova live.
4. Continuare gruppi prioritari: ERP residuo e riconciliazione banca, poi Lotti, HR, Protocollo, noleggi e B&B; investigare e correggere una causa per volta, documentare le prove.
5. Per ogni modifica: riprodurre, identificare la fonte canonica, preparare modifica isolata, ricompilare da `src/`, eseguire i controlli esistenti, controllare diff, aggiornare il registro di audit e il passaggio di consegne su main. Nessuna operazione di scrittura di prova su dati contabili o di produzione.
