# Audit vecchio contro nuovo: esiti della costruzione (registro della chat di costruzione)

Qui si scrive **che cosa è stato fatto e verificato** su ogni scheda dell'audit. Il testo dell'audit sta in `docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md` (scritto dalla chat dell'audit, non si modifica da qui) e, per le aree 1 e 3 e la mappa delle aree, nella pagina condivisa dal titolare (https://claude.ai/artifact/9DU4jSjyX6n8etpE1N7Z6u, privata) e in `docs/AUDIT_AREA_1_INSERIMENTO_DASHBOARD.md`.

## Area 1: Inserimento e Dashboard
- Fatto (`0575`, 21/11/2026): blocco dei corrispettivi e dei versamenti inseriti a mano (il nuovo li legge già da XML e dall'estratto banca: a mano si contano due volte), blocco dei doppioni, ultime 5 registrazioni con «Annulla». Dettagli nel file dell'area 1, punto 8.
- Fatto (21/11/2026, `0578`): acconto dipendente dai bonifici, associato alla persona e visibile nel partitario con la natura. Non fatto (serve la scelta del titolare): cifre della dashboard (fatturato, costi, margine, scadenze, trend 12 mesi, IVA, fascia energia).

## Area 2: Banca
- S1-S3 corrette (`0577`, 21/11/2026): Riconciliazione banca letta a pagine (2.032 movimenti, non 1.000); «incasso POS» solo per le entrate e non per i giroconti; addebito Nexi = «carta di credito» (11, 15.651,58 €); giroconti = «giroconto» (9, 90.000 €); `bollo` e `canone` più stretti. Da chiarire: 360 → 357.
- Da costruire in ordine: B1 «Riconosciuto: …» dalle causali chiare; B2 «Classifica e collega»; B3 lista riga per riga con filtri. Poi 2.13 (fatture estere), 2.14 (pagamenti confermati), 2.21 (stipendi).

## Area 3: Fatture (parziale, lettura dei rischi sui dati del nuovo)
Verifica fatta il 21/11/2026 sul database nuovo (vista `fatture_pagamento_controllo`, 1.172 fatture ricevute 2026 non note di credito):
| Stato | Fatture | Importo | Prova di pagamento |
|---|---|---|---|
| `pagata_in_banca` | 276 | 292.094,37 € | movimento di banca collegato |
| `pagata_dichiarata` | 801 | 140.993,74 € | **dichiarazione del titolare** registrata in Prima nota (`esito = dichiarato`), tutte con dichiarato > 0 |
| `cassa_dichiarata` | 38 | 5.044,28 € | **nessuna**: viene solo dal metodo «cassa» del fornitore, dichiarato = 0 |
| `banca_da_collegare`, `misto_da_decidere` | 16 + 10 | 13.471,61 € + 4.418,79 € | nessuna: restano da collegare |
| altri (in parte, differenza minima, nota di credito, carta personale, non da pagare) | 31 | | collegamenti o dichiarazioni parziali |

Esito sul rischio dell'audit («il metodo del fornitore preso per pagamento»): **il nuovo non lo tratta come pagato.** Lo stato «pagata» richiede un collegamento in banca o una dichiarazione registrata; il solo metodo dà «da collegare» o «cassa prevista». Resta un punto da migliorare: lo stato `cassa_dichiarata` ha un nome ingannevole (non c'è nessuna dichiarazione: è solo il metodo «cassa» del fornitore) e quelle 38 fatture compaiono solo nel conteggio degli alert, non nella pagina «Da collegare» (che elenca `banca_da_collegare`, `misto_da_decidere`, `senza_metodo`). **Fatto (21/11/2026, `0579`, su indicazione del titolare: seguire l'app di Valerio): 27 sono «contanti + pagata» nell'app → `pagata_contanti`; 11 → `cassa_da_verificare`, ora in «Da collegare».** (Proposta originale, superata: chiamarlo `cassa_prevista` e mostrarlo nella pagina «Da collegare» con il pulsante «Dichiara pagata in contanti» (stessa risposta del titolare già usata il 20/11/2026). Non fatto: serve la tua conferma, perché cambia il nome di uno stato e una pagina.
- Da verificare ancora (come scritto nell'audit): ordine dei badge (3.5), sposta movimento tra registri (3.9), selezione ed esportazione (3.7), riclassifica con traccia (3.8).
