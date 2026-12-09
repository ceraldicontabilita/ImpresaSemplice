# Pagine: Lotti

[Indice delle pagine](INDICE.md) · [Regole comuni](../AGENT_RULES.md)

File generato da `strumenti/genera_schede_pagine.js`. Non si modifica a mano: si scrive in `docs/pagine/schede.json`.

## HACCP e Lotti: produzione, scorte, acquisti

### Fornitori e dizionario

Indirizzo: `#/s14/associa`

Scopo: Decidere a quale nome nostro corrisponde ogni prodotto in fattura.

Chi la usa: Titolare

Legge: `articoli_fornitore`, `nomi_nostri`, `lotti_fornitori`

Scrive: `articoli_fornitore`, `nomi_nostri`

Scaletta operativa:
1. Scegli «da decidere» per vedere solo i prodotti in attesa.
2. Associa a un nome nostro esistente o creane uno nuovo.
3. Scarta spese, buste, cancelleria e spese varie: non entrano nei lotti.
4. In coda entrano solo righe da fatture dal 2026 di fornitori classificati come merce.

### Magazzino

Indirizzo: `#/s14/magazzino`

Scopo: Giacenza per lotto, con scadenze.

Chi la usa: Laboratorio, titolare

Legge: `lotti`

Scrive: nessuno

Scaletta operativa:
1. Controlla i lotti in scadenza entro 7 giorni.
2. Lotto scaduto con giacenza: propone lo smaltimento, non si chiude da solo.
3. Merce comprata da oltre 60 giorni mai scaricata: rispondi se è ancora in magazzino.

### Carico merci

Indirizzo: `#/s14/ricezione`

Scopo: Ricevere la merce in consegna e crearne i lotti.

Chi la usa: Laboratorio

Legge: `fatture`, `ordini`, `ordini_righe`

Scrive: `lotti`

Scaletta operativa:
1. Apri la consegna o la fattura del fornitore.
2. Controlla righe e quantità, scrivi il lotto del fornitore se c'è.
3. Conferma: ogni riga alimentare crea il suo lotto.

### Ricettario

Indirizzo: `#/s14/ricette`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Costi acquistati

Indirizzo: `#/s14/costiacq`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Produzione

Indirizzo: `#/s14/produzione`

Scopo: Produrre una ricetta e generare i lotti dei prodotti finiti.

Chi la usa: Laboratorio (tablet), titolare

Legge: `ricette`, `ricette_ingredienti`, `lotti`

Scrive: `produzioni`, `produzioni_ingredienti`, `lotti`

Scaletta operativa:
1. Scegli la ricetta (create e modificate solo dal titolare).
2. Conferma la quantità: lo scarico consuma prima il lotto più vecchio (FIFO).
3. Stampa l'etichetta del lotto prodotto.

### Banco e vendite

Indirizzo: `#/s14/banco`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Cassa pasticceria

Indirizzo: `#/s14/cassa-pasticceria`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Ordini

Indirizzo: `#/s14/ordini`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Lavagna magazzino

Indirizzo: `#/s14/lavagna`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Richieste da ordinare

Indirizzo: `#/s14/richieste`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Cataloghi fornitori

Indirizzo: `#/s14/cataloghi`

Scopo: Cataloghi dei fornitori di merce con gli articoli e le associazioni.

Chi la usa: Titolare

Legge: `cataloghi_fornitori_articoli`, `cataloghi_fornitori_riepilogo`

Scrive: nessuno

Scaletta operativa:
1. Apri un fornitore e controlla gli articoli associati.
2. Correggi un'associazione sbagliata dalla pagina «Associa».

### Confronto prezzi

Indirizzo: `#/s14/comparatore`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Scorte minime

Indirizzo: `#/s14/scorte`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## HACCP e Lotti: registri e controlli

### Libro allergeni

Indirizzo: `#/s15/allergeni`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### HACCP

Indirizzo: `#/s15/haccp`

Scopo: Registri e controlli HACCP del laboratorio.

Chi la usa: Laboratorio, titolare

Legge: `haccp_registri`, `haccp_registrazioni`, `haccp_anomalie`

Scrive: `haccp_registrazioni`

Scaletta operativa:
1. Compila il controllo del giorno.
2. Le anomalie restano visibili e non si nascondono.

### Lotti e archivio

Indirizzo: `#/s15/archivio`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Smaltimenti

Indirizzo: `#/s15/smaltimenti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Etichette

Indirizzo: `#/s15/etichette`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## HACCP e Lotti: impostazioni

### Impostazioni HACCP

Indirizzo: `#/s16/impostazioni-haccp`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Home operativa dei reparti: tablet

### Home reparti

Indirizzo: `#/s17/home-reparti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).
