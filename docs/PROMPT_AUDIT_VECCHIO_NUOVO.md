# Prompt per la chat di audit: vecchio GestionaleCloud contro ImpresaSemplice

Da incollare in una chat nuova (scritto il 21/11/2026). Serve a **confrontare pagina per pagina** il vecchio gestionale con il nuovo e a produrre l'elenco preciso delle funzioni da ricostruire. Questa chat **non costruisce niente**: guarda, legge, descrive, classifica.

---

**Rispondi sempre in italiano, con frasi brevi e semplici: il titolare legge dal telefono.**

## Contesto
Ci sono due gestionali dello stesso titolare (Ceraldi Group srl):
- **Vecchio** «Ceraldi ERP»: sito `https://gestionalecloud.onrender.com`, codice nel repository GitHub `ceraldicontabilita/GestionaleCloud` (aggiungilo con `add_repo`, **solo lettura**), vecchio database Supabase `lohczjdiawjryuopncwc` (**solo lettura**, mai scrivere).
- **Nuovo** «ImpresaSemplice»: sito `https://impresasemplice.onrender.com`, repository `ceraldicontabilita/ImpresaSemplice` (la pagina è `public/index.html`), database Supabase `qswbzkfyphpzivjogthe`.

Il titolare dice che il vecchio aveva funzioni utili che nel nuovo non ci sono, e che il passaggio di consegne non le descriveva. Esempio: nel vecchio, «Riconciliazione › Movimenti banca» ha la schermata «Eccezioni da riconciliare» con il pulsante «Classifica» e la finestra «Classifica e collega» (10 scelte: Fornitore senza fattura, Fornitore/fattura, Cedolino/collaboratore, F24, Noleggio/veicolo, Verbale, Corrispettivo/POS, Commissione bancaria, Trasferimento interno, Altro; filtri «Entrate e uscite» e «Da classificare»; etichette tipo «Riconosciuto: F24 — Manca il documento da collegare»; il messaggio «Nessuna scrittura o stato pagato viene creato automaticamente»). Nessuno ha scritto come funziona davvero.

## Prima di iniziare (obbligatorio)
1. Leggi `CLAUDE.md`, `docs/INDICE.md`, `docs/HANDOFF.md` (sezione 0), `docs/AGENT_RULES.md`, `docs/ESTRATTO_VECCHIO_GESTIONALE.md`, `docs/VECCHIO_GESTIONALE_IMPORTAZIONI.md`, `docs/CONFRONTO_BB_VECCHIO_NUOVO.md` (esempio di confronto già fatto).
2. Le regole di `CLAUDE.md` valgono anche qui: mai `drop/delete/truncate/revoke`; ogni modifica al database in `supabase/migrations/`; domande per il titolare in `promemoria_titolare` e `docs/PROMEMORIA_APERTI.md`; i titoli dei file non si leggono, i dati stanno dentro i documenti; **non inventare mai un dato**; lavora sul ramo assegnato, apri la pull request e uniscila senza aspettare quando il lavoro è completo.
3. Browser: usa il browser già collegato e già acceso con il titolare (Claude in Chrome o simile). **Non scrivere mai una password.** Se non puoi aprire il vecchio sito, chiedi al titolare gli screenshot e lavora dal codice.

## Come procedere: un'area alla volta
Aree, in quest'ordine (dopo ognuna fai commit e aggiorni il file di risultato): 1) Prima nota e Cassa; 2) Banca: Conti, Movimenti banca, Riconciliazione, Eccezioni, Regole; 3) Corrispettivi, POS, SumUp, PayPal, carte; 4) Fatture ricevute, emesse, estere, Fornitori, Scadenzario; 5) Paghe, Dipendenti, Cedolini, HR, Presenze; 6) F24, Tributi, INPS, Cartelle, Avvisi; 7) Verbali, Noleggio, Veicoli; 8) Magazzino, Lotti, HACCP, Ricette; 9) B&B; 10) Contabilità, Bilancio, Registri IVA; 11) Archivio, Drive, Posta, Documenti, Scadenze, Dashboard; 12) tutto il resto che nel vecchio menu non è nell'elenco.

