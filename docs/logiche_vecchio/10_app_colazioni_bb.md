# Logiche del vecchio gestionale: app Colazioni / B&B (`/convenzioni/`)

Fonte: codice di `/home/user/gestionalecloud` e database vecchio `lohczjdiawjryuopncwc` (solo letture, 21/11/2026).
- Frontend: `frontend_colazioni/index.html` (una pagina sola, 2.270 righe, nessuna build) più `navigation.js`. Parla con Supabase solo con funzioni `bb_*` (RPC) e con il backend `app/routers/colazioni.py` per ricariche SumUp, ordini asporto e catalogo ospite.
- Backend: `app/routers/colazioni.py`, `app/services/colazioni_asporto.py`, `colazioni_menu_importo.py`, `colazioni_sumup.py`, `colazioni_notifiche.py`, `colazioni_ordini_notifiche.py`, `app/lotti/servizi/ordini_hotel*.py`, `scheduler.py`.
- Database: le definizioni vere sono lette dal database vivo (`pg_get_functiondef`) e confrontate con `frontend_colazioni/sql/*.sql` e `supabase/migrations/*colazioni*`.
- Regole del titolare: `AGENT_RULES.md` righe 1434-1466 e 1582.

Marche: **[codice]** letto nel codice o nelle funzioni del database. **[dati]** visto nei dati. **[non verificato]** dedotto o non controllato.
«Nel nuovo» confronta con `/home/user/ImpresaSemplice` (migrazioni `0093`-`0130`, `0280`-`0285`, `0566`, `0571`, `albergatore.html`, `banco.html`, `ospite.html`, `public/index.html` schede 19-21, `docs/CONFRONTO_BB_VECCHIO_NUOVO.md`). Stati: **presente**, **parziale**, **mancante**, **non si porta** (decisione già presa dal titolare).

## Indice

0. Quadro generale: ruoli, indirizzi, tabelle, formule del credito, numeri reali, cose spente
1. Home pubblica (`#/`)
2. Albergatore · accesso con link personale e PIN (`#/hotel/<codice>`)
3. Albergatore · recupero del PIN (`#/recupero/<codice>`)
4. Albergatore · invito e registrazione (`#/invito/<token>`)
5. Albergatore · Colazioni: credito libero, ricarica SumUp, movimenti (`#/albergatore/home`, parte alta)
6. Albergatore · «Colazione per i nuovi QR» (menu da 4, 5, 6, 7, 12 €)
7. Albergatore · Camere e creazione dei QR OSPITE (serie ospiti × giorni)
8. Albergatore · QR già emessi: condividi, QR, stampa, annulla, «consumato»
9. Albergatore · Ordini prodotti (asporto) e QR ASPORTO (`#/albergatore/prodotti`)
10. Albergatore · Camere (editor, `#/albergatore/camere`)
11. Albergatore · Profilo (benvenuto, immagine, dati fattura, PIN, codice di recupero)
12. Albergatore · Pacchetti da 4 € e soggiorni vecchi (sola lettura)
13. Albergatore · Avvisi
14. Ospite · pagina del QR OSPITE (`#/ospite/<id>`)
15. Ospite · pagina del soggiorno vecchio, extra, allergie, carta, guida di Napoli
16. Ospite · pagina del pacchetto da 4 €
17. QR ASPORTO: pagina del buono (`#/asporto/<id>`) e lettura al banco
18. Recensioni: pagina ospite, invito, configurazione
19. Titolare · accesso (sessione del gestionale)
20. Titolare · Riepilogo (cruscotto)
21. Titolare · Pacchetti da 4 €
22. Titolare · Produzione colazioni
23. Titolare · Verifica e consegna buoni QR (scanner)
24. Titolare · Prenotazioni colazioni per soggiorno
25. Titolare · Ordini prodotti degli hotel (asporto lato bar)
26. Titolare · Strutture (elenco, invito, scheda struttura, telefoni, disattivazione)
27. Titolare · Prodotti ordinabili dall'hotel
28. Titolare · Fatture delle ricariche
29. Titolare · Offerte colazione e varianti (colazioni standard, senza glutine)
30. Titolare · Impostazioni
31. Automatismi, regole nascoste trasversali e buchi del vecchio
32. Riepilogo «Nel nuovo»: cosa manca

---

## 0. Quadro generale

**Ruoli e indirizzi** [codice]. L'app si apre su `/convenzioni/` (il vecchio `/colazioni/` rimanda lì con redirect 307). Si naviga con `#/...`:
- ospite: `#/ospite/<id>`, `#/asporto/<id>`, `#/recensioni/<token>/<fonte>`, `#/recensione-invito/<token>`;
- albergatore: `#/hotel/<codice struttura>` (accesso con PIN), `#/hotel/<codice>/<sezione>` con sezioni `home`, `prodotti`, `camere`, `profilo`, `pacchetti`; `#/invito/<token>`, `#/recupero/<codice>`;
- titolare: `#/titolare/<sezione>` con sezioni `cruscotto`, `pacchetti`, `produzione`, `scan`, `ordini`, `forniture`, `strutture`, `prodotti`, `fatture`, `menu`, `impostazioni` (+ `struttura/<id>`, `invito/<id>`, `invita`, `recensioni/<id>`).

**Come parla col database** [codice]. Il browser chiama `POST {supabase}/rest/v1/rpc/bb_*` con la chiave pubblica. La protezione sta dentro le funzioni (tutte `SECURITY DEFINER`): l'albergatore passa `sid` (struttura) e `p` (token di sessione `tk:...`), il titolare passa `p` (token). L'ospite non ha token: il codice del buono è la chiave. Il backend (`/api/colazioni/...`) serve solo ricariche SumUp, ordini asporto, lettura/consegna del QR asporto e catalogo carta dell'ospite; usa la chiave di runtime `x-gc-api-key` per le funzioni riservate (`gc_assert_runtime_secret`).

**Tabelle** [dati] (conteggi del 21/11/2026):
| Tabella | Righe | A cosa serve |
|---|---|---|
| `bb_strutture` | 2 | gli alberghi (PIN, accesso, invito, dati fattura, disattivazione) |
| `bb_camere` | 11 | camere per struttura (nome, ospiti, servizio al tavolo) |
| `bb_menu_colazione` | 5 | i 5 menu 4, 5, 6, 7, 12 € |
| `bb_menu_colazione_prodotti` | **0** | prodotti scegliibili per menu e gruppo: **vuota** |
| `bb_qr_ospite` | 0 | i QR OSPITE |
| `bb_impegni` | 0 | importi bloccati degli ordini asporto |
| `bb_movimenti` | 0 | il borsellino (ricariche, consumi, rimborsi) |
| `bb_ricariche_sumup` | 0 | ricariche con carta |
| `bb_vouchers` | 0 | buoni dei soggiorni vecchi e dei pacchetti |
| `bb_pacchetti` | 0 | pacchetti da 4 € |
| `bb_fatture_da_emettere` | 0 | ricariche da fatturare |
| `bb_avvisi_albergatore` | 0 | avvisi asporto |
| `bb_config` | 29 | impostazioni |
| `bb_menu` / `bb_menu_voci` | 11 / 34 | menu fissi dei soggiorni vecchi (fasce 3-12, 15 €) |
| `bb_prodotti` / `bb_prod_cat` / `bb_prod_sub` | 439 / 8 / 42 | catalogo extra dei soggiorni vecchi |
| `bb_senza_glutine` | 8 | varianti senza glutine |
| `bb_recensioni_link` | 2 | link recensioni per struttura |
| `bb_richieste_pin` | 1 (chiusa) | richieste «ho perso il PIN» |
| `bb_sessioni` | 1 (titolare) | sessioni |
| `bb_esterni` | 2 | navi e scioperi |

Gli ordini asporto stanno nell'archivio documenti di Lotti (collezione `ordini_hotel`, comandi in `operazioni_idempotenti`): in `gestionale.documents` non c'è nessuna riga con queste collezioni [dati]; dove altro stiano non è verificato [non verificato].

