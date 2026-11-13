# Anteprima: area 01 Fatture (non eseguita)

Stato: **solo anteprima**. Nulla è stato creato, spostato, rinominato o cancellato su Drive. Si esegue solo con il sì del titolare, un passo alla volta.
Data della lettura: 13/11/2026. Conteggi approssimati di ±1, da ricontrollare prima di eseguire.

## 1. Cosa esiste oggi

| Cartella | Dove | File | Note |
|---|---|---|---|
| Fatture ricevute / 2019…2026 | ImpresaSemplice | 6.760 XML | 2025 e 2026 anche come `(1)` (copie doppie da confrontare) |
| Fatture emesse / 2019…2026 | ImpresaSemplice | 24 XML in totale | 19 nel 2025, 0 nel 2024 e nel 2026; sottocartelle create l'11/11/2026 alle 05:57 |
| Fatture emesse | dentro «Anno 2023» | 4 XML | creata il 28/10/2026, file in parte uguali a quelli dell'altra cartella |
| Documenti / Fatture estere | ImpresaSemplice | 42 PDF | |

Dal database risultano 68 fatture emesse (2021: 3, 2022: 12, 2023: 11, 2024: 10, 2025: 19, 2026: 13). Solo i nomi dei file del 2025 e di parte del 2023 coincidono con quelli su Drive. Le altre fatture emesse vengono da zip non archiviati su Drive: **l'anteprima non le sposta né le crea** finché non si decide la fonte di ciascun anno.

## 2. Struttura di destinazione (area 01)

```
ImpresaSemplice/
└── 01 Fatture/
    ├── Ricevute/<anno>/
    ├── Emesse/<anno>/
    └── Estere/<anno>/
```

## 3. Operazioni previste (in ordine)

1. **Creare** `01 Fatture` dentro `ImpresaSemplice`.
2. **Creare** `Ricevute`, `Emesse`, `Estere` dentro `01 Fatture`.
3. **Spostare** le cartelle `Fatture ricevute/<anno>` dentro `01 Fatture/Ricevute/`, rinominando `Fatture ricevute` in `Ricevute`. Solo dopo aver aggiornato le destinazioni nel sistema (vedi sezione 5).
4. **Copie doppie** (`2025 (1)`, `2026 (1)`): prima si confronta il contenuto (stesso nome e stessa dimensione per ogni file). Solo le copie identiche vanno in `99 Copie da eliminare`. Quelle diverse restano e si decide il titolare.
5. **Fatture emesse**: unire in `01 Fatture/Emesse/<anno>/` i file della cartella `ImpresaSemplice/Fatture emesse`. I 4 file dentro «Anno 2023» si confrontano prima per contenuto: se sono già presenti, vanno in `99 Copie da eliminare`, altrimenti si spostano.
6. **Documenti / Fatture estere** → `01 Fatture/Estere/<anno>/`, dopo aver letto l'anno di ciascun file (anno dal nome o dal contenuto).

Non viene cancellato nulla. Le cartelle vuote restano finché il titolare non le approva.

## 4. Cosa si rompe se si esegue senza preparazione

- I lettori del sistema salvano i nuovi documenti nei percorsi vecchi: senza la tabella delle destinazioni, ricreano `Fatture ricevute/` e `Fatture emesse/`.
- Il database registra il percorso di ogni documento (per esempio `spostato_in`, che inizia con `Documenti/`): va aggiornato con una migrazione dopo lo spostamento.
- Le fatture emesse del database non coincidono con Drive (vedi sezione 1): spostare solo quelle su Drive non è una riorganizzazione completa.

## 5. Prerequisiti prima di eseguire

1. Tabella delle destinazioni nel sistema, letta da tutti i lettori (vecchio percorso → nuovo percorso).
2. Migrazione dei percorsi già salvati nel database.
3. Decisione del titolare sulla fonte delle fatture emesse 2022–2024 e 2026.
4. Verifica di chi ha creato le cartelle dell'11/11/2026 alle 05:53–05:58 (la cartella `ImpresaSemplice` stessa è stata creata alle 05:53).

## 6. Domande per il titolare

1. Le fatture emesse del 2022, 2023, 2024 e 2026 sono da caricare su Drive, o restano solo nel database?
2. Le copie doppie di `Fatture ricevute` (2025 e 2026) sono identiche alle originali?
3. Confermi la struttura `01 Fatture / Ricevute | Emesse | Estere`?
