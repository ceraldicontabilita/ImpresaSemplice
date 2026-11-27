# Continuazione audit gestionale — 26/11/2026

## Aggiornamento audit — 26/11/2026, 17:15 Italia

### Chiusure e attribuzione dei corrispettivi
Il titolare ricorda chiusure anche a Pasqua e Natale, da confermare anno per anno. Per agosto ricorda indicativamente 13–25; la data puntuale già registrata per il 2026 è 15–22 agosto, compatibile con vendite XML il 13, 14, 24 e 25 agosto. Non estendere le date a tutti gli anni. Per il 2026 il titolare conferma 26/01–09/03, ma l’XML serale del 09/03 alle 20:25 Italia (411 documenti, €2.580,98) va attribuito sull’originale prima di considerare chiusa l’intera giornata.

Nuova regola permanente: se un giorno sembra privo di corrispettivo, verificare il corrispettivo/chiusura RT e il POS del giorno successivo: senza chiusura giornaliera, possono inglobare anche le vendite del giorno prima. Esaminare giorni adiacenti, date fiscali coperte, orari, progressivi e importi; evitare omissioni apparenti e doppi conteggi. Nessuna vendita va attribuita a una giornata specifica senza prova documentale. Questa regola vale per audit manuale e controlli automatici.

### Censimento 126 schede — PR #338 ancora bloccata dai controlli
Il test aggiornato deriva dalla configurazione src/js/69-sezioni-e-schede.js: 22 sezioni, 126 schede (124 pannelli e 2 segnaposto); il menu visibile contiene 108 rotte dopo schede nascoste e raggruppamento. PR #338: https://github.com/ceraldicontabilita/ImpresaSemplice/pull/338, branch test/censimento-126-schede-menu-20261126, commit 6a754d2fbfad3429c85fc9ab6a0289d3289f233f. CI run 45855687465 è FALLITO al controllo pagine, quindi non unire.

Rilievi del run (26/11):
- Modalità dati pieni e vuoti: la pagina segnaposto «Previsioni» fallisce il controllo perché il test cerca il titolo nel contenitore sbagliato. La pagina va verificata usando il pannello p-vuota e la sua intestazione; il contenuto segnaposto è definito da VUOTA(...).
- Modalità errore: «Cose da guardare» e «Impostazioni» B&B non producono contenuto testuale rilevabile nel pannello durante l’errore simulato; distinguere l’eventuale avviso globale dalla pagina vuota. Se non compare un messaggio leggibile associato alla pagina, correggere il caricatore e gestire anche eccezioni/reiezioni, non allentare il controllo.
- Verifica impaginazione 390/1280 e pagine esterne è passata; nessun errore JavaScript riportato nel test.
Prossima azione: correggere il test dei segnaposto secondo il markup reale, poi ripetere pieno/vuoto/errore. Per i due casi di errore riprodurre il flusso e assicurare una risposta visibile e page-specific; ricompilare da src/, controllare i file generati e ottenere CI verde prima del merge. Restano escluse le circa 190 viste richieste finché inventario di schede interne, schede esterne e menu live non è riconciliato.

### Diagnosi Costi acquistati — evidenza nuova
Le registrazioni dei log confermano che la richiesta Supabase della pagina #/s14/costiacq è fallita con HTTP 500 dopo circa 8.139 ms e Postgres ha annullato la query con SQLSTATE 57014 (query cancelled). La query admin equivalente su prodotti_acquistati_costi restituisce 28 righe in circa 1,93 s; il piano mostra join annidati costosi e circa 27.341 righe scartate dal join filter. Questo dimostra che la vista ha righe e che l’API scade per il percorso del browser, ma non individua ancora se la differenza dipenda da RLS/identità, piano applicato al ruolo autenticato o altra parte del percorso. La pagina resta «Carico…» senza avviso anche se il componente sorgente controlla l’errore restituito: verificare se la promessa viene rifiutata/annullata prima del ramo di gestione e aggiungere uno stato di errore robusto solo dopo aver riprodotto. Nessuna modifica a policy, permessi o dati.

## Scopo e stato reale

