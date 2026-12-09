# Flusso dell'app: ogni schermata, ogni passo

[Regole comuni](../AGENT_RULES.md) · [Indice dei documenti del progetto](README.md)

## Il flusso del documento
1. **Arriva** un documento: per posta, per caricamento o da un connettore.
2. **Si archivia** l'originale in Storage con la sua impronta.
3. **Si legge** il dato dall'originale (mai dal titolo del file).
4. **Si registra** una sola volta; i doppioni si scartano.
5. **Si collega** al pagamento o al fatto che lo spiega (banca, cassa, carta, PayPal, SumUp).
6. **Si controlla** la quadratura del mese.
7. Se manca qualcosa, **«Da caricare» lo dice** e il titolare carica.

## La giornata del titolare
1. Apre «Cose da guardare» ([scheda](../pagine/erp.md)).
2. Carica ciò che «Da caricare» chiede: estratto conto, corrispettivi XML dal … al …, buste paga, fatture mancanti.
3. Decide le proposte: collegamenti, associazioni prodotti, nuovi fornitori.
4. Controlla tributi, scadenze e avvisi.

## Le schermate
Ogni pagina ha la sua scheda con scopo, chi la usa, dati letti e scritti, scaletta operativa: [indice delle pagine](../pagine/INDICE.md). Le schede si generano dal codice con `node strumenti/genera_schede_pagine.js`.

## Le automazioni che già girano
Posta, fatture estere, cedolini, F24, PayPal, SumUp e Nexi si leggono da soli ([cron](../PERCORSO_DOCUMENTI.md)). Il titolare non rilancia le letture: carica solo ciò che il gestionale chiede.
