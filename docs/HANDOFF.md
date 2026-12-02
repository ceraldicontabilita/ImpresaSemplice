# Collaudi e lavori aperti

Aggiornato il 2 dicembre 2026. Per chiudere una riga servono l’esito del caso d’uso e il riferimento alla verifica. I dettagli delle modifiche pubblicate stanno nelle relative pull request.

| Area | Verifica da completare |
| --- | --- |
| Menu › Ordini | Verificare che consegna e annullamento scarichino o stornino i prodotti finiti una sola volta, con cronologia, quantità e giacenza coerenti. La registrazione dell’incasso segue la prova effettiva. |
| B&B › Banco e consumazioni | Ricontrollare il flusso disponibile dalla scelta del prodotto allo scarico e all’eventuale rettifica. Verificare la copertura delle consumazioni senza duplicare gli incassi. |
| Menu › Prodotti e allergeni | Confermare le schede ancora da verificare sulla referenza effettivamente servita. Dimostrare che una modifica di ingredienti o ricetta richieda una nuova conferma. |
| Lotti › Dizionario e associazioni | Risolvere le associazioni XML–canonico e le inclusioni o esclusioni rimaste incerte. Verificare la riapplicazione su una nuova fattura e le provenienze sulla ricetta. |
| Lotti › Produzione e confezioni | Confermare conversioni mancanti tra pezzi, cartoni e peso. Provare scarico FIFO su più lotti e fornitori dello stesso canonico, anche dopo uno storno. |
| Ricette › Valori nutrizionali | Confermare le referenze ancora ambigue e la copertura delle schede, con unità e base di calcolo. Mantenere visibili i dati non disponibili. |
| HR › Presenze e consulente | Al primo invio reale verificare missioni, assenze, timbrature, conflitti, rettifiche e coerenza con il foglio presenze. |
| Noleggi | Verificare il collegamento del costo alla fattura esatta usando fornitore, data e documento. |
| Contabilità | Riscontrare sui documenti le fatture estere, i preventivi, le righe paghe e i collegamenti storici rimasti incerti. Per Cassa e incassi verificare anno, riporto e prove mancanti. |
| Fatture e chiusure RT | L'abbinamento da scontrino usa anno, data e matricola della chiusura. Verificati 17 scenari e l'unico abbinamento dei dati live. Restano da recuperare le causali XML delle fatture storiche. Vedi [PR #423](https://github.com/ceraldicontabilita/ImpresaSemplice/pull/423). |
| Archivio documenti | Misurare la copertura del passaggio a Storage per flusso, provare l’apertura dalle pagine operative e verificare la copia indipendente dei file. Vedi [Percorso dei documenti](PERCORSO_DOCUMENTI.md). |

La tabella Magazzino ora consente di confermare la giacenza reale direttamente per lotto. Nel prossimo collaudo operativo verificare inserimento in sequenza, storico e saldo dopo aggiornamento.

Il [passaggio di consegne precedente](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/HANDOFF.md) conserva le prove, le migrazioni e i dettagli dei collaudi eseguiti. Le decisioni aziendali e i documenti da richiedere si verificano nei [promemoria](PROMEMORIA_APERTI.md).