Questo file è il punto di ripresa per una nuova chat. Progetto di riferimento: repository `ceraldicontabilita/ImpresaSemplice`, database Supabase `qswbzkfyphpzivjogthe`. Le letture live sono state eseguite con sessione autorizzata. Non sono stati eseguiti salvataggi contabili, modifiche ai dati applicativi o correzioni live al sito in questo giro.

L’audit complessivo **non è concluso**. Il titolare chiede il censimento e la verifica di tutte le pagine (circa 190). Il report storico `docs/CONTROLLO_PAGINE_21_11_2026.md` riporta 127 schede menu e 8 pagine esterne (135 indirizzi complessivi); la scansione aggiornata del 26/11 visita il menu renderizzato e ha trovato 108 voci in ciascuno dei tre scenari di dati simulati. Questi conteggi non sono ancora riconciliati: prima di dichiarare copertura completa, costruire l’inventario dal menu attuale, contare anche schede interne, pannelli, pagine esterne, stati autorizzati e percorsi nascosti, e confrontarlo con le circa 190 viste richieste. Non considerare le 108 visite del test una verifica live autenticata.

## Regole permanenti sui corrispettivi

- Per il 2026 la chiusura dal 26 gennaio al 9 marzo è stata dichiarata dal titolare come periodo in cui l’attività era chiusa. La data di un XML non dimostra da sola la riapertura: verificare date fiscali e copertura del documento. Un controllo successivo ha trovato il 09/03 due XML: progressivo 2461 alle 06:46 UTC con 0 documenti e progressivo 2462 alle 19:25 UTC (20:25 ora italiana), 411 documenti e €2.580,98; il 10/03 progressivo 2463 con 419 documenti e €2.047,90. Il documento serale del 09/03 è un’eccezione da attribuire sull’XML originale, non assumere automaticamente che tutto il giorno sia stato chiuso.
- Il titolare ricorda chiusure durante Pasqua e Natale, da verificare anno per anno. Per agosto il ricordo generale è 13–25, mentre la data puntuale registrata per il 2026 è 15–22 agosto; XML di vendita il 13, 14, 24 e 25 agosto sono compatibili con quest’ultima finestra. Non estendere automaticamente ad altri anni.
- Un corrispettivo assente in un giorno può essere compreso nella chiusura RT del giorno successivo se la chiusura serale non è stata eseguita. Prima di segnalarlo come mancante, confrontare XML RT originali dei giorni adiacenti, date fiscali, orari/progressivi e importi; fare lo stesso controllo sul POS quando disponibile. Attribuire i ricavi solo alle giornate dimostrate e non duplicarli. Se gli originali non consentono di determinare la copertura, lasciare l’elemento “da verificare”, non errore definitivo.
- La regola è già presente in `docs/AGENT_RULES.md`, sezione “Corrispettivi e ricavi”, e nel `docs/HANDOFF.md` del branch della correzione SQL.

## Verifica read-only del motivo dei giorni senza corrispettivi

Il database conferma la spiegazione del titolare: fra l’ultimo XML precedente la chiusura (25/01/2026, progressivo 2459, €1.211,60) e la ripresa dei documenti il 07/03/2026 (progressivo 2460, 0 documenti, €0) non risultano XML giornalieri con vendite. Il 09/03/2026 ci sono due XML: progressivo 2461 alle 06:46 UTC con 0 documenti/€0; progressivo 2462 alle 19:25 UTC (20:25 ora italiana), 411 documenti commerciali e €2.580,98; il 10/03 progressivo 2463 con 419 documenti e €2.047,90. I progressivi sono consecutivi nel periodo osservato. Quindi la mancanza dei giorni interni alla chiusura è spiegata dal fatto che l’esercizio era chiuso, non va trattata come corrispettivo omesso. Il documento serale del 09/03 è un’eccezione da confrontare con l’XML originale: potrebbe segnare la ripresa dell’attività oppure richiedere la regola di chiusura differita; non riclassificarlo automaticamente come giorno di apertura o attribuirlo a date precedenti senza leggere la copertura temporale dell’originale. Tutte le query eseguite sono state in sola lettura; nessuna riga è stata modificata.

## Censimento menu: nuova discrepanza trovata nel codice

