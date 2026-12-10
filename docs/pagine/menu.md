# Pagine: Menu

[Indice delle pagine](INDICE.md) · [Regole comuni](../AGENT_RULES.md)

File generato da `strumenti/genera_schede_pagine.js`. Non si modifica a mano: si scrive in `docs/pagine/schede.json`.

## Menu

### Catalogo

Indirizzo: `#/s18/prodotti`

Scopo: Catalogo del Menu: prodotti Qromo e ricette vendibili di Lotti.

Chi la usa: Titolare

Scaletta operativa:
1. Filtra «Prezzi mancanti», «In vendita da completare», «Da revisionare · Qromo» o «Fuori carta».
2. Completa prezzi banco e sala.
3. Per aggiungere una ricetta alla carta usa «Mostra nel Menu» in Lotti.
4. Gli allergeni si confermano qui.

### Carta e QR

Indirizzo: `#/s18/carta`

Scopo: Gestire la carta dei clienti e il QR.

Chi la usa: Titolare

Scaletta operativa:
1. Controlla i prodotti in carta ora e quelli non pubblicati.
2. La carta si aggiorna da sola: compaiono i prodotti visibili nel loro orario (ora italiana) con almeno un prezzo deciso.
3. Apri, copia o stampa la carta e il QR.
4. Gli allergeni si vedono solo se confermati.

### Ordini del locale

Indirizzo: `#/s18/ordini-locale`

Scopo: Gestire gli ordini del locale (banco e sala).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il giorno.
2. Crea un ordine alla cassa.
3. Fallo avanzare: in corso → pronto → consegnato.
4. Segna come ha pagato o annulla con il motivo: ogni passaggio resta nello storico.
