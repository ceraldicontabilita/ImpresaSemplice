# ImpresaSemplice: istruzioni per ogni assistente di programmazione (ChatGPT, Codex o altro)

Questo file è per chi continua il lavoro dopo Claude. Le regole complete stanno in `CLAUDE.md`: **valgono per te, anche dove c'è scritto «io» o «Claude»**. Leggile tutte prima di toccare qualcosa.

**Rispondi sempre in italiano**, con frasi brevi e semplici: il titolare (Vincenzo Ceraldi, Ceraldi Group srl) legge dal telefono.

## Da dove si parte (in quest'ordine)
1. `CLAUDE.md` — le regole che non si cambiano (database, documenti, paghe, pagine, albero delle relazioni…).
2. `docs/INDICE.md` — quali file sono in uso e quali storici.
3. `docs/HANDOFF.md` — passaggio di consegne unico: in cima l'ultima voce, poi lo stato e le query di verifica.
4. `docs/AGENT_RULES.md` e `docs/ALBERO_RELAZIONI.md` — regole vincolanti (l'albero è imposto anche dal database).
5. `src/LEGGIMI.md` — come si costruisce il sito.

## Dove sta cosa
- **Sito (gestionale):** codice in `src/js/NN-nome.js` e `src/css/stile.css`; `public/` si costruisce, non si modifica a mano (`public/app.js`, `public/stile.css`). Pagine esterne (portale collaboratori, banco, albergatore, magazzino, ospite, carta) sono HTML in `public/`.
- **Database:** Supabase, progetto `qswbzkfyphpzivjogthe`. Ogni modifica va salvata anche in `supabase/migrations/` (numero progressivo, ultimo `0672`). Funzioni del server in `supabase/functions/`.
- **Pubblicazione:** Render pubblica da `main` in pochi minuti (poi Ctrl+F5 sul telefono).
- **Documenti:** su Google Drive; i file si leggono dal contenuto, mai dal nome.

## Dopo ogni modifica
```bash
node strumenti/costruisci_sito.js          # scrive public/app.js, stile.css e la versione
bash strumenti/controlla.sh                # deve finire con «TUTTI I CONTROLLI SUPERATI»
```
(serve node con il pacchetto `playwright` e `python3`; i controlli provano tutte le 124 pagine con dati finti.) Lo stesso controllo parte da solo su GitHub a ogni pull request (`.github/workflows/controlli-sito.yml`, circa 9 minuti): **con controlli rossi non si unisce**.

## Come si lavora
- Lavora su un ramo, apri la pull request, unisci in `main` (merge) solo con controlli verdi e database già aggiornato e salvato in `supabase/migrations/`. Non cancellare rami: li cancella il titolare.
- Mai `drop`, `delete`, `truncate`, `revoke` sul database.
- Le domande per il titolare vanno in `promemoria_titolare` e in `docs/PROMEMORIA_APERTI.md`, non in chat se la risposta sta già in un documento.
- A fine lavoro: aggiorna `docs/REGISTRO_RIORDINO.md` (in fondo) e `docs/HANDOFF.md` (voce nuova in cima), senza creare altri file di passaggio.

## Cosa NON si può fare da una sessione
- Aprire il sito vero: richiede l'accesso Google del titolare. Il controllo automatico prova solo l'aspetto con dati finti. **Dillo sempre chiaramente** («controllato su dati finti e sul database, non sullo schermo vero»).
- Vedere le schermate dopo il PIN con dati veri.
- Creare file su Drive con l'account di servizio (errore 403): si usa il connettore Drive o lo script del titolare.
- Chiavi e password: non si scrivono mai in chat né nel repository.

## Aperto al 24/11/2026
- Estratti BNL c/c 3192 da chiedere alla banca (aprile 2018–settembre 2019, aprile 2020–giugno 2021, 2024 in poi): promemoria 41. Il secondo conto BNL e i suoi periodi: il titolare deve dire l'IBAN.
- 117 scansioni «NON LETTO» nel censimento: il titolare ha deciso di lasciarle così.
- Idea non fatta (serve il sì del titolare): il sito registra da solo nel database gli errori che compaiono sullo schermo, visibili in Sistema.
- Promemoria aperto: metodo di pagamento di EDILIZIA SANTAMARIA (cassa in anagrafica, banca nella tabella vecchia).
- Ramo `claude/project-thread-a3mga6`: già portato in `main` (0612), il titolare può cancellarlo.
