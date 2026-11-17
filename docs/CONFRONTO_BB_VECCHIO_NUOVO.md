# Confronto B&B: vecchio gestionale e sito nuovo

Fatto il 17/11/2026. Serve a vedere cosa del B&B (colazioni, borsellino, QR) mancava nel sito nuovo e cosa è stato completato.

**Fonti lette.** Vecchio: pacchetto «estratto utile» (cartella `12_BB_COLAZIONI_SQL`: 30 file `frontend_colazioni/sql` e 33 migrazioni, più `routers/colazioni.py`), skill `regole-menu-bb`, regole B&B di `AGENT_RULES.md`. Le pagine del vecchio sito (`frontend_colazioni`) **non sono nel pacchetto**: la struttura delle pagine si ricava dall'SQL, dalle rotte del router e dall'elenco di `PAGINE_DA_COSTRUIRE.md` (sezione 5, 17 pagine). Nuovo: schede 19-21 di `public/index.html`, pagine `albergatore.html`, `banco.html`, `ospite.html`, funzioni `bb-*` in `supabase/functions`, tabelle e funzioni `bb_*` del database, migrazioni `0093`-`0130` e `0280`-`0285`.

**Regole decise dal titolare (valgono nel nuovo, non cambiano).** Un solo borsellino per struttura; il QR ospite scala il credito alla lettura del banco, mai all'emissione; nessuna scadenza sui buoni; il QR asporto impegna il credito all'ordine e addebita alla consegna sulla quantità consegnata; l'asporto non ritirato si addebita alle **12:00** (correzione del titolare: il vecchio codice diceva 20:00; nel database c'è `bb_asporto_ritiro_entro = 12:00`); annullo dell'asporto fino a 1 ora prima; rimborsi solo a mano dal titolare; niente crediti o consumi di prova in produzione; niente prenotazioni, notifiche o calendario di produzione. I dati del vecchio gestionale non si importano.

Legenda stato nel nuovo: **fatto** (c'era già), **completato oggi** (questa chat), **decisione del titolare** (promemoria aperto), **non si porta** (scelta già presa o non serve).

## 1. Ospite (pagine pubbliche)

| Funzione | Nel vecchio (dove) | Nel nuovo (stato) | Azione |
|---|---|---|---|
| Pagina del buono dell'ospite: QR, camera, scelta | `bb_ospite`, `bb_qr_ospite_json`, rotta `#/ospite/<id>` | **Completato oggi**: `ospite.html?c=<codice>` + funzione `bb_ospite_apri` (0281). Senza account, il codice è la chiave, nessun prezzo né credito mostrato | Provata a 390 e 840 px (stati valido, usato, annullato, non trovato) |
| Link del buono da dare all'ospite | `bb_alb_crea_voucher` + pagina ospite | **Completato oggi**: tasto «Link ospite» (condividi o copia) su ogni QR valido in `albergatore.html` | Fatto |
| Allergeni dei prodotti scelti | `bb_menu_allergeni`, `bb_ospite_json` | **Completato oggi**: pagina ospite mostra gli allergeni solo se confermati, altrimenti «chiedi al personale» (stessa regola della carta) | Fatto |
| Fine colazione («consegnata», grazie) | `bb_ospite_qr_consumato` | **Completato oggi**: stato «consegnata» in `ospite.html` | Fatto |
| Recensioni (link, consensi, inviti WhatsApp) | `bb_recensioni_*` (v23, v29), rotta `#/recensioni` | **Completato in parte**: link «Scrivi una recensione» dopo la colazione, impostabile (0282). Inviti WhatsApp e consensi **non portati** | Promemoria 56: serve il link Google; inviti solo se il titolare li vuole |
| QR asporto: pagina del buono | rotta `#/asporto/<id>`, `bb_asporto_qualificato` | **Fatto**: il QR asporto lo mostra l'albergatore nella sua area (`BBA:codice`), lo legge il banco | Nessuna pagina pubblica: non serve (ritira l'albergatore) |
| Presentazione del servizio, home pubblica | «Home», `bb_hotel_info`, `bb_bar_pubblico` | **Non si porta** per ora: l'albergatore entra dal link personale, l'ospite dal link del buono | Chiedere solo se il titolare vuole una pagina di presentazione |
| Menu glutine, scelta per giornata, soggiorni con date | `bb_senza_glutine`, `bb_ospite_salva_giorno`, `bb_alb_crea_soggiorni` | **Non si porta**: decisione del 07/11/2026, una scelta per acquisto, soggiorni spenti | Nessuna |
| Navi e scioperi (informazioni esterne) | `bb_esterni`, `bb_aggiorna_esterni` | **Non si porta**: non fa parte delle regole del titolare | Chiedere solo se serve |

