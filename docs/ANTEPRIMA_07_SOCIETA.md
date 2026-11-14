# Anteprima: area 07 Società (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «Area 07 Società»). Solo conteggi.

## 1. Cosa c'è da spostare (da `Documenti`)
| Cartella oggi | PDF | Destinazione |
|---|---|---|
| Camera di Commercio | 61 | `07 Società/Camera di Commercio` |
| PEC e comunicazioni | 43 | `07 Società/PEC e comunicazioni` |
| Utenze | 30 | `07 Società/Utenze` |
| Auto e noleggio | 36 | `07 Società/Auto e noleggio` |
| Contabilità - registri | 22 | `07 Società/Contabilità/Registri` |
| Contabilità - schede contabili | 16 | `07 Società/Contabilità/Schede contabili` |
| **Totale** | **208** | |

Le cartelle sono del gestionale (account di servizio) e sono già registrate in `cartelle_drive`. Il conteggio copre solo i PDF inventariati.

## 2. Destinazioni: già esistono (verificato)
`07 Società` (id `16U_JsL_knlmxX72MPefPzUq065vqh7Tq`, creata il 13/11 sera) con le cinque sottocartelle `Camera di Commercio`, `PEC e comunicazioni`, `Utenze`, `Auto e noleggio`, `Contabilità`, **tutte vuote**. Non sono registrate in `cartelle_drive`.
Due cartelle omonime vuote in `Documenti` («Auto e noleggio» e «Contabilità - registri», seconde copie del 12/11) non vanno toccate.

## 3. Differenza rispetto alle aree 05 e 06: Contabilità
Le due cartelle «Contabilità - registri» e «Contabilità - schede contabili» vanno nella stessa destinazione `Contabilità`. Per non creare duplicati, la cartella `Contabilità` già presente resta **come cartella madre** (non va rinominata) e le due cartelle piene vengono spostate dentro, rinominate `Registri` e `Schede contabili`. Per le altre quattro cartelle si procede come nell'area 06: la vuota omonima diventa «(vuota, duplicata)» e quella piena prende il suo posto.

## 4. Fuori area 07
- Fatture di cortesia senza XML (56, categoria «Fatture - copie di cortesia senza XML», in `Documenti`): non hanno una destinazione nella struttura; da decidere (area 01 o «Copie da eliminare»).
- «Da verificare» (77 documenti): area 90.

## 5. Proposta (serve il sì del titolare)
1. Spostare le 6 cartelle piene come descritto sopra, intere, non i file uno a uno.
2. Rinominare le 4 sottocartelle vuote omonime «(vuota, duplicata)». Nessuna cancellazione.
3. Registrare le cartelle in `cartelle_drive`, aggiornare `drive_pdf.spostato_in` e la vista `drive_da_spostare`.