Lettura diretta di `src/js/69-sezioni-e-schede.js` (menu/configurazione, 26/11): 22 sezioni e **126 schede dichiarate**, di cui 124 con pannello e 2 placeholder; 14 sono marcate `nascosta: true`. La scansione CI ha raggiunto 108 collegamenti visibili. Quindi non si deve riusare senza verifica il totale storico 127 (fuori di 1 dalla configurazione attuale) né concludere che la scansione abbia coperto tutte le 126 schede: 14 nascoste, 2 placeholder e altre 2 voci non spiegate dal semplice conteggio richiedono una riconciliazione esplicita. Il test corrente fallisce se una voce visibile raccolta non apre, ma non confronta la lista del menu con le 126 schede dichiarate. Prossima correzione del test: derivare l’inventario dalla configurazione sorgente, marcare separatamente pannelli e placeholder, aprire direttamente ogni rotta supportata compresi i pannelli interni, confrontare attese con menu, e fallire in caso di voce mancante o duplicata. Non chiamare questo conteggio “190”: i circa 190 richiesti dal titolare possono includere sottoschede e pagine esterne non ancora censite.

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

### Follow-up PR #338 — correzione rotta del segnaposto (26/11/2026)
I run 45857700339 e 45858624533 hanno confermato che i pannelli in modalità errore mostrano un avviso globale leggibile; il controllo ora considera quel messaggio come errore di pagina visibile, dopo aver azzerato l’avviso a ogni navigazione. È passato il controllo di compilazione src/public. Il caso «Previsioni» è però rimasto fallito: l’apertura diretta veniva prima riconosciuta, ma la selezione della sezione ricadeva comunque sulla prima scheda costruita. Correzione aggiunta sul branch test/censimento-126-schede-menu-20261126: consentire la rotta vuota nel parser e selezionare la scheda vuota ricordata senza aggiungerla al menu. Sorgente src/js/71-navigazione-gestionalecloud.js, public/app.js e cache-busting sono stati allineati manualmente al builder; hash app aggiornato 96aa809a. Run 45859287563 è in corso. Non unire finché passa l’intera suite e il controllo src/public.
### Esito definitivo PR #338 — merge su main (26/11/2026)
PR #338 è stata unita con squash: commit main c680aa08929dd8cc5db707a215f472316a33e3d6. Run CI 45859287563 superato. Verifiche: 126 schede in 22 sezioni, 108 rotte visibili confrontate col menu, scenari dati pieno/vuoto/errore tutti completati, generato public allineato a src, layout 390 e 1280 px senza pagine problematiche. Il router ora conserva la scheda vuota richiesta dalla rotta diretta e la seleziona senza mostrarla come voce nel menu. Non sono stati modificati dati Supabase. La nuova verifica è automatizzata sui sorgenti locali/simulati: non equivale all’audit live autenticato di circa 190 viste e non dimostra un deployment live dopo il merge. Proseguire riconciliando schede interne, rotte esterne e pagine effettivamente richieste.
### Verifica live dopo il deploy (26/11/2026)
Render service ImpresaSemplice pubblica `main` con auto-deploy per commit. Il deploy `dep-dc45us5bedkc73d6mml0` è in stato live sul commit `634c6b25c262b41ed22ebf4855508ede0fee3123`; il commit contiene il merge della correzione PR #338 `c680aa08929dd8cc5db707a215f472316a33e3d6`. La prima navigazione nella scheda browser preesistente ha cambiato solo l’ancora e continuava a usare il bundle vecchio `f8cefe87`; non valeva come prova. Dopo ricaricamento completo, il sito ha servito `app.js?v=96aa809a`; apertura diretta e ricaricamento di `#/s4/previsioni` hanno mostrato «Previsioni» e il testo esplicito «Senza dati. Non invento previsioni...». Fix live verificato. La prova si riferisce a questo solo percorso; l’audit live di tutte le altre schede e il confronto puntuale con il database non sono conclusi.

