# Pagine: B&B

[Indice delle pagine](INDICE.md) · [Regole comuni](../AGENT_RULES.md)

File generato da `strumenti/genera_schede_pagine.js`. Non si modifica a mano: si scrive in `docs/pagine/schede.json`.

## Colazioni B&B: area del titolare

### Strutture

Indirizzo: `#/s19/strutture`

Scopo: Gestire le strutture del B&B, i crediti e i pagamenti SumUp da assegnare.

Chi la usa: Titolare

Scaletta operativa:
1. Crea un nuovo albergatore: compare il link d'invito da mandare per WhatsApp o posta.
2. L'albergatore sceglie il suo PIN: tu non lo vedi mai.
3. Assegna i pagamenti da link senza struttura riconoscibile.
4. Il nome è quello dei link di pagamento: «Ricarica colazioni – nome».

### Camere

Indirizzo: `#/s19/camere`

Scopo: Gestire le camere di ogni struttura.

Chi la usa: Titolare

Scaletta operativa:
1. Aggiungi la camera.
2. Una camera non si cancella: si disattiva.
3. L'albergatore le trova come suggerimento quando crea i QR.

### Offerte

Indirizzo: `#/s19/offerte`

Scopo: Definire per ogni menu i prodotti e le bevande che l'albergatore può combinare.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli i prodotti del menu.
2. Si propongono solo le combinazioni che non superano l'importo, ai prezzi banco del Menu.
3. Compaiono solo prodotti segnati per i B&B con prezzo banco deciso.

### Ordini del giorno

Indirizzo: `#/s19/ordini-del-giorno`

Scopo: Vedere cosa hanno scelto gli ospiti, struttura per struttura, e cosa preparare.

Chi la usa: Titolare

Scaletta operativa:
1. Guarda gli ordini asporto del giorno e i pezzi da preparare.
2. I QR non hanno un giorno: valgono finché non si usano.

### Ricariche

Indirizzo: `#/s19/ricariche`

Scopo: Controllare le ricariche da verificare, in attesa e i rimborsi da fare.

Chi la usa: Titolare

Scaletta operativa:
1. Apri i bonifici non ancora arrivati, i pagamenti non riconosciuti o con importo diverso e i rimborsi falliti.
2. Il resto sta nella scheda di ogni struttura.

### Incassi

Indirizzo: `#/s19/incassi`

Scopo: Vedere gli incassi del B&B: ricariche accreditate, rimborsi e consumi dei QR.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi i totali dai movimenti del credito (ora italiana).
2. La ricarica è un incasso del bar; il consumo è il credito speso al banco.
3. Fattura o scontrino della ricarica: in attesa della risposta della commercialista.

### Banco

Indirizzo: `#/s19/banco`

Scopo: Leggere i QR al banco e scalare il credito dell'albergo.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi il QR con la fotocamera.
2. Ogni QR si legge una sola volta: uno già usato o annullato non scala nulla.
3. Per il tablet imposta il PIN del banco (6 cifre) e apri la pagina banco.html.

### Impostazioni

Indirizzo: `#/s19/impostazioni-bb`

Scopo: Regole del servizio colazioni.

Chi la usa: Titolare

Scaletta operativa:
1. Modifica le regole.
2. I QR già creati e gli ordini già fatti non cambiano.

## Colazioni B&B: area dell'albergatore

### Area dell'albergatore

Indirizzo: `#/s20/area-albergatore`

Scopo: Controllare cosa vede e usa ogni albergatore.

Chi la usa: Titolare

Scaletta operativa:
1. L'area si apre dal link personale (albergatore.html) con il PIN scelto da lui.
2. Controlla accessi, telefoni collegati, QR e ordini di ogni struttura.

## Colazioni B&B: pagine pubbliche e dell'ospite

### Pagine dell'ospite

Indirizzo: `#/s21/pagine-ospite`

Scopo: Pagine pubbliche del servizio colazioni per l'ospite.

Chi la usa: Titolare

Scaletta operativa:
1. L'ospite apre il link del suo buono da telefono, senza account.
2. Mostra il QR al banco; a colazione fatta vede il ringraziamento e, se impostato, il link per la recensione.
3. Controlla indirizzi, recensioni e ultimi buoni.