Per **ogni pagina**:
1. **Guarda** la pagina vecchia e quella nuova equivalente, a 1280 px e a 390 px (telefono). Screenshot di tutte e due.
2. **Elenca ogni elemento visibile** della vecchia: menu e percorso, filtri, selettori, colonne (nell'ordine), pulsanti, finestre che si aprono, etichette colorate, contatori, messaggi, stati vuoti, esportazioni.
3. **Leggi il codice della vecchia** che la fa funzionare: percorso (route), servizio, query SQL, regole (condizioni esatte, soglie, tolleranze, parole cercate), tabelle e colonne usate. Scrivi file e righe.
4. **Prova a cosa serve davvero** con un caso reale: scegli un esempio dal vecchio e dal nuovo (stesso movimento, stessa fattura) e confronta il risultato.
5. **Classifica ogni funzione**: `presente` (uguale), `parziale` (c'è ma manca qualcosa: dì cosa), `mancante`, `migliorata` (il nuovo fa di più), `da non ricostruire` (con il motivo).
6. Per ogni `parziale` o `mancante` scrivi la **scheda di costruzione**: a cosa serve per il titolare; dati necessari (tabella vecchia → tabella nuova, cosa manca nel nuovo database); regole **copiate dal codice** (non riassunte a memoria); come deve apparire (colonne, pulsanti, testi in italiano semplice); prova di accettazione con un esempio vero e il risultato atteso; rischi (duplicati, scritture automatiche, dati personali); stima della dimensione (piccola, media, grande).

## Cosa consegnare
- `docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md`: una sezione per area, con la tabella `funzione | vecchio | nuovo | stato | scheda`, e in cima l'elenco ordinato delle funzioni da costruire (priorità: prima ciò che il titolare usa ogni giorno e ciò che evita errori contabili).
- Una cartella `docs/audit/` con gli screenshot (nome: `area_pagina_vecchio_1280.png`, `..._nuovo_390.png`).
- Le domande vere per il titolare (solo scelte che solo lui può fare) in `promemoria_titolare` e `docs/PROMEMORIA_APERTI.md`, una alla volta.
- A fine di ogni area: `docs/REGISTRO_RIORDINO.md` e `docs/HANDOFF.md` (data in cima, stato, da fare). Non creare altri passaggi di consegne.

## Regole dell'audit
- **Solo lettura** sul vecchio sito, sul vecchio database e sul codice vecchio. Nel nuovo non si cambia niente di funzionante: le uniche modifiche ammesse sono i documenti.
- **Niente costruzione.** Se vedi un errore evidente nel nuovo, scrivilo come segnalazione, non correggerlo.
- Ogni affermazione porta la prova: file e riga del codice, screenshot, query con il risultato.
- Distingui sempre **«l'ho visto»** da **«l'ho dedotto dal codice»** da **«non l'ho verificato»**.
- Non copiare dati personali (IBAN, codici fiscali, importi di stipendi) nei documenti oltre a quanto serve a spiegare la funzione: usa esempi senza nome o con la sola iniziale.
- Se una funzione del vecchio fa una scrittura automatica (stato «pagato», collegamenti, registrazioni), descrivi **quando** scatta e **con quale prova**: il nuovo non crea scritture o stati «pagato» senza prova e senza conferma del titolare.
- Tieni il lavoro corto da leggere: tabelle, frasi brevi, niente lunghe premesse.

## Primo passo
Inizia dall'area 2 (Banca): è quella che il titolare ha segnalato. Ricostruisci in dettaglio «Eccezioni da riconciliare» e «Classifica e collega»: cosa succede a ognuna delle 10 scelte (quale tabella scrive, quale controllo fa, cosa vede il titolare dopo), come il vecchio decide «Riconosciuto: F24», «Riconosciuto: Giroconto», «Da classificare», e confrontalo con le pagine nuove «Da collegare», «Riconciliazione banca», «Regole banca» e con la nuova Prima nota. Poi continua con le altre aree.
