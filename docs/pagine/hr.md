# Pagine: HR

[Indice delle pagine](INDICE.md) · [Regole comuni](../AGENT_RULES.md)

File generato da `strumenti/genera_schede_pagine.js`. Non si modifica a mano: si scrive in `docs/pagine/schede.json`.

## Collaboratori e paghe: persone

### Anagrafica

Indirizzo: `#/s11/anagrafica`

Scopo: Gestire persone, contratti e PIN dei collaboratori.

Chi la usa: Titolare

Scaletta operativa:
1. Nome, contratto e date si leggono dai cedolini e dalle comunicazioni obbligatorie (UNILAV): ciò che manca resta vuoto e si scrive a mano.
2. Per un nuovo collaboratore premi «+ Nuovo collaboratore».
3. «Nuovo PIN» crea il PIN e lo mostra una sola volta: non si conserva in chiaro.
4. Dopo l'inserimento sul tablet si apre una sessione di 3 minuti.

### Documenti personali

Indirizzo: `#/s11/documenti-personali`

Scopo: Trovare i documenti di ogni collaboratore, raggruppati per tipo, con il link all'originale su Drive.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli la persona o cerca nei documenti.
2. Il legame con la persona si legge dentro il documento (codice fiscale), mai dal titolo.
3. I documenti di più persone (Libro unico, prospetti) compaiono per ognuna; quelli senza codice fiscale stanno sotto «Documenti senza persona».

### Assunzione e contratti

Indirizzo: `#/s11/contratti`

Scopo: Vedere il rapporto di lavoro di ogni collaboratore: livello, mansione, CNEL, paga, CCNL, date.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi i dati dall'ultimo cedolino e dal contratto archiviato; dato mancante = «—».
2. «Genera contratto» compila un modello con i dati della persona: è una bozza.
3. Fai controllare la bozza al consulente del lavoro prima della firma.

### Foglio presenze

Indirizzo: `#/s11/presenze`

Scopo: Tenere il foglio presenze: una voce per persona e giorno.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il mese.
2. Tocca la cella per scrivere la voce: una cella vuota vuol dire «non indicato».
3. Usa «Foglio dello studio» e «Confronto» per leggere le stampe di controllo dello studio paghe.

### Turni

Indirizzo: `#/s11/turni`

Scopo: Decidere i turni della settimana.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli i turni nella scheda «Turni configurati».
2. Tocca una cella per assegnarli.
3. «Genera settimana» copia i turni di un'altra settimana (prima mostra quanti sono).
4. La sostituzione si indica nella cella: chi lavora e chi sostituisce.

### Ferie e permessi

Indirizzo: `#/s11/ferie`

Scopo: Gestire ferie e permessi: calendario, richieste e nuova richiesta.

Chi la usa: Titolare

Scaletta operativa:
1. Apri le richieste da approvare o rifiutare.
2. Una richiesta approvata scrive i giorni anche nel Foglio presenze (riposo, chiusura e festività restano come erano).
3. Il riepilogo dell'anno conta le voci del Foglio presenze.

### Timbrature

Indirizzo: `#/s11/timbrature`

Scopo: Vedere le timbrature del giorno, le ore del mese e le sedi con il raggio ammesso.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il giorno.
2. Una timbratura fuori dal raggio della sede è segnata «fuori raggio».
3. Per correggere, scrivi o annulla una timbratura.

### Missioni

Indirizzo: `#/s11/missioni`

Scopo: Registrare le missioni dei collaboratori: dove, quando, perché e spese.

Chi la usa: Titolare

Scaletta operativa:
1. Scrivi la missione.
2. Alla fine segnala «conclusa» o «annullata».

## Collaboratori e paghe: retribuzioni

### Fascicolo paghe

Indirizzo: `#/s12/fascicolo-paghe`

Scopo: Vedere per ogni persona i bonifici per data bancaria, il dovuto dai cedolini e il saldo paghe.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli persona e periodo (o «Tutto il periodo», o «Solo da dicembre 2022»).
2. Il dovuto viene dai cedolini; il saldo usa i pagamenti registrati come stipendio.
3. Associa i bonifici a persone ancora da associare.

### Paghe (netti)

Indirizzo: `#/s12/cedolini`

Scopo: Buste paga dei collaboratori, lette dalla posta dello studio.

Chi la usa: Titolare

