# Struttura Drive: come deve venire (proposta, poi eseguita)

Stato: **proposta del 13/11/2026, poi eseguita** area per area con il sì del titolare (cartelle 01-08, 90, 95, 99: vedi `REGISTRO_RIORDINO.md`). Resta come descrizione della struttura voluta; per lo stato reale fa fede il registro.

```mermaid
flowchart TD
    ROOT["Il mio Drive"]
    ROOT --> IS["ImpresaSemplice/<br/>archivio unico dei documenti"]
    ROOT --> VEC["Vecchio Drive - ancora da leggere/"]
    ROOT --> LAV["Lavoro sul gestionale/"]

    IS --> DL["00 DA LEGGERE/<br/>resta com'è"]
    IS --> F01["01 Fatture/"]
    IS --> F02["02 Corrispettivi/<anno>/"]
    IS --> F03["03 Banca e pagamenti/"]
    IS --> F04["04 Tributi e contributi/"]
    IS --> F05["05 Personale/"]
    IS --> F06["06 Fornitori/"]
    IS --> F07["07 Società/"]
    IS --> F08["08 Laboratorio/"]
    IS --> F90["90 Da classificare/"]
    IS --> F95["95 File personali/"]
    IS --> F99["99 Copie da eliminare/<br/>li cancella solo il titolare"]

    F01 --> F01R["Ricevute/<anno>/"]
    F01 --> F01E["Emesse/<anno>/"]
    F01 --> F01X["Estere/<anno>/"]

    F03 --> B1["Estratti conto/<conto>/"]
    F03 --> B2["Bonifici e contabili/"]
    F03 --> B3["Conto anticipi/"]
    F03 --> B4["Liste movimenti/"]
    F03 --> B5["Carte di credito/"]
    F03 --> B6["POS e pagamenti elettronici/"]
    F03 --> B7["PagoPA/"]
    F03 --> B8["Finanziamenti e mutui/"]

    F04 --> T1["F24/"]
    T1 --> T1a["Quietanze/<anno>/"]
    T1 --> T1b["Modelli/<anno>/"]
    T1 --> T1c["Ricevute Entratel/"]
    T1 --> T1d["Elenchi Cassetto fiscale/"]
    F04 --> T2["Dichiarazioni/"]
    T2 --> T2a["770/<anno>/"]
    T2 --> T2b["Altre dichiarazioni/"]
    F04 --> T3["Avvisi bonari e AdE/"]
    F04 --> T4["Riscossione e cartelle/"]
    F04 --> T5["Verbali e sanzioni/"]
    F04 --> T6["INPS/"]
    T6 --> T6a["DM10/"]
    T6 --> T6b["Dilazioni/"]
    T6 --> T6c["Regolarità contributiva/"]
    T6 --> T6d["Comunicazioni/"]

    F05 --> P1["Cedolini/<anno>/"]
    F05 --> P2["Presenze/"]
    F05 --> P3["Prospetti paghe/"]
    F05 --> P4["Contratti/"]
    F05 --> P5["Certificazioni uniche/"]
    F05 --> P6["Comunicazioni obbligatorie/"]
    F05 --> P7["TFR/"]
    F05 --> P8["Dichiarazioni dei dipendenti/"]

    F06 --> R1["Estratti conto/"]
    F06 --> R2["Solleciti e interessi/"]
    F06 --> R3["Acquisti online/"]

    F07 --> S1["Camera di Commercio/"]
    F07 --> S2["Contabilità/"]
    F07 --> S3["PEC e comunicazioni/"]
    F07 --> S4["Utenze/"]
    F07 --> S5["Auto e noleggio/"]

    F08 --> L1["HACCP temperature/"]
    F08 --> L2["Schede tecniche Lotti/"]
    F08 --> L3["Ricettario/"]

    VEC --> V1["DA ELABORARE/"]
    VEC --> V2["ARRETRATO/"]
    VEC --> V3["ELABORATE/"]
    VEC --> V4["ERRORI/"]
    VEC --> V5["DA VERIFICARE/"]
    VEC --> V6["FILE DA ELIMINARE/"]

    LAV --> LA["Consegne e passaggi/"]
    LAV --> LB["Codice vecchio/"]
    LAV --> LC["Archivi zip/"]
```

## Albero testuale

