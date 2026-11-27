# Indice dei documenti (aggiornato il 16/11/2026)

Punto di partenza per ogni nuova chat. Stato dei file: **in uso** = da leggere e aggiornare; **storico** = resta per memoria, non si aggiorna; **da costruire** = elenco di lavoro.

## 1. Da leggere sempre, in quest'ordine
| File | Stato | A cosa serve |
|---|---|---|
| `AGENTS.md` (radice) | in uso | Punto di ingresso per ChatGPT, Codex o altri assistenti: dove si parte, come si controlla, cosa non si può fare, cosa è aperto. Rimanda a `CLAUDE.md`. |
| `CLAUDE.md` (radice) | in uso | Regole di avvio di ogni chat e regole sul database. |
| `docs/PASSAGGIO_A_CHATGPT.md` | in uso | Per il titolare: accessi da dare e primo messaggio da incollare. |
| `docs/HANDOFF.md` | in uso | Passaggio di consegne unico: dove sta ogni cosa, regole, stato, da fare, query di verifica. Si aggiorna, non se ne crea un altro. |
| `docs/ALBERO_RELAZIONI.md` | in uso | **Regola vincolante** (nel database, `0611`). Albero delle relazioni: ogni tabella col suo ramo e i suoi legami; come si aggiunge una tabella o un legame. Si rigenera da `albero_elenco`. |
| `docs/MAPPA_DATI.md` | in uso | Come sono collegate le tabelle (da `documenti` alle fatture, banca, F24, stipendi, personale, magazzino, B&B), con conteggi e differenze verificate sul database (22/11/2026). |
| `docs/AGENT_RULES.md` | in uso | Regole stabili del progetto, scritte dal titolare. Prevale su ogni altro file. |
| `docs/PROMEMORIA_APERTI.md` | in uso | Domande aperte per il titolare (copia della tabella `promemoria_titolare`, che resta la fonte). |
| `docs/REGISTRO_RIORDINO.md` | in uso | Cosa è stato fatto, con numeri e motivi. Si aggiunge in fondo a fine lavoro. |

## 2. Fisco, tributi e commercialista
| File | Stato |
|---|---|
| `PIANO_TRIBUTI.md` | in uso: piano di Fisco › Tributi |
| `RIEPILOGO_TRIBUTI_E_DOCUMENTI.md` | in uso: tributi non pagati o in ritardo, documenti mancanti |
| `ELENCO_PER_COMMERCIALISTA.md` | in uso: copia del documento condiviso con la commercialista |
| `VERIFICA_CU_DALMA.md` | in uso: confronto CU contro cedolini (16/11/2026) |

## 3. Drive: struttura e riordino
| File | Stato |
|---|---|
| `STRUTTURA_DRIVE_PROPOSTA.md` | proposta del 13/11, poi eseguita: descrive la struttura voluta |
| `VERIFICHE_DRIVE.md` | storico (13/11) |
| `CENSIMENTO_VECCHIO_DRIVE.md`, `ANALISI_CESTINO_DRIVE.md` | storico (14/11), sola lettura |
| `ANTEPRIMA_*.md` (19 file) | storico: ognuno è l'anteprima di un passo del riordino, già applicato; l'esito è nel registro. Lo stato è scritto in cima a ciascun file |
| `SCRIPT_DA_ESEGUIRE.md` | in uso: script Drive da lanciare sul PC, uno alla volta |
| `CENSIMENTO_CONTENUTO.md` | in uso: censimento dei file dal contenuto (nomi e cartelle), script Gemini per Drive (`strumenti/drive_censimento_gemini.gs`) |
| `RIORDINO_CARTELLA_LOCALE.md` | in uso: censimento e riordino per contenuto della cartella del PC «Nuova cartella» (22/11/2026), indice in `_INDICE_CENSIMENTO/` |

