# Collaudi e lavori aperti

Aggiornato il 2 dicembre 2026. Per chiudere una riga servono l’esito del caso d’uso e il riferimento alla verifica. I dettagli delle modifiche pubblicate stanno nelle relative pull request.

| Area | Verifica da completare |
| --- | --- |
| Menu › Ordini | Verificare che consegna e annullamento scarichino o stornino i prodotti finiti una sola volta, con cronologia, quantità e giacenza coerenti. La registrazione dell’incasso segue la prova effettiva. |
| B&B › Banco e consumazioni | Ricontrollare il flusso disponibile dalla scelta del prodotto allo scarico e all’eventuale rettifica. Verificare la copertura delle consumazioni senza duplicare gli incassi. |
| Menu › Prodotti e allergeni | Riesaminate le 167 voci richieste con una matrice dei 14 allergeni, fonti e riscontri nel Ricettario. Aggiornate 15 proposte Menu. Restano da confrontare confezioni effettive, tracce, preparazioni variabili e fonti discordanti. Verificare che un cambio di ingredienti o ricetta richieda una nuova conferma. |
| Lotti › Dizionario e associazioni | Risolvere le associazioni XML–canonico e le inclusioni o esclusioni rimaste incerte. Verificare la riapplicazione su una nuova fattura e le provenienze sulla ricetta. |
| Lotti › Produzione e confezioni | Confermare conversioni mancanti tra pezzi, cartoni e peso. Provare scarico FIFO su più lotti e fornitori dello stesso canonico, anche dopo uno storno. |
| Ricette › Valori nutrizionali | Per le 291 voci esaminate, 83 hanno una scheda o un riferimento e 41 una stima del Ricettario. Per completare le altre 167 servono le etichette delle referenze effettive o le dosi e la resa delle ricette. Per Aspritz servono composizione e dosi dell’infuso, referenza dello spumante e millilitri per calice. |
| HR › Presenze e consulente | Al primo invio reale verificare missioni, assenze, timbrature, conflitti, rettifiche e coerenza con il foglio presenze. |
| Noleggi | Verificare il collegamento del costo alla fattura esatta usando fornitore, data e documento. |
| Contabilità | Riscontrare sui documenti le fatture estere, i preventivi, le righe paghe e i collegamenti storici rimasti incerti. Per Cassa e incassi verificare anno, riporto e prove mancanti. |
| Fornitori › Assegni, fatture e DDT | Recuperate e riconciliate le due fatture Kimbo di aprile e maggio con XML, riferimenti DDT e addebiti. Proseguire la verifica sui documenti senza originale recuperato e sugli assegni che richiedono una prova del beneficiario o del riparto. |
| Archivio documenti | Misurare la copertura del passaggio a Storage per flusso, provare l’apertura dalle pagine operative e verificare la copia indipendente dei file. Vedi [Percorso dei documenti](PERCORSO_DOCUMENTI.md). |

La tabella Magazzino ora consente di confermare la giacenza reale direttamente per lotto. Nel prossimo collaudo operativo verificare inserimento in sequenza, storico e saldo dopo aggiornamento.

Le decisioni aziendali e i documenti da richiedere si verificano nei [promemoria](PROMEMORIA_APERTI.md).
