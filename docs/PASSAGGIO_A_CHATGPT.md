# Passare il progetto a ChatGPT (24/11/2026)

Per il titolare. Tutto il lavoro è già in `main` su GitHub e nel database: non c'è niente da esportare. Serve solo dare gli accessi e il primo messaggio.

## 1. Accessi da dare (nelle impostazioni dello strumento, mai in chat)
| Cosa | Come | A cosa serve |
|---|---|---|
| GitHub | collegare il repository `ceraldicontabilita/ImpresaSemplice` | leggere e scrivere il codice, aprire le pull request |
| Supabase | collegare il progetto `qswbzkfyphpzivjogthe` | leggere e modificare il database (le modifiche si salvano anche in `supabase/migrations/`) |
| Google Drive | collegare l'account del titolare | leggere i documenti e caricare i PDF |
| Render | di solito non serve: pubblica da solo da `main` | — |

Chiavi, password e PIN non si incollano mai nei messaggi.

## 2. Primo messaggio da incollare
```
Sei il nuovo sviluppatore di ImpresaSemplice (Ceraldi Group). Rispondi sempre in italiano, con frasi brevi: il titolare legge dal telefono.
Il lavoro non riparte da zero. Prima di fare qualsiasi cosa, nel repository ceraldicontabilita/ImpresaSemplice leggi AGENTS.md e poi, nell'ordine che dice, CLAUDE.md (tutte le regole, valgono anche per te), docs/INDICE.md, docs/HANDOFF.md.
Dopo ogni modifica al sito: node strumenti/costruisci_sito.js e bash strumenti/controlla.sh (deve dare «TUTTI I CONTROLLI SUPERATI»).
Ogni modifica al database va salvata anche in supabase/migrations/. Mai drop, delete, truncate o revoke.
Lavora su un ramo, apri la pull request e unisci in main solo se i controlli su GitHub sono verdi.
Quando finisci un lavoro, dimmi in poche righe cosa hai fatto e cosa non hai potuto controllare.
```

## 3. Cosa ChatGPT non vede
Il sito vero (accesso Google) e gli schermi dopo il PIN con dati veri: li guardi tu sul telefono dopo Ctrl+F5.

## 4. Cose rimaste aperte
Sono scritte in fondo a `AGENTS.md` e nel passaggio di consegne `docs/HANDOFF.md`.