## 4. Vecchio gestionale e pagine da costruire
| File | Stato |
|---|---|
| `VECCHIO_GESTIONALE_IMPORTAZIONI.md` | da costruire: cosa importare dal vecchio gestionale |
| `PAGINE_DA_COSTRUIRE.md`, `GUIDA_PAGINE_STATO.md` | da costruire: pagine del vecchio gestionale |
| `ORDINI_DA_COSTRUIRE.md`, `RICETTE_PREZZI_DA_COSTRUIRE.md` | da costruire |
| `ESTRATTO_VECCHIO_GESTIONALE.md` | in uso: come si usa il pacchetto di codice del vecchio gestionale (zip da ricaricare in chat), che cosa è stato preso e che cosa resta |
| `PROMPT_AUDIT_VECCHIO_NUOVO.md` | in uso: prompt da incollare in una chat nuova per l'audit visivo e di codice del vecchio gestionale contro il nuovo (solo analisi; produce `AUDIT_FUNZIONI_VECCHIO_NUOVO.md`) |
| `AUDIT_FUNZIONI_VECCHIO_NUOVO.md`, cartella `audit/` | in uso (dal 21/11/2026): risultato dell'audit vecchio contro nuovo, area per area, con le schede di costruzione; screenshot in `docs/audit/`. Fatta la prima parte dell'area 2 (Banca) |
| cartella `logiche_vecchio/` | **in uso (dal 21/11/2026, è il riferimento per capire il vecchio gestionale)**: logiche pagina per pagina del vecchio «Ceraldi ERP» (codice, dati veri, giro live). Si parte da `00_INDICE_E_MANCANZE.md` (mappa vecchio → nuovo, 113 funzioni mancanti, ordine di costruzione); file 01-10 per gruppo di pagine, `11_giro_live.md` |
| `POSTA_PAROLE_CHIAVE.md` | posta a parole chiave (costruita il 21/11/2026): come funziona, parole, giudizio degli allegati |
| `DEBUG_21_11_2026.md` | controllo con Chromium e sui dati del 21/11/2026: errori trovati, correzioni, segnalazioni da decidere |
| `AUDIT_AREA_1_INSERIMENTO_DASHBOARD.md` | audit area 1 (Inserimento e Dashboard, vecchio contro nuovo) con l'esito della costruzione (`0575`) |
| `AUDIT_ESITI_COSTRUZIONE.md` | che cosa è stato costruito e verificato per ogni scheda dell'audit (area 1, 2, 3) |
| `CONFRONTO_BB_VECCHIO_NUOVO.md` | in uso: confronto funzione per funzione tra il B&B del vecchio gestionale e il nuovo (che cosa c'è, che cosa manca, che cosa è stato scelto di non portare) |

## 5. Passaggio di consegne
| File | Stato |
|---|---|
| `HANDOFF.md` | in uso: l'unico. Sostituisce i vecchi `HANDOFF_2026-11-13`, `HANDOFF_2026-11-15`, `HANDOFF_2026-11-16`, `HANDOFF_2026-11-16_STIPENDI` e `PASSAGGIO_DI_CONSEGNE.md` (cancellati il 16/11/2026, restano nella cronologia di Git) |

## 6. Dove sta il resto
- Database: `supabase/migrations/` (l'ultima si legge con `ls`; il 16/11/2026 nel deposito era la `0240`; le `0241`-`0243` risultavano applicate sul database ma non ancora salvate qui) e funzioni in `supabase/functions/`.
- Sito: `public/` (pagina unica `index.html`, su Render).
- Strumenti per i cedolini: `strumenti/` (cartella dei PDF come argomento o variabile `CED_DIR`).
- Prova sui cedolini: `tests/paghe/controlla.mjs`.

## 7. Regole per tenere i file coerenti
- Un fatto vero si scrive in un posto solo; gli altri file rimandano.
- Le regole stanno in `AGENT_RULES.md`; i numeri e il lavoro fatto in `REGISTRO_RIORDINO.md`; le domande in `PROMEMORIA_APERTI.md`.
- Il passaggio di consegne è uno solo (`HANDOFF.md`): si aggiorna, non se ne crea uno nuovo con la data nel nome.
- Un file nuovo in `docs/` si aggiunge qui nello stesso commit.
- `docs/REGOLA_SPAZIO_PAGINE.md` (+ `.css.txt`): regola e misure dello spazio nelle pagine (in uso).
- `docs/CONTROLLO_PAGINE_21_11_2026.md`, `docs/PAGINE_DA_REALIZZARE.md`: controllo di tutte le pagine e pagine ancora da realizzare (in uso).
