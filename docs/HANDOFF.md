# Collaudi e lavori aperti

## 02/12/2026 — Consegne Menu e B&B, allergeni e confezioni

La consegna usa FIFO sui lotti finiti del banco. I prodotti diretti usano il magazzino del nome canonico. Le righe ancora senza associazione restano da verificare. L’asporto usa le quantità consegnate e la lettura del QR si registra una volta. Lo storno Menu conserva storico e motivo e richiede che i prodotti siano rimasti al banco. Lo storno automatico si ferma dopo la chiusura della giornata o una conta fisica successiva. La riapertura di una giornata chiusa non è disponibile. La migrazione 20261202022137 sincronizza lo storno e la conta fisica sul magazzino.

- Migrazione Banco 20261202021253 applicata e verificata. Superati i controlli su database isolato e la suite Chromium sul primo ramo. Nessun movimento aziendale creato da prove.
- Confermati 10 prodotti Menu e la scheda Nutkao NP080 dalla dichiarazione SAIMA. Migrazione 20261202020019 applicata.
- Registrati 8 fattori documentati su 14 lotti e corretto il canonico di Caputo Pizzeria in Farina 00. Migrazione 20261202020037 applicata.
- Verificate nella sessione aziendale le schermate Ordini, Banco B&B, Foglio presenze e Invii al consulente. Nessun invio presente. La prova Epson ha ricevuto un rifiuto della connessione HTTPS.

- La base della carta è l'importazione Qromo per ID di prodotto. Su 472 schede riconducibili a Qromo, la carta alle 12:00 ne mostra 314 con le condizioni di vendita attive. Le voci Qromo già nascoste restano consultabili nei filtri di importazione.
- Nascondi 37 schede fuori importazione nel riallineamento iniziale. Il totale rimane 777. Verificata l'impronta di tutti gli altri dati di prodotto prima e dopo.
- In Lotti › Ricette, «Mostra nel Menu» aggiunge o toglie una ricetta vendibile con il ponte esistente. Categoria e prezzi regolano la comparsa in carta. Le voci Qromo collegate hanno la loro provenienza e la scheda Menu. Nessun aggiornamento di giacenze o ordini già registrati.
- Migrazione applicata `20261202015853_menu_qromo_e_selezione_ricette.sql`. Collaudi Chromium su dati simulati e prova lato database con rollback per selezione, ripetizione, rimozione e tutela di Qromo.
- Riscontrate 17 rate AR071-812706 con contabili e addebiti BPM, per 13.283,69 euro. Migrazione 20261202022138 applicata. Il calendario mantiene da riscontrare le rate prive di una prova univoca.

- Giacenze per prodotto e Dettaglio forniture affiancano alla quantità del gestionale i campi Giacenza reale per i lotti mostrati, nell’unità della fornitura. La conferma usa il salvataggio già in uso per Conta fisica: storico, controllo di concorrenza, chiave anti-doppio invio e aggiornamento dei saldi effettivi. Invio passa al prossimo campo visibile senza ridisegnare la tabella.
- Riletti 303 XML consegnati dal titolare per il confronto: 302 già presenti, importata ME.PA. n. 175455 del 30/11/2026 con 11 righe merce. Il periodo delle giacenze resta dalla data documento 01/09/2026.
- Noleggi: su 36 costi, 27 hanno fattura registrata e 3 un XML originale verificato. Restano 5 schede contabili e 1 costo da documentare. Migrazioni 20261202022442 e 20261202022609.
- Corrispettivi: abbinamento RT per esercizio, data riportata e matricola quando presente. Confermato l’unico collegamento con XML disponibile. Migrazione 20261202022630.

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
| Archivio documenti | Misurare la copertura del passaggio a Storage per flusso, provare l’apertura dalle pagine operative e verificare la copia indipendente dei file. Vedi [Percorso dei documenti](PERCORSO_DOCUMENTI.md). |

La tabella Magazzino ora consente di confermare la giacenza reale direttamente per lotto. Nel prossimo collaudo operativo verificare inserimento in sequenza, storico e saldo dopo aggiornamento.

Il [passaggio di consegne precedente](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a2bbd8401db1740f0e3f12034b9e11f7c2f329e3/docs/HANDOFF.md) conserva le prove, le migrazioni e i dettagli dei collaudi eseguiti. Le decisioni aziendali e i documenti da richiedere si verificano nei [promemoria](PROMEMORIA_APERTI.md).
