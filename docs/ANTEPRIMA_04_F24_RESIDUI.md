# Anteprima: i PDF rimasti in `Documenti/F24`

> **Aggiornamento del 13/11/2026 (sera).** Su indicazione del titolare sono stati spostati 203 dei 295 file: le 111 quietanze «A0GHE» in `F24/Quietanze/2018`, 75 F24 scaricati dal Cassetto fiscale con data, ABI e CAB in `F24/Quietanze/<anno>`, 17 elenchi in `F24/Elenchi Cassetto fiscale`. **Restano 92 file**: 12 modelli F23 scaricati dal Cassetto (data e ABI/CAB presenti, ma in una forma che la lettura automatica non ha ancora preso), 27 modelli F24 senza intestazione di scarico, 53 altri (elenchi INPS, deleghe, comunicazioni). Le domande 1 e 3 in fondo sono superate; resta la 2. Il testo sotto è l'anteprima originale.

Stato: **anteprima, nulla spostato**. Cartella su Drive: `Documenti/F24` (id `1KryGT0zOwJvzu83NARnXGZ9BGvzi7a-i`). Conteggi del 13/11/2026, da elenco Drive (305 file, tutti PDF, nessun nome ripetuto) incrociato con `drive_pdf`, `documenti` e `documenti_testo`.

Dei 305 file, 10 avevano la data nel nome e sono stati spostati in `04 Tributi e contributi/F24/Quietanze/<anno>`. Per gli altri 295 il database non ha né data di versamento né scadenza né anno di riferimento: il sistema li ha conservati come «tipo da riconoscere».

## Gruppi e proposta

| Gruppo (dal nome) | File | Cosa sono (dal testo) | Proposta |
|---|---|---|---|
| `<n>_<n>_A0GHE_<partita IVA>.pdf` | 111 | Quietanze bancarie di una pagina. Il protocollo in testa al testo contiene la data: tutte del 2018. | Vedi sotto: 109 hanno già un gemello archiviato. |
| Deleghe e modelli vari (`NON QUADRA`, `DATA NON LETTA`, `RIGHE MANCANTI`, `DOCUMENTO - …`, allegati di posta) | 114 | In 94 casi modello F24 «delega irrevocabile»; gli altri sono comunicazioni, una cartella di pagamento, una risoluzione, un articolo. | Leggere la data dal testo; con data: `F24/Modelli/<anno>` o `F24/Quietanze/<anno>`; senza: restano. |
| Nomi con «INPS» (`F24_dettaglio_INPS_<anno>`, `INPS-CPC Lista F24`) | 30 | Elenchi dei versamenti registrati dall'INPS, più anni per file. | `INPS/Comunicazioni` (non hanno una sola data). |
| `<codice tributo> <anno>.pdf` | 17 | Stampe del Cassetto fiscale: versamenti per codice tributo. | `F24/Elenchi Cassetto fiscale`. |
| `CassettoFiscaleServlet …` | 10 | Modelli F24 stampati dal Cassetto fiscale. | Data dal testo, poi `F24/Quietanze/<anno>`. |
| `F23_…` | 9 | Modelli F23. | Serve una cartella `F23` nell'area 04: da decidere. |
| `delegaF24 …` | 4 | Stampe di delega F24 con «Data versamento» nel testo. | Data dal testo, poi `F24/Quietanze/<anno>`. |

Totale: 295.

## Il caso delle 111 quietanze «A0GHE»

- Tutte hanno protocollo e data valida nel testo (anno 2018).
- 109 hanno un gemello: un file `F24_<data>_<protocollo>-<progressivo>.pdf` già registrato e già presente nella tabella `f24`. Il contenuto non è identico byte per byte (impronta diversa): è lo stesso versamento in un secondo file.
- 2 non hanno gemello e non sono nella tabella `f24`.

Scelte possibili per le 109: lasciarle dove sono, oppure metterle in `Copie da eliminare/Stesso documento, file diverso` (non si cancella nulla: decide il titolare). Le 2 senza gemello andrebbero rinominate con data e protocollo e messe in `F24/Quietanze/2018`, poi lette dal sistema.

## Cosa serve dal titolare

1. Le 109 quietanze doppie: restano o vanno in «Stesso documento, file diverso»?
2. Va bene creare `04 Tributi e contributi/F23`?
3. Per i gruppi con «data dal testo»: sì a leggere la data e spostare, mostrando prima l'elenco file → cartella?
