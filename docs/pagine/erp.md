# Pagine: ERP

[Indice delle pagine](INDICE.md) · [Regole comuni](../AGENT_RULES.md)

File generato da `strumenti/genera_schede_pagine.js`. Non si modifica a mano: si scrive in `docs/pagine/schede.json`.

## Pagine iniziali

### Cose da guardare

Indirizzo: `#/s1/cose-da-guardare`

Scopo: Dire ogni mattina cosa serve al titolare: cosa caricare, cosa decidere, cosa controllare.

Chi la usa: Titolare

Legge: `cose_da_guardare()`, `da_caricare()`, `controllo_giornaliero_avanzamento()`

Scrive: nessuno

Scaletta operativa:
1. Apri «Da caricare»: ogni voce rossa dice cosa caricare (estratto conto, corrispettivi XML dal … al …, buste paga) e porta alla pagina giusta.
2. Carica il dato richiesto: la voce sparisce quando il dato c'è.
3. Apri «Serve a te»: prima le voci rosse (da fare), poi le gialle (da controllare).
4. Controlla «Tributi: la cifra torna?» e l'avanzamento delle verifiche.

### Dashboard

Indirizzo: `#/s1/dashboard`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Alert

Indirizzo: `#/s1/alert`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Inserisci

Indirizzo: `#/s1/inserisci`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Importa

Indirizzo: `#/s1/importa`

Scopo: Caricare fatture e corrispettivi in XML, P7M o ZIP e registrarli.

Chi la usa: Titolare

Legge: `fatture`, `corrispettivi`, `lotti_riepilogo_import()`

Scrive: `fatture`, `corrispettivi`, `soggetti`

Scaletta operativa:
1. Scegli i file (XML, P7M o ZIP) e premi «Importa file».
2. Leggi l'esito: Già presenti, Registrati, Scartati.
3. Se compaiono «Decidi i prodotti» o «Classifica fornitori», aprili e decidi.
4. I doppioni si scartano da soli; non si importano due volte.

## Fatture e documenti

### Fatture

Indirizzo: `#/s2/fatture`

Scopo: Elenco delle fatture ricevute con fornitore, importo, stato di pagamento e originale.

Chi la usa: Titolare, commercialista

Legge: `fatture`, `soggetti`

Scrive: nessuno

Scaletta operativa:
1. Filtra per anno, fornitore o stato.
2. Apri la fattura: l'originale XML è in Storage.
3. Da qui vai al pagamento collegato o a «Da pagare» se è aperta.

### Fatture estere

Indirizzo: `#/s2/estere`

Scopo: Fatture di fornitori esteri arrivate per posta, con autofattura TD17/TD18 e pagamento.

Chi la usa: Titolare

Legge: `fatture_estere`, `fatture_estere_autofatture`

Scrive: `fatture_estere`

Scaletta operativa:
1. Controlla che il pagamento sia stato fatto con carta o PayPal aziendale, non con carta personale.
2. Il 2025 è escluso dalle autofatture.
3. Prepara la bozza di autofattura solo dopo il controllo del pagamento.
4. Collega il pagamento dall'estratto della carta, di PayPal o di SumUp.

### Fatture emesse

Indirizzo: `#/s2/emesse`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Righe acquisti

Indirizzo: `#/s2/righeacquisti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Corrispettivi

Indirizzo: `#/s2/corrispettivi`

Scopo: Chiusure giornaliere del registratore, lette dagli XML dei corrispettivi.

Chi la usa: Titolare

Legge: `corrispettivi`

Scrive: `corrispettivi`

Scaletta operativa:
1. Se «Da caricare» segnala giorni mancanti, scarica gli XML dal portale Fatture e Corrispettivi per quel periodo.
2. Carica gli XML: ogni giorno entra una sola volta.
3. Un giorno di chiusura del locale resta senza corrispettivo: non si stima mai.

### Fornitori

Indirizzo: `#/s2/fornitori`

