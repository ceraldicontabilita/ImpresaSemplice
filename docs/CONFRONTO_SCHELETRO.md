# Scheletro (zip del 17/11/2026) e sito nuovo: cosa funziona già, cosa manca

Aggiornato il 19/11/2026. Fonte: `documentazione/pagine.csv` e `mappa-pagine.json` dello zip `GestionaleCloud_Scheletro_HTML_CSS_2026-11-17` (262 pagine: ERP 95, HR 37, Lotti 93, Menu 14, B&B 23). Lo scheletro è solo grafica e catalogo: dice quali pagine c'erano nel vecchio gestionale e che campi e pulsanti avevano (`facts` nel JSON). La logica e i dati stanno nel database nuovo, letti dai PDF originali: non si copia dal vecchio gestionale.

Regola di lavoro: una pagina dello scheletro si costruisce qui solo se nel database nuovo c'è il dato letto da un originale. Senza dato resta «Da costruire» (segnaposto nel menu), mai con cifre inventate.

## HR (37 pagine): finite
Vedi `docs/HANDOFF.md`. Le 13 schede di «archivio salari e controlli» (sezione `s22`) sono state fatte il 19/11/2026 su un solo pannello `hrcontrolli` con 12 viste (pannello, diagnostica, impostazioni, riepilogo salari, da controllare, documenti azienda, estratti, rapporti finanziari, consulente, pagamenti, prove bancarie, acquisizioni): ogni scheda del menu apre la sua vista.

