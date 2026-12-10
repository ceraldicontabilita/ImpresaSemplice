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
5. Dizionario: «Sposta» su un prodotto, poi «Metti qui» sulla card di arrivo (da computer basta trascinare la riga). «Unisci in un altro nome» sposta tutti i prodotti e toglie il vecchio nome se nessuna ricetta lo usa.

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

Scopo: Ricettario: tutte le ricette per reparto, con basi, varianti e presenza nel Menu.

Chi la usa: Titolare

Scaletta operativa:
1. Filtra per reparto (Rosticceria, Pasticceria, Gelateria), «Nel Menu», «Basi e preparazioni interne» o «Con varianti».
2. Apri la ricetta per leggerla o modificarla (le ricette si creano e modificano dal titolare).
3. Per mostrarla nella carta usa «Mostra nel Menu».

### Costi acquistati

Indirizzo: `#/s14/costiacq`

Scopo: Vedere il costo di un pezzo dei prodotti Acquaviva e Vandemoortele e il margine al banco.

Chi la usa: Titolare

Scaletta operativa:
1. Il costo di un pezzo è l'ultimo prezzo di fattura al kg × i grammi del pezzo.
2. Filtra «Solo quelli collegati al banco (con margine)» o «Prezzo da controllare».
3. Il margine è sul prezzo al banco e non è l'utile netto (mancano personale, affitto, imposte).
4. Gli abbinamenti ai prodotti del banco sono da confermare.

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

Scopo: Registrare ciò che si manda al banco e quanto si vende: la differenza è lo scarto.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il giorno.
2. Le produzioni «al banco» compaiono da sole; il resto (dalle riserve) si registra con «Manda al banco».
3. Scegli il lotto disponibile in riserve, quantità e unità.
4. A fine giornata registra i venduti: da qui nascono classifica e scarto medio in Analitiche.

### Cassa pasticceria

Indirizzo: `#/s14/cassa-pasticceria`

Scopo: Conto non fiscale: scegliere i prodotti e stampare il riepilogo.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli i prodotti.
2. Stampa il riepilogo.
3. Non è uno scontrino fiscale.

### Ordini

Indirizzo: `#/s14/ordini`

Scopo: Ordinare merce ai fornitori: catalogo, carrello, lavagna richieste, confronto prezzi e ordini inviati.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto dal catalogo ricavato dalle fatture: il prezzo è quello dell'ultima fattura.
2. Aggiungi al carrello.
3. Dal carrello invia l'ordine (diviso per fornitore).
4. Le richieste dei reparti stanno nella «Lavagna richieste».

### Lavagna magazzino

Indirizzo: `#/s14/lavagna`

Scopo: Lavagna del magazzino: segnare cosa serve ai reparti.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto (nome nostro), quantità e unità.
2. Premi «Aggiungi alla lavagna»: è un promemoria senza scarico.

### Richieste da ordinare

Indirizzo: `#/s14/richieste`

Scopo: Richieste di merce dei reparti da ordinare.

Chi la usa: Titolare

Scaletta operativa:
1. Leggi le richieste.
2. Mettile nel carrello (cerca il prodotto) oppure segnale evase.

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

Scopo: Confrontare i prezzi dei prodotti tra fornitori.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca un prodotto normalizzato (almeno 3 lettere).
2. Confronta i prezzi e scegli il fornitore.

### Scorte minime

Indirizzo: `#/s14/scorte`

Scopo: Impostare la scorta minima per prodotto e cosa ordinare quando scende sotto.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto (nome nostro), la misura (peso, volume o pezzi) e la scorta minima.
2. Scegli l'articolo da ordinare.
3. Sotto soglia l'articolo entra nel carrello con la quantità preimpostata.
4. L'amministratore conferma o modifica e invia l'ordine.

## HACCP e Lotti: registri e controlli

### Libro allergeni

Indirizzo: `#/s15/allergeni`

Scopo: Libro degli allergeni: ingredienti, allergeni e tracce dei prodotti del Menu.

Chi la usa: Titolare

Scaletta operativa:
1. Pieno = confermato; tratteggiato = proposto dagli ingredienti, da confermare.
2. «Nessun allergene» compare solo se confermato: un dato mancante non vuol dire «nessun allergene».
3. Si conferma in Menu › Prodotti.
4. Scegli «Bozza interna» o «Libro da esporre».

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

Scopo: Cercare un lotto prodotto o un lotto di un fornitore e vederne scadenza e usi.

Chi la usa: Titolare

Scaletta operativa:
1. Cerca per codice lotto (P…), ricetta, ingrediente, fornitore o numero fattura.
2. Filtra «Scadono entro 3 giorni», «Scaduti», «Scadenza da definire» o «Annullati».
3. Per un lotto fornitore vedi chi lo ha usato (richiamo).
4. Controlla i lotti con origine in XML da verificare.

### Smaltimenti

Indirizzo: `#/s15/smaltimenti`

Scopo: Registrare i prodotti buttati (scaduti, sbagliati, rovinati).

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il prodotto e il motivo.
2. Il prodotto esce dal magazzino e si calcola il valore perso (quantità × prezzo di fattura).
3. Lo spreco compare in Analitiche.
4. Un errore si annulla con il motivo e il prodotto torna in magazzino.

### Etichette

Indirizzo: `#/s15/etichette`

Scopo: Stampare le etichette dei lotti prodotti.

Chi la usa: Titolare

Scaletta operativa:
1. Scegli il lotto: compaiono solo produzioni registrate.
2. La prima volta è «stampa», le volte dopo «ristampa»: ogni stampa si registra.
3. Si stampa dalla finestra di stampa del dispositivo, scegliendo la stampante delle etichette.

## HACCP e Lotti: impostazioni

### Impostazioni HACCP

Indirizzo: `#/s16/impostazioni-haccp`

Scopo: Vedere cosa c'è già e cosa manca per far funzionare HACCP, scorte e ricette (sola lettura).

Chi la usa: Titolare

Scaletta operativa:
1. Leggi l'elenco.
2. Ogni voce rimanda alla pagina dove si sistema.

## Home operativa dei reparti: tablet

### Home reparti

Indirizzo: `#/s17/home-reparti`

Scopo: Home operativa dei reparti sul tablet.

Chi la usa: Laboratorio (tablet)

Scaletta operativa:
1. Apri la pagina dal tablet del reparto.
2. I passi di questa pagina vanno ancora descritti: il codice non li dichiara.