Scopo: Anagrafica dei fornitori con metodo di pagamento e regole di magazzino e lotti.

Chi la usa: Titolare

Legge: `soggetti`, `lotti_fornitori`

Scrive: `soggetti`, `lotti_fornitori`

Scaletta operativa:
1. Fornitore nuovo: scegli «cassa o banca».
2. Se vende alimenti: scegli «entra in magazzino» e «entra nei lotti».
3. Spese, buste, cancelleria e spese varie non entrano mai nei lotti.

### Listini fornitori

Indirizzo: `#/s2/listini`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Archivio

Indirizzo: `#/s2/archivio`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Atti amministrativi

Indirizzo: `#/s2/atti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Scheda protocollo

Indirizzo: `#/s2/protocollo`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Posta in arrivo

Indirizzo: `#/s2/posta`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Posta da leggere

Indirizzo: `#/s2/posta-parole`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Cassa, banca e pagamenti

### Prima nota

Indirizzo: `#/s3/registrazioni`

Scopo: Prima nota di cassa e banca: ogni fatto alla sua data.

Chi la usa: Titolare, commercialista

Legge: `prima_nota`

Scrive: `prima_nota`

Scaletta operativa:
1. Scegli cassa o banca e il mese.
2. Controlla le registrazioni automatiche: la data è quella del fatto.
3. Le differenze di cassa o banca si spiegano, non si cancellano.

### Verifica prima nota

Indirizzo: `#/s3/verificapn`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Conti

Indirizzo: `#/s3/conti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Da collegare

Indirizzo: `#/s3/collegare`

Scopo: Collegare i movimenti di banca ai documenti che li spiegano.

Chi la usa: Titolare

Legge: `movimenti_banca`, `banca_collegamenti`, `documenti_candidati()`

Scrive: `banca_collegamenti`

Scaletta operativa:
1. Apri un movimento senza spiegazione.
2. Guarda i candidati: importo al centesimo, fornitore e data compatibile.
3. Conferma solo se il candidato è uno; con più candidati scegli tu.
4. Se non c'è nessun documento, manca un documento: si chiede, non si inventa.

### Riconciliazione banca

Indirizzo: `#/s3/riconc`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Cassa

Indirizzo: `#/s3/cassa`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Coerenza POS

Indirizzo: `#/s3/coerenza`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Assegni

Indirizzo: `#/s3/assegni`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Carnet

Indirizzo: `#/s3/carnet`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Registro assegni

Indirizzo: `#/s3/registro-assegni`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Da pagare

Indirizzo: `#/s3/pagare`

Scopo: Fatture aperte da pagare, con scadenza e metodo.

Chi la usa: Titolare

Legge: `fatture`, `banca_collegamenti`

Scrive: nessuno

Scaletta operativa:
1. Ordina per scadenza.
2. Paga in banca o in cassa: il pagamento si collega quando entra nell'estratto.
3. La fattura si chiude solo con il pagamento riscontrato.

### Carte personali

Indirizzo: `#/s3/cartepers`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Estratti

Indirizzo: `#/s3/estratti-tutti`

Scopo: Estratti conto di banca, carte, PayPal e SumUp, dal più recente al più vecchio.

Chi la usa: Titolare

Legge: `movimenti_banca`, `estratti`, `estratti_elenco`

Scrive: `movimenti_banca`

Scaletta operativa:
1. Carica l'estratto conto bancario (Saldo e movimenti C/C, PDF) quando «Da caricare» lo chiede.
2. Controlla che il mese sia coperto fino all'ultimo giorno.
3. Apri un movimento: il collegamento porta alla riga evidenziata.

### Pacchetto commercialista

Indirizzo: `#/s3/pacchetto`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Riconciliazione: stipendi

Indirizzo: `#/s3/riconc-stipendi`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Riconciliazione: documenti

Indirizzo: `#/s3/riconc-documenti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Bonifici

Indirizzo: `#/s3/bonifici`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Distinta bonifici

Indirizzo: `#/s3/distinta-bonifici`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### PagoPA