```
Il mio Drive
├── ImpresaSemplice/
│   ├── 00 DA LEGGERE/
│   ├── 01 Fatture/
│   │   ├── Ricevute/<anno>/
│   │   ├── Emesse/<anno>/
│   │   └── Estere/<anno>/
│   ├── 02 Corrispettivi/<anno>/
│   ├── 03 Banca e pagamenti/
│   │   ├── Estratti conto/<conto>/
│   │   ├── Bonifici e contabili/
│   │   ├── Conto anticipi/
│   │   ├── Liste movimenti/
│   │   ├── Carte di credito/
│   │   ├── POS e pagamenti elettronici/
│   │   ├── PagoPA/
│   │   └── Finanziamenti e mutui/
│   ├── 04 Tributi e contributi/
│   │   ├── F24/
│   │   │   ├── Quietanze/<anno>/
│   │   │   ├── Modelli/<anno>/
│   │   │   ├── Ricevute Entratel/
│   │   │   └── Elenchi Cassetto fiscale/
│   │   ├── Dichiarazioni/
│   │   │   ├── 770/<anno>/
│   │   │   └── Altre dichiarazioni/
│   │   ├── Avvisi bonari e AdE/
│   │   ├── Riscossione e cartelle/
│   │   ├── Verbali e sanzioni/
│   │   └── INPS/
│   │       ├── DM10/
│   │       ├── Dilazioni/
│   │       ├── Regolarità contributiva/
│   │       └── Comunicazioni/
│   ├── 05 Personale/
│   │   ├── Cedolini/<anno>/
│   │   ├── Presenze/
│   │   ├── Prospetti paghe/
│   │   ├── Contratti/
│   │   ├── Certificazioni uniche/
│   │   ├── Comunicazioni obbligatorie/
│   │   ├── TFR/
│   │   └── Dichiarazioni dei dipendenti/
│   ├── 06 Fornitori/
│   │   ├── Estratti conto/
│   │   ├── Solleciti e interessi/
│   │   └── Acquisti online/
│   ├── 07 Società/
│   │   ├── Camera di Commercio/
│   │   ├── Contabilità/
│   │   ├── PEC e comunicazioni/
│   │   ├── Utenze/
│   │   └── Auto e noleggio/
│   ├── 08 Laboratorio/
│   │   ├── HACCP temperature/
│   │   ├── Schede tecniche Lotti/
│   │   └── Ricettario/
│   ├── 90 Da classificare/
│   ├── 95 File personali/
│   └── 99 Copie da eliminare/          (le cancella solo il titolare)
├── Vecchio Drive - ancora da leggere/
│   ├── DA ELABORARE/
│   ├── ARRETRATO/
│   ├── ELABORATE/
│   ├── ERRORI/
│   ├── DA VERIFICARE/
│   └── FILE DA ELIMINARE/
└── Lavoro sul gestionale/
    ├── Consegne e passaggi/
    ├── Codice vecchio/
    └── Archivi zip/
```

## Mappa: dove sta oggi → dove deve andare

| Oggi | Domani |
|---|---|
| `Fatture ricevute/<anno>` | `01 Fatture/Ricevute/<anno>` |
| `Fatture emesse` | `01 Fatture/Emesse/<anno>` |
| `Documenti/Fatture estere` | `01 Fatture/Estere/<anno>` |
| `Corrispettivi/<anno>` | `02 Corrispettivi/<anno>` |
| `Estratti conto/<conto>` | `03 Banca e pagamenti/Estratti conto/<conto>` |
| `Documenti/Banca - bonifici e contabili` | `03 Banca e pagamenti/Bonifici e contabili` |
| `Documenti/POS e pagamenti elettronici` | `03 Banca e pagamenti/POS e pagamenti elettronici` |
| `F24/<anno>` + `Documenti/F24` | `04 Tributi e contributi/F24/Quietanze/<anno>` |
| `F24/Modelli` | `04 Tributi e contributi/F24/Modelli/<anno>` |
| `Dichiarazioni/770` | `04 Tributi e contributi/Dichiarazioni/770/<anno>` |
| `Documenti/INPS DM10` | `04 Tributi e contributi/INPS/DM10` |
| `Personale/Cedolini/<anno>` | `05 Personale/Cedolini/<anno>` |
| `Documenti/Personale - …` (8 cartelle) | `05 Personale/<sottocartella corrispondente>` |
| `Documenti/Fornitori - …` | `06 Fornitori/<sottocartella corrispondente>` |
| `Documenti/HACCP - temperature` | `08 Laboratorio/HACCP temperature` |
| `Ricettario_GestionaleCloud_368_immagini` | `08 Laboratorio/Ricettario` |
| `Conservati da classificare` | `90 Da classificare` |
| `File personali` | `95 File personali` |
| `Copie da eliminare` | `99 Copie da eliminare` |
| `GESTIONALE/DATI SOCIETA CERALDI` | `Vecchio Drive - ancora da leggere` |
| `ImpresaSemplice/GestionaleCloud-main` | `Lavoro sul gestionale/Codice vecchio` |
| zip `Dipendenti_Parte_0X_di_04` | `Lavoro sul gestionale/Archivi zip` |

## Prerequisiti

1. Tabella delle destinazioni letta da tutti i lettori del sistema (vecchio percorso → nuovo percorso).
2. Migrazione del database per i percorsi già salvati (per esempio `spostato_in`).
3. Decisione sulla fonte delle fatture emesse 2022–2024 e 2026.
4. Verifica di chi ha creato le cartelle dell'11/11/2026 (le 05:53–05:58).
