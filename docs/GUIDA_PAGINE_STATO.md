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
| 2 | Fatture e documenti | completa nella parte di lettura (da verificare in produzione). Fatte: Corrispettivi, Righe acquisti, Archivio documenti, Atti amministrativi, Scheda protocollo, Fatture emesse (68 fatture 2021–2026, migrazioni 0158–0159), Posta in arrivo (elenco dei 9 mittenti attendibili, migrazione 0160). Da fare: lettura automatica della posta (il lettore non esiste ancora) |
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

## Confronto con l'albero della guida (13/11/2026)

Il menu attuale di `public/index.html` (array `SEZIONI`) non segue le 21 sezioni della guida. Il riferimento della guida è la versione `main` commit `42d5a0848`, che non è presente in questo repository. Confronto fatto sui nomi del menu: una voce può esistere con un nome diverso.

| Sezione guida | Nel nostro menu | Esito |
|---|---|---|
| 1 Pagine iniziali | Oggi (Da fare, Dashboard, Alert), Documenti (Importa) | Mancano Inserisci nel gruppo giusto |
| 2 Fatture e documenti | Acquisti e vendite | Quasi tutte presenti |
| 3 Cassa, banca e pagamenti | Banca e pagamenti, Cassa, Coerenza POS | Mancano Movimenti banca, Bonifici, Distinta, PagoPA, PayPal, Regole banca |
| 4 Contabilità e prospetti | Bilancio, Finanziaria, Controllo mensile, Analitiche, Previsioni | Mancano Piano dei conti, Cespiti, Mutui, Budget, Dati ISA, Chiusura esercizio, Libro giornale |
| 5 Tributi e cartelle | Fisco: Tributi, Avvisi e cartelle | Parziale |
| 6 Altre pagine fiscali | Fisco: F24, 770, IVA, INPS | Parziale: mancano Calendario fiscale, Scadenze, Dilazioni |
| 7 Vecchie voci fiscali | nessuna | Mancante |
| 8 Noleggi e veicoli | solo Beni, mutui e noleggi | Mancano Fascicoli noleggio, Auto e conducenti, Verbali dei noleggi, Costi dei noleggi |
| 9 Controlli, consulente, assistenza | nessuna | Quasi assente |
| 10 Impostazioni e integrazioni | Impostazioni, Utenti, Collegamenti, Sistema | Mancano Integrazioni, Mittenti email, Assistente AI |
| 11 Collaboratori e paghe: persone | Personale: Collaboratori, Presenze, Dipendenti e PIN | Mancano Anagrafica, Contratti, Turni, Ferie e permessi, Timbrature, Missioni |
| 12 Retribuzioni e pagamenti | Paghe | Parziale |
| 13 Portale collaboratori | nessuna | Mancante |
| 14 HACCP e Lotti: produzione, scorte, acquisti | Magazzino, Ricette, Produzione, Lotti, Ordini, Scorte, Smaltimenti | In gran parte presenti |
| 15 Registri HACCP | HACCP, Allergeni | Mancano Temperature, Sanificazione, Disinfestazione, Ricezione merce, Reclami, Checklist |
| 16 Impostazioni HACCP | nessuna | Mancante |
| 17 Home reparti (tablet) | nessuna | Mancante |
| 18 Menu digitale | Menu, Prodotti, Carta e QR, Vetrina Menu | Parziale |
| 19–21 Colazioni B&B | gruppo B&B: Strutture, Offerte, Ricariche, Banco | Non corrisponde alla guida: da decidere |

Decisione presa dal titolare: il menu è stato riallineato alle 21 sezioni della guida (array `SEZIONI` in `public/index.html`). Le schede esistenti sono state spostate, senza cambiarne gli identificativi; le voci mancanti sono segnalate con «Da costruire». Restano da decidere le sezioni 19–21 (B&B).

## Sezione 3 — Cassa, banca e pagamenti (13/11/2026)

| Voce della guida | Nel menu | Stato |
|---|---|---|
| Prima nota | Prima nota | costruita, da verificare in produzione |
| Verifica e pulizia prima nota | Verifica prima nota | costruita, da verificare |
| Movimenti banca | Conti (estratti) e Riconciliazione banca (movimenti 2026) | da verificare: il dettaglio dei movimenti va separato? |
| Riconciliazione: riepilogo e banca | Riconciliazione banca | costruita, da verificare |
| Riconciliazione: stipendi | segnaposto | da costruire |
| Riconciliazione: documenti | segnaposto | da costruire |
| Coerenza POS | Coerenza POS | costruita, da verificare |
| Assegni | Assegni | costruita, da verificare |
| Bonifici | segnaposto | da costruire |
| Distinta bonifici | segnaposto | da costruire |
| PagoPA | segnaposto | da costruire |
| PayPal | segnaposto | da costruire |
| Regole banca | segnaposto | da costruire |
| Pagamenti | Da pagare | da confermare con il titolare |
| (non in guida) | Cassa, Da collegare, Vendite al banco | presenti nel menu, da collocare |

## Modifiche all'albero (13/11/2026)

- Tolta «Vendite al banco» (sezione 3): nel gestionale non c'è una funzione di vendita al banco. Il riquadro dei fornitori ora rimanda a «Cassa».
- Tolta «Cassa e sale» (sezione 18), con la sua pagina e il suo codice nel file `public/index.html`. Restano nel database le funzioni `ordine_crea`, `sala_salva` e le tabelle `menu_sale` e `menu_ordini`: non sono state cancellate.
- Restano nel menu «Cassa» (riepilogo mensile dei corrispettivi, alimenta la prima nota cassa) e «Da collegare», che è in attesa di conferma.