Indirizzo: `#/s3/pagopa`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### PayPal

Indirizzo: `#/s3/paypal`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Regole banca

Indirizzo: `#/s3/regole-banca`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Contabilità e prospetti

### Bilancio

Indirizzo: `#/s4/bilancio`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Piano dei conti

Indirizzo: `#/s4/piano-dei-conti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Finanziaria

Indirizzo: `#/s4/finanziaria`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Controllo mensile

Indirizzo: `#/s4/controllomese`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Dividendi ai soci

Indirizzo: `#/s4/dividendi`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Analitiche

Indirizzo: `#/s4/analitiche`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Previsioni

Indirizzo: `#/s4/previsioni` (pagina ancora senza pannello)

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Mutui e finanziamenti

Indirizzo: `#/s4/beni`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Tributi e cartelle

### Tributi

Indirizzo: `#/s5/tributi`

Scopo: Tributi per periodo: dovuto, pagato e se la cifra torna.

Chi la usa: Titolare, commercialista

Legge: `tributi_fascicolo`

Scrive: nessuno

Scaletta operativa:
1. Apri i tributi con la cifra che non torna.
2. Cerca la quietanza F24 o il ravvedimento che spiega la differenza.
3. Un periodo mancante si segnala come non pagato solo dopo aver cercato compensazioni.

### Avvisi e cartelle

Indirizzo: `#/s5/avvisi`

Scopo: Avvisi e cartelle esattoriali con le rate dei piani di rateizzazione.

Chi la usa: Titolare

Legge: `riscossione_rateizzi_elenco`

Scrive: `riscossione_rate`

Scaletta operativa:
1. Controlla prima i tributi che la cartella contiene: già pagati o da pagare.
2. Le rate nascono solo dal piano di rateizzazione o dalla lettera di accoglimento.
3. Collega il pagamento alla rata con numero cartella, codice avviso o IUV.

### PagoPA

Indirizzo: `#/s5/pagopa`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Altre pagine fiscali

### F24

Indirizzo: `#/s6/f24`

Scopo: Modelli F24 letti dalla posta, con quietanza e addebito in banca.

Chi la usa: Titolare, commercialista

Legge: `f24_unici`, `f24_movimenti`

Scrive: `f24_movimenti`

Scaletta operativa:
1. Controlla gli F24 senza movimento di banca: usa «Cerca il movimento di banca».
2. La quietanza chiude il tributo; l'addebito si collega alla riga dell'estratto.
3. Ogni F24 senza quietanza ha un avviso 5 giorni prima della scadenza.

### 770 e dichiarazioni

Indirizzo: `#/s6/770`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### IVA

Indirizzo: `#/s6/iva`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### INPS

Indirizzo: `#/s6/inps`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Ritenute

Indirizzo: `#/s6/ritenute`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Calendario e scadenze

Indirizzo: `#/s6/calendario`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Vecchie voci fiscali

### Vecchie voci fiscali

Indirizzo: `#/s7/vecchie-voci-fiscali` (pagina ancora senza pannello)

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Noleggi e veicoli

### Fascicoli noleggio

Indirizzo: `#/s8/fascicoli-noleggio`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Auto e conducenti

Indirizzo: `#/s8/auto-e-conducenti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Verbali dei noleggi

Indirizzo: `#/s8/verbali-dei-noleggi`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Costi dei noleggi

Indirizzo: `#/s8/costi-dei-noleggi`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Controlli, consulente e assistenza

### Controlli e consulente

Indirizzo: `#/s9/controlli-e-consulente`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

## Impostazioni e integrazioni

### Utenti e accessi

Indirizzo: `#/s10/utenti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Collegamenti

Indirizzo: `#/s10/collegamenti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Sistema

Indirizzo: `#/s10/sistema`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Da dove arrivano i dati

Indirizzo: `#/s10/fonti-dati`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).

### Mittenti email attendibili

Indirizzo: `#/s10/mittenti`

Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).
