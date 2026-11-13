# Stato delle pagine secondo la «Guida completa alle pagine del gestionale» (13/11/2026)

Fonte: `Guida_completa_pagine_gestionale.pdf` (240 voci, 21 sezioni, 5 aree). Ogni voce va costruita, verificata con schermate e collegamenti, e segnata qui. Stati: **da fare** · **in corso** · **fatta** · **verificata**.

## Sezione 1 — Amministrazione: Pagine iniziali (in corso)
| Voce | Stato | Note |
|---|---|---|
| Dashboard | costruita, da verificare in produzione | prima nota 2026 per registro, stato delle fatture, documenti. Funzione `dashboard_riepilogo` (migrazione 0156), sola lettura |
| Alert | costruita, da verificare in produzione | scarti della prima nota, fatture da collegare, avvisi aperti, documenti da guardare o scartati. Funzione `alert_riepilogo` (migrazione 0156), sola lettura |
| Inserisci | costruita, da verificare in produzione | registrazione manuale entrata/uscita dal 2026. Corretta la migrazione 0155 (fattura_id facoltativo). Test nel database con rollback: importo, data e categoria respinti come da regola; in produzione manca la prova con login |
| Importa | costruita, da verificare in produzione | fatture XML e ZIP (funzione fatture-carica, duplicati riconosciuti). PDF, estratti e F24 arrivano da Drive («00 DA LEGGERE»): non sono caricabili da questa pagina |

## Sezioni da 2 a 21 (da costruire dopo la 1)
| N. | Sezione | Stato |
|---|---|---|
| 2 | Fatture e documenti | quasi completa (da verificare in produzione). Fatte: Corrispettivi, Righe acquisti, Archivio documenti, Atti amministrativi, Scheda protocollo, Fatture emesse (13 fatture 2026 dal file ExportFattureInviate, migrazione 0158). Già presenti: Fatture ricevute, Fatture estere, Fornitori, Archivio. Da fare: Posta in arrivo (manca il lettore della posta e l'elenco dei mittenti) |
| 3 | Cassa, banca e pagamenti (prima nota, verifica, movimenti banca, riconciliazioni, coerenza POS, assegni) | da fare |
| 4 | Contabilità e prospetti | da leggere nel PDF |
| 5 | Tributi e cartelle | da leggere nel PDF |
| 6 | Altre pagine fiscali | da leggere nel PDF |
| 7 | Vecchie voci fiscali | da leggere nel PDF |
| 8 | Noleggi e veicoli | da leggere nel PDF |
| 9 | Controlli, consulente e assistenza | da leggere nel PDF |
| 10 | Impostazioni e integrazioni | da leggere nel PDF |
| 11 | Collaboratori e paghe — Persone e organizzazione | da fare |
| 12 | Collaboratori e paghe — Retribuzioni e pagamenti | da fare |
| 13 | Portale collaboratori | da fare |
| 14 | HACCP e Lotti — Produzione, scorte e acquisti | da fare |
| 15 | HACCP e Lotti — Registri e controlli | da leggere nel PDF |
| 16 | HACCP e Lotti — Impostazioni | da leggere nel PDF |
| 17 | Home operativa dei reparti — Tablet | da leggere nel PDF |
| 18 | Menu digitale — Carta e servizio | da leggere nel PDF |
| 19 | Colazioni B&B — Area del titolare | da leggere nel PDF |
| 20 | Colazioni B&B — Area dell'albergatore | da leggere nel PDF |
| 21 | Colazioni B&B — Pagine pubbliche e dell'ospite | da leggere nel PDF |
