# Interfaccia, sicurezza e collaudi

[Regole comuni](../AGENT_RULES.md)

## Aspetto
- ERP: crema, inchiostro, terracotta. Niente blu, viola o colori freddi.
- HR, Menu e Lotti: salvia e crema. Niente blu, indaco, viola, ciano o grigi freddi.
- Si usano i colori già definiti. Non si crea un secondo sistema di design.
- Font Plus Jakarta Sans, icone Lucide. Niente emoji nelle nuove interfacce.
- La sola carta pubblica del Menu segue l’identità di Ceraldi Caffè: marmo e avorio, espresso, verde e ottone; Jost per il testo e Bodoni Moda per i titoli, con caratteri locali di ripiego. Può usare una foto del locale come decorazione e un link al sito ufficiale `https://www.ceraldicaffe.it/`. La decorazione non sostituisce la foto mancante di un prodotto e non attesta composizione o disponibilità. Le interfacce amministrative conservano i colori e i caratteri già definiti.
- Struttura ERP: intestazione di pagina, filtri, tabella, caricamento progressivo.
- Nei testi visibili si scrive sempre "collaboratore" e "collaboratori". I nomi tecnici (API, campi, ruoli, URL) non cambiano.

## Smartphone e tablet
- Vale per ERP, HR, Menu, Lotti e B&B, per ogni pagina, menu, dettaglio e finestra.
- Si progetta prima a 390 px. Si verifica anche a 360, 768, 820 e 1024 px.
- Nessuno scorrimento orizzontale nelle pagine e nessun contenuto tagliato. Lo scorrimento verticale resta.
- Margine di 16 px per lato su smartphone. Testi lunghi a capo.
- Tutto ciò che si tocca è almeno 44 x 44 px, fino a 1024 px.
- Le dimensioni fisse sono massimi, mai minimi che superano lo schermo.
- Le tabelle diventano card impilate fino a 1024 px, con un solo meccanismo comune.
- Si misura nel browser, con righe di prova vere. Una lista vuota non dimostra nulla.
- Si verifica anche a 320 e 340 px: i telefoni con «dimensione schermo» ingrandita hanno meno di 360 px di larghezza utile.
- Nessun elemento esce dalla sua card, né a destra né a sinistra. Righe di pulsanti e quantità usano una griglia con colonna centrale `minmax(0,1fr)`, mai larghezze fisse sommate.
- In GitHub Actions, `strumenti/controlla.sh` esegue i controlli Chromium. La scansione generale verifica le larghezze principali. `docs/strumenti/audit-card-390.cjs` controlla sette larghezze da 320 a 1024 px nelle schede Cose da guardare e Menu.

## Semplicità d'uso
- Si preferiscono scelte strutturate quando il dato ha valori definiti, senza moltiplicare bottoni o passaggi.
- Si unificano le pagine e i controlli che svolgono la stessa funzione, conservando dati, permessi e collegamenti esistenti. Si misurano i passaggi e lo spazio prima del dato utile (titolare 09/11/2026).
- I metadati semplici si salvano alla modifica con stato visibile e bozza conservata in caso di errore. Passare dal writer canonico e rispettare il controllo di versione. Importi, cancellazioni, pubblicazioni e invii richiedono una conferma esplicita. Aprire o ricaricare una pagina esegue soltanto letture.
- Prima i comandi, la ricerca e i record su cui lavorare.
- I bottoni di una pagina sono subito visibili: mai dentro un menu a tendina, un bottone che apre altri bottoni o una sottopagina (titolare 03/11/2026, sostituisce il menu unico «Operazioni» del 07/10). Le operazioni automatiche restano raccolte in un solo gruppo (`MenuOperazioni`), come riga di bottoni compatti che va a capo. Schede del hub tutte visibili, a pastiglia.
- Niente pareti di contatori, UUID o nomi di tabelle. I numeri servono a decidere: importi, scadenze, quantità.
- Ogni azione ha un effetto reale, un nome completo e un bersaglio chiaro. Un numero non diventa un falso pulsante.
- Errori, prove e permessi non si nascondono mai.
- La navigazione è la stessa in tutte le app, dal catalogo comune. Contiene solo link, non permessi.
- I permessi si controllano sempre sul server.
- Un dato si trova in un solo posto e da lì si raggiunge con un tocco (titolare 04/11/2026). Dove due dati sono legati (ingrediente, lotto fornitore, fornitore, fattura, ricetta, lotto prodotto) il nome è un collegamento che apre l'altro, in tutti e due i versi.
- Al tablet di laboratorio chi lavora ha le mani sporche (titolare 04/11/2026): una scheda operativa (ricetta, produzione, popup) entra nello schermo senza scorrere, con pochi tocchi grandi.

## Accesso e sessioni
- Un solo accesso admin, nel Gestionale. HR, Menu, Lotti e B&B riusano la sua sessione unica.
- Chi entra direttamente in un'altra app passa dal login del Gestionale e torna dov'era. Non esiste un secondo PIN.
- Non si creano login admin paralleli.
- Ogni nuova route va protetta.
- La doppia verifica è una conferma esplicita dell'operazione prima di eseguirla. È obbligatoria per le cancellazioni e per le modifiche di importi (compresi pagamenti registrati e paghe).
- Non si dichiara una doppia verifica universale dove non è applicata davvero.
- Le operazioni di massa richiedono controllo dei permessi sul server, conferma esplicita e tracciabilità.