### Follow-up Costi acquistati — correzione applicata e verificata (26/11/2026)
- Root cause confermata con `authenticated`: la vista `prodotti_acquistati_costi` appiattiva `ordini_prezzi_ultimi` nel piano e ricalcolava le righe fattura per ciascun nome nostro. La query attuale restituiva 28 righe in 19,88 s; la variante con CTE materializzata restituiva gli stessi 28 record in 3,67 s, con zero differenze in tutti i campi confrontati.
- PR #339, migrazione `20261126170000_ottimizza_costi_acquistati.sql`, superata CI run 45861910852 e unita su main con squash commit `362151a5fabfeb7dc554155e5020b52d626c134a`.
- Migrazione applicata al progetto operativo `qswbzkfyphpzivjogthe`, ledger remoto `20261126165141 ottimizza_costi_acquistati`. Query post-migrazione: 28 righe, 28 prezzi coerenti; EXPLAIN ANALYZE 1,754 s, la scansione della vista prezzi eseguita una sola volta.
- `security_invoker=true` confermato dopo la modifica. I grant di SELECT preesistenti per authenticated e anon restano invariati; nessuna policy o dato applicativo modificato.
- Resta da verificare live la schermata autenticata `#/s14/costiacq` dopo ricaricamento completo. Separatamente, rendere l’errore di rete/timeout sempre visibile al posto di «Carico…» in `caricaCostiAcquistati()`, se il controllo live conferma ancora il difetto; ricompilare src/public secondo `src/LEGGIMI.md`.

### Prova live Costi acquistati dopo la migrazione (26/11/2026)
Ricaricato il sito ImpresaSemplice già autenticato e aperta la rotta `#/s14/costiacq`. Dopo circa 8 secondi di caricamento, la scheda ha mostrato «Prodotti acquistati» 28, «Con costo a pezzo» 15, «Collegati al banco» 7 e una tabella con i 28 record. La schermata non è rimasta su «Carico…» e il controllo console non ha restituito errori/avvisi. Il test è live e autenticato sul sito Render; non sono state effettuate scritture. La funzionalità bloccata è quindi risolta nella prova eseguita.
**Nuovo rilievo da verificare nel contenuto:** la tabella visualizza alcuni prezzi al kg molto alti (es. €1.815,455/kg) e margini negativi marcati; possono essere corrette conversioni d’imballo oppure errori di unità/prezzo. Non modificare dati né regole di conversione finché le righe XML originali e l’unità di acquisto non sono confrontate. Prossimo controllo: ricostruire provenienza e unità per ogni valore anomalo e correggere soltanto se il documento lo prova.


## Prezzi Acquaviva: unità del collo scambiata per unità del pezzo (26/11/2026, sola lettura)

Confrontati i record di `prodotti_acquistati_costi`, le righe fattura XML originali e il listino Acquaviva 2026. La causa è dimostrata almeno per due referenze: la fattura riporta il prezzo totale del collo (`unita=CF`) e la descrizione il peso del singolo pezzo, ma il parser usa quel peso come peso totale del collo.

- CI0012-1, ciambella mini zuccherata 22 g: fattura €39,94 per collo; listino: 120 pezzi × 22 g, prezzo unitario €0,333. Prezzo implicito circa €15,13/kg, contro circa €1.815,45/kg mostrati ora.
- Cornetto dritto integrale vuoto 65 g: fattura €29,55 per collo; listino: 62 pezzi, circa €0,477/pezzo. Il prezzo del collo non è il prezzo del singolo cornetto.

`fatture_righe` non conserva il codice articolo XML. `nomi_nostri_conversioni` conosce massa per pezzo, ma non il numero di pezzi per confezione specifico del fornitore. Scrivere il solo peso per pezzo non basta a correggere il prezzo del collo. Non è stato scritto alcun dato Supabase né cambiato il parser/codice: il listino esaminato non consente di abbinare automaticamente tutte le fatture storiche in modo univoco.

**Correzione necessaria:** conservare la referenza sorgente (fornitore + codice prodotto XML) e la quantità documentata per collo; calcolare €/kg, €/pezzo e costo ricetta solo quando la confezione ha una fonte. Dove manca la prova mostrare prezzo/conversione da verificare. Prima di una migrazione, quantificare le righe interessate: la regola attuale è usata anche da Ordini e dai costi ingredienti.


