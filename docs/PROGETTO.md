# Progetto ImpresaSemplice

Cosa fa il gestionale e come si costruisce: requisiti, pezzi tecnici, flusso, design, schema dei dati e ordine di lavoro. In fondo, come sono organizzati il codice e gli strumenti.

Sei parti da scrivere prima di costruire o cambiare il gestionale. Ognuno rimanda alla regola che già esiste: non duplica e non crea un secondo sistema.

| # | Documento | Risponde a |
| --- | --- | --- |
| 1 | [PRD](#prd-requisiti-del-prodotto) | Cosa fa il gestionale, per chi, cosa resta fuori |
| 2 | [TRD](#trd-con-quali-pezzi-è-montato) | Con quali pezzi è montato e chi li sceglie |
| 3 | [Flusso](#flusso-dellapp-ogni-schermata-ogni-passo) | Ogni schermata e ogni passo; schede per pagina in [PAGINE.md](PAGINE.md) |
| 4 | [Design](#brief-di-design) | Colori, caratteri, pulsanti, misure |
| 5 | [Back-end](#schema-del-back-end) | Domini e tabelle |
| 6 | [Piano](#piano-di-implementazione-lordine-in-cui-si-costruisce) | L'ordine in cui si costruisce |

## PRD: requisiti del prodotto


### Cosa fa il gestionale
ImpresaSemplice tiene la contabilità e il lavoro di Ceraldi Group. Acquisisce i documenti dalla posta, dai caricamenti e dai connettori attivi. Legge i dati dagli originali, li collega tra loro e dice al titolare cosa manca. Legge, collega, propone e avvisa.

### Per chi
- Il titolare: decide, carica ciò che il gestionale chiede, conferma le proposte.
- Il commercialista e lo studio paghe: ricevono il pacchetto e le quadrature.
- I collaboratori: portale personale, presenze, schede di lavoro.
- Il laboratorio (tablet): ricette, produzione, lotti, HACCP, con le mani sporche.
- Il locale e il B&B: menu, ordini, colazioni.

### Cosa deve riuscire a fare
1. Dire ogni mattina cosa caricare per avere la contabilità aggiornata («Da caricare»).
2. Registrare ogni documento una sola volta, dall'originale, e collegarlo al pagamento che lo spiega.
3. Quadrare cassa, banca, carte, PayPal e SumUp mese per mese.
4. Tenere tributi, F24, cartelle e rate con la prova del pagamento.
5. Seguire merce, lotti, ricette, allergeni e HACCP dal fornitore al prodotto finito.

### Cosa resta fuori
- Non inventa dati: il dato mancante non è zero.
- Non paga, non invia e non pubblica senza conferma esplicita del titolare.
- Non decide fatti contabili con l'intelligenza artificiale: propone, scrive la regola fissa approvata.
- Non cancella la storia; un dato eliminato resta eliminato.
- Spese, buste, cancelleria e spese varie non entrano nei lotti: solo nella contabilità.
- Il 2025 è escluso dalle autofatture.

### Come si capisce che funziona
Il titolare apre «Cose da guardare» e vede solo ciò che serve: niente da caricare, niente di rosso. Ogni numero ha un originale e un collegamento a un tocco.

## TRD: con quali pezzi è montato


Chi sceglie i pezzi: i pezzi tecnici li sceglie Claude; il titolare decide le regole del dominio. Una scelta tecnica non cambia una regola.

| Pezzo | Cosa è | Dove sta |
| --- | --- | --- |
| Sito | HTML e JavaScript statici, un solo blocco costruito da `src/` in `public/` | `src/js`, `src/css`, `strumenti/costruisci_sito.js`; pubblicato su Render |
| Database | Postgres su Supabase con RLS; i permessi si controllano sempre sul server (`ammesso()`) | `supabase/migrations` |
| Funzioni | Edge Functions per posta, estratti, fatture, cedolini, PayPal, SumUp | `supabase/functions` |
| Pianificazione | `pg_cron`: letture della posta e dei connettori, controlli notturni | tabella `cron.job` |
| Originali | Bucket privato `archivio-originali` in Supabase Storage | [percorso dei documenti](AGENT_RULES.md#percorso-dei-documenti) |
| Connettori | Gmail, PayPal, SumUp, Nexi, estratti BPM | Edge Functions e cron |

### Regole tecniche
- Il sito non si modifica in `public/`: si cambia `src/` e si ricostruisce ([build](#codice-del-sito-tappa-1-della-riprogettazione-23112026)).
- Ogni modifica passa da una pull request e da `bash strumenti/controlla.sh`.
- Lo schema cambia solo con una migrazione versionata. Una migrazione non applicata non si descrive come esistente.
- Un solo motore per funzione e un solo writer per dato ([domini](AGENT_RULES.md)).
- Le letture automatiche sono idempotenti: rileggere non duplica.
- Gli originali si aprono solo dalle copie verificate in Storage.

## Flusso dell'app: ogni schermata, ogni passo


### Il flusso del documento
1. **Arriva** un documento: per posta, per caricamento o da un connettore.
2. **Si archivia** l'originale in Storage con la sua impronta.
3. **Si legge** il dato dall'originale (mai dal titolo del file).
4. **Si registra** una sola volta; i doppioni si scartano.
5. **Si collega** al pagamento o al fatto che lo spiega (banca, cassa, carta, PayPal, SumUp).
6. **Si controlla** la quadratura del mese.
7. Se manca qualcosa, **«Da caricare» lo dice** e il titolare carica.

### La giornata del titolare
1. Apre «Cose da guardare» ([scheda](PAGINE.md#pagine-erp)).
2. Carica ciò che «Da caricare» chiede: estratto conto, corrispettivi XML dal … al …, buste paga, fatture mancanti.
3. Decide le proposte: collegamenti, associazioni prodotti, nuovi fornitori.
4. Controlla tributi, scadenze e avvisi.

### Le schermate
Ogni pagina ha la sua scheda con scopo, chi la usa, dati letti e scritti, scaletta operativa: [indice delle pagine](PAGINE.md#schede-delle-pagine). Le schede si generano dal codice con `node strumenti/genera_schede_pagine.js`.

### Le automazioni che già girano
Posta, fatture estere, cedolini, F24, PayPal, SumUp e Nexi si leggono da soli ([cron](AGENT_RULES.md#percorso-dei-documenti)). Il titolare non rilancia le letture: carica solo ciò che il gestionale chiede.

## Brief di design


Il design system esiste già e non se ne crea un secondo. La fonte è [interfaccia.md](AGENT_RULES.md#interfaccia-sicurezza-e-collaudi); le misure delle schermate sono in [REGOLA_SPAZIO_PAGINE.md](AGENT_RULES.md#spazio-nelle-pagine).

| Voce | Regola |
| --- | --- |
| Colori ERP | crema, inchiostro, terracotta; niente blu, viola o colori freddi |
| Colori HR, Menu, Lotti | salvia e crema |
| Carta pubblica del Menu | identità di Ceraldi Caffè (marmo, avorio, espresso, verde, ottone) |
| Caratteri | Plus Jakarta Sans; Jost e Bodoni Moda solo nella carta pubblica |
| Icone | Lucide; niente emoji nelle nuove interfacce |
| Struttura pagina | intestazione, filtri, tabella, caricamento progressivo |
| Pulsanti | sempre visibili, mai dentro menu o sottopagine |
| Misure | prima a 390 px; si verifica anche a 320, 340, 360, 768, 820, 1024 px; ogni tocco almeno 44 x 44 px |
| Tabelle | card impilate fino a 1024 px |
| Testi | «collaboratore»; frasi brevi; niente pareti di contatori |
| Tablet laboratorio | pochi tocchi grandi, la scheda entra nello schermo senza scorrere |

## Schema del back-end


Lo schema vero è nel database: si legge da lì (`information_schema`) e dalle migrazioni. Qui c'è solo la mappa dei domini. Le relazioni ammesse sono nell'[albero delle relazioni](AGENT_RULES.md#albero-delle-relazioni-dei-dati).

| Dominio | Tabelle principali |
| --- | --- |
| ERP, fatture | `fatture`, `fatture_estere`, `fatture_estere_autofatture`, `soggetti`, `corrispettivi` |
| ERP, banca e cassa | `movimenti_banca`, `estratti`, `prima_nota`, `banca_collegamenti` |
| Fisco | `f24_unici`, `f24_movimenti`, `tributi_fascicolo`, `riscossione_rate` |
| HR | `cedolini`, `partitario_stipendi` |
| Lotti | `articoli_fornitore`, `nomi_nostri`, `lotti_fornitori`, `lotti`, `ricette`, `produzioni`, `haccp_registrazioni` |
| Piattaforma | documenti e originali, `promemoria_titolare`, `cron.job` |

### Regole di schema
- Ogni fatto ha una sola fonte e un solo writer; gli altri domini leggono o collegano un ID.
- Gli ID nuovi nascono dal database, mai da `max(id)+1`.
- RLS su ogni tabella; i permessi si controllano sul server.
- Le viste e le funzioni di lettura (`cose_da_guardare()`, `da_caricare()`) leggono e non scrivono.
- Per aggiungere una tabella o un legame si segue [l'unico modo descritto nell'albero](AGENT_RULES.md#albero-delle-relazioni-dei-dati).

## Piano di implementazione: l'ordine in cui si costruisce


Vale per ogni nuova pagina o funzione. Piccoli passi, ognuno da collaudare. Lo stato dei lavori aperti sta solo in [HANDOFF.md](HANDOFF.md): questo file non contiene cronaca.

1. **Scheda prima del codice.** Si scrive la scheda della pagina in `docs/pagine/schede.json` (scopo, chi, dati letti e scritti, scaletta operativa) e si lancia `node strumenti/genera_schede_pagine.js`.
2. **Tabelle.** Migrazione in `supabase/migrations`, con RLS e legami nell'albero delle relazioni. Si prova su dati veri.
3. **Lettura.** Funzione o vista di sola lettura. Si prova su dati veri, non su una lista vuota.
4. **Schermata.** Si costruisce in `src/js` con il design system esistente e si controlla a 390 px e alle altre larghezze.
5. **Scrittura.** Solo con il writer canonico, conferma esplicita per importi, cancellazioni, invii e pubblicazioni.
6. **Controlli.** `node strumenti/costruisci_sito.js`, `bash strumenti/controlla.sh`, verifica dei dati toccati.
7. **Pull request.** Commit di `src/` e `public/` insieme; documentazione aggiornata; poi unione a `main`.

## Codice e strumenti

### Codice del sito (tappa 1 della riprogettazione, 23/11/2026)

Il sito non si modifica più in `public/index.html` (solo per l'HTML delle pagine). Il codice sta qui:

- `src/js/NN-nome.js`: un file per sezione (la prima riga è il commento `// ── Nome ──`). L'ordine dei numeri conta: i file sono incollati uno dopo l'altro dentro un solo blocco `(() => { … })()`, con le stesse variabili condivise di prima.
- `src/css/stile.css`: lo stile.

Dopo ogni modifica:

```bash
node strumenti/costruisci_sito.js            # scrive public/app.js, public/stile.css e il numero di versione in public/index.html
node strumenti/costruisci_sito.js --controlla  # esce con errore se public/ non corrisponde a src/
```

Si committano insieme `src/` e i file costruiti in `public/` (app.js, stile.css, index.html). Non si modificano a mano `public/app.js` e `public/stile.css`.
Per aggiungere un file: usare il numero giusto nell'ordine (es. `45b-nome.js` va dopo `45-…`). I nomi si ordinano come testo.

### Migrazioni recuperate dal database

Queste 25 migrazioni sono già applicate al database (tabella `supabase_migrations.schema_migrations`), ma al momento dell'esecuzione non erano state salvate nel repository. Il 22/11/2026 sono state copiate dal database, senza modificarle: ogni file è una copia fedele (stessa lunghezza e stesso md5 delle istruzioni salvate nel database), con in più la prima riga di commento.

Stanno in una sottocartella perché **sono già applicate: non vanno rieseguite dalla CLI** (`supabase db push` o simili). Sono qui solo come documentazione e per poter ricostruire il database da zero. Alcune hanno errori o dipendono dallo stato di quel giorno (per esempio leggono la definizione di una vista o funzione e la riscrivono): non vanno corrette né riapplicate.

Elenco (versione, nome):

1. 20261114061400 cedolini_tipo
2. 20261114064517 drive_da_spostare_nuovi_percorsi
3. 20261114064650 drive_da_spostare_area_06
4. 20261114064907 drive_da_spostare_area_07
5. 20261114073405 drive_da_spostare_area_08
6. 20261114074224 drive_da_spostare_area_90
7. 20261114074339 drive_da_spostare_aree_95_99
8. 20261114084127 drive_da_spostare_copie_cortesia
9. 20261114084712 riconoscimento_quarto_giro
10. 20261114090630 percorsi_nuovi_in_funzioni_riordino
11. 20261114092236 mappa_documenti_dove_stanno
12. 20261114093539 promemoria_titolare
13. 20261114095619 riconoscimento_quinto_giro
14. 20261114105927 riconoscimento_sesto_giro
15. 20261114110514 riconoscimento_sesto_giro_correzione_tirocini
16. 20261114110939 catalogo_tributi_e_attese_documentali
17. 20261114111306 f24_formato_barcode_candidati
18. 20261114112353 lipe_periodi_letti_dal_testo
19. 20261114120921 f24_codice_atto_9001_9002
20. 20261114121124 atti_riscossione_da_codice_atto
21. 20261114121807 f24_copie_e_viste_uniche
22. 20261114123916 iva_credito_catena
23. 20261114123939 f24_ricevute_link
24. 20261114124635 iva_liquidazioni_versamenti_2017_2020
25. 20261121072339 registro_protocollo_base

### Lettura delle stampe «BILANCIO 4 SEZIONI» con le colonne del PDF (19/11/2026)

Perché: nelle stampe 2017, 2019 e 2021 il testo semplice (`documenti_testo`) mescola le due colonne (attività/passività, costi/ricavi) e le righe dei partitari, e `bilancio4_leggi()` non quadra. Con le colonne del PDF (`pdftotext -layout`) il lato di ogni conto è certo.

Passi usati:
1. scarica il PDF da Drive (strumento Drive del connettore) e fai `pdftotext -layout file.pdf file.txt`;
2. `leggi_layout.py file.txt` (stampe 2017 e 2021: colonne Conto/Part./Descrizione) oppure `leggi_2019.py file.txt` (stampa 2019, altro software, importi senza punti): stampano le somme dei conti principali per lato e i totali scritti nel documento: devono coincidere;
3. carica le righe con la funzione `bilanci-importa` (header `x-chiave` = `impostazioni.chiave_caricamento`, da impostare per il tempo del caricamento e poi riportare a vuota): corpo `{ "documento": "<uuid>", "righe": [{riga, lato, sezione, codice, livello, descrizione, nr, rt, fi}] }`. La funzione del database `bilancio4_importa` rifiuta tutto se la somma dei conti principali non coincide con i totali stampati nel documento (stesso controllo di `bilancio4_leggi`).

I partitari (clienti e fornitori con il loro numero nelle stampe 2021) non vengono salvati: la pagina Bilancio mostra solo i conti.

### Prove delle pagine fuori dal gestionale (24/11/2026)

Pagine: `portale.html` (collaboratori), `banco.html`, `albergatore.html`, `magazzino.html`, `ospite.html`, `carta.html`. Non hanno il login Google: entrano con PIN o con un codice.

- `online.js`: apre le pagine pubblicate (https://impresasemplice.onrender.com) a 390, 768 e 1280 px: errori JavaScript, risposte di rete, scorrimento laterale, testi rotti. La carta (`carta.html`) e il buono dell'ospite usano il database vero.
- `portale.js`, `banco.js`, `albergatore.js`: dopo il PIN, con risposte finte della funzione del server (stesse forme dei dati veri), aprono tutte le schede e provano a 390, 768 e 1280 px. Server locale su `public/`, porta 8790: `python3 -m http.server 8790` poi `node portale.js`.
- Si guarda sempre anche uno screenshot a 390 px: un testo spezzato lettera per lettera non lo trova nessun controllo automatico.
- I PIN veri non si usano mai: la funzione del server è finta nelle prove.

### Script del riordino della cartella locale (22/11/2026)

Sul PC (shell del dispositivo, a giri di 100 secondi, riprendono da dove erano):
- `inventario` (elenco file con dimensione e data), `impronte` (sha256 di ogni file), `testi` (testo dei file che il gestionale non conosce): vedi `docs/RIORDINO_CARTELLA_LOCALE.md`.
- `sposta` e `verifica`: eseguono `_INDICE_CENSIMENTO/piano.tsv` (rename, mai copia o cancellazione) e controllano che ogni file sia arrivato.

Nel contenitore:
- `piano.py`: decide la cartella di ogni file dal contenuto (impronta → `censimento_contenuto`; testo → regole sul testo, `classifica_testo`, `cartella_di_categoria` eseguite su un Postgres locale con le stesse funzioni del database). Il nome del file non è mai usato.