## 2. Albergatore (area con il PIN)

| Funzione | Nel vecchio (dove) | Nel nuovo (stato) | Azione |
|---|---|---|---|
| Invito e scelta del PIN | `bb_invito_accetta`, `bb_alb_pin_cambia` | **Fatto** (0100-0102): link d'invito valido 7 giorni, PIN di 6 cifre scelto dall'albergatore, blocco 15 minuti dopo 5 errori | Nessuna |
| Recupero del PIN | `bb_alb_recupera`, `bb_richieste_pin`, `#/recupero/<codice>` | **Fatto in altro modo**: il titolare prepara un nuovo invito («PIN dimenticato») | Nessuna |
| Sessione di 30 minuti, esci, telefoni | `bb_alb_login_ricorda`, `bb_tit_dispositivi` | **Fatto** per la sessione; **completato oggi** per il titolare: vede i telefoni collegati e li scollega (0284, scheda 20) | Fatto |
| Credito libero, saldo, impegnato | `bb_borsellino_json`, `bb_disponibile` | **Fatto** (`bb_disponibile`, `bb_alb_borsellino`) | Nessuna |
| Crea i QR ospite per camera (ospiti × giorni, max 60) | `bb_alb_ospite_emetti_camera` | **Fatto** (`bb_alb_emetti`, scelta prodotto + bevanda entro l'importo del menu) | Nessuna |
| Camere della struttura (elenco) | `bb_camere`, `bb_alb_camere_salva` | **Completato oggi**: tabella `bb_camere`, gestione del titolare (scheda «Camere»), suggerimento nel campo camera dell'albergatore (0280) | Fatto |
| Annulla un QR non usato | `bb_alb_ospite_annulla` | **Fatto** | Nessuna |
| Ordine asporto con QR, consegna parziale, annullo entro 1 ora, scadenza | `colazioni_asporto.py`, `bb_impegno_*` | **Fatto** (0107, 0108, `bb_asporto_scadenze`) | Nessuna |
| Avvisi all'albergatore (rimborsi, non ritirato) | `bb_alb_avvisi`, `bb_avvisi_albergatore` | **Fatto** (`bb_notifiche`, «Ho letto») | Nessuna |
| Ricarica con carta (SumUp), con bonifico, contanti dal titolare | `bb_alb_ricarica`, `bb_alb_ricarica_sumup` | **Fatto** (0093-0097, 0130, funzioni `bb-ricarica-*`) | Nessuna |
| Dati fiscali della struttura (P.IVA, codice destinatario, PEC) | `bb_alb_fiscali_salva`, `bb_fiscali_json` | **Completato oggi** lato titolare: modifica di tutti i dati e di codice destinatario e PEC (0282). Non li inserisce l'albergatore | Se serve, l'albergatore potrà vederli: da chiedere |
| Profilo / aiuto («richiedi aiuto») | `bb_alb_profilo_salva`, `bb_alb_richiedi_aiuto` | **Non si porta**: il titolare gestisce i dati; l'aiuto si chiede al bar | Nessuna |
| Allergie e intolleranze per camera | `20261002133000_..._attenzione_alimentare` | **Decisione del titolare** | Promemoria 55 |
| Pacchetti da 4 €, soggiorni pagati all'ordine | `bb_pacchetti`, `bb_alb_pacchetto_acquista` | **Non si porta**: sostituiti dai QR ospite con menu da 4 € (decisione del 07/11/2026) | Nessuna |

## 3. Titolare (area nel gestionale)

| Funzione | Nel vecchio (dove) | Nel nuovo (stato) | Azione |
|---|---|---|---|
| Strutture: crea, rinomina, anagrafica | `bb_tit_struttura_salva`, `bb_tit_invita` | **Fatto** per crea e rinomina; **completato oggi** la modifica dell'anagrafica (referente, telefono, email, P.IVA, codice destinatario, PEC, indirizzo, note) nella scheda di ogni struttura | Fatto |
| Invito e PIN | `bb_tit_invito_rigenera`, `bb_tit_pin_cambia` | **Fatto** (invito con link WhatsApp o email) | Nessuna |
| Camere | `bb_tit_camere_salva` | **Completato oggi** (scheda «Camere»; si disattiva, non si cancella) | Fatto |
| Listino colazioni (menu da 4, 5, 6, 7, 12 €, prodotti scelgibili) | `colazioni_menu_importo.py`, `bb_tit_menu_colazione_salva` | **Fatto** (scheda «Offerte», collegata al Menu: prodotti segnati «per i B&B» con prezzo banco) | Nessuna |
| Importi dei menu e regole del servizio modificabili | `bb_tit_config_set` | **Completato oggi**: scheda «Impostazioni» (menu, importi rapidi, ricarica minima e massima, orario ritiro, ore di annullo, link recensioni), con controlli (0282) | Fatto |
| Ordini del giorno / produzione colazioni | «Produzione colazioni», `bb_extra_del_giorno` | **Completato oggi**: scheda «Ordini del giorno»: asporto del giorno con totali da preparare, ordini, QR ospite ancora da usare per struttura e scelta, usati nel giorno. Nessuna lista di produzione automatica: la regola dice niente calendario di produzione | Fatto |
| Annulla un QR o un ordine asporto | `bb_tit_annulla` | **Completato oggi** (0284): QR non usato e ordine non ritirato; nessun rimborso automatico | Fatto |
| Lettura del QR al banco (con PIN banco da tablet) | `bb_tit_riscatta` | **Fatto** (`banco.html`, scheda «Banco», funzioni `bb-banco*`) | Nessuna |
| Ricariche da seguire e rimborsi | `bb_tit_conferma_ricarica`, `bb_tit_ricarica_manuale` | **Fatto** (scheda «Ricariche», `bb-rimborso`, `bb-ricarica-manuale`, pagamenti SumUp da assegnare) | Nessuna |
| Incassi e consumi | `bb_tit_stato`, `bb_tit_extra_incassato` | **Completato oggi**: scheda «Incassi», mese per mese e per struttura, dalla vista `bb_riepilogo_mensile` (0283): ricariche, rimborsi, colazioni consumate, asporto | Fatto |
| Fatture delle ricariche (da emettere) | `bb_fatture_da_emettere`, `bb_trg_fattura_ricarica`, `bb_tit_fattura_stato` | **Decisione del titolare**: la regola è in attesa della commercialista (buono multiuso o monouso?) | Promemoria 54 |
| Sospendere una struttura | `bb_tit_struttura_disattiva` | **Decisione del titolare** | Promemoria 54 |
| Servizio al tavolo per camera (maggiorazione) | `bb_supplemento_tavolo`, `bb_tit_tavolo_set` | **Decisione del titolare** (serve l'importo) | Promemoria 53 |
| Avvisi al bar (Telegram) quando l'albergatore ordina | `bb_notifiche_operative`, `colazioni_notifiche.py` | **Decisione del titolare** (serve il canale e un suo accesso) | Promemoria 52 |
| SumUp: configurazione | `bb_tit_sumup_configura` | **Fatto in altro modo**: chiavi SumUp nei segreti delle funzioni | Nessuna |
| Pagine del vecchio sito: Home, Area riservata del bar, Riepilogo, Prenotazioni per soggiorno, Prodotti ordinabili dall'hotel, Profilo | `PAGINE_DA_COSTRUIRE.md` sez. 5 | **Coperte** dalle schede 19-21 (Strutture, Camere, Offerte, Ordini del giorno, Ricariche, Incassi, Banco, Impostazioni, Area dell'albergatore, Pagine dell'ospite). «Prodotti ordinabili dall'hotel» = prodotti con «Nelle colazioni B&B» in Menu › Prodotti. «Prenotazioni per soggiorno»: non si porta | Aggiornare la lista in `PAGINE_DA_COSTRUIRE.md` |

## 4. Schede 17 e 18 (solo se collegate)

| Scheda | Stato | Collegamento col B&B |
|---|---|---|
| 17 «Home reparti: tablet» | ancora «Da costruire» (pasticceria, rosticceria, bar, produzioni al banco) | Nessuno diretto: la «Colazione» dei reparti registra produzione e lotti, non i B&B. **Non toccata** |
| 18 «Menu digitale» (Vetrina, Prodotti, Carta e QR) | costruita | Collegata: i prodotti per i B&B si segnano in «Prodotti» e i prezzi banco alimentano «Offerte». **Non toccata** |

## 5. Cosa è stato aggiunto in questa chat

- Database (migrazioni `0280`-`0285`, applicate e salvate in `supabase/migrations/`): camere (`bb_camere`, `bb_camera_salva`, `bb_camera_attiva`, `bb_alb_camere`); pagina ospite (`bb_ospite_apri`); impostazioni controllate (`bb_impostazione_salva`) e dati fiscali (`bb_struttura_fiscali`); vista `bb_riepilogo_mensile`; annulli del titolare (`bb_tit_voucher_annulla`, `bb_tit_asporto_annulla`) e telefoni (`bb_tit_telefoni`, `bb_tit_telefoni_scollega`); promemoria 52-56.
- Sito: scheda 19 con Camere, Ordini del giorno, Incassi, Impostazioni (e anagrafica nella scheda di ogni struttura); scheda 20 «Area dell'albergatore»; scheda 21 «Pagine dell'ospite»; pagina pubblica `ospite.html`; in `albergatore.html` elenco camere e tasto «Link ospite».
- Sicurezza: tutte le funzioni del titolare controllano `ammesso()` dentro; `bb_alb_camere` è chiamabile solo con il token della sessione dell'albergatore (come le altre funzioni dell'albergatore); `bb_ospite_apri` è pubblica ma risponde solo con il codice del buono (14 caratteri casuali) e senza importi. Le tabelle nuove hanno RLS con `lettura_ammessi`; nessun `revoke`, nessuna cancellazione.

## 6. Cosa resta e perché

- Decisioni del titolare: promemoria 52-56 (avvisi al bar, servizio al tavolo, sospendere una struttura e fatture delle ricariche, allergie per camera, link recensioni e inviti).
- Non provato con dati veri: nel database non ci sono QR né ordini asporto (le tabelle sono vuote: «in produzione non si registrano crediti o consumi di prova»). Le schede sono provate con dati finti (Playwright, 390 e 840 px) e le funzioni nuove con una prova a transazione annullata; la pagina dell'ospite con un QR vero sarà visibile al primo buono creato.
- `bb_voucher` non ha il giorno: i QR valgono finché non si usano, quindi «Ordini del giorno» mostra i QR da usare in totale e quelli usati nel giorno, non una lista per giorno.
- Le funzioni `bb-albergatore` non sono state modificate né ridistribuite: le nuove letture dell'albergatore (camere) passano da una chiamata diretta con il token di sessione.