## Migrazione Supabase: confezioni Acquaviva (26/11/2026)

Applicata al progetto `qswbzkfyphpzivjogthe` la migrazione `20261126180217_confezioni_acquaviva_conversioni_documentate`. Il file SQL versionato è `supabase/migrations/20261126180217_confezioni_acquaviva_conversioni_documentate.sql` nel branch `fix/confezioni-acquaviva-conversioni`.

- Aggiunti ai prodotti fornitore i metadati di confezione (massa, pezzi, unità, stato e fonte) e i codici articolo; le righe fattura conservano i codici XML storici verificati.
- Inserite le conversioni Acquaviva: ciambella mini 2.640 g / 120 pezzi; coda d’aragosta 7.000 g; tappi grandi 6.000 g; tappi mignon 4.000 g. Per gli ultimi tre non è stato inventato il numero pezzi/cartone.
- La vista `ordini_prezzi_ultimi` ora calcola €/kg usando il peso documentato della confezione. Verifica live: ciambella €15,1288/kg; coda €6,1424/kg; tappi grandi €4,3000/kg; tappi mignon €4,9825/kg.
- Conversione pezzo della ciambella aggiornata a 22 g sulla scheda canonica, separata dai 2.640 g della confezione.

**Da completare nel seguito:** propagare i fattori documentati alle funzioni di giacenza, scarico FIFO, produzione e soglie scorta; aggiornare l’importatore XML affinché estragga automaticamente i codici articolo per tutte le nuove fatture. Questa migrazione corregge i confronti di acquisto e registra i codici storici, ma non dichiara concluse queste due integrazioni.


## Confronto prezzi per tutti i fornitori (26/11/2026)

Applicate le migrazioni `20261126181233_confronto_prezzi_multi_fornitore` e `20261126181508_riconcilia_ciambella_mini_vandemoortele` al progetto Supabase `qswbzkfyphpzivjogthe`. La vista `confronto_prezzi_fornitori` espone le ultime righe di acquisto per prodotto canonico e fornitore, con prezzo in fattura e prezzi confrontabili per kg, litro, pezzo, collo, cartone e confezione. Le conversioni mancanti sono NULL (mostrate come «—»), mai zero; collo/cartone vengono mostrati quando l'unità della fattura li identifica o c'è una conversione documentata.

La scheda «Confronta» in Ordini ora interroga questa vista e mostra i prezzi insieme, raggruppati per lo stesso `nome_nostro_id`. Quindi l'associazione dei diversi articoli fornitore allo stesso nome canonico è il requisito per confrontarli; articoli non associati o con associazioni canoniche diverse non vengono fusi automaticamente. È stata riallineata solo la ciambella mini 22 g Vandemoortele, perché descrizione e confezione 2,64 kg coincidono con il prodotto Acquaviva documentato. Verifica live: Acquaviva €0,3328/pezzo e €15,1288/kg; Vandemoortele €0,3462/pezzo e €15,7348/kg.

Resta da portare i fattori documentati nelle funzioni di giacenza, scarico FIFO e produzione e automatizzare l'estrazione dei codici articolo per gli XML futuri. Nessuna associazione di altri prodotti è stata accorpata per somiglianza.


## Sovrapprezzi e blocco ordini (26/11/2026)

Applicata la migrazione `20261126182332_blocca_ordine_sovrapprezzo_confronto_fornitori` al progetto `qswbzkfyphpzivjogthe`. Nel confronto multi-fornitore, per ogni unità normalizzata condivisa, la scheda mostra lo scarto in euro e in percentuale rispetto all'offerta più conveniente. La scheda ordini disabilita l'aggiunta al carrello per l'offerta più cara quando esiste un confronto valido. Inoltre `ordine_invia` ripete il controllo lato database e rifiuta l'invio se un articolo nel carrello risulta ancora più caro di un'altra offerta comparabile, indicando prezzo, unità e differenza.

Il confronto usa €/pezzo, €/kg e €/litro; le unità senza fattore comune non determinano il blocco. Non confronta né blocca articoli senza associazione allo stesso prodotto canonico o senza unità normalizzata comune. Prezzi uguali e prezzo più basso restano ordinabili.
