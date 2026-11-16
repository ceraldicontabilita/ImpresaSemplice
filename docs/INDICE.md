# Indice dei documenti (aggiornato il 16/11/2026)

Punto di partenza per ogni nuova chat. Stato dei file: **in uso** = da leggere e aggiornare; **storico** = resta per memoria, non si aggiorna; **da costruire** = elenco di lavoro.

## 1. Da leggere sempre, in quest'ordine
| File | Stato | A cosa serve |
|---|---|---|
| `CLAUDE.md` (radice) | in uso | Regole di avvio di ogni chat e regole sul database. |
| `docs/HANDOFF_*.md`, il più recente | in uso | Passaggio di consegne. Oggi: `HANDOFF_2026-11-16.md` (generale), `HANDOFF_2026-11-16_STIPENDI.md` (stipendi) e `HANDOFF_2026-11-15.md` (documenti, tributi, regole generali). |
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

## 4. Vecchio gestionale e pagine da costruire
| File | Stato |
|---|---|
| `VECCHIO_GESTIONALE_IMPORTAZIONI.md` | da costruire: cosa importare dal vecchio gestionale |
| `PAGINE_DA_COSTRUIRE.md`, `GUIDA_PAGINE_STATO.md` | da costruire: pagine del vecchio gestionale |
| `ORDINI_DA_COSTRUIRE.md`, `RICETTE_PREZZI_DA_COSTRUIRE.md` | da costruire |

## 5. Passaggi di consegne
| File | Stato |
|---|---|
| `HANDOFF_2026-11-16.md` | in uso (generale, parte dal 15/11) |
| `HANDOFF_2026-11-16_STIPENDI.md` | in uso (partitario stipendi dal 2023) |
| `HANDOFF_2026-11-15.md` | in uso (documenti, tributi, regole generali) |
| `HANDOFF_2026-11-13.md` | storico, superato |
| `PASSAGGIO_DI_CONSEGNE.md` (radice) | storico, superato (12/11) |

## 6. Dove sta il resto
- Database: `supabase/migrations/` (l'ultima si legge con `ls`; il 16/11/2026 nel deposito era la `0240`; le `0241`-`0243` risultavano applicate sul database ma non ancora salvate qui) e funzioni in `supabase/functions/`.
- Sito: `public/` (pagina unica `index.html`, su Render).
- Strumenti per i cedolini: `strumenti/` (cartella dei PDF come argomento o variabile `CED_DIR`).
- Prova sui cedolini: `tests/paghe/controlla.mjs`.

## 7. Regole per tenere i file coerenti
- Un fatto vero si scrive in un posto solo; gli altri file rimandano.
- Le regole stanno in `AGENT_RULES.md`; i numeri e il lavoro fatto in `REGISTRO_RIORDINO.md`; le domande in `PROMEMORIA_APERTI.md`.
- Un passaggio di consegne superato non si riscrive: si mette in cima «Storico, superato» e si aggiorna questo indice.
- Un file nuovo in `docs/` si aggiunge qui nello stesso commit.
