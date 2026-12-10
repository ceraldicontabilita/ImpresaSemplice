# ImpresaSemplice

Rispondi in italiano con frasi brevi. Parti dalle regole e verifica il comportamento sul progetto attuale.

Per il lavoro corrente usa i documenti del ramo di lavoro confrontato con `main`. Apri le revisioni storiche solo per ricostruire una decisione o una prova specifica. Le istruzioni operative si verificano sempre sui file correnti e sul gestionale.

La documentazione è in sei file, tutti in `docs/`:

| Documento | Quando consultarlo |
| --- | --- |
| [AGENT_RULES.md](docs/AGENT_RULES.md) | Regole del titolare: regole comuni, poi un capitolo per dominio (documenti, banca, fisco, fatture, personale, flotta, lotti, controlli, interfaccia) e l'albero delle relazioni dei dati. **Si legge sempre.** |
| [MAPPA_GESTIONALE.md](docs/MAPPA_GESTIONALE.md) | Per ogni pagina: quale codice la carica e quali tabelle, viste e funzioni usa. Generata dal codice. **Si legge prima di toccare una pagina, una vista o una tabella.** |
| [PAGINE.md](docs/PAGINE.md) | Scheda di ogni pagina: scopo, chi la usa, dati letti e scritti, scaletta operativa. Generata da `docs/pagine/schede.json`. |
| [PROGETTO.md](docs/PROGETTO.md) | Requisiti, pezzi tecnici, flusso, design, schema dei dati, piano di costruzione; come sono organizzati codice e strumenti. |
| [HANDOFF.md](docs/HANDOFF.md) | Lavori e collaudi aperti, con criteri di chiusura; promemoria per il titolare. |
| [REGISTRO_RIORDINO.md](docs/REGISTRO_RIORDINO.md) | Regole archiviate e collegamenti alle versioni storiche in Git. |

Il progetto Supabase operativo è `qswbzkfyphpzivjogthe`. Le migrazioni e le Edge Functions pubblicate si versionano nel repository. Le operazioni distruttive e le rimozioni di permessi sono riservate alle decisioni autorizzate del titolare. Le credenziali restano nei meccanismi previsti dal servizio.

Controlla lo stato del ramo e lavora su una pull request. Per le modifiche a sorgenti e pagine segui la [build del sito](docs/PROGETTO.md#codice-del-sito-tappa-1-della-riprogettazione-23112026) ed esegui `bash strumenti/controlla.sh`. Verifica anche i dati e i flussi toccati. Per una modifica documentale verifica i riferimenti, il diff e le condizioni del ramo. I test sintetici e le prove autenticate hanno esiti distinti.

Conserva i riscontri nel commit o nella pull request. Aggiorna il passaggio operativo quando cambia un’attività aperta. I quesiti aziendali per il titolare si registrano nel [promemoria del gestionale](docs/HANDOFF.md#promemoria-e-richieste-al-titolare).