## ERP (95 pagine)
**Già nel sito**: Dashboard, Da fare, Alert, Inserisci, Importa, Fatture, Fatture estere (+ verifica), Fatture emesse, Righe acquisti, Corrispettivi, Fornitori, Listini, Atti amministrativi, Scheda protocollo, Posta in arrivo, Prima nota, Verifica prima nota, Conti, Da collegare, Riconciliazione banca, Cassa, Coerenza POS, Assegni, Da pagare, Finanziaria, Controllo mensile, Analitiche, Tributi, F24 (con scheda), 770 e dichiarazioni, Cedolini.
**Fatte il 19/11/2026 (migrazione 0375, solo lettura)**: IVA (LIPE mese per mese + credito per anno), INPS (versato per anno, diffide e inviti, tutte le comunicazioni), Verbali dei noleggi (esito pagamento), PayPal (movimenti dell'estratto), Dividendi ai soci (movimenti e finanziamenti).
**Fatta il 19/11/2026 (migrazione 0376, solo lettura)**: Avvisi e cartelle, Riscossione, Agenzia Riscossione (erp-073/083/092/093): cartelle e avvisi per famiglia (cartelle, rateizzazioni, rottamazioni, INPS, Agenzia delle Entrate, ricorsi, pagamenti), atti pagati con F24 (codice atto, 9001 e 9002), tributi locali (TARI, COSAP, IMU, multe PagoPA).
**Fatte il 19/11/2026 (migrazione 0377)**: Bonifici, Distinta bonifici, Archivio bonifici (erp-036/066): operazioni bancarie lette dai PDF con controllo «trovato in banca»; **Regole banca** (erp-062): regole fisse e regole insegnate dal titolare (con anteprima prima di salvare; una regola sbagliata si annulla).
**Fatte il 19/11/2026 (migrazione 0378, solo lettura)**: Riconciliazione stipendi (quadro per anno, pagamenti da chiarire, esclusi; i saldi restano nel Fascicolo paghe) e Riconciliazione documenti (collegamenti per tipo, documenti attesi e non trovati, ricevute di bonifico senza movimento).
**Segnaposto con dati già nel database (da fare per primi)**
| Pagina dello scheletro | Dati disponibili |
| --- | --- |
| Noleggi: Auto e conducenti, Costi, Fascicoli (erp-010/012/063/075) | `verbali_*`, `assicurazioni_pagamenti`; manca l'elenco veicoli (non è nelle fonti lette) |
| Archivio documenti (erp-041) | `documenti`, `drive_inventario` (grande: serve paginazione sul server) |
| Dilazioni e diffide INPS (erp-081/082/090) | in parte già nella pagina INPS (tabs «Diffide e inviti»); le dilazioni vanno lette dai PDF |
| PagoPA (erp-050) | `verbali_letti` (avvisi PagoPA), `pagamenti_riferimenti` |
| Utenti, Sistema, Collegamenti (erp-052/055/094) | `utenti_ammessi`, `impostazioni`, stato letture |
**Fatte il 19/11/2026 (migrazione 0383)**: Bilancio (stato patrimoniale, conto economico, confronto tra esercizi completi) e Piano dei conti (359 conti con codice, nome, ultimo saldo e anni), letti dalle stampe «BILANCIO 4 SEZIONI» dello studio per 2017, 2019 (al 31/05), 2021, 2022, 2023, 2024 (al 30/09), 2025 (al 30/09 e intero): otto stampe, tutte accettate solo se la somma dei conti principali coincide con i totali stampati. Lo studio ha cambiato impianto dei conti nel 2021: il Piano dei conti ha due elenchi (precedente 2017–2019 e attuale dal 2021).
**Senza dato nel database nuovo** (restano segnaposto finché non si leggono i documenti): Libro giornale, Cespiti, Budget, Chiusura esercizio, Dati ISA, Utile obiettivo, Previsioni acquisti, Calendario fiscale (scadenze), Learning machine, Agenti AI, Telegram, OpenAPI, Pianificazione.

## Lotti e HACCP (93 pagine)
Nel sito: Magazzino, Ricette, Costi acquistati, Produzione, Ordini (richieste, comparatore, scorte), Lavagna (con tablet), Libro allergeni, HACCP, Lotti e archivio, Smaltimenti, Etichette, Fornitori e dizionario. Le tabelle HACCP (`haccp_*`, `lotti`, `produzioni`, `magazzino_movimenti`, `ordini*`) sono vuote: le pagine funzionano ma mostrano «niente da mostrare» finché il titolare non inserisce i registri. Pagine dello scheletro che mancano del tutto: Ordini hotel, Frigoriferi/Collaudi/Stampanti, Merce ferma, Manuale e Guida.

**Fatte il 19/11/2026 (migrazione 0379, solo lettura)**: Cataloghi fornitori (lotti-181/191/192/219-225): per fornitore gli articoli delle fatture con ultimo prezzo, nome nostro, prezzo di listino e scostamento (solo se le unità coincidono). **Confronto prezzi** (lotti-193) esisteva già: Ordini › Confronta prezzi, ora con la scheda chiamata «Confronto prezzi». I cataloghi web dei fornitori (Mepa, Irca…) e «Sync» non esistono nel database nuovo: non si leggono da fonti esterne.

## Menu (14 pagine) e B&B (23 pagine)
Nel sito: Vetrina Menu (prezzi e «da completare»), Prodotti (allergeni, foto), Carta e QR, area titolare e albergatore del B&B, pagina ospite, banco. Tabelle B&B vuote (nessuna struttura inserita).
**Fatte il 19/11/2026**: Ordini del locale (`#/s18/ordini-locale`: coda per stato, nuovo ordine alla cassa, avanzamento, pagamento, annullo con motivo; usa le funzioni già nel database `ordine_crea`, `ordine_stato`, `ordine_pagamento`; migrazione non necessaria), Privacy (`/privacy.html`) e Cookie (`/cookie.html`) pubbliche, collegate in fondo alla carta (promemoria 69: recapiti del titolare e controllo del consulente). Già coperte da pagine esistenti: Da completare (Vetrina Menu e Prodotti), Prezzi banco e tavolo (Vetrina Menu), Immagini dei prodotti (Prodotti), Magazzino del locale (Magazzino). **Non fatto di proposito**: Backup Menu (i backup sono quelli del database Supabase) e Accesso gestione (c'è l'accesso unico del gestionale).

## Prossimi passi
Le pagine dello scheletro con dati nel database nuovo sono state portate nel sito. Restano le pagine senza dati (Bilancio, Cespiti, Budget, Mutui, Dati ISA, Piano dei conti…): serve prima leggere i documenti. Restano anche B&B (tabelle vuote: servono le strutture) e HACCP (registri vuoti: li compila il titolare).

**Fatte il 19/11/2026 (sera)**: Mutui (`#/s4/beni`), Archivio (`#/s2/archivio`), Controlli e consulente (`#/s9/controlli-e-consulente`). Restano segnaposto: Utenti e accessi, Collegamenti, Sistema, Previsioni, Auto e conducenti, Vecchie voci fiscali.

**Fatta il 20/11/2026 (migrazione 0516)**: Ritenute (`#/s6/ritenute`). Restano con dati nel database: Verifica coerenza, Calendario e scadenze, Mittenti email attendibili.

**Fatta il 20/11/2026**: Mittenti email attendibili (`#/s10/mittenti`). Verifica coerenza esiste già (Controlli e consulente). Resta con dati: Calendario e scadenze.

**Fatta il 20/11/2026 (migrazione 0517)**: Calendario e scadenze (`#/s6/calendario`). Tutte le pagine con dati nel database sono fatte.