**Formula del credito** [codice] (funzioni `bb_saldo`, `bb_impegnato*`, `bb_disponibile`, `bb_borsellino_json`):
- `saldo` = somma di `bb_movimenti.importo` con `confermato = true`. Tipi di movimento ammessi: `ricarica` (+), `prenotazione` (− consumo), `rimborso` (+), `storno_ricarica` (− rimborso di una ricarica SumUp). Un movimento nasce `confermato = true` di default.
- `impegnato asporto` = somma `bb_impegni.importo` con stato `impegnato`.
- `impegnato QR ospite` = somma `bb_qr_ospite.valore` con stato `valido`.
- `impegnato pacchetti` = numero di buoni pacchetto non annullati e non usati, il cui pacchetto non è ancora pagato (`movimento_id` vuoto), per 4 €.
- **`disponibile` (credito libero) = saldo − impegnato asporto − impegnato QR ospite − impegnato pacchetti.** Il vecchio gestionale lo calcola solo sul server; chi lo mostra (albergatore, titolare) legge `bb_borsellino_json`.
- «Già pagato da usare» (soggiorni e pacchetti pagati all'acquisto): `Σ max(qta − usate, 0) × fascia` dei buoni vecchi non annullati con `data_fine >= oggi`. Non entra nel credito libero.

**Regole del titolare messe in pratica nel vecchio** [codice] (da `AGENT_RULES.md`): un solo borsellino per struttura; credito del QR OSPITE scalato alla lettura del banco, mai all'emissione; nessuna scadenza dei QR OSPITE; asporto impegnato all'ordine, addebitato alla consegna sul consegnato, annullo fino a 1 ora prima del ritiro; rimborsi decisi a mano dal titolare.

**Cosa è spento o non attivo** [codice] [dati]:
1. Soggiorni «pagati all'ordine» (`bb_alb_crea_soggiorni`, `bb_alb_annulla`, `bb_alb_pacchetto_acquista`): rinominati `..._spento_07_11` dal 07/11/2026. Le pagine dell'ospite per i soggiorni vecchi restano in lettura.
2. Lavori periodici `notifiche_operative_colazioni` e `ricariche_sumup_hotel`: ritirati (`scheduler_policy.py`, `ERP_RETIRED_JOBS`).
3. Lavoro `bb_asporto_scadenze` (ogni 5 minuti): attivo nello scheduler ma **chiuso** senza `BB_ASPORTO_SCADENZE_ENABLED=true`, `BB_ASPORTO_CUTOFF_UTC` e `BB_ORDINI_COMANDI_V1_ENABLED=true`; nessuna di queste variabili è in `render.yaml` [codice]; se siano impostate su Render: [non verificato].
4. Le migrazioni `20261109092340_colazioni_ordine_retry` e `20261109103000_colazioni_scadenze_qualificate` **non sono applicate** al database vivo (ultima applicata: `20261107105745`, «albergatore una schermata») [dati]. Il backend nuovo chiama `bb_impegni_scaduti` con argomenti che nel database vivo non esistono (la funzione vera ha solo `psid`).
5. Nel database non c'è nessun lavoro pianificato per il B&B (`cron.job` ha solo `drive_id_citati_aggiorna`) [dati].
6. Non c'è nessun dato vero: 0 QR, 0 impegni, 0 movimenti, 0 ricariche, 0 buoni [dati]. Le 2 strutture («Hotel enzo» del 29/09/2026 e «PROVA 1» del 02/10/2026) sono di prova.

**Nel nuovo (quadro).** Il sito nuovo ha tabelle diverse (`bb_voucher`, `bb_asporto`, `bb_movimenti_wallet`, `bb_ricariche`, `bb_banco_*`), PIN a 6 cifre scelto con invito, area albergatore in `albergatore.html`, banco in `banco.html` con PIN del banco, pagina ospite `ospite.html`, schede 19-21 nel gestionale. Il confronto del 17/11/2026 (`docs/CONFRONTO_BB_VECCHIO_NUOVO.md`) è confermato in gran parte; qui sotto sono aggiunte le differenze di formula che quel confronto non cita (sezione 31).

---

## 1. Home pubblica (`#/`)

**Scopo.** Pagina d'ingresso senza dati.
**Dati letti/scritti.** Nessuno. Legge solo `localStorage["bb_telefono_ricordato"]` [codice].
**Logica.** Se il telefono ha «ricorda questo telefono» (c'è la struttura salvata) e l'indirizzo è vuoto, rimanda subito a `#/hotel/<codice>`. Altrimenti mostra titolo «Colazioni per i B&B · Bar Pasticceria Ceraldi · Napoli», due frasi (albergatore: apri il link personale; ospite: apri il link o il QR dell'albergo) e il collegamento «Area riservata del bar» (`#/titolare`) [codice].
**Azioni.** Solo il collegamento all'area riservata.
**Stati e valori.** Nessuno.
**Automatismi.** Nessuno.
**Casi limite.** Non esiste elenco pubblico di alberghi; senza link non si entra [codice].
**Numeri reali.** Non applicabile.
**Nel nuovo.** **Non si porta** (decisione del 17/11/2026): l'albergatore entra dal suo link, l'ospite dal link del buono.

---

## 2. Albergatore · accesso con link personale e PIN (`#/hotel/<codice>`)

**Scopo.** L'albergatore entra con il PIN nella sua area.
**Dati letti/scritti.** Legge `bb_hotel_info(codice)`; scrive in `bb_sessioni` e `bb_tentativi` con `bb_alb_login_ricorda(paccesso, ppin, pricorda, pdispositivo)` [codice].
**Logica passo per passo** [codice]:
1. `bb_hotel_info` cerca la struttura per `accesso` (8 caratteri esadecimali minuscoli). Risponde `id`, `nome`, `sfondo`, `benvenuto`, `attivo` (= PIN impostato e non disattivata), `disattivata`, `demo`, dati pubblici del bar.
2. La pagina mostra: link non valido; struttura disattivata («Questo accesso è stato disattivato dal bar»); struttura di prova («Registrazione del gestore richiesta»: PIN dimostrativo vietato); non ancora attiva («usa il link di invito»); altrimenti il campo PIN con la casella «Ricorda questo telefono».
3. `bb_alb_login`: se disattivata → «Struttura disattivata: contatta il bar»; senza PIN → «Accesso non ancora attivato»; `demo` → «Registrati con il link condiviso dal bar».
4. Blocco: chiave `alb:<accesso>` e chiave per indirizzo IP (`bb_chiave_ip`). Se una delle due è bloccata → «Troppi tentativi: riprova tra N minuti» con i secondi residui.
5. PIN confrontato con `crypt` (bcrypt). Giusto → cancella i tentativi e crea sessione. Sbagliato → `bb_fallito(chiave, 5)`: conta gli errori nella finestra di 15 minuti (si azzera se il primo errore è più vecchio di 15 minuti); **al quinto errore blocco di 15 minuti**. Per IP soglia **25**. Risposta: «PIN errato: ti restano N tentativi».
6. `bb_alb_login_ricorda` imposta sulla sessione `scade = now + 30 minuti`, `ultimo_uso = now`, `ricorda`, `dispositivo` (nome del telefono: iPhone, Telefono Android, Computer Windows ... + browser, massimo 80 caratteri, caratteri di controllo tolti).
7. Il frontend mostra un conto alla rovescia mm:ss con i secondi del blocco, lo salva in `sessionStorage` e disabilita i campi fino alla fine.
**Azioni.** «Entra» (anche con Invio); «Ho perso il PIN» (→ sezione 3).
**Stati e valori.** Token sessione `tk:` + 48 esadecimali; il database conserva solo l'hash (`bb_tok_hash`). Token in `sessionStorage`; con «ricorda» in `localStorage` restano solo codice e id della struttura, **mai il PIN né il token**.
**Automatismi (sessione scorrevole di 30 minuti)** [codice]: ogni funzione albergatore chiama `bb_check_alb`, che (a) vieta se la struttura è disattivata o senza PIN, (b) richiede token `tk:`, (c) aggiorna `ultimo_uso` e porta `scade` a ora + 30 minuti **solo se** la sessione non è scaduta e l'ultimo uso è più recente di 30 minuti; altrimenti «Sessione scaduta: rientra con il PIN». Se il server risponde «Sessione scaduta» il frontend cancella la sessione, avvisa e torna alla schermata del PIN; le richieste in sospeso restano nel telefono.
**Casi limite.** Il PIN ha 4-20 caratteri (non solo cifre). Cambiando o recuperando il PIN le altre sessioni si chiudono (`bb_alb_pin_cambia` cancella le sessioni degli altri telefoni). «Esci» chiama `bb_alb_logout` e rimanda al link.
**Numeri reali.** 2 strutture, entrambe con PIN; 1 sessione (del titolare, scaduta il 04/11/2026); 4 righe in `bb_tentativi` [dati].
**Nel nuovo.** **Presente** (0100, 0101): PIN, sessione 30 minuti scorrevole, «ricorda» solo il link, 5 errori = blocco 15 minuti. Differenze: PIN **solo 6 cifre**; l'accesso è `albergatore.html?s=<id struttura>` (non il codice di 8 caratteri); nessun blocco per indirizzo IP (solo per struttura); nuovo nome dispositivo non registrato (c'è solo il numero di sessioni, 0284). Conto alla rovescia del blocco: non verificato.

---

## 3. Albergatore · recupero del PIN (`#/recupero/<codice>`)

**Scopo.** Rimettere un PIN perso senza chiamare il bar.
**Dati letti/scritti.** Legge/scrive `bb_strutture.recupero_hash`, `pin_hash`, `bb_sessioni`, `bb_richieste_pin`, `bb_tentativi` [codice].
**Logica** [codice]:
1. Si scrive il **codice di recupero** (8 caratteri, per esempio `K7QM-2XPD`; alfabeto di 31 lettere e cifre senza I, L, O, 0, 1) e il nuovo PIN (4-20 caratteri, ripetuto due volte).
2. `bb_alb_recupera`: stesso controllo di disattivazione; blocco con chiave `rec:<accesso>` (5 errori = 15 minuti; IP: 25). Se manca il codice di recupero → «chiedi un nuovo invito al bar».
3. Codice giusto → nuovo PIN, **nuovo codice di recupero** (il vecchio non vale più), chiude tutte le sessioni, chiude le richieste di aiuto aperte, apre una sessione di 12 ore (poi la regola dei 30 minuti vale dal primo uso).
4. Il codice nuovo si mostra **una volta sola** in grande, con «Copia il codice» e «Ho salvato il codice».
5. «Chiedi aiuto al bar» (`bb_alb_richiedi_aiuto`): crea una riga in `bb_richieste_pin` con la nota (massimo 200 caratteri); non ne crea un'altra se ce n'è una aperta negli ultimi 10 minuti; risponde sempre «ok» (non rivela se la struttura esiste).
**Azioni.** «Imposta il nuovo PIN»; «Chiedi aiuto al bar»; «Torna all'accesso».
**Casi limite.** Il codice si rigenera anche dal Profilo (`bb_alb_recupero_nuovo`, serve il PIN). Il titolare vede la richiesta nel Riepilogo e preme «Invia nuovo link» (sezione 20).
**Numeri reali.** 1 richiesta PIN in totale, chiusa [dati].
**Nel nuovo.** **Parziale**: il codice di recupero e la richiesta di aiuto **mancano**. Il PIN dimenticato si risolve con «un nuovo invito» dal titolare (0102, promemoria «PIN dimenticato»).

---

## 4. Albergatore · invito e registrazione (`#/invito/<token>`)

**Scopo.** Primo accesso: l'albergatore sceglie il suo PIN.
**Dati letti/scritti.** `bb_invito_info(token)`, `bb_invito_accetta(token, ppin, pindirizzo, ptelefono, pemail)` su `bb_strutture` [codice].
**Logica** [codice]:
1. Il titolare crea la struttura con `bb_tit_invita`: genera `accesso` (8 esadecimali) e `invito_token` (24 esadecimali), PIN vuoto.
2. L'albergatore apre il link, vede nome, benvenuto e dati precompilati (indirizzo, telefono, email), sceglie il PIN (4-20 caratteri, due volte; **1111, 2222, 3333 rifiutati**), può correggere indirizzo (150), telefono (30), email (100).
3. `bb_invito_accetta` (con blocco di riga): token valido o «Invito non valido o già utilizzato»; imposta PIN e codice di recupero (bcrypt), azzera `invito_token`, mette `demo = false`, chiude le richieste di aiuto, **cancella tutte le sessioni** della struttura, apre sessione di 12 ore.
4. Si mostra il codice di recupero una volta sola, poi si va al Profilo.
5. L'invito **non ha scadenza** nel vecchio [codice] (vale finché non è usato o rigenerato).
**Azioni.** «Attiva il mio accesso».
**Casi limite.** Rigenerare l'invito (`bb_tit_invito_rigenera`) crea un token nuovo, **toglie la disattivazione** (`disattivata_il = null`) ma non cancella il PIN vecchio: la struttura resta utilizzabile col vecchio PIN finché il nuovo invito non è usato.
**Numeri reali.** Nessuna delle 2 strutture ha un invito aperto [dati].
**Nel nuovo.** **Presente** (0102): invito segreto monouso, **valido 7 giorni**, PIN a 6 cifre scelto dall'albergatore, il titolare non lo vede. Mancano: indirizzo, telefono, email modificabili dall'albergatore all'invito; codice di recupero.

---

## 5. Albergatore · Colazioni: credito libero, ricarica, movimenti

**Scopo.** In alto nella schermata unica (`#/albergatore/home`, decisione del 07/11/2026): quanto credito è libero e come ricaricare.
**Dati letti.** `bb_alb_stato` (struttura, config, fatture, movimenti, camere, vouchers vecchi, avvisi, `borsellino`) e `bb_alb_portafoglio` (borsellino + `consumato` + elenco ricariche SumUp) [codice].
**Logica passo per passo** [codice]:
1. Il numero grande è `portafoglio.disponibile` (formula nel quadro generale). Se manca, si scrive «Dato non disponibile» con «Riprova»: **un dato che manca non diventa mai zero**.
2. Sotto: «N QR da usare riservano X €» (numero e importo dei QR OSPITE validi), asporto riservato, pacchetti riservati.
3. «+ X € di ricarica in arrivo» = ricariche non confermate dei movimenti vecchi.
4. Tagli di ricarica: `[100, 250, 500]` filtrati tra `ricarica_min` e `ricarica_max` (impostazioni, default 5 e 2.000 €); più un importo libero tra i due limiti.
5. «Movimenti e spese» (a tendina): tabella «Come si forma il credito libero» (saldo, − QR ospite, − QR pacchetti, − ordini asporto = credito libero), «già pagato da usare», elenco ricariche con stato, elenco movimenti confermati (data, nota, importo), fatture.
6. **Ricarica con carta (SumUp)** (`POST /api/colazioni/ricariche/sumup`, `bb_alb_ricarica_prepara`):
   - controlli: sessione; struttura attiva; importo tra min e max e con **al massimo 2 decimali**; `idempotenza` 8-80 caratteri;
   - stessa idempotenza = stessa ricarica (stessi dati altrimenti «Richiesta già usata con dati diversi»); se ha già il link lo restituisce;
   - nuova: riferimento `RICARICA-<NOME STRUTTURA IN MAIUSCOLO, MASSIMO 24>-<numero a 6 cifre>` (sequenza `bb_ricariche_numero`), stato `CREATA`, **scadenza 30 minuti**;
   - il backend crea un «Hosted Checkout» SumUp (importo, EUR, codice esercente, descrizione «Ricarica credito colazioni · struttura», `redirect_url` = `<COLAZIONI_PUBLIC_URL>#/albergatore/borsellino`, `return_url` = webhook con `?chiave=<segreto>`); il database passa a `PENDING` con link e codice checkout; se SumUp fallisce → stato `ERROR`, errore salvato, risposta 503;
   - il browser va alla pagina SumUp.
7. **Quando il credito entra** (`bb_ricarica_applica_sumup`, solo con la chiave di runtime):
   - il webhook (`POST /api/colazioni/ricariche/sumup/webhook`) accetta solo `?chiave=` (o intestazione `x-webhook-secret`) uguale al segreto; senza segreto configurato rifiuta con 403; ignora gli eventi diversi da `CHECKOUT_STATUS_CHANGED`; **non si fida mai del contenuto**: rilegge sempre il checkout dall'API SumUp e applica solo quello;
   - controlli di coerenza: riferimento, importo al centesimo, valuta, codice esercente; altrimenti stato `ERROR` («Dati SumUp non coerenti»);
   - se `PAID`: movimento `ricarica` di +importo con chiave unica `sumup:<checkout>:paid` (non si accredita due volte); stati `PAID` / `PARTIALLY_REFUNDED` / `REFUNDED` secondo `refunded_amount`; se SumUp ha rimborsato, nasce un movimento `storno_ricarica` di −differenza (chiave `sumup:<checkout>:refund:<centesimi>`);
   - `FAILED`/`EXPIRED` → stato corrispondente, senza movimento;
   - altro → resta in attesa, e diventa `EXPIRED` se la scadenza è passata senza pagamento.
8. **«Aggiorna stato delle ricariche»** (`POST /ricariche/sumup/sincronizza`): verifica la sessione, prende fino a 20 checkout della struttura non verificati negli ultimi 5 secondi (stati non `FAILED`/`REFUNDED`/`ERROR`, creati negli ultimi 365 giorni) e li rilegge da SumUp. Il lavoro periodico (ogni 10 minuti per tutte) è ritirato: restano webhook e questo tasto.
9. «Riprendi la ricarica»: se c'è una richiesta salvata nel telefono, un nuovo tocco con lo **stesso importo** riusa la stessa chiave (non crea una seconda ricarica); con importo diverso → «Prima riprendi la ricarica di X € ancora da verificare».
**Azioni.** Tagli, importo libero, «Aggiorna stato», «Completa pagamento» (link SumUp di una ricarica in attesa), «Movimenti e spese».
**Stati e valori.** Ricarica: `CREATA` «In preparazione», `PENDING` «In attesa», `PAID` «Pagata», `EXPIRED` «Scaduta», `FAILED` «Non riuscita», `ERROR` «Da verificare», `PARTIALLY_REFUNDED`, `REFUNDED`.
**Casi limite.** I rimborsi li decide il titolare e si fanno su SumUp: il vecchio li riconosce da lì (storno). Fatturazione: ogni movimento `ricarica` confermato >0 crea una riga in `bb_fatture_da_emettere` (sezione 28); **il trigger scrive `metodo = 'carta SumUp'` solo se il movimento ha `sumup_id`, ma le ricariche del nuovo percorso (tabella `bb_ricariche_sumup`) non lo valorizzano: nella lista fatture risultano «bar»** [codice]. Esiste ancora la vecchia ricarica «a richiesta» (`bb_alb_ricarica`, movimento non confermato che il titolare conferma con «Incassata»), ma nessun bottone la richiama [codice].
**Numeri reali.** 0 ricariche, 0 movimenti [dati]. Limiti reali: min 5 €, max 2.000 € [dati].
**Nel nuovo.** **Presente e più ricco** (0093-0097, 0130): carta SumUp, bonifico con riconciliazione dalla banca, contanti dal titolare, link fissi SumUp assegnati dalla descrizione, rimborsi (`bb_rimborso_*`, 0099), pagamenti da assegnare. Differenze: limiti nuovi min 20 €, max 1.000 €, tagli 50/100/200/500; **manca** l'elenco completo «spese e movimenti» per l'albergatore (ci sono «Ultime ricariche» e «I tuoi QR»); manca la tabella «Come si forma il credito libero»; la fattura della ricarica non c'è (promemoria 54).

---

## 6. Albergatore · «Colazione per i nuovi QR» (menu da 4, 5, 6, 7, 12 €)

**Scopo.** Scegliere **una** colazione (importo del menu + un prodotto per gruppo) uguale per tutti gli ospiti e tutti i giorni di quell'acquisto.
**Dati letti.** `bb_alb_menu_colazione` → `bb_menu_colazione_json(false)`: per ogni menu attivo `{importo, nome, attivo, note, gruppi: {gruppo: [{prodotto_id, nome, prezzo_banco}]}}`. Prende solo prodotti del Menu digitale `visible is not false` e con **`prezzo_banco > 0`** [codice].
**Logica** [codice]:
1. Menu fissi: 4, 5, 6, 7 e 12 € (vincolo di tabella). Nomi: «Colazione €4/5/6/7», «Colazione €12 con colazione inglese» [dati].
2. Il frontend tiene solo i menu con `attivo != false` e **almeno un gruppo con almeno un prodotto**. Il server, all'emissione, pretende un prodotto per **ogni** gruppo che ha righe in `bb_menu_colazione_prodotti` per quel menu, anche se in quel gruppo nessun prodotto è vendibile (visibile e con prezzo banco): in quel caso il menu non è emettibile.
3. Proposta iniziale: l'ultima scelta salvata nel telefono (`localStorage`, per struttura) se è ancora valida; altrimenti, menu per menu, il prodotto **più economico di ogni gruppo** purché il totale non superi l'importo.
4. Una scelta è valida se ha **un prodotto per ogni gruppo** e la **somma dei prezzi banco ≤ importo del menu** (tolleranza 1e-9).
5. Il foglio «Colazione per i nuovi QR»: pastiglie dei menu, un menu a tendina per gruppo (nome + prezzo banco), totale «X / importo», avviso rosso se supera, bottone «Usa questa colazione» attivo solo se valida. Si salva solo nel telefono.
6. Il server ricontrolla tutto all'emissione (sezione 7). Il backend ha anche `POST /api/colazioni/menu-colazione/proposte` (tutte le combinazioni con totale ≤ importo, ordinate dal totale più alto, massimo 200; importi ammessi 4, 5, 6, 7, 12) ma **la pagina non lo usa** [codice].
**Azioni.** «Cambia» → foglio; «Usa questa colazione».
**Casi limite (importante).**
- **Nel vecchio non esiste nessuna schermata per scegliere i prodotti di ogni menu.** La funzione `bb_tit_menu_colazione_salva` esiste ma `index.html` non la chiama [codice]. Nel database `bb_menu_colazione_prodotti` ha **0 righe** [dati]: quindi nessun menu ha gruppi, e l'albergatore vede «Il bar non ha ancora attivato i menu colazione (4, 5, 6, 7 o 12 €)». I QR OSPITE nel vecchio non si sono mai potuti emettere dalla pagina.
- Gruppi liberi: il nome del gruppo (per esempio «cibo», «bevanda») lo decide chi chiama la funzione; massimo 30 caratteri, minuscolo; massimo 200 prodotti per menu.
**Numeri reali.** 5 menu attivi, 0 prodotti collegati; 204 prodotti del Menu hanno prezzo banco tra 0,30 e 20,00 € [dati].
**Nel nuovo.** **Parziale**: scheda **Offerte** (0103, `bb_offerte_prodotti`) con i ruoli fissi **principale** e **bevanda** invece di gruppi liberi; stessa regola (prezzo banco, somma ≤ importo). Manca la proposta automatica «ultima scelta del telefono / più economico» [non verificato]. Il nuovo ha in più l'importo configurabile (`bb_offerte`, fino a 8 importi interi ≤ 100 €).

---

## 7. Albergatore · Camere e creazione dei QR OSPITE

**Scopo.** Creare in un colpo solo i QR di una camera: ospiti × giorni, uno per colazione.
**Dati scritti.** `bb_qr_ospite` tramite `bb_alb_ospite_emetti_camera` che chiama `bb_alb_ospite_emetti` (che chiama `bb_alb_ospite_emetti_prima_07_11`) [codice].
**Logica passo per passo** [codice]:
1. La pagina mostra una scheda per camera dell'elenco (`bb_camere`) con «N QR da usare» (quanti validi per quel nome) e il bottone grande «Colazioni: N ospiti × G gg». In fondo «+ Camera non in elenco» (nome libero, massimo 80 caratteri).
2. Il foglio mostra Ospiti (1-10, valore iniziale = ospiti della camera) e Giorni (1-30; ricorda l'ultimo valore per camera), la colazione scelta con «Cambia», il totale **«N colazioni · X € al banco»** e «Credito libero dopo».
3. Anteprima di totale: `Σ prezzo banco dei prodotti scelti × ospiti × giorni` (calcolato in centesimi).
4. Se totale > credito libero: avviso «**Mancano X €**» con il bottone «Ricarica T €» (T = primo taglio ≥ mancante, altrimenti l'ultimo taglio) e la frase «Nessun QR creato. Dopo la ricarica riprendi da qui: i dati restano». Il bottone «Crea» è disabilitato.
5. «Crea N QR» chiama `bb_alb_ospite_emetti_camera(sid, p, pcamera, pospiti, pgiorni, pmenu, pprodotti, pidempotenza)`:
   - ospiti 1-10 e giorni 1-30; **N = ospiti × giorni ≤ 60** («Al massimo 60 QR per volta»);
   - `pidempotenza` 8-70 caratteri; la chiave di ogni QR è `pidempotenza:<n>` (n da 1 a N);
   - struttura attiva; se sono già presenti alcuni ma non tutti i QR della serie, oppure ne esiste uno in più → «Richiesta già usata con dati diversi»;
   - **ripetizione**: se tutti N esistono, restituisce gli stessi QR con `ripetuto = true`, senza nuovi impegni;
   - per ogni QR `bb_alb_ospite_emetti` verifica: struttura attiva; chiave già usata con camera o menu diversi → errore; **menu attivo**; `pprodotti` è una lista non vuota senza ripetizioni; ogni prodotto appartiene al menu, è visibile e ha prezzo banco > 0; **un solo prodotto per ogni gruppo** del menu e tanti prodotti quanti sono i gruppi; **somma dei prezzi banco ≤ importo del menu**;
   - crea il QR con `id` = 32 esadecimali maiuscoli (16 byte casuali), `camera` (1-80 caratteri), `menu_importo`, `scelta` (JSON con prodotto, gruppo e prezzo banco **fotografati** in quel momento), **`valore` = somma dei prezzi banco scelti** (non l'importo del menu), stato `valido`;
   - prima di creare ricalcola `bb_impegni_regola` (applica eventuali scadenze asporto) e controlla `valore ≤ credito libero` (a ogni QR, tenendo conto dei QR già creati nella serie); se non basta: errore interno `PBB04` → **annulla l'intera serie** (blocco con savepoint) e risponde `{ok:false, codice:'credito_insufficiente', qr_previsti, totale, disponibile, mancano = max(totale − disponibile, 0,01)}`;
   - successo: `{ok:true, ripetuto:false, qr_creati, totale, disponibile_prima, disponibile_dopo, qr:[...]}`.
6. **Nessun addebito**: il credito resta nel borsellino ma diventa «impegnato» (riduce il credito libero). Si scala alla lettura del banco (sezione 23).
7. La richiesta (chiave + dati) si salva in `localStorage` finché il server non dà un esito **certo** (successo o rifiuto di merito). Sessione scaduta (401/403), rete o errore 5xx **non cancellano** la richiesta: «Riprova lo stesso invio: non crea doppioni». Dopo la ricarica «Riprendi».
8. Esito: «N QR pronti», «Creati N QR OSPITE per X € al banco. Nessun addebito ora», «Condividi» (un solo messaggio con un link per ogni colazione: `<bar>: N QR, uno per ogni colazione. Mostrate un QR al bar per ogni colazione` + elenco di link `#/ospite/<id>`; usa la condivisione del telefono o copia negli appunti) e «Stampa» (griglia di schede con titolo struttura, camera, «QR OSPITE · scelta», QR, codice).
**Azioni.** Passi, «Cambia», «Ricarica T €», «Crea N QR», «Condividi», «Stampa», «Cambia i dati della richiesta».
**Stati e valori.** QR: `valido`, `consegnato`, `annullato`. Il QR OSPITE è stampato con scritta «OSPITE» al centro e bordo verde `#1b7a43`; il QR ASPORTO con «ASPORTO» arancione `#c2410c`; correzione errori livello H.
**Casi limite.** Il servizio al tavolo (supplemento) **non** si applica ai QR OSPITE: `bb_camere.servizio_tavolo` e `bb_supplemento_tavolo()` sono usati solo dai soggiorni vecchi spenti [codice]. Nessuna scadenza sui QR [codice].
**Numeri reali.** 0 QR emessi [dati]. Camere: «Hotel enzo» 5 (Suite Vesuvio 2 posti, Suite Capri 2, Suite Procida 3, Camera 101 2, Camera 102 2); «PROVA 1» 6 camere da 2 [dati].
**Nel nuovo.** **Presente** (0103, 0107 `bb_alb_emetti`, 0571 `bb_alb_emetti_servizio`): ospiti × giorni, massimo 60, chiave di idempotenza, tutto o niente, «mancano X €». **Differenze importanti**:
- il nuovo impegna e **scala l'intero importo del menu** (`importo × persone`) più il supplemento, mentre il vecchio impegna e scala **la somma dei prezzi banco scelti** (che può essere minore dell'importo del menu). Da decidere/spiegare al titolare;
- il nuovo ha il **servizio al tavolo** (1,50 € a persona, scelta al momento della richiesta, 0571) che il vecchio non applicava ai QR OSPITE;
- il nuovo non ha limiti 1-10 ospiti / 1-30 giorni nel database (solo `numero` 1-60) [non verificato per l'interfaccia];
- manca il bottone «Ricarica T €» direttamente nel foglio e la conservazione della richiesta nel telefono dopo un errore di rete [non verificato];
- manca la scheda «Condividi tutto in un messaggio»: il nuovo condivide il link per singolo QR.

---

## 8. Albergatore · QR già emessi: condividi, QR, stampa, annulla, «consumato»

**Scopo.** Vedere, dare agli ospiti, stampare e annullare i QR creati.
**Dati letti.** `bb_alb_ospite_validi` (tutti i QR validi, senza limite) + `bb_alb_ospite_elenco` (ultimi 200 QR di ogni stato) [codice].
**Logica** [codice]:
1. I QR sono raggruppati per camera. Per ciascuna: etichetta «N da usare» o «tutti usati o annullati», «X consegnati al banco · Y annullati»; ordine: prima le camere con QR validi, poi per data più recente.
2. «Condividi» manda un messaggio unico con i link dei QR validi; «QR» apre un foglio con tutti i QR (validi + consegnati) con stato, codice, scelta e valore, e «Stampa i N QR da usare».
3. Stati mostrati: «Valido · da usare», «Consegnato al banco», «Consumato», «Annullato».
4. **«Annulla i non usati»**: conferma dentro la pagina («Gli ospiti non potranno più usarli. Non c'è nulla da rimborsare: questi QR non hanno addebitato niente»), poi `bb_alb_ospite_annulla_gruppo(pids)` a blocchi da **massimo 200 id**; per ogni QR: non trovato → conteggio; già annullato → conteggio; già letto → «già usati»; valido → annullato (`annullato_il = now`). Risposta con `annullati`, `gia_annullati`, `gia_usati`, `non_trovati`, `rimborso = 0`, nuovo `disponibile`. Se un blocco fallisce dice quanti sono stati annullati e lascia aperta la conferma.
5. Annullo singolo (`bb_alb_ospite_annulla`): un QR `consegnato` dà «QR già letto al banco: non annullabile»; già annullato → ok, `gia = true`.
6. **«Consumato»**: su un QR consegnato, l'albergatore (o l'ospite) conferma che la colazione è stata consumata (`bb_alb_ospite_consumato`: serve stato `consegnato`, scrive `consumato_il` una volta). Non cambia nulla nei conti: «consegnato» e «consumato» sono due fatti diversi.
**Casi limite.** Annullare un QR valido libera subito l'impegno (il credito libero risale), non ci sono movimenti. Un QR già letto non si annulla da qui; i rimborsi li decide il titolare a mano [codice].
**Numeri reali.** 0 [dati].
**Nel nuovo.** **Parziale**: elenco QR con stato, QR grande, link da condividere, annulla singolo (0100, 0284 lato titolare). **Mancano**: raggruppamento per camera con riepilogo, annulla di gruppo, stampa delle schede, passaggio «consumato», pagina per ospite che conferma il consumo.

---

## 9. Albergatore · Ordini prodotti (asporto) e QR ASPORTO

**Scopo.** L'albergatore ordina prodotti da ritirare al banco (per esempio dieci cornetti) per un giorno futuro; l'importo è bloccato e si paga alla consegna.
**Dati letti.** `bb_alb_prodotti` → `bb_menu_prodotti_struttura_json` (prodotti scelti per la struttura, con `prezzo = prezzo_banco` attuale del Menu e solo se `prezzo_banco > 0` e prodotto visibile); `POST /api/colazioni/ordini-prodotti/albergatore/elenco` (storico ordini + termini) [codice].
**Logica passo per passo** [codice]:
1. Il carrello usa le chiavi `menu:<id>` (o `interno:<id>`, `vandemoortele:<hash>`). Quantità 0-200 per riga.
2. **Termini di consegna** (costanti in `ordini_hotel.py`, non nelle Impostazioni):
   - si ordina **entro le 14:00 del giorno prima** della consegna (ora di Roma); `prima_consegna_possibile` = domani se adesso è prima delle 14:00, altrimenti dopodomani;
   - la data massima è **oggi + 30 giorni**;
   - l'orario di ritiro deve essere in elenco: **fasce** ogni mezz'ora **06:00-11:30** di default, oppure quelle scelte dal titolare (`ordini_fasce_ritiro`, formato `HH:MM`, massimo 24, nel database ordinate e senza doppioni);
   - l'orario di ritiro deve essere **prima delle 20:00** (chiusura, `CHIUSURA_BANCO`) del giorno di ritiro.
3. **Metodo di pagamento**: «Impegna credito dal borsellino» (disabilitato se il credito libero non basta) oppure «Paga in loco» (al bar, alla consegna).
4. Problemi che bloccano l'invio (testo rosso): prodotto non più disponibile, totale non disponibile, termini non disponibili, data fuori limiti, orario non valido, credito insufficiente.
5. Invio `POST /api/colazioni/ordini-prodotti/albergatore` con `sid`, `p`, `data_consegna`, `ora_ritiro`, `pagamento_metodo`, `righe` (massimo 100), `nota` (massimo 500), `idempotenza` (1-80 caratteri; il telefono la conserva finché non c'è esito certo). Il backend:
   - autentica con `bb_alb_stato`; **richiede `BB_ORDINI_COMANDI_V1_ENABLED=true`**, altrimenti 503 «Ordini temporaneamente sospesi per aggiornamento»;
   - se la richiesta è nuova controlla i termini e **ricarica il catalogo** della struttura dal database (i prezzi del browser non contano);
   - crea un **comando durevole** (`bb_asporto_<hash>`) con la fotografia di prodotti e prezzi; l'id ordine è `OH-` + 12 esadecimali maiuscoli; stesso `idempotenza` con dati diversi → 409 «Identificativo richiesta già usato con dati diversi»;
   - totale = `Σ prezzo (due decimali, arrotondato) × quantità`;
   - con borsellino: `bb_impegno_crea(psid, importo, riferimento, ritiro_il, scade_il)` con `ritiro_il` = giorno + ora ritiro (Roma) e **`scade_il` = giorno + 20:00 (Roma)**; errore «Saldo insufficiente: servono X €, disponibili Y €» se il credito libero non basta; stesso riferimento con importo uguale → risposta `gia = true` senza doppio impegno;
   - salva l'ordine con stato `ricevuto`, pagamento `impegnato` (borsellino) o `da_incassare` (in loco), `impegno` vero/falso, audit; ogni riga conserva nome, prezzo, allergeni e **tracciabilità**: prodotto interno → ricetta e «produzione da registrare»; prodotto del Menu con riferimento a una ricetta Lotti → stessa cosa; prodotto segnato «Acquaviva» → lotto fornitore **associato in automatico** alla fattura Acquaviva in uso (prima in entrata, prima in uscita) con numero lotto; Vandemoortele → fatture trovate con identità esatta;
   - dopo il salvataggio parte in background l'**avviso al bar**: Telegram **non silenzioso** (struttura, id ordine, data e ora, righe con importo, totale, «PAGATO dal borsellino» o «DA INCASSARE in loco», nota) e **email** all'indirizzo `bar_email` (o all'account di posta dell'azienda); se un canale fallisce l'ordine resta valido e l'altro parte lo stesso.
6. L'esito mostra «Ordine OH-... inviato al bar», giorno e ora, stato del pagamento; poi aggiorna il saldo.
7. **Storico «I tuoi ordini prodotti»**: per ogni ordine id, data e ora, stato, pagamento, righe con allergeni e lotti, nota e, se impegnato, il riquadro **QR ASPORTO** (QR a colori «ASPORTO», scadenza «scade alle HH:MM», esito di consegna: consegnato X €, tornati Y €, pagati al banco Z €).
8. **Testi dei pagamenti** (`apPagamento`): «Credito impegnato · addebito alla consegna o alla scadenza», «Addebitato dal borsellino», «Da pagare in loco alla consegna», «Ordine annullato · credito liberato».
9. **Annulla ordine** (fino a 1 ora prima del ritiro): conferma nella pagina, `POST .../albergatore/annulla`: l'ordine deve essere dell'albergatore; già annullato → lo restituisce; stato chiuso (consegnato, annullato, scaduto) → «L'ordine non è più annullabile»; **adesso ≤ ritiro − 1 ora**, altrimenti «Non è più possibile annullare: servono almeno 1 ora prima del ritiro»; un ordine pagato all'ordine (vecchio, senza impegno) non si annulla: «contatta il bar»; con impegno chiama `bb_impegno_libera` (`pforza=false`: stesso controllo di 1 ora nel database) → stato `liberato`; l'ordine passa ad `annullato`.
10. **«Consumato»**: su un ordine consegnato.
**Consegna al banco (lato titolare/banco)** — sezione 17: consegna per quantità, rimborso della differenza, pezzi in più pagati al banco.
**Scadenza del QR asporto (pagamento del non ritirato)** [codice] — `bb_impegni_regola(psid)`:
- impegni `impegnato` con `scade_il <= now()` → movimento `prenotazione` di −importo (nota «Asporto non ritirato <riferimento>», chiave `bb-asporto-scaduto:<rif>`), impegno `scaduto` (`addebitato = importo`, `liberato = 0`), **avviso** «Ordine non ritirato: il QR è scaduto e l'importo preparato è stato addebitato»;
- impegni con `ritiro_il <= now()` e non ancora sollecitati → avviso «Ordine da ritirare al banco: se non viene ritirato entro la chiusura l'importo verrà addebitato» (una volta sola: `sollecitato_il`).
- **Nel database vivo la regola è «pigra»**: la funzione viene eseguita ogni volta che qualcuno tocca il borsellino della struttura (`bb_alb_portafoglio`, `bb_alb_avvisi`, creazione, consegna, annullo, lettura QR, emissione QR); il lavoro periodico di scadenza è chiuso (vedi quadro generale, punto 3) [codice].
**Stati e valori.** Ordine: `ricevuto`, `confermato`, `in_preparazione`, `pronto`, `consegnato`, `annullato`, `scaduto`. Pagamento: `da_incassare`, `incassato`, `impegnato`, `addebitato` (`liberato` compare nei testi ma non è ammesso dal servizio). Impegno (`bb_impegni.stato`): `impegnato`, `addebitato`, `liberato`, `scaduto`.
**Casi limite.** Il prezzo mostrato e addebitato è il **prezzo banco del Menu** (anche se per struttura si può salvare un prezzo diverso: `bb_tit_menu_prodotti_salva` forza `prezzo = prezzo_banco`). Una struttura disattivata non può impegnare. `bb_impegno_crea` non accetta importi ≤ 0. Il codice scrive «20:00» ma la regola decisa dal titolare per il nuovo è **12:00** (`bb_asporto_ritiro_entro`).
**Numeri reali.** 0 ordini, 0 impegni [dati]; impostazioni `ordini_fasce_ritiro` e `ordini_limite_ora` vuote [dati].
**Nel nuovo.** **Parziale** (0107, 0108, 0284):
- presente: ordine con giorno e ora, impegno sul credito, addebito alla consegna sul consegnato, consegna parziale con avviso (saldo prima e dopo), annullo fino a 1 ora prima (`bb_asporto_annullo_ore`), scadenza (non ritirato si addebita) con **ritiro entro le 12:00**, QR «BBA:<codice>» mostrato nell'area dell'albergatore, annullo del titolare;
- **mancano**: pagamento «in loco»; termine «entro le 14:00 del giorno prima» e massimo 30 giorni; fasce di ritiro configurabili (il nuovo ha una tendina di orari); stati dell'ordine (ricevuto → pronto) e sua gestione; **consegna in più** (pezzo extra pagato al banco): il nuovo la rifiuta («quantità consegnata non valida»); passaggio «consumato»; sollecito «ordine da ritirare» prima della scadenza; avviso Telegram + email al bar (promemoria 52, aperto); tracciabilità dei lotti e collegamento alla fattura Acquaviva; scelta dei prodotti per struttura (il nuovo mostra tutti i prodotti col flag B&B); idempotenza con comando durevole (il nuovo ha la chiave unica per struttura).

---

## 10. Albergatore · Camere (editor, `#/albergatore/camere`)

**Scopo.** Tenere l'elenco camere della struttura.
**Dati scritti.** `bb_alb_camere_salva` → `bb_camere_set(sid, camere)` [codice].
**Logica** [codice]:
1. Righe: nome (massimo 40), ospiti 1-10 (pulsanti − e +), servizio **Banco** o **Tavolo** (alternativi; il tavolo aggiunge il supplemento a persona per colazione, ma solo ai soggiorni vecchi).
2. «Crea più camere insieme»: prefisso (per esempio «Camera»), dal numero, quante (massimo 100), ospiti (1-10, default 2).
3. «Salva camere»: la funzione **cancella tutte le camere della struttura e le reinserisce** nell'ordine mostrato; ignora i nomi vuoti; massimo **150** camere; ospiti forzati tra 1 e 10 (default 2).
**Casi limite.** Chi apre il foglio di creazione QR vede le camere salvate; senza camere compare «Aggiungi le camere». Il titolare ha lo stesso editor nella scheda della struttura (`bb_tit_camere_salva`).
**Numeri reali.** 11 camere in 2 strutture [dati].
**Nel nuovo.** **Parziale** (0280): le camere le gestisce il **titolare** (scheda Camere, una camera si disattiva, non si cancella); l'albergatore le usa come suggerimento (`bb_alb_camere`) e può scrivere un nome libero. Manca il «servizio abituale banco/tavolo» per camera (nel nuovo si sceglie a ogni richiesta, 0571) e la creazione in serie lato albergatore.

---

## 11. Albergatore · Profilo

**Scopo.** Benvenuto e immagine dell'hotel, dati per la fattura, sicurezza, link di accesso.
**Logica** [codice]:
1. **Benvenuto e immagine** (`bb_alb_profilo_salva`): messaggio fino a 200 caratteri; immagine caricata dal telefono, ritagliata nel browser a **1200 × 400 (3:1)** con cursori orizzontale e verticale, compressa JPEG (qualità da 0,8 a 0,3 finché la stringa è ≤ 420.000 caratteri; sopra 440.000 si rifiuta); il database accetta solo `data:image/(jpeg|png|webp);base64` fino a 450.000 caratteri. Indirizzo (150) e telefono (30). Appare in alto sulla pagina dell'albergatore e dell'ospite.
2. **Fattura delle ricariche** (`bb_alb_fiscali_salva`): senza dati l'albergatore riceve lo scontrino fiscale; «Voglio la fattura» mostra il modulo. Regole: ragione sociale obbligatoria (massimo 100); **P.IVA di 11 cifre oppure codice fiscale** (16 caratteri o 11 cifre); indirizzo e comune obbligatori; **CAP 5 cifre**; provincia 2 lettere; codice destinatario di 7 caratteri alfanumerici (vuoto = `0000000`); PEC con formato valido. «Completi» = ragione sociale + (P.IVA o CF) + indirizzo + CAP + comune + provincia.
3. **Sicurezza**: «Cambia PIN» (`bb_alb_pin_cambia`: PIN attuale corretto, nuovo di 4-20 caratteri; sbagliando il vecchio conta nei 5 errori; cambiato il PIN si chiudono le altre sessioni); «Crea un nuovo codice di recupero» (chiede il PIN, `bb_alb_recupero_nuovo`, il vecchio smette di valere).
4. **Il tuo link di accesso**: QR e «Copia link» del link personale.
**Numeri reali.** «PROVA 1» ha i dati fiscali, «Hotel enzo» no [dati].
**Nel nuovo.** **Mancante** per l'albergatore: benvenuto, immagine, dati fattura, cambio PIN, codice di recupero. Il **titolare** modifica anagrafica, codice destinatario e PEC (0102, 0282). «Profilo / aiuto» non si porta (decisione 17/11/2026).

---

## 12. Albergatore · Pacchetti da 4 € e soggiorni vecchi (sola lettura)

**Scopo.** Far vedere cosa è già stato pagato con i percorsi vecchi.
**Logica** [codice]:
- **Soggiorni già pagati**: elenco dei buoni di `bb_vouchers` senza pacchetto, con stato (Annullata, Ritirata, Scaduta, Programmata, In corso: calcolato da `annullato`, `usate >= qta`, `data_fine < oggi`, `data > oggi`), periodo, ritirate N/M e pulsante «QR» (apre il QR `#/ospite/<id>`). Per annullare si contatta il bar.
- **Pacchetti** (`bb_pacchetti`, offerta «Colazione B&B €4», tabelle di sezione 16/21): conteggi Acquistate / Consumate / Da consumare dai buoni `bb_vouchers`.
- Percorso spento dal 07/11/2026: l'albergatore non compra più pacchetti; «Il pacchetto da 4 € è il menu da 4 € dei QR colazione».
**Numeri reali.** 0 buoni, 0 pacchetti [dati].
**Nel nuovo.** **Non si porta** (decisione 07/11/2026).

---

## 13. Albergatore · Avvisi

**Scopo.** Notifiche dell'asporto (e vecchie recensioni).
**Dati letti.** `bb_alb_avvisi` (ultimi 50, ordinati dal più recente; esegue prima `bb_impegni_regola`), `bb_avvisi_albergatore` con chiave unica per evitare doppi avvisi [codice].
**Tipi** (vincolo): `asporto_rimborso`, `asporto_non_ritirato`, `asporto_scaduto` [codice]. I testi `recensione_completata` e `recensione_click` esistono nell'interfaccia ma la tabella non li ammette.
**Testi**:
- «Consegna parziale OH-...: tornano X € nel borsellino (saldo precedente Y €, saldo nuovo Z €)»;
- «Ordine OH-... da ritirare al banco: se non viene ritirato entro la chiusura l'importo (X €) verrà addebitato»;
- «Ordine OH-... non ritirato: QR scaduto, addebitati X €».
**Azioni.** «Segna letti» (`bb_alb_avvisi_letti`).
**Numeri reali.** 0 avvisi [dati].
**Nel nuovo.** **Presente** (`bb_notifiche`, «Ho letto», 0107). Testi simili; manca l'avviso «ordine da ritirare».

---

## 14. Ospite · pagina del QR OSPITE (`#/ospite/<id>`)

**Scopo.** L'ospite apre il link e mostra il QR al banco.
**Dati letti.** `bb_ospite(vid)` poi, se non è un soggiorno, `bb_ospite_qr(pid)` → `bb_qr_ospite_json` [codice].
**Logica** [codice]:
1. Il codice è cercato in ordine: pacchetto/soggiorno (`bb_ospite`), poi QR OSPITE. Il QR stampato contiene il **link completo** della pagina (`.../#/ospite/<id>`): il banco ne estrae il codice.
2. La pagina mostra: camera, struttura e bar; stato «QR valido per una sola colazione, senza scadenza», «Colazione consegnata dal bar», «Colazione consumata», «QR annullato dall'albergo»; l'elenco dei prodotti scelti (solo nomi); il QR con scritta OSPITE; il codice in grande; «Mostra questo QR al bancone» con indirizzo e orari.
3. Pulsante **«Ho consumato la colazione»** solo se il QR è `consegnato` e non ancora consumato (`bb_ospite_qr_consumato`: non cambia i conti); «Aggiorna stato».
4. Limite di richieste per indirizzo IP (`bb_limite_ospite`): chiave `ospite:<ip>`, **60 richieste in 10 minuti → blocco di 15 minuti** («Troppe richieste: riprova tra N minuti»).
**Casi limite.** La risposta della funzione contiene anche `valore` e `menu_importo` (e i prezzi banco dentro `scelta`): la pagina non li mostra, ma sono visibili a chi conosce il codice [codice]. Il codice (32 esadecimali) è la sola chiave.
**Numeri reali.** 0 QR [dati].
**Nel nuovo.** **Presente** (`ospite.html`, 0281, `bb_ospite_apri`): stati valido/usato/annullato/non trovato, QR, scelta, servizio banco/tavolo, allergeni **solo se confermati**, link recensione dopo l'uso, **nessun prezzo né credito**. Mancano: «Ho consumato» (non esiste lo stato consegnato/consumato: il nuovo ha solo `usato`), contatti e mappa del bar, «Aggiorna stato» [non verificato].

---

## 15. Ospite · pagina del soggiorno vecchio, extra, allergie, carta, guida di Napoli

**Scopo.** Per i buoni dei soggiorni (non più creati dal 07/11/2026): mostrare QR e consentire richieste e extra.
**Dati letti/scritti.** `bb_ospite_json`, `bb_ospite_salva` → `bb_ospite_salva_giorno_v27` (tabelle `bb_vouchers`, `bb_voucher_giorni`), `bb_catalogo`, `bb_ospite_menu_salva` [codice].
**Logica** [codice]:
1. Intestazione con immagine/benvenuto della struttura; «Colazione inclusa · N ospiti × G giorni»; periodo; «ritirate X/Y»; banco o tavolo; QR e codice (16 esadecimali); mappa del bar; contatti; blocco «Recensioni e privacy».
2. **Navigatore dei giorni** ‹ › entro il periodo; ogni giorno ha le sue scelte.
3. **«Cambia un prodotto»**: per una voce del menu l'ospite può chiedere «Senza un ingrediente» (suggeriti gli ingredienti), «Versione senza glutine» (scelta tra le varianti di `bb_senza_glutine`, **si paga solo la differenza al bar**), «Altra richiesta» (massimo 120 caratteri), per tutti o per «Ospite N».
4. **«Allergie»**: elenco di allergeni e nota libera (massimo 500 caratteri). Testo: segnalazione per maggiore attenzione, non garantisce l'assenza di contaminazioni.
5. **Extra**: «Menu e prodotti extra» apre `/menu/carta/index.html?bb=<id>&giorno=<g>`; la carta usa `POST /api/colazioni/menu-ospite/catalogo` (solo i prodotti assegnati alla struttura, **ai prezzi concordati**, e solo giorni validi: nel periodo e non passati) e salva il carrello con `/api/colazioni/menu-ospite/ordine` → `bb_ospite_menu_salva` (massimo 40 righe, quantità 1-20; il giorno non deve essere già pagato). In alternativa il catalogo interno `bb_prodotti` (categorie «per gli ospiti», prezzo > 0).
6. «Invia al bar» salva richieste ed extra **per quel giorno**; non si modifica un giorno passato; per il giorno di oggi non si modifica se tutte le colazioni sono già state ritirate; gli extra già incassati non si toccano.
7. Sezioni accessorie: «Il tuo albergo» con indicazioni, **guida di Napoli** (linee ANM, biglietti, musei, infopoint con link a Maps e fonti ufficiali, «verificati il 01/10/2026»), **navi in porto oggi** e **scioperi dei trasporti** (sezione 31).
**Casi limite.** Ritiro di una colazione: massimo `ospiti` ritiri per giorno (altrimenti «Oggi le N colazioni di questa camera sono già state consegnate»).
**Numeri reali.** 0 buoni; catalogo `bb_prodotti` 439 righe; 8 varianti senza glutine da 1,50 a 5,00 € [dati].
**Nel nuovo.** **Non si porta** (decisione 07/11/2026: una scelta per acquisto, soggiorni spenti). Allergie per camera: promemoria 55 aperto. Navi e scioperi: non si portano.

---

## 16. Ospite · pagina del pacchetto da 4 €

**Scopo.** Pacchetto prepagato: QR monouso, scelta di formula, prodotto e bevanda.
**Logica** [codice] (`bb_pacchetto_offerta`, `bb_pacchetto_scelta_salva`, `bb_tit_pacchetto_consegna`):
- Offerta «Colazione B&B €4» fissa (codice `COLAZIONE_BB_4_20261015`): tre formule — Italiana classica (4 prodotti), Dolce napoletana (2), Colazione salata (3) — e 13 bevande (4 calde, 9 fredde). Elenco di 22 prodotti del Menu verificati: se uno manca → errore «Offerta colazione non disponibile».
- Regola: **un prodotto e una sola bevanda**; la parigina (id 153886) **solo con acqua da 33 cl** (id 153895).
- L'ospite o il bar scelgono; la consegna richiede la scelta fatta.
- Un buono pacchetto vale **una** colazione (`usate` 0 o 1), non scade (`data_fine = infinito`), non si annulla dal soggiorno.
- Pacchetto non ancora pagato: addebito di 4 € alla consegna e impegno di 4 € per buono non usato. Pacchetto pagato all'acquisto: nessun addebito.
**Numeri reali.** 0 pacchetti; struttura con offerta abilitata: 2 su 2 [dati].
**Nel nuovo.** **Non si porta**: sostituito dal menu da 4 € dei QR OSPITE.

---

## 17. QR ASPORTO: pagina del buono (`#/asporto/<id>`) e lettura al banco

**Scopo.** Il QR dell'ordine da ritirare e la sua consegna al banco.
**Logica** [codice] (`colazioni_asporto.py`):
1. **Pagina del buono** (`#/asporto/<id>`): con sessione albergatore mostra struttura, ritiro, righe ordinate e stato (`consumato` se confermato); senza sessione mostra solo il QR e la frase «Il QR scade alle 20:00 del giorno di ritiro». Con sessione titolare apre la **lettura al banco**.
2. **Lettura**: il banco può incollare il link (`#/asporto/<id>`) o il codice `OH-xxxx` nella pagina «Verifica e consegna»; il codice si estrae dall'ultimo pezzo dell'indirizzo (maiuscolo).
3. **Apertura** (`POST /asporto/apri`, titolare; `/asporto/apri-albergatore`, albergatore della stessa struttura): mostra struttura, data e ora di ritiro, stato, righe con quantità e prezzo, nessun saldo.
4. **Conferma consegna** (`POST /asporto/consegna`, solo titolare): per ogni riga il banco indica i pezzi consegnati (default = ordinati; 0-1000).
   - Righe sconosciute → «Prodotto non presente nell'ordine»; quantità negativa o non intera → «Quantità consegnata non valida».
   - Per riga: pagati = min(consegnati, ordinati); in più = max(consegnati − ordinati, 0). `importo_ordinato`, `importo_consegnato` (pagati × prezzo), `mancante` = ordinato − consegnato, **`da_pagare_al_banco`** = in più × prezzo (e, se l'ordine era «in loco», anche tutto il consegnato).
   - Ordine già `consegnato` con esito → lo restituisce uguale (**idempotente**, `ripetuta`). Ordine annullato o scaduto → errore («scaduto: importo già addebitato»).
   - Con impegno: `bb_impegno_consegna(psid, riferimento, importo)`: struttura bloccata, esegue `bb_impegni_regola`; impegno già `addebitato` → risposta uguale (se l'importo è diverso, 409 «Consegna già registrata per X euro»); `liberato` → «Ordine annullato»; `scaduto` → «QR scaduto: ordine non ritirato, importo già addebitato»; importo consegnato fuori da 0-importo impegnato → errore; crea il movimento `prenotazione` di −consegnato (chiave `bb-asporto:<rif>`), imposta `addebitato`, `liberato = importo − consegnato`, `saldo_prima/dopo`; se il rimborso è > 0 scrive l'avviso `asporto_rimborso` (saldo precedente, rimborso, saldo nuovo).
   - Ordine pagato all'ordine (senza impegno) con consegna parziale → «il rimborso lo decide il titolare».
   - Poi aggiorna l'ordine: stato `consegnato`, `consegna` (con righe e importi), pagamento `addebitato`, audit.
5. Esito mostrato: «Consegna registrata», righe «N× prodotto (ordinati, non consegnati, in più)», «Addebitato X su Y ordinati · tornano nel borsellino Z», e riquadro «Da pagare al banco: W (pezzi in più)».
**Esempio** (regola del titolare): 10 cornetti da 17 € totali, uno non consegnato → tornano 1,70 € [codice/regola].
**Numeri reali.** 0 ordini [dati].
**Nel nuovo.** **Parziale**: `banco.html` e scheda Banco leggono `BBA:<codice>` (`bb_banco_asporto_apri`, `bb_asporto_consegna`), consegna parziale con avviso. Mancano **consegna in più**, «ripetuta» idempotente con esito, e la pagina pubblica del buono (non serve: il QR sta nell'area dell'albergatore).

---

## 18. Recensioni: pagina ospite, invito, configurazione

**Scopo.** Portare gli ospiti a recensire su Google/Tripadvisor, con consensi separati.
**Logica** [codice]:
1. **Da un buono** (`bb_recensioni_voucher_apri`) o da un **link unico per struttura** (`#/recensioni/<token>/<fonte>` con fonte `qr`, `nfc`, `wifi`, `link`, `whatsapp`): apre una «visita» (`bb_recensioni_visite`, sessione valida 90 giorni; massimo **120 visite all'ora** per struttura).
2. L'ospite deve scegliere **due consensi separati e mai preselezionati**: geolocalizzazione e invito WhatsApp. Senza informativa pubblicata si può solo «Non acconsento / continua» (il database rifiuta comunque un sì).
3. Geolocalizzazione: salva coordinate; dice se «in sede» (distanza ≤ `bar_raggio_m`, default 300 m dal punto `bar_lat/bar_lon`) o «fuori sede» — solo informazione, nessun blocco.
4. WhatsApp: numero in formato internazionale (conservato cifrato nelle tabelle del buono); l'invito parte `recensioni_ritardo_minuti` dopo «Ho terminato la colazione» (default 180, massimo 10.080), **un solo messaggio**, nessun promozionale; revoca in ogni momento.
5. Fine: «Grazie» con pulsanti **Google** e **Tripadvisor** («Nessun premio o incentivo è associato alla recensione»); registra il clic.
6. Titolare: per struttura vede aperture, opt-in WhatsApp, inviti inviati, clic, in sede/fuori sede, ultime visite; può **stampare i QR** (QR, NFC, Wi-Fi) e **rigenerare il link** (quelli stampati smettono di funzionare); la configurazione (URL Google, Tripadvisor, informativa, versione informativa, ritardo) è unica per tutte le strutture.
7. Disattivando una struttura il link recensioni si spegne.
**Automatismi.** L'invio degli inviti WhatsApp usa le funzioni `bb_recensioni_inviti_prendi` / `bb_recensioni_claim_runtime` con massimo 5 tentativi; il lavoro che le chiama non risulta tra quelli attivi [non verificato].
**Numeri reali.** 2 link recensioni, 0 visite, 0 consensi, 0 inviti [dati]; URL Google e Tripadvisor impostati; ritardo 180 minuti [dati].
**Nel nuovo.** **Parziale**: solo il link «Scrivi una recensione» dopo l'uso (`bb_recensioni_link`, 0282). Consensi, geolocalizzazione e inviti WhatsApp **non portati** (promemoria 56).

---

## 19. Titolare · accesso

**Scopo.** Il titolare entra con la sessione del gestionale.
**Logica** [codice]: `POST /api/colazioni/accesso` (solo amministratore, con il PIN amministratore e l'eventuale secondo fattore): il backend chiama `bb_tit_sessione_apri(12)` con la chiave di runtime e restituisce un token valido **12 ore** (non scorrevole: `bb_sessione_ok` controlla solo `scade > now()`). 401 → rimanda al login del gestionale con `?next=`; 403 → «riservata all'amministratore». «Esci» chiude la sessione e fa il logout del gestionale. Barra «SEI NELL'AREA BAR CERALDI» quando si gestisce una struttura. Il menu a cassetto `navigation.js` raggruppa le sezioni in «Colazioni e consegne», «Hotel e forniture», «Fatture e configurazione» più i moduli del gestionale.
**Nel nuovo.** **Presente**: schede 19-21 dentro il gestionale, funzioni controllate da `ammesso()`.

---

## 20. Titolare · Riepilogo (`#/titolare/cruscotto`)

**Scopo.** Colpo d'occhio e avvisi.
**Dati letti.** `bb_tit_stato` (+ `borsellino` per struttura), `bb_tit_richieste_pin`, `bb_tit_fatture`, `/api/colazioni/ordini-prodotti` [codice].
**Logica** [codice]:
1. Avvisi in alto: **ordini prodotti da lavorare** (stato diverso da consegnato e annullato) e **«da incassare»** (somma dei totali con pagamento ≠ `incassato`, compresi quelli già impegnati sul borsellino); **fatture da emettere** (stato `da_emettere`, non di prova) con importo; **richieste di recupero PIN** con «Invia nuovo link» (rigenera l'invito e chiude la richiesta) e «Ignora»; **ricariche da confermare** (movimenti non confermati senza SumUp) con «Incassata»; colazioni di oggi con richieste o extra.
2. Conteggio pacchetti (Acquistate, Consumate, Da consumare).
3. «Colazioni prenotate per soggiorno»: da preparare oggi, consegnate oggi, consegnato del mese, borselli totali (somma dei saldi), grafico dei prossimi 7 giorni, «Strutture del mese» (le 5 con più consegnato), **navi di oggi** e **scioperi dei prossimi 14 giorni**. **Tutti questi numeri leggono solo i buoni dei soggiorni vecchi (`bb_vouchers`): i QR OSPITE e gli ordini asporto non vi compaiono** [codice].
**Azioni.** «Apri» (ordini/fatture), «Incassata», «Invia nuovo link», «Vai alla produzione di oggi».
**Numeri reali.** Tutto a zero [dati].
**Nel nuovo.** **Parziale**: schede Strutture, Ricariche (con pagamenti da assegnare), Incassi mensili (`bb_riepilogo_mensile`), Ordini del giorno. Mancano gli avvisi delle richieste PIN e delle fatture; nessun grafico dei 7 giorni (regola: niente calendario di produzione).

---

## 21. Titolare · Pacchetti da 4 €

**Scopo.** Il bar crea pacchetti per una struttura e ne distribuisce i QR.
**Logica** [codice]: scelta della struttura, interruttore «Abilita/Disabilita questa offerta» (`bb_tit_pacchetto_abilita`: blocca solo i nuovi acquisti, i QR già venduti restano validi), quantità 1-1000, costo = qta × 4 €, confronto col credito libero, «Acquista e genera i QR» (`bb_tit_pacchetto_crea` → `bb_pacchetto_acquista`: struttura attiva, offerta attiva, **credito libero ≥ qta × 4**, idempotenza 8-80 caratteri, crea un buono `bb_vouchers` per ciascuna colazione con QR di 32 esadecimali); richiesta salvata nel browser per ripetere senza doppioni; elenco pacchetti con contatori e QR a pagine da 50 (massimo 100) con «Stampa tutti i QR da consumare» e «Scarica elenco completo e link» (CSV).
**Casi limite.** Il pacchetto creato dal titolare **non è pagato all'acquisto**: impegna 4 € per buono non usato e addebita alla consegna.
**Nel nuovo.** **Non si porta.**

---

## 22. Titolare · Produzione colazioni

**Scopo.** Cosa preparare in un giorno.
**Logica** [codice]: scelta del giorno (Oggi, Domani, Dopodomani, data); per ogni colazione della giornata (raggruppata per nome e prezzo) mostra il totale da preparare (`ospiti` per giorno), quanti già ritirati, la composizione, gli hotel con quantità; sezione **Extra da preparare** (somma per prodotto), **Richieste degli ospiti** (allergie in rosso, note, modifiche, extra con totale e «da incassare»); «Stampa». Riguarda **solo i buoni dei soggiorni** (`bb_vouchers` senza pacchetto), non i QR OSPITE né l'asporto.
**Numeri reali.** Vuota [dati].
**Nel nuovo.** **Parziale** (scheda «Ordini del giorno»: asporto del giorno con totali da preparare, QR ospite da usare per struttura). Nessun calendario di produzione (regola del titolare).

---

## 23. Titolare · Verifica e consegna buoni QR (scanner)

**Scopo.** Il banco legge un QR e consegna.
**Logica** [codice] (`pScan`, `doScan`):
1. Campo «Codice voucher» (Invio per verificare) e «Scansiona con fotocamera» (usa `BarcodeDetector` del browser; se non c'è, si digita il codice). Il QR può contenere il link completo: si estrae il codice.
2. Ordine di riconoscimento: **asporto** (link `#/asporto/<id>` o `OH-...`) → lettura asporto (sezione 17); **pacchetto** (`bb_tit_pacchetto_voucher`); **QR OSPITE** (`bb_tit_ospite_apri`, sola lettura); **soggiorno** (cerca in `bb_tit_stato`).
3. **QR OSPITE**: mostra struttura, camera, id, scelta, menu, «credito da scalare X €», stato; «Questa apertura non ha scalato nulla». Bottone «Consegna la colazione e scala il credito» con una **chiave di idempotenza nata alla lettura** (`bb_tit_ospite_leggi(p, pid, pidempotenza)`):
   - non trovato → «Codice non trovato»; `annullato` → «QR annullato dall'albergatore: non consegnare»; già `consegnato` → se la chiave è la stessa «Colazione già consegnata con questa lettura: nessun nuovo addebito» (esito ok, ripetuta), altrimenti «QR già utilizzato: nessuna colazione scalata»;
   - se valido: struttura bloccata, esegue `bb_impegni_regola`, calcola `disp = credito libero + valore` (il QR è già nell'impegnato, non si conta due volte); struttura disattivata → «Struttura non attiva»; `disp < valore` → «Credito insufficiente del B&B»; altrimenti movimento `prenotazione` di **−valore** (nota «Colazione ospite camera X · QR id», chiave `bb-ospite:<id>`), QR `consegnato` con `letto_il`; esito «Colazione consegnata: credito scalato»;
   - sotto: «Da preparare: scelta».
4. **Soggiorno vecchio**: «Verifica buono soggiorno» → «Conferma il ritiro di una colazione del soggiorno» (`bb_tit_riscatta`): blocca annullato, esaurito, scaduto (`data_fine`), non ancora valido (`data`), e oltre `ospiti` ritiri per giorno; scrive `usate + 1` e l'istante in `riscatti`; mostra richieste ed extra del giorno con «Incassato X di extra di oggi» (`bb_tit_extra_incassato`).
5. **Pacchetto**: richiede formula, prodotto e bevanda; consegna e scala 1 colazione (se non ancora pagato, addebita 4 €).
**Casi limite.** Il banco usa **la sessione del titolare** (amministratore): nel vecchio non c'è un PIN del banco separato [codice].
**Numeri reali.** 0 letture [dati].
**Nel nuovo.** **Presente e migliorato**: `banco.html` con **PIN del banco** (6 cifre, sessione 10 ore, 5 errori = 15 minuti) e scheda Banco; `bb_voucher_consuma` consuma una sola volta, scala `importo + supplemento` (differenza di formula, sezione 31); ultime 30 letture. Manca la ripetizione idempotente con chiave e la distinzione consegnato/consumato.

---

## 24. Titolare · Prenotazioni colazioni per soggiorno (`#/titolare/ordini`)

**Scopo.** Elenco di tutti i buoni dei soggiorni.
**Logica** [codice]: filtri struttura, stato (Da ritirare, Programmata, Ritirata, Scaduta, Annullata), date dal/al, ricerca per ospite, camera o codice; tabella con periodo, struttura, camera/ospite, colazione, ritirate, stato, note (⚠️ richieste, 🛒 extra), codice; paginazione di 100; «Stampa QR della prenotazione», **«Annulla prenotazione colazioni»** (`bb_tit_annulla`: motivo obbligatorio scelto tra «No-show», «Errore di prenotazione» o testo libero; le colazioni non ritirate **tornano nel borsellino**: movimento `rimborso` = `(qta − usate) × fascia`; già annullato → errore; nulla da rimborsare se tutte ritirate); CSV; stampa a gruppi di 60 QR.
**Numeri reali.** Vuota [dati].
**Nel nuovo.** **Non si porta** (soggiorni spenti). L'annullo del titolare dei nuovi QR e ordini asporto c'è (`bb_tit_voucher_annulla`, `bb_tit_asporto_annulla`, 0284), senza rimborso automatico.

---

## 25. Titolare · Ordini prodotti degli hotel (`#/titolare/forniture`)

**Scopo.** Lavorare gli ordini asporto.
**Dati.** `GET /api/colazioni/ordini-prodotti` (ultimi 300) [codice].
**Logica** [codice]: due numeri (da lavorare, da incassare); per ogni ordine: struttura, id, data e ora di ritiro, stato, metodo, totale, righe con allergeni e tracciabilità (ricetta, lotto), nota; **tendina di stato** (Ricevuto → Confermato → In preparazione → Pronto → Consegnato → Annullato); **«Segna incassato»** (pagamento `incassato`/`da_incassare`); «Apri in Lotti».
- `PATCH /ordini-prodotti/<id>` richiede il gate degli ordini; per un ordine con impegno non si può mettere a mano `consegnato`, `scaduto` o `annullato` salvo l'annullo (che prima libera l'impegno con `pforza=true`, **anche dopo il termine di 1 ora**) e non si cambia a mano il pagamento a `incassato/addebitato/impegnato`; per un ordine pagato all'ordine con borsellino l'annullo fa un rimborso tracciato.
**Numeri reali.** 0 ordini [dati].
**Nel nuovo.** **Parziale** (scheda «Ordini del giorno», annullo titolare 0284). Mancano gli stati di lavorazione, «Segna incassato», il legame con Lotti, il rimborso dei vecchi ordini.

---

## 26. Titolare · Strutture

**Scopo.** Gestire gli alberghi.
**Logica** [codice]:
1. **Elenco**: per struttura nome, indirizzo, numero ordini, credito libero (`borsellino.disponibile`); etichette DEMO, «disattivata», «in attesa di attivazione»; «Condividi con l'albergatore», «Inviti recensione».
2. **«+ Invita nuovo B&B»** (`bb_tit_invita`): nome (obbligatorio, massimo 80), telefono, email, indirizzo; sceglie le colazioni da offrire (vecchie, facoltative); crea struttura con `accesso` e `invito_token`; vai alla pagina invito.
3. **Pagina invito**: «Condividi» (messaggio da `msg_invito` con `{bar}`, `{hotel}`, `{link}`; condivisione del telefono o copia), QR del link, «Genera un nuovo invito» (conferma: il vecchio link smette di funzionare; toglie anche la disattivazione).
4. **Scheda struttura**: credito libero con riga «Saldo X · riservato ai QR e all'asporto Y»; ordini; consegnato; azioni «+ Registra ricarica» (importo in euro → `bb_tit_ricarica_manuale`, movimento `ricarica` subito confermato), «Pacchetti e QR da €4», «Modifica dati» (nome, indirizzo), «Prodotti e prezzi», «Inviti recensione», «Disattiva struttura»; **Telefoni collegati** (`bb_tit_dispositivi`: elenco sessioni aperte con nome dispositivo, «ricordato» e ultimo uso; «Scollega tutti i telefoni» → `bb_tit_dispositivi_scollega`: chiude le sessioni, l'albergatore rimette il PIN); camere (editor); colazioni offerte; accesso con QR e «Stampa QR» del link; movimenti; colazioni.
5. **Disattivazione** (`bb_tit_struttura_disattiva`): motivo obbligatorio (scelta tra «Collaborazione terminata», «Struttura chiusa», «Richiesta dell'albergatore» o testo) e conferma; azzera PIN, codice di recupero, invito; chiude le sessioni; spegne il link recensioni; chiude le richieste di aiuto. **Borsellino e storico restano.** Si riattiva con un nuovo invito. Una struttura disattivata non può creare QR, impegni, ricariche, né il banco leggere QR.
6. **Telefoni, PIN**: il titolare non imposta il PIN: lo sceglie l'albergatore.
**Numeri reali.** 2 strutture (nessuna disattivata, nessuna di prova) [dati].
**Nel nuovo.** **Presente** per crea, rinomina, anagrafica, invito, camere, ricarica manuale (con contanti e bonifico), telefoni (0284). **Mancano**: disattiva struttura (promemoria 54), inviti recensione, stampa QR di accesso, modello di messaggio di invito `msg_invito`, elenco movimenti/colazioni nella scheda.

---

## 27. Titolare · Prodotti ordinabili dall'hotel (`#/titolare/prodotti/<id>`)

**Scopo.** Scegliere per ogni hotel quali prodotti del Menu può ordinare in asporto (e come extra dei soggiorni).
**Logica** [codice]:
1. Si sceglie l'hotel; il catalogo viene dal **Menu digitale** (`/menu/api/menu/carta?destinazione=bb`: prodotti con `menu_bb` non falso, con foto e allergeni).
2. Per ogni prodotto: casella, foto, allergeni, **prezzo hotel** (precompilato col prezzo banco) e un pulsante **«Fornitore: Acquaviva?»** (segna il prodotto come acquistato da Acquaviva: i lotti nascono dalla fattura) (`/api/colazioni/prodotti-acquaviva`, PUT).
3. Strumenti: ricerca, filtro sezione, «Spunta sezione», «Togli sezione», contatore «N selezionati · M senza prezzo».
4. «Salva per l'hotel» (`bb_tit_menu_prodotti_salva`): per ogni prodotto richiede prezzo > 0 nel Menu; **il database forza `prezzo = prezzo_banco`** (il prezzo scritto a mano è solo scenografia); prodotti duplicati rifiutati; massimo 1000; **sostituisce l'elenco** (cancella quelli non più scelti).
**Numeri reali.** 0 prodotti assegnati; 204 prodotti del Menu con prezzo banco [dati].
**Nel nuovo.** **Parziale**: un solo elenco per tutte le strutture (prodotti con «Nelle colazioni B&B» in Menu › Prodotti); manca la scelta per hotel, il segno «Acquaviva» e il lotto automatico.

---

## 28. Titolare · Fatture delle ricariche

**Scopo.** Seguire le ricariche che richiedono fattura.
**Logica** [codice] (`bb_trg_fattura_ricarica`, `bb_tit_fatture`, `bb_tit_fattura_stato`):
1. Ogni movimento `ricarica` **confermato** con importo > 0 crea una riga `da_emettere` in `bb_fatture_da_emettere` (una sola per movimento); `metodo` = «carta SumUp» se il movimento ha `sumup_id`, altrimenti «bar» (vedi sezione 5, nota).
2. Filtro Da emettere / Emesse / Non dovute / Tutte, totale della lista, **CSV** (data, struttura, importo, metodo, stato, numero, data emissione, dati fiscali).
3. Per ogni riga: dati fiscali (se «completi») o avviso «Dati fiscali mancanti» con scorciatoia WhatsApp; **«Copia i dati»** (ragione sociale, P.IVA/CF, indirizzo, codice destinatario/PEC, importo, descrizione «Ricarica credito colazioni del <data>»), «Apri SumUp (menu Fatture)» (`me.sumup.com`), **«Segna come emessa»** (numero obbligatorio, massimo 40; data = oggi se non indicata), **«Non dovuta»** (con motivo), «Riapri».
4. Nessuna fattura è emessa dal sistema: SumUp non ha API pubblica per questo (regola esplicita).
**Stati.** `da_emettere`, `emessa`, `non_dovuta` (vincolo).
**Numeri reali.** 0 righe [dati].
**Nel nuovo.** **Mancante** (promemoria 54 aperto: in attesa della commercialista: buono multiuso o monouso?). I dati fiscali (anagrafica, codice destinatario, PEC) ci sono.

---

## 29. Titolare · Offerte colazione e varianti (`#/titolare/menu`)

**Scopo.** Il listino di base «colazioni standard» e le varianti senza glutine.
**Logica** [codice]:
1. **Colazioni standard** (`bb_tit_colazioni_salva(p, null, righe)`): nome (massimo 60), prezzo (0-200), descrizione (200), attiva, ordine; voci con nome, quantità 1-10, prodotto del Menu (con allergeni) o voce libera con ingredienti e allergeni, prezzo opzionale; massimo 30 colazioni e 30 voci; «usa come prezzo» la somma delle voci; l'eliminazione di una colazione **già usata** da buoni la **disattiva** invece di cancellarla. La stessa interfaccia gestisce le colazioni di una struttura («importa dalle standard»).
2. **Versioni senza glutine** (`bb_tit_glutine_salva`): nome, **differenza in euro** (si paga solo quella), «per» (parola del prodotto, per esempio «cornetto»); anche da elenco incollato `nome ; differenza ; per`.
3. **I menu da 4, 5, 6, 7 e 12 € dei QR OSPITE non si gestiscono qui né altrove** (sezione 6).
**Numeri reali.** 0 colazioni; 11 menu vecchi (fasce) con 34 voci; 8 varianti senza glutine [dati].
**Nel nuovo.** **Parziale**: la scheda **Offerte** gestisce i menu da 4-12 € con prodotto e bevanda (0103). Colazioni standard e senza glutine **non si portano**.

---

## 30. Titolare · Impostazioni

**Scopo.** Parametri del servizio.
**Logica** [codice] (`bb_tit_config_set`, salvataggio alla modifica; solo chiavi ammesse):
- **Dati del bar**: nome, indirizzo, telefono, WhatsApp (con prefisso), email, orari, link Google Maps (https).
- **Regole di vendita**: ricarica minima (1-1000), massima (5-10000), giorni di anticipo (1-365, default 60), supplemento tavolo (euro, 1,50), **orario limite per ordinare il giorno prima** (`ordini_limite_ora`, HH:MM; vale solo per i soggiorni spenti, **non** per l'asporto che ha 14:00 nel codice).
- **Fasce di ritiro** degli ordini prodotti: pastiglie ogni mezz'ora dalle 05:00 alle 13:30, «Altro orario», massimo 24; «Usa le predefinite» svuota (valgono 06:00-11:30).
- **Posizione del bar**: latitudine, longitudine (gradi decimali), raggio «in sede» 10-5000 m.
- **Messaggi**: all'ospite (`{ospite}`, `{bar}`, `{link}`) e di invito ai B&B (`{hotel}`, `{bar}`, `{link}`).
- **Recensioni** (blocco unico): URL Google, Tripadvisor, informativa, versione informativa, ritardo; salvataggio con verifica e riletura, bozza conservata in caso di errore.
- **Pagamenti con carta (SumUp)**: stato attivo, aggiornamento o rimozione della chiave (`bb_tit_sumup_configura` la controlla e la conserva cifrata); la chiave vera di produzione sta su Render (`SUMUP_API_KEY`).
- **Stato dei collegamenti** (`bb_tit_diagnostica`): database (strutture, ordini), SumUp (chiama l'API), navi, scioperi.
- **Dati di prova**: «Elimina tutti i dati di prova» (per strutture demo).
**Numeri reali.** Valori in `bb_config` [dati]: ricarica min 5, max 2000; anticipo 60; supplemento tavolo 1,50; raggio 300; ritardo recensioni 180; indirizzo del bar e telefono impostati; email, orari, WhatsApp, Maps, latitudine, longitudine vuoti; fasce di ritiro e limite ora vuoti.
**Nel nuovo.** **Parziale** (0282): `bb_impostazione_salva` con controlli: limiti e tagli di ricarica, importi dei menu, ritiro entro (06:00-23:30), ore di annullo (0-48), link recensioni; supplemento tavolo (0571). Mancano dati del bar, messaggi, posizione, SumUp da schermata (chiavi nei segreti), diagnostica, navi e scioperi.

---

## 31. Automatismi, regole nascoste trasversali e buchi del vecchio

**Automatismi** [codice]:
1. **Ordini: avviso al bar** Telegram + email all'invio (attivo se Telegram/SMTP configurati).
2. **Notifiche operative** (`bb_notifiche_operative`): trigger sul buono (inserimento = «prenotazione_hotel»; cambio extra = «extra_ospite») + lavoro che manda a Telegram con massimo 8 tentativi. Lavoro **ritirato**.
3. **Navi e scioperi** (`bb_esterni_pubblico`): alla lettura, se non c'è un aggiornamento di meno di 20 minuti (e nessun tentativo da meno di 3), il database scarica da due siti (arrivi/partenze del porto di Napoli di passeggeri; scioperi MIT). Navi aggiornate il 04/11/2026; scioperi fermi al 21/10/2026 per timeout [dati].
4. **SumUp**: webhook + tasto «Aggiorna stato» (il periodico è ritirato).
5. **Scadenza asporto**: pigra nel database; lavoro periodico chiuso (vedi quadro).
6. **Sessioni**: `bb_sessioni` ripulita ad ogni nuova sessione (cancella le scadute).

**Regole nascoste e incoerenze** [codice]:
- **QR OSPITE: addebito = somma dei prezzi banco scelti** (non l'importo del menu). Esempio: menu 4 €, cappuccino 1,50 € + cornetto 1,80 € → impegno e addebito 3,30 €. Il nuovo scala l'importo del menu (4 €) più il supplemento.
- **Il menu 4-12 € non ha editor**: senza prodotti collegati i QR OSPITE non si emettono (0 righe in `bb_menu_colazione_prodotti`).
- Il **servizio al tavolo** non tocca i QR OSPITE.
- **Termine ordine asporto = 14:00 del giorno prima** (costante), fasce 06:00-11:30; l'impostazione `ordini_limite_ora` non lo influenza.
- **Scadenza dell'asporto = 20:00** del giorno di ritiro (non l'ora scelta); il titolare ha deciso 12:00 nel nuovo.
- Le funzioni dell'albergatore **rinnovano la sessione** a ogni chiamata, comprese le semplici letture.
- Il titolare «da incassare» conta anche gli ordini già impegnati sul borsellino.
- Le ricariche SumUp del percorso nuovo compaiono come «bar» nelle fatture.
- Produzione, Riepilogo e Prenotazioni **non mostrano QR OSPITE né asporto**.
- `bb_ospite_qr` pubblica `valore` e `menu_importo` a chiunque abbia il codice.
- Il backend «scadenze qualificate» (migrazione `20261109*`) non è sul database: il lavoro non può funzionare.
- Gli ordini asporto richiedono `BB_ORDINI_COMANDI_V1_ENABLED=true` [non verificato su Render].
- `bb_impegno_libera` con `pforza=true` (titolare) annulla anche dopo il limite di 1 ora.

**Aree non portate nel nuovo (per decisione):** home pubblica, soggiorni con date, pacchetti da 4 €, navi e scioperi, guida di Napoli, profilo con immagine, colazioni standard e senza glutine, prenotazioni per soggiorno, notifiche operative, inviti WhatsApp e consensi recensioni (in attesa).

---

## 32. Riepilogo «Nel nuovo»: cosa manca (priorità per il titolare)

**Differenze di regola da decidere:**
1. Addebito del QR OSPITE: somma dei prezzi banco (vecchio) o importo del menu (nuovo).
2. Asporto: termine «entro le 14:00 del giorno prima»; pagamento in loco; fasce di ritiro; massimo 30 giorni.
3. Asporto: consegna in più (pagata al banco) e passaggio «consumato».

**Mancano nel nuovo (vecchio presente e utile):**
- codice di recupero e «chiedi aiuto» (il nuovo usa il nuovo invito); richiesta di aiuto con avviso nel riepilogo;
- albergatore: profilo (benvenuto, immagine, dati fattura), cambio PIN, elenco completo movimenti, QR per camera con annullo di gruppo, stampa, «consumato»;
- titolare: disattiva struttura; fatture delle ricariche (promemoria 54); avvisi Telegram + email degli ordini (promemoria 52); stati degli ordini asporto e incasso; tracciabilità dei lotti e fornitore Acquaviva; dati del bar e messaggi; inviti recensione.
**Già coperto o migliore nel nuovo:** ricariche con bonifico, contanti, link SumUp fissi e rimborsi; PIN del banco; servizio al tavolo per i QR; incassi mensili; camere gestite dal titolare; allergeni confermati sulla pagina dell'ospite; sessione e PIN a 6 cifre.