## Segreti e chiavi
- Chiavi e password stanno solo in ambienti sicuri. Mai nel codice, nel repository, nei documenti, in chat o nei file di memoria.
- Se una chiave o password finisce nel codice, si sostituisce con una nuova. La cronologia di Git non si riscrive.

## Chiave Anthropic
- Il titolare l'ha riattivata il 27/10/2026 con una chiave nuova (`ANTHROPIC_ENABLED=true`), con tetto prudente: `AI_TETTO_GIORNALIERO=200` chiamate al giorno in tutto (giorno di Roma). Alzare il tetto è una scelta del titolare. Esiste un secondo tetto, separato, per gli agenti documentali (`AGENTI_AI_TETTO_GIORNALIERO`, `render.yaml`). I valori in uso stanno solo nella dashboard Render: il default nel codice di `AI_TETTO_GIORNALIERO` è 1000.
- La chiave sta solo nelle variabili d'ambiente di Render: mai in chat, file, codice o repository.
- `ANTHROPIC_ENABLED=false` resta l'interruttore per spegnerla; la credenziale non si cancella.
- L'AI propone soltanto: le regole di «L'IA propone, non scrive fatti contabili» restano invariate.
- I lettori deterministici di documenti restano attivi e vengono prima dell'AI.

## Collaudi
- Un risultato di test non è un collaudo autenticato dell'utente.
- Prove con dati finti e servizi simulati non attestano la sessione reale del titolare.
- Il registro del collaudo distingue: apertura, caricamento dati, azione, persistenza dopo ricarica, relazioni, originali.
- Un HTTP 200 o l'apertura di una pagina non certificano tutti i pulsanti.
- Pagine e alias non provati restano dichiarati.
- I test non scrivono mai sui dati di produzione.
- Le prove che scrivono dati girano in ambiente isolato. Sul sito operativo si verificano le letture con una sessione autorizzata.

- Le proposte di pagine si mostrano con schermate.
- Sui campi importo usare il tastierino numerico. Rendere visibili i comandi necessari e l'uscita dalla scheda.
## Segreti, funzioni e sito
- Segreti: nel Vault di Supabase `ANTHROPIC_API_KEY`, `EMAIL_SMTP_USER`, `EMAIL_SMTP_PASS`, letti con `segreto(nome)` (`0138`); le chiavi dei connettori stanno negli Edge Function Secrets, messe dal titolare. Se il sistema nega la creazione di un segreto, non aggirarlo.
- Per un’esecuzione manuale verificare funzione, parametri, autorizzazioni e stadio nel progetto corrente. Usare l’anteprima quando prevista.
- Provare nuove letture e migrazioni su dati isolati o in rollback. Controllare le policy e le viste già esistenti prima della modifica.
- Sito `public/index.html` (pagina unica, funzioni in un solo ambito: controllare i nomi doppi). Per una scheda nuova serve la voce in `SEZIONI` con `pannello`, un `<div id="p-…">`, il nome nell'elenco di `scheda()` e il caricatore in `caricatori`. Le pagine leggono viste e non scrivono dati fiscali. Prova con Playwright e finto `window.supabase` a 390 e 840 px.
- Caricamento fatture XML/ZIP: riquadro «Carica fatture XML» in Acquisti e vendite › Fatture, con conservazione dell’originale e controllo delle copie.

## Ogni numero è un collegamento (titolare, 10/12/2026)
- Ogni cifra, carta, riga di riepilogo o etichetta di stato che compare in una pagina si può toccare e apre l’elenco dei documenti che la compongono (stessa cifra, stessi documenti).
- Uno stato (es. «banca da collegare», «misto da decidere») ha sempre una frase in italiano semplice che dice cosa significa e, se serve un’azione, un pulsante che porta alla pagina dove farla.
- Il filtro passa da una pagina all’altra con `ricorda(chiave, valore)` e si legge una volta sola all’apertura; in cima all’elenco c’è sempre «Mostra tutte» per toglierlo.
- Per le carte usare `cifreGC([[etichetta, valore, apri]])`, per le righe `tabellaGC(..., {clic})`. Un numero senza collegamento è un difetto da correggere.
- Esempio fatto: Dashboard → Stato dei pagamenti delle fatture 2026 (`apriFattureStato` in `01-copia-locale-delle-liste-che-crescono.js`).

## Le spiegazioni del titolare restano nel gestionale (10/12/2026)

- Quando il titolare spiega un fatto (un mese chiuso, una fattura gia nei corrispettivi, un metodo di pagamento) la spiegazione si scrive nel gestionale, in un campo che resta, e la pagina la mostra. Non vale una risposta in chat: il titolare non deve ripetere la stessa cosa.
- Esempi gia fatti: nota per mese in Analitiche (tabella mesi_note); scelta Gia nei corrispettivi / Aggiungi ai corrispettivi sulle fatture emesse (colonna nei_corrispettivi).