Legge: `cedolini`, `partitario_stipendi`

Scrive: `cedolini`

Scaletta operativa:
1. Se «Da caricare» segnala buste mancanti, aspetta la posta dello studio o caricale qui.
2. Controlla le stampe di controllo: la versione definitiva le sostituisce.
3. Il bonifico a un collaboratore si associa alla sua posizione dal fascicolo paghe.

### 13ª e 14ª

Indirizzo: `#/s12/tredicesima`

Scopo: Leggere 13ª e 14ª mensilità come sono scritte nei cedolini dello studio.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli anno e persona.
2. Le voci sono «13ma Mensilita'» (Z50000) e «14ma Mensilita'» (Z50022), più i cedolini di tredicesima dove ci sono.
3. Se in un mese la voce non c'è, il mese non ha importo.

### TFR

Indirizzo: `#/s12/tfr`

Scopo: Leggere il TFR dal blocco «T.F.R.» in fondo ai cedolini.

Chi la usa: Titolare

Scaletta operativa:
1. Guarda fondo al 31/12, rivalutazione, imposta, quota dell'anno e anticipi.
2. Il «maturato» è una stima (fondo + rivalutazione − imposta + quota anno − anticipi): la cifra ufficiale la dà il consulente.

### Calcola F24

Indirizzo: `#/s12/calcola-f24`

Scopo: Stimare l'F24 delle ritenute dai cedolini di un mese e confrontarlo con quello del consulente (scade il 16 del mese dopo).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il mese dei cedolini.
2. Leggi i codici 1001, 1075, 3802, 3848 e 3847.
3. I contributi INPS (DM10) non si stimano: nel cedolino c'è solo la quota del lavoratore.

## Portale collaboratori

### Portale collaboratori

Indirizzo: `#/s13/portale-collaboratori`

Scopo: Gestire il portale dei collaboratori: ognuno con il suo PIN vede turni, timbrature, cedolini e documenti, e chiede ferie o permessi.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi l'indirizzo da dare ai collaboratori.
2. Controlla chi può entrare e cosa arriva dal portale.
3. I PIN si creano in Anagrafica.

## Collaboratori e paghe: archivio salari e controlli

### Pannello di controllo

Indirizzo: `#/s22/pannello-hr`

Scopo: Quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri il quadro.
2. Passa da una vista all'altra con le schede del menu «archivio salari e controlli».

### Diagnostica

Indirizzo: `#/s22/diagnostica-hr`

Scopo: Vista «Diagnostica» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Impostazioni

Indirizzo: `#/s22/impostazioni-hr`

Scopo: Vista «Impostazioni» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Riepilogo salari

Indirizzo: `#/s22/riepilogo-salari`

Scopo: Vista «Riepilogo salari» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Da controllare

Indirizzo: `#/s22/da-controllare`

Scopo: Vista «Da controllare» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Documenti azienda

Indirizzo: `#/s22/documenti-azienda`

Scopo: Vista «Documenti azienda» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Verifica estratti

Indirizzo: `#/s22/verifica-estratti`

Scopo: Vista «Verifica estratti» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Rapporti finanziari

Indirizzo: `#/s22/rapporti-finanziari`

Scopo: Vista «Rapporti finanziari» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Consulente

Indirizzo: `#/s22/consulente`

Scopo: Vista «Consulente» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Riconciliazione pagamenti

Indirizzo: `#/s22/riconciliazione-pagamenti`

Scopo: Vista «Riconciliazione pagamenti» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Prove bancarie

Indirizzo: `#/s22/prove-bancarie`

Scopo: Vista «Prove bancarie» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Acquisizioni bancarie

Indirizzo: `#/s22/acquisizioni-bancarie`

Scopo: Vista «Acquisizioni bancarie» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.

### Riconciliazione estratti

Indirizzo: `#/s22/riconciliazione-estratti`

Scopo: Vista «Riconciliazione estratti» del quadro di controllo di paghe e personale, in sola lettura.

Chi la usa: Titolare

Scaletta operativa:
1. Apri la vista dal quadro di controllo.
2. Leggi i dati: sono già nel gestionale e la vista non modifica nulla.
3. Per correggere un dato vai alla pagina che lo produce.
4. Lo scopo preciso della vista va ancora descritto: la pagina condivide il testo del quadro di controllo.
