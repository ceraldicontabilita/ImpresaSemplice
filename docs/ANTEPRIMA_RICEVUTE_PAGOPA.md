# Anteprima: le 13 ricevute PagoPA lette (14/11/2026)

Stato: **lette per intero, nessuna scrittura nel database**. Si propone una tabella `pagopa_ricevute` (punto 3), in attesa del sì del titolare. Dati dell'impresa (veicoli e verbali aziendali); nessun dato di dipendenti.

## 1. Cosa sono
Tutte e 13 sono «Attestazione di pagamento» di **multe al Codice della Strada del Comune di Napoli**, intestate a Ceraldi Group srl. Non sono tributi né F24: vanno collegate ai **verbali** (`04 Tributi e contributi/Verbali e sanzioni`), non ad avvisi bonari o cartelle esattoriali. Il collegamento si fa con il **numero di verbale**, scritto nella ricevuta.

## 2. Le ricevute
| # | Verbale | Targa | Violazione | Richiesta | Importo | Esito | Verbale già in cartella 04 |
|---|---|---|---|---|---|---|---|
| 1 | A25110685326 | GW980EP | 12/06/2025 | 16/06/2025 | 57,05 € | pagato | sì |
| 2 | A25111105244 | GG782PN | 17/06/2025 | 19/06/2025 | 57,05 € | **non eseguito** | no |
| 3 | A25111105244 | GG782PN | 17/06/2025 | 19/06/2025 | 57,05 € | pagato (secondo tentativo) | no |
| 4 | A25111100610 | GG782PN | 18/06/2025 | 19/06/2025 | 57,05 € | pagato | no |
| 5 | A25111111375 | GG782PN | 17/06/2025 | 04/08/2025 | 62,55 € | pagato | sì |
| 6 | A25111385234 | GG782PN | 01/09/2025 | 04/09/2025 | 68,90 € | pagato | no |
| 7 | A25111437311 | GG782PN | 05/09/2025 | 10/09/2025 | 68,90 € | pagato | no |
| 8 | A25111856676 | GW980EP | 12/11/2025 | 15/11/2025 | 29,40 € | pagato | no |
| 9 | A25111971292 | GW980EP | 05/12/2025 | 21/01/2026 | 74,40 € | pagato | sì |
| 10 | B25123429675 | GG782PN | 03/12/2025 | 21/01/2026 | 170,50 € | pagato | sì |
| 11 | A26110181643 | HB411GV | 30/01/2026 | 30/01/2026 | 29,40 € | pagato | no |
| 12 | B25123609980 | GW980EP | 24/12/2025 | 06/02/2026 | 121,00 € | pagato | sì |
| 13 | B26120449023 | GW980EP | 28/01/2026 | 12/03/2026 | 34,90 € | pagato | sì |

- **12 pagamenti eseguiti per 11 verbali** (il verbale A25111105244 ha un tentativo non eseguito e uno riuscito): totale **831,10 €**. Ogni ricevuta indica anche «Commissioni 1,50 €»: non so se siano comprese nell'importo o addebitate a parte; da verificare sull'estratto conto.
- La ricevuta n. 2 (pagamento non eseguito) **non è una spesa**: va tenuta ma marcata «non eseguito».
- **6 verbali non hanno il documento del verbale** nella cartella 04 (A25111100610, A25111105244, A25111385234, A25111437311, A25111856676, A26110181643): c'è solo la ricevuta. Il verbale va recuperato o la ricevuta resta come unica traccia.
- I pagamenti avvengono tramite Intesa Sanpaolo, Mooney o Nexi (non dal conto BPM/BNL dell'impresa): per la riconciliazione bancaria serve capire con quale carta o conto sono stati pagati.

## 3. Proposta (serve il sì del titolare)
1. Creare `pagopa_ricevute` (documento, verbale, targa, data violazione, data richiesta, importo da pagare, importo pagato, esito, ente, intermediario) con queste 13 righe, collegata ai documenti letti.
2. Nessuno spostamento di file: restano in `03 Banca e pagamenti/PagoPA`.
3. Segnalare i 6 verbali mancanti e le 2 domande (commissioni; con quale carta/conto) per lunedì.
