# Logiche del vecchio gestionale: noleggio, strumenti, protocollo

Vecchio gestionale = codice in `/home/user/gestionalecloud` + database Supabase `lohczjdiawjryuopncwc`.
Le collezioni del vecchio sono righe jsonb nella tabella `gestionale.documents` (colonna `collection`).
Fonte di ogni affermazione: **[codice]** letto nel codice, **[dati]** visto nei dati reali (solo `select`), **[non verificato]** non controllato.
Nessun nome di persona, IBAN, codice fiscale o password è riportato. Le targhe sono citate solo dove serve al ragionamento.

## Indice

1. `/noleggio` Flotta noleggio (`NoleggioAuto.jsx`)
2. `/noleggio/verbali` Verbali noleggio (`VerbaliRiconciliazione.jsx`)
3. `/noleggio/costi` Costi noleggio (`hub/VeicoliHub.jsx`, scheda «Riepilogo Costi»)
4. `/verbali-noleggio/:identificativo` Dettaglio verbale (`DettaglioVerbale.jsx`)
5. `/noleggio/posizione` Posizione auto e driver (`PosizioneNoleggio.jsx`)
6. `/noleggio/fascicoli` Fascicoli noleggio (`FascicoliNoleggio.jsx`)
7. Trasversale noleggio: come un verbale si lega a veicolo, conducente, contratto, fattura e pagamento; costi; chi risponde; scadenze di notifica; rinomina conducente
8. `/learning-machine` Learning Machine (`LearningMachine.jsx`, `LearningMachineUniversale.jsx`)
9. `/strumenti` Verifica coerenza (`VerificaCoerenza.jsx`)
10. `/strumenti/commercialista` Commercialista (`Commercialista.jsx`)
11. `/strumenti/pianificazione` Pianificazione (`Pianificazione.jsx`)
12. `/agenti` Agenti AI (`Agenti.jsx`, `AgentiSettori.jsx`, `AgentiSpecialisti.jsx`, `app/agents`)
13. `/mappa-gestionale` Mappa gestionale (`MappaGestionale.jsx`)
14. `/protocollo/:id` Scheda protocollo (`ProtocolloScheda.jsx`) e numerazione dei protocolli
15. Riepilogo finale: presente / parziale / mancante nel nuovo

## Premessa valida per tutto il noleggio

- **Lavori pianificati**: il vecchio gestionale ha ritirato (11/10/2026) quasi tutti i lavori periodici: `verbali_email_scan`, `verbali_notifications`, `controllo_canoni_noleggio`, `verifica_trattenute_retro`, `link_verbali_fatture`, `quietanze_orfane` sono nell'elenco `ERP_RETIRED_JOBS` di `app/scheduler_policy.py` [codice]. Restano accesi solo: il ciclo delle 07:00 (`controlli_giornalieri`, con riprove alle 08/09/10), il fiscale ogni due ore, la posta storica notturna e la cartella Drive (notturna e di giorno) [codice]. Il noleggio gira solo in due punti del ciclo delle 07:00: la fase «noleggio» (`controlla_regolarita_canoni`) e l'agente «ConsulenteAuto» [codice]. Il resto (scan posta verbali, ricerca pagamenti, trattenute) parte solo con i bottoni della pagina Verbali o dalla lettura documenti.
- **Effetto visibile nei dati**: le 176 notifiche dei verbali (`notification_log`: 44 verbali x 4 eventi «ricevuto / promemoria 2 giorni / promemoria 1 giorno / sconto scaduto») sono **tutte `pending`**, nessuna mai spedita [dati]. Il lavoro che le spediva è ritirato.
- **Fornitori di noleggio riconosciuti** (costante `FORNITORI_NOLEGGIO`) [codice]: ALD 01924961004, ARVAL 04911190488, Leasys 06714021000, LeasePlan 02615080963. Una fattura di un altro noleggiatore (es. «PSA Renting / Free2Move», presente su 2 auto in flotta) **non è mai letta** dal motore costi [codice + dati].
- **Dati reali del noleggio** [dati]: 10 veicoli, 118 fatture di noleggio (Leasys 46, ALD 37, Arval 34, LeasePlan 1), 124 verbali (118 non in quarantena), 114 ricevute PagoPA, 23 trattenute, 7 fascicoli, 0 collegamenti manuali fattura-veicolo, 0 righe in `verbali_noleggio_completi`.

---

## 1. `/noleggio` Flotta noleggio

**Scopo.** Elenco delle auto a noleggio con costi per categoria, driver attuale, contratto; cruscotto «Controlli»; collegamento delle fatture senza targa.

**Dati letti/scritti** [codice].
- Legge: `GET /api/noleggio/veicoli?anno=`, `/drivers`, `/fornitori`, `/riepilogo-controlli`, `/fatture-non-associate`, `GET /api/openapi-automotive/info/{targa}`.
- Scrive: `PUT /api/noleggio/veicoli/{targa}`, `DELETE /veicoli/{targa}`, `POST /associa-fornitore`, `POST /fatture/{id}/associa-veicolo`, `POST /api/openapi-automotive/aggiorna-veicolo`.
- Collezioni: `veicoli_noleggio` (anagrafica, storico `assegnazioni`), `invoices` (fatture lette per fornitore), `noleggio_fattura_veicolo_links` (collegamenti manuali), `verbali_noleggio` e `verbali_noleggio_completi` (verbali), `trattenute_dipendenti`, `alerts`, `dipendenti`.
- Anno: usa l'anno globale della barra in alto; senza anno carica tutti gli anni.

**Logica passo per passo** (`get_veicoli`, `app/routers/noleggio.py` + `app/services/noleggio/`) [codice].
1. **Scansione fatture** (`scan_fatture_noleggio`): prende da `invoices` le fatture con `supplier_vat` in uno dei 4 noleggiatori e con filtro «fattura attiva» (copie archiviate escluse: nel 2026 ogni fattura esisteva due volte e i costi raddoppiavano). Con anno: `invoice_date` che inizia con l'anno. Massimo 5.000 fatture.
2. **Pagamento «verificato in banca»**: una fattura `pagato=True` conta come «provata in banca» solo se la riga di prima nota banca collegata ha un `estratto_conto_id`. Altrimenti il sistema dice «pagato per metodo fornitore, non verificato».
3. **Targa della riga**: cerca nella descrizione la targa con la regola `[A-Z]{2}\d{3}[A-Z]{2}`. Se non c'è, legge `AltriDatiGestionali` → campo «TARGA» (Arval scrive «TARGA: GW980EP MAZDA CX-60 / 2022 / 5P / SUV»).
4. **Fattura senza nessuna targa**: se le righe parlano di bollo / tassa di proprietà, la fattura va al veicolo **del fornitore attivo alla data** (`data_fine` vuota o ≥ data fattura; se più veicoli, quello con `data_inizio` più recente ≤ data fattura). Altrimenti finisce in «fatture senza targa».
5. **Assegnazione delle fatture senza targa a un veicolo** (`scegli_veicolo_per_fattura`), in quest'ordine:
   - collegamento manuale in `noleggio_fattura_veicolo_links` (se la targa esiste in flotta): **certo**;
   - un solo veicolo di quel fornitore: **certo**;
   - numero contratto della fattura = contratto del veicolo (solo lettere e cifre, maiuscolo): **certo**;
   - ripiego: veicolo non ancora toccato da altre fatture → poi veicolo con `data_fine` passata → poi il primo. Questi tre sono **stime, non certi**.
   Solo le assegnazioni **non certe** restano nell'elenco «Fatture da associare» (contatore `fatture_non_associate`).
6. **Categoria di ogni riga** (`categorizza_spesa`), testo = descrizione + NOTE di riga (Leasys mette la causale vera nelle NOTE), in minuscolo, **ordine di controllo decisivo**:
   1. **verbali**: contiene «verbale nr», «verbale n.», «verbale:», multa, sanzione, contravvenzione, infrazione, codice strada, riaddebito verbale, rifatturazione verbale. Estrae numero verbale (pattern `Verbale Nr: A25111540620`, oppure lettera A/B + 10-11 cifre, oppure 8-12 cifre dopo «n. verbale») e data verbale (`Data Verbale: gg/mm/aa` o «data del verbale gg.mm.aaaa»; la «data notifica del verbale» è un'altra data e si ignora).
   2. **riparazioni**: sinistro, rca/ard passivo, danni al veicolo, carrozzeria, riparaz, ripristino, paraurti, parafango, cofano, portiera, specchietto, retrovisore, fanale, faro, parabrezza, vetro, ammortizzatore, montante, sedili, «rifatturazione 015», danni.
   3. **bollo**: bollo, tassa automobilistica, tasse auto, tassa di proprietà, imposta provinciale, ipt, superbollo, «rifatturazione (002) tasse», tassa regionale. **Eccezione**: «imposta di bollo» con importo ≤ 2,10 € è il bollo della fattura, non la tassa auto: va in **costi extra** con `tipo_costo=bollo_fiscale_fattura`.
   4. **pedaggio**: pedaggio, telepass, autostrad, «spese gestione multe», «rifatturazione 011».
   5. **costi_extra**: penale stato d'uso, doppie chiavi, penalità, penale, commissione, mora, ritardo, «rifatturazione 008» (non se contiene «sinistro»).
   6. **canoni** = tutto il resto (default).
   Nota di credito (`tipo_documento` contiene «nota» o `TD04`, o importo totale < 0, o testo «nota di credito»): importo con segno negativo.
7. **IVA di riga**: aliquota letta dalla riga; **0 resta 0** (bug corretto: prima `0.0 or 22` dava 22% a bollo e verbali esenti). 22 vale solo se la riga non dichiara l'aliquota. `iva = |importo| × aliquota / 100`, con segno dell'importo. `totale = imponibile + iva` (arrotondato a 2 decimali).
8. **Per verbali**: un record per ogni riga fattura (non raggruppato), con `numero_verbale`, `numeri_verbale` (una fattura può riaddebitare più verbali), `data_verbale`. Le altre categorie sono raggruppate per fattura e categoria.
9. **Fattura senza righe**: se `linee` è vuoto ma c'è `descrizione`, costruisce una riga sintetica con imponibile = `taxable_amount` (o totale/1,22) e categoria dalle parole chiave `KEYWORDS_*`.
10. **Dati tecnici del veicolo** estratti dalle righe (solo se mancano): marca/modello (pattern Alfa Stelvio/Giulia/Tonale, BMW X1-X7, Mazda CX-n), telaio, data immatricolazione (`data immat`), cilindrata (`cc`), potenza (`cv`), anno immatricolazione, e **split del canone** (`noleggio` e `servizio` imponibili) per ALD.
11. **Codice cliente**: ALD «Cod. Cli.»; Leasys «codice NNNNNN+» nelle NOTE; Arval «Codice Cliente» nelle causali. **Numero contratto**: `DatiContratto` a livello fattura, poi campo «Contratto» di riga.
12. **Merge con l'anagrafica salvata**: il valore salvato a mano vince sul valore letto dalle fatture (driver, driver_id, modello, marca, contratto, codice cliente, centro fatturazione, date, note, canone mensile, specifiche tecniche, stato contratto – default «attivo» –, stato veicolo, canone previsto, fringe benefit, storico `assegnazioni`).
13. **Canone mensile stimato**: se non configurato, = imponibile dell'**ultima fattura di canone** per data; si segna `canone_mensile_stimato=True` (la scheda dice «stimato dall'ultimo canone fatturato»).
14. **Veicoli in flotta senza fatture dell'anno** compaiono lo stesso con totali a 0.
15. **Unione verbali** (`_get_verbali_completi_per_targa`): per ogni targa unisce `verbali_noleggio` (posta/PEC/PDF) e `verbali_noleggio_completi` (da fatture), **deduplicati per numero verbale**. Con anno: posta per `data_verbale` o `created_at` che inizia con l'anno; fatture per campo `anno`. «Pagato» se: stato in {pagato, riconciliato, chiuso} oppure c'è `pagamento_id`, `paypal_transaction_id`, `ricevuta_pagopa_id`, `movimento_banca_id`. «Ha ricevuta» se c'è PDF ricevuta, quietanza o ricevuta pagoPA. Metodo = `psp` o `metodo_pagamento`. Un verbale presente solo nel database (non nelle fatture) viene aggiunto alla lista della targa con `iva=0` e **sommato** a `totale_verbali` e `totale_generale`.
16. **Numero verbale in fattura = «Registro n.» del Comune** (Leasys): il numero della fattura si risolve nel verbale vero cercando `numero_registro` in entrambe le collezioni (`verbali_risolti`). Il bottone apre il verbale solo se è in archivio (`verbali_in_archivio`).
17. **Statistiche**: somma dei totali per categoria e generale (6 categorie: canoni, pedaggio, verbali, bollo, costi extra, riparazioni). Ordinamento veicoli per `totale_generale` decrescente.

**Cruscotto «Controlli»** (`GET /riepilogo-controlli`, paginato con offset/limit 10, la pagina chiede 50) [codice]. Sei chip + 1 sezione non mostrata come chip:
- **Verbali aperti**: unione posta+fatture dedup per numero; «chiuso» se **almeno una** delle due fonti è pagata/chiusa/quarantena (`e_chiuso`). Ordinati per data decrescente. Il chip porta alla pagina Verbali.
- **Trattenute da confermare**: `trattenute_dipendenti` con stato `proposta`, `da_applicare` (legacy) o assente. Istruzione a video: apri il dettaglio del verbale e usa «Conferma trattenuta» o «Rifiuta».
- **Contratti cessati**: veicoli con `stato_contratto` in {cessato, chiuso} (nel codice, non nei chip).
- **Auto senza driver**: `driver` e `driver_id` vuoti/assenti **e** stato contratto non cessato/chiuso.
- **Fatture da associare**: lo stesso elenco del punto 5 (apre il modale con select veicolo per fattura).
- **Pagamenti noleggio da verificare**: fatture dei 4 noleggiatori dell'anno (default anno corrente), attive, non pagate (`FILTRO_NON_PAGATE`), `riconciliato != True`. Si apre una fattura e si vedono i candidati in banca; **nessun abbinamento automatico**, mai per solo importo.
- **Avvisi**: alert aperti con codice che inizia per `NOL_` (oggi `NOL_FATTURA_MANCANTE`, `NOL_CESSAZIONE_RILEVATA`).
- `totale_segnalazioni` = somma dei conteggi.

**Azioni dell'utente** [codice].
- **Nuovo veicolo** (`POST /associa-fornitore`): obbligatori targa e P.IVA fornitore; la P.IVA deve essere una delle 4 note. **Non crea il veicolo**: se la targa non è in flotta risponde 404 «inseriscilo prima dalla Flotta» (bug corretto: prima l'upsert creava un veicolo per qualunque targa e azzerava marca/modello). Scrive solo i campi passati.
- **Modifica veicolo** (`PUT`): whitelist di campi (driver, driver_id, marca, modello, contratto, codice_cliente, centro_fatturazione, date, note, fornitore, canone_mensile, specifiche tecniche, stato_contratto, stato_veicolo, canone_previsto, fringe_benefit, assegnazioni). Se arriva `driver_id` verifica che il dipendente esista (400 se no) e scrive il nome. **Cambio driver = storico**: se il driver cambia, chiude le assegnazioni aperte (`al` = adesso, ora di Roma al minuto) e ne apre una nuova (`dal` = adesso, `al=None`), tranne quando la richiesta porta già l'elenco `assegnazioni`. Le assegnazioni inviate a mano sono validate: `dal` obbligatorio e valido (`AAAA-MM-GG` o `AAAA-MM-GGThh:mm`), `al` non prima di `dal`, driver obbligatorio; errori = 400, mai riga salvata a metà. Senza targa nel database fa upsert con `id` nuovo.
- **Elimina veicolo** (`DELETE`): rimuove il solo veicolo, non le fatture.
- **Associa fattura a veicolo** (`POST /fatture/{id}/associa-veicolo`): controlla che la fattura esista, che sia di un noleggiatore, che il veicolo esista e che **la P.IVA coincida** (409 se il fornitore della fattura non è quello del veicolo). Scrive in `noleggio_fattura_veicolo_links` (idempotente, regola `NOLEGGIO_FATTURA_VEICOLO_MANUALE_V1`, chi, quando, contratto del veicolo). **Non tocca il pagamento.** L'id canonico è `id`, non `_id` (bug corretto 28/10).
- **Cerca dati veicolo / Aggiorna da OpenAPI Automotive**: chiama il servizio esterno (`openapi_automotive.py`) per targa e riempie anno, alimentazione, kW, cilindrata. [non verificato: chiave e costi del servizio]
- **Export PDF costi** (`GET /export-pdf-costi?anno=`): PDF per il commercialista: tabella per categoria e tabella per veicolo (targa, veicolo, driver, canoni, verbali, bollo, «altro» = pedaggio+extra+riparazioni, totale). Riusa `get_veicoli`, nessun secondo motore contabile.
- **Controllo canoni manuale** (`POST /controllo-canoni`).
- **Apri fascicolo** del veicolo (vai a `/noleggio/fascicoli/{targa}`).

**Stati e valori.** `stato_contratto`: attivo (default), cessato, chiuso, archiviato (gli ultimi tre escludono ogni controllo) [codice]. Stato lo cambia **solo l'utente**.

**Automatismi** [codice].
- Fase «noleggio» del ciclo delle 07:00 e `POST /controllo-canoni`: `controlla_regolarita_canoni`. Soglia **35 giorni** (`NOLEGGIO_GIORNI_SENZA_FATTURA`, scelta del titolare). Per ogni veicolo non chiuso: trova l'**ultima fattura** del noleggiatore che cita la targa (testo di descrizione, righe, altri dati, causali); se il fornitore ha un solo veicolo basta qualunque sua fattura. Se `giorni dall'ultima fattura ≤ 35` risolve l'alert `NOL_FATTURA_MANCANTE`. Se > 35: **un solo avviso per «buco»** (se la fattura ultima è la stessa dell'ultimo avviso non ripete, campo `alert_canoni_su_fattura`). Se l'ultima fattura contiene una dicitura di cessazione («cessazione contratto», «contratto cessato», «fine contratto», «chiusura contratto», «restituzione veicolo», «ultimo canone», «conguaglio finale», «addebito finale», «periodo finale», «fine noleggio») → alert **informativo** `NOL_CESSAZIONE_RILEVATA` («probabile contratto cessato: conferma tu»). Altrimenti alert **soft** `NOL_FATTURA_MANCANTE` («da verificare, non è detto sia un problema»).
- **Regola non negoziabile**: contratto cessato = mai avviso di fattura mancante; lo stato del contratto non lo cambia mai il sistema.
- Il codice conteneva un'inizializzazione storica (una Stelvio messa «cessata» da specifica utente 10/07/2026), con interruttore spento nel ciclo giornaliero (`inizializza_stati_contratto=False`).

**Casi limite e regole nascoste** [codice].
- P.IVA normalizzata (tolti prefisso IT, spazi, simboli) in ogni confronto.
- Il driver di una riga di costo è quello **alla data** della riga, non l'attuale (vedi pagina 5).
- Se lo storico `assegnazioni` esiste ma non copre una data, il responsabile è «da assegnare» (mai il driver di oggi). Senza storico si ripiega sul driver attuale, con fonte esplicita `driver_attuale`.
- Etichetta «pool» (anche «Driver pool», «Pool aziendale», «auto in pool»; non «Liverpool») = nessuna persona: «Auto in pool: DA_ASSEGNARE, il sistema non sceglie nessuno».
- Un solo veicolo per targa; la creazione (`POST /veicoli`) respinge una targa già esistente (409) e assegna sempre un `id` UUID immutabile (senza id il fascicolo risponde 409).

**Numeri reali** [dati].
- 10 veicoli; nessuno ha `stato_contratto`, `canone_mensile`, `marca` o `driver` diretto; tutti hanno storico `assegnazioni` (1 riga; l'auto con più storia ne ha 4). Fornitori in anagrafica: ALD 3 (di cui 1 «ALD/Ayvens»), Arval 2, Leasys 2, LeasePlan 1, «PSA Renting / Free2Move» 2.
- 6 veicoli portano `alert_canoni_su_fattura` (il controllo canoni li ha esaminati). Alert `NOL_FATTURA_MANCANTE`: 6 aperti, 1 risolto.
- Collegamenti manuali fattura-veicolo: **0**. `verbali_noleggio_completi`: **0** (la seconda fonte non è mai stata popolata).
- Fascicoli (`noleggio_fascicoli`): 7. Agente «Auto»: 5 veicoli con dati incompleti (3 senza fascicolo, 3 assegnazioni da confermare, 2 senza conducente).

**Nel nuovo.** *Parziale.*
- Presente: elenco targhe dai verbali letti (`noleggi_veicoli_elenco`), documenti per targa (`noleggi_veicoli_documenti`), contratti e offerte (`noleggi_contratti`, `noleggi_offerte`), fatture per targa (`noleggi_fatture_targa`), costi verificati (`noleggi_costi_verificati`), storico conducenti con **fonte obbligatoria** (`veicoli_conducenti`, annullo con motivo), veicoli personali, importazione controllata dal vecchio file (`import_noleggi_*`, 13 periodi driver).
- Mancante: anagrafica veicolo modificabile (marca, modello, stato contratto, canone previsto, fringe benefit); motore categorie di spesa (canoni, bollo, pedaggio, riparazioni, extra, verbali) applicato a **tutte** le fatture dei noleggiatori; stima canone dall'ultima fattura; associazione manuale fattura-veicolo (tabella link) con controllo P.IVA; elenco «fatture senza targa / da associare»; controllo regolarità canoni a 35 giorni con avvisi `NOL_*` per tutti i veicoli (nel nuovo c'è solo il controllo `leasys_fatture` sulla targa HB411GV); lookup OpenAPI Automotive; export PDF costi; gestione «pool».

---

## 2. `/noleggio/verbali` Verbali noleggio

**Scopo.** Pannello di riconciliazione verbale ⇄ fattura del noleggiatore ⇄ pagamento ⇄ veicolo ⇄ driver, con tre cifre di sintesi e sei azioni di lavoro.

**Dati letti/scritti** [codice].
- Legge: `GET /api/verbali-riconciliazione/dashboard`, `/lista` (filtri `stato`, `targa`, `da_riconciliare`, `ordinamento`), `GET /api/dipendenti`.
- Scrive: `POST /scan-fatture-verbali`, `/scan-email?days_back=30`, `/migra-attesa-quietanza`, `/collega-driver-massivo`, `/pulisci-duplicati?dry_run=`, `/riconcilia/{numero}?dry_run=`, `/api/auto-repair/collega-targa-driver`.
- Collezione principale `verbali_noleggio`; poi `documents_inbox`, `invoices`, `estratto_conto_movimenti`, `paypal_transactions`, `ricevute_pagopa`, `veicoli_noleggio`, `dipendenti`.

**Stati del verbale** [codice: `app/constants/stati_verbale.py`].
- **Aperti** (la prova di pagamento è ancora da trovare): aperto, attesa_quietanza, pagato_attesa_quietanza, pagato_attesa_fattura (legacy: nome sbagliato di «attesa quietanza»), salvato, importato, da_scaricare, da_gestire, notificato, identificato, fattura_ricevuta, da_pagare, in_attesa_conferma.
- **Pagati** (solo prova documentale): `pagato`, `riconciliato`.
- **Chiusi**: pagati + `chiuso` + `quarantena`.
- Nei dati convivono minuscolo e maiuscolo (`da_pagare`/`DA_PAGARE`): i filtri li elencano entrambi (`varianti`).
- `stato_pratica` (testo): APERTO, DA_ACQUISIRE_VERBALE, ATTESA_QUIETANZA, PAGATO_DOCUMENTALE, RICONCILIATO_BANCA.
- `origine`: VERBALE_ORIGINALE (PDF del verbale), AVVISO_PAGOPA (avviso che cita numero/targa ma non è l'originale), FATTURA_SPESA_NOLEGGIO (nato dalla riga di una fattura), NOTIFICA_PEC (nato da una PEC), RICEVUTA_PAGOPA.
- **Regola di verità dell'importo** (`verbali_evidence`): un importo letto da OCR/regex è solo un **candidato**. Diventa operativo solo se `importo_verificato=True` oppure `importo_stato` in {VERIFICATO_DOCUMENTO, VERIFICATO_PAGAMENTO, CONFERMATO_OPERATORE}. Finché non è verificato la lista mostra «importo da verificare» e non lo somma. Stessa regola per la data del verbale. Un verbale «pagato» senza importo verificato **o** senza prova di pagamento viene mostrato come `da_verificare` (con `stato_originale` e motivo).

**Logica passo per passo.**
1. **Cifre della dashboard** (`/dashboard`): conta i verbali per stato (con la regola sopra), somma gli importi **solo se verificati**, conta `importi_da_verificare`, conta `da_riconciliare` = verbali aperti **senza `pagamento_id`** + verbali pagati **senza `fattura_id`** (`_rami_da_riconciliare`; prima la lista nominava 3 stati su 9). Mostra gli ultimi 5 verbali e lo stato delle sorgenti (email configurata? sincronizzazione abilitata? cartella Drive collegata? n. documenti-verbale in archivio) con un avviso se «il totale zero non è un collaudo valido».
2. **Lista**: massimo 500 righe, escluso ogni campo pesante (PDF). Ordinamento per `data_verbale` (decrescente), `created_at` (decrescente) o `numero_verbale` (crescente). Ogni riga passa da `sanitize_verbale_evidence`; `fattura_id/numero` si leggono dai campi canonici o dai legacy (`fattura_associata_*`, `numero_fattura`); `pagamento_id` = `pagamento_id` o transazione PayPal o ricevuta pagoPA o movimento banca; metodo di pagamento dedotto: PayPal / PagoPA / «Bonifico bancario».
3. **Estrazione numero verbale da una riga fattura** (`extract_verbale_from_description`): prima pattern ancorati alla parola «Verbale» (Nr, N., Numero, «N. Verbale»), poi codici generici lettera+cifre (`A25111540620`, «Nr: …», «Numero: …») **solo se entro 60 caratteri c'è «verbal», «sanzion» o «violazion»**. Motivo: i numeri di fattura Arval hanno la stessa forma e avevano creato 69 «verbali» falsi su 105.

**Azioni dell'utente** [codice].
- **Scansiona fatture** (`scan-fatture-verbali`): rilegge fino a 5.000 fatture attive dei noleggiatori e quelle con un codice `[AB]\d{8,12}` in testi. Per ogni numero trovato vicino alla parola chiave: cerca il verbale per `numero_verbale`, `numero_registro`, `numero_atto` o `numero_riferimento_fattura`.
  - Se esistono più righe, o una è in quarantena → salta.
  - Se la fattura candidata non è **una sola** → conta come ambigua, non collega.
  - Se la targa del verbale e quella letta nella riga fattura sono diverse → ambigua, non collega.
  - Se il verbale ha già un'altra fattura collegata → ambigua.
  - Altrimenti scrive `fattura_id`, `fattura_numero` e `fattura_collegamento {regola: numero_in_riga_fattura, at}`; **non cambia lo stato di pagamento** («la fattura del noleggiatore documenta le sue spese, non il versamento della sanzione»); completa fornitore e targa se mancano.
  - Se il verbale **non esiste** lo crea: id `verbale_fattura_<sha256 del numero>`, `origine=FATTURA_SPESA_NOLEGGIO`, `stato=fattura_ricevuta`, `stato_pratica=DA_ACQUISIRE_VERBALE`, `verbale_originale_acquisito=False`, `source=scan_fatture`, targa dalla riga.
- **Controlla posta** (`scan-email?days_back=30`): stesso orchestratore del vecchio lavoro orario (`verbali_email_logic.scan_email_con_priorita`). Principio **«prima completa, poi aggiungi»**.
  - Fase 1 (cose sospese, massimo `MAX_COMPLETAMENTI_PER_SCAN` per tipo): quietanze per i verbali senza prova di pagamento; PDF per i verbali senza allegato; poi ricerca del pagamento in PayPal / ricevute pagoPA / estratto conto (vedi sezione 7).
  - Fase 2: nuovi verbali nelle email (parole nell'oggetto: verbale, multa, contravvenzione, notifica; allegato PDF; numero con pattern `[A-Z]\d{10,12}`), nuove quietanze (oggetto: quietanza, pagamento, ricevuta, PayPal, bonifico), nuove fatture dei noleggiatori.
  - La connessione IMAP è fuori dal loop asincrono con timeout 20 s (collaudo: senza rete il server restava fermo 272 s). Senza posta l'esito lo dice e cerca solo le prove già in archivio.
  - Importa solo da mittenti della **lista attendibile canonica** (`mittenti_email` con tipo `verbale` o `verbale_cds`, canale gmail); lista vuota = zero download (nessun ripiego su una PEC generica). Ogni PDF: conserva copia nell'app, deduplica per hash, archivia su Drive, legge il PDF (sezione 7), registra la PEC di notifica.
- **Aggiorna stati quietanze** (`migra-attesa-quietanza`): `pagato_attesa_fattura` con prova ZIP (quietanza ricevuta / pagato documentalmente / file `02_QUIETANZE`) → `pagato` + `PAGATO_VERIFICATO`; tutti gli altri legacy → `pagato_attesa_quietanza`. Scrive audit.
- **Collega driver** (`collega-driver-massivo`): per i verbali con targa e driver mancante/incompleto (esclusa quarantena, massimo 1.000). Strategie in ordine: (0) `driver_id` già noto → completa il nome; (1) **storico assegnazioni alla data e ora dell'infrazione** (`driver_alla_data`); (3) contratto noleggio (`contratti_noleggio`); (4) dipendente con veicolo assegnato; (5) cognome del dipendente (≥ 3 lettere) nella descrizione. **Si scrive solo se la strategia è «storico» o «driver_id»** (e per lo storico serve una data). Le altre 3 sono «richiedono conferma temporale» e finiscono in `non_trovati`. Scrive `driver_id`, `driver_nome`, `driver`, `driver_match_basis=assegnazione_storica_alla_data`, `driver_associazione_fonte`, prova (assegnazioni del veicolo).
- **Pulisci duplicati** (`pulisci-duplicati`): anteprima obbligatoria (`dry_run=true`) con conferma esplicita; raggruppa per `numero_verbale`; tiene il record **più completo** (conta 9 campi: fattura_id, fattura_numero, numero_fattura, importo, pagamento_id, driver_id, driver, targa, quietanza_ricevuta; a parità il più recente), riversa i campi mancanti dalle copie e mette le copie in **quarantena** per id (`motivo_quarantena`, `doppione_di`, `stato_precedente`). **Mai cancellate.**
- **Riconcilia (singolo verbale)** (`riconcilia/{numero}`): anteprima `dry_run=true` → l'utente vede proposte e blocchi → conferma → `dry_run=false`.
  1. Fattura: cerca il numero nelle righe di `invoices` (descrizione, body, note, oggetto, `linee.descrizione`); se ne trova **una** la propone; **più di una → blocco** «serve una scelta manuale».
  2. Targa: se manca la cerca in `verbali_noleggio_completi`.
  3. Veicolo e driver: `veicolo_id` (id canonico `id`); il driver è quello **alla data della violazione** (se la fonte è lo storico); se c'è un driver attuale ma nessuna assegnazione valida alla data → blocco.
  4. Stato (regola «quattro fatti distinti»): `riconciliato` solo con prova documentale **e** prova banca **e** importo verificato; `pagato` con prova documentale e importo verificato; `fattura_ricevuta` se c'è fattura; un verbale già chiuso non cambia per effetto di un collegamento (bug 28/10: tornava a `fattura_ricevuta`). Blocchi dichiarati: «la riga di banca o il pagamento dichiarato non bastano: serve la prova documentale»; «prova di pagamento ma importo non verificato»; «targa non in flotta».
- **Associa targa a driver** (modale → `auto-repair/collega-targa-driver`): scrive sul veicolo `driver_id`, `driver`, `driver_nome`, `driver_assignment_source`; poi riempie `driver_id`, `driver_nome` **solo dei verbali della targa che non ce l'hanno** (in entrambe le collezioni). **Non scrive lo storico**: data d'inizio sconosciuta, non inventata. L'«inferenza da fatture» propone un driver solo se il suo nome (≥ 6 caratteri) o il suo codice fiscale compare in una fattura che cita la targa e il candidato è **unico**; altrimenti `requires_review`.

**Automatismi** [codice]. Nessuno attivo (job ritirati). Gli stessi motori girano da: lettura documenti (Drive cartella unica, posta), `riconcilia_verbali_strict` (riconciliazione automatica), notifiche PEC (sezione 7).

**Casi limite.**
- `verbali_noleggio` è scritto da **8 percorsi indipendenti** (scan email, scan fatture, trigger fattura, pipeline, scanner PagoPA, upload…): non c'è indice unico, per questo esiste «Pulisci duplicati» [codice].
- Un'etichetta di stato sconosciuta si mostra come «Da verificare».
- Un verbale **senza numero e senza IUV** non si crea: il documento resta «da revisionare» [codice].

**Numeri reali** [dati]. 124 verbali. Per stato: aperto 53, fattura_ricevuta 31, pagato 25, salvato 6, riconciliato 2, attesa_quietanza 1, quarantena 6. Per origine: 29 da fattura (tutti `fattura_ricevuta`, senza driver, senza importo verificato), 23 avvisi PagoPA, il resto verbali originali. Sui 118 non in quarantena: 55 con notifica PEC provata, 42 con importo già passato all'ordinario, 27 con «pagamento probabile», 32 «driver da rivedere», 40 «da acquisire» (manca l'originale), 10 con importo verificato, 0 fuori flotta. Con prova documentale di pagamento: 27 (25 «pagato» + 2 «riconciliato»); con riscontro banca: 3 (2 «riconciliato» + 1 «attesa quietanza»).

**Nel nuovo.** *Parziale.* Presente: lettore dei PDF dal contenuto (`verbali_letti`), elenco (`verbali_elenco`) con importi a 5 giorni / 60 giorni / ruolo, esito del pagamento (`verbali_esito`: ok entro 5 gg, importo troppo basso, ritardo con importo ridotto, oltre 60 gg…), pagamenti dalle quietanze lette (`verbali_pagamenti`), verbali senza pagamento con motivo, altri verbali (da ricevute e dal file del vecchio), veicoli personali, pagina «Verbali». Mancante: stati di lavoro del verbale e il ciclo «fattura → pagato → riconciliato»; collegamento verbale↔fattura del noleggiatore (scan delle righe); quarantena dei duplicati; anteprima+conferma del collegamento; collega-driver massivo con storico; scan posta con priorità (nel nuovo la posta si legge ogni 5 minuti e i PDF si classificano dal contenuto); la parola «da verificare» sugli importi non verificati (il nuovo mostra direttamente l'importo letto).

---

## 3. `/noleggio/costi` Costi noleggio («Riepilogo Costi»)

**Scopo.** Totali per categoria e per veicolo dell'anno globale, con PDF.

**Dati.** `GET /api/noleggio/veicoli?anno=` (stesso motore della pagina 1) [codice]. Link `GET /api/noleggio/export-pdf-costi?anno=` per «Esporta PDF».

**Logica** [codice].
1. Intestazione: `statistiche.totale_generale` + «N veicoli • M con fatture» (M = veicoli con `totale_canoni > 0`).
2. Sei schede: Canoni, Pedaggio, Verbali, Bollo, Costi extra, Riparazioni (valori di `statistiche`).
3. Tabella per veicolo: Targa, Veicolo (marca + primi 25 caratteri del modello), Driver, Canoni, Verbali, Bollo, **Altro = pedaggio + costi extra + riparazioni**, **Totale = somma delle sei categorie**. Riga finale con i totali. Mostra 200 righe per volta.
4. Su telefono le righe diventano schede con lo stesso calcolo.
5. Nel PDF: intestazione con ragione sociale e P.IVA dell'azienda, tabella categorie, dettaglio per veicolo, totale, riga «generato il … — Ceraldi ERP».
6. Cifre: ogni totale = somma di `imponibile + iva` delle fatture di quella categoria (non l'imponibile da solo); i verbali presenti solo in database si sommano a `totale_verbali` senza IVA.

**Casi limite.** Anno obbligatorio (l'anno globale; senza anno l'API darebbe tutti gli anni). Un errore di rete mostra «Riprova», non zero. Il driver mostrato è l'attuale, non quello alla data della spesa (a differenza della pagina Posizione).

**Numeri reali** [dati]. Non calcolati: dipendono dall'anno scelto e dal filtro «fattura attiva». 118 fatture di noleggio in archivio.

**Nel nuovo.** *Parziale.* Esiste «Multe per veicolo» (`vv` vista «costi»: multe, con pagamento trovato, pagato) e `noleggi_costi_verificati` (costi dal vecchio file confrontati con fatture e banca). **Mancano**: totali per le sei categorie su tutte le fatture dell'anno, tabella per veicolo con driver, esportazione PDF per il commercialista.

---

## 4. `/verbali-noleggio/:identificativo` Dettaglio verbale

**Scopo.** Scheda completa di un verbale: documenti (verbale, notifica, quietanza, bonifico), importo, conducente, veicolo, fattura, trattenuta.

**Dati** [codice]. Legge `GET /api/verbali-noleggio/dettaglio/{numero:path}` (il numero può contenere `/`). Scrive: `POST /api/noleggio/trattenute/{id}/conferma|rifiuta`, `/api/verbali-noleggio/correggi-trasgressore`, `/associa-pdf`, `/ricalcola-pdf`, `/correggi-importo`, `/api/auto-repair/collega-targa-driver`.

**Logica di lettura** (`verbali_fascicolo.get_verbale_detail`) [codice].
1. Cerca il verbale **prima** in `verbali_noleggio_completi`, poi in `verbali_noleggio`, per `numero_verbale`, `numero_verbale_old` o `id`.
2. Arricchisce con: dettaglio driver (nome, cognome, codice fiscale **non mostrato nell'elenco**), la **trattenuta** collegata, il veicolo (`veicoli_noleggio` per targa), la fattura (`invoices` per `fattura_id`, senza righe), il movimento banca (da `estratto_conto_movimenti`, ripiego su `prima_nota_banca` storica).
3. **Fascicolo a 4 caselle** (`_compose_fascicolo`): ogni PDF ha **un solo ruolo**, deciso dal tipo e dal nome del file (non da `source`): prima **quietanza** (parole: quietanz, ricevut, partenopay, pagopa, attestazione, pagamento), poi **notifica** (notific, relata, relatapec), il resto è «verbale» (preferisce un nome con «verbale»). Per ogni casella: `presente`, documento, documenti Drive collegati (`documenti_drive` per tipo), riferimento d'archivio (`source_files`). Per la banca: movimento e flag `banca_verificata`. Per la quietanza: fonte (`psp`) e `pagamento_documentale_verificato`.

**Azioni dell'utente** [codice].
- **Conferma / Rifiuta trattenuta**: vedi sezione 7 (ciclo di vita). Il rifiuto richiede il motivo; la conferma è idempotente.
- **Correggi importo** (`correggi-importo`): importo > 0 e ≤ 100.000 €, in centesimi. Scrive `importo`, `importo_centesimi`, `importo_fonte=correzione_manuale_da_pdf`, `importo_verificato=True`, `importo_stato=CONFERMATO_OPERATORE`, `importo_precedente`, chi/quando, e un record in `audit_log`. La correzione di un admin è una conferma: senza questi campi il pagamento non si riconcilia mai al verbale.
- **Correggi trasgressore** (`correggi-trasgressore`): testo 3-200 caratteri, spazi normalizzati. Scrive `trasgressore`, `trasgressore_verificato=True`, fonte, data; audit. **Il trasgressore non è il driver**: sono due campi separati.
- **Associa PDF** (`associa-pdf`): carica un PDF originale, controlla che sia un PDF vero, che il numero letto nel PDF **coincida** con quello del verbale (409 altrimenti), deduplica per SHA-256, lo registra in `documents_inbox` (`category=verbale_codice_strada`) e lo fa leggere dal lettore verbali.
- **Ricalcola da PDF** (`ricalcola-pdf`): rilegge i PDF già collegati (quietanze escluse) e corregge **solo conflitti documentali certi**.
- **Collega driver** (select dipendente, oppure «automatico» da fatture): vedi pagina 2.

**Casi limite.** Un verbale in quarantena si apre ma non riceve notifiche PEC né trattenute. Un file di un altro dominio (bolletta, pignoramento, documento personale) è escluso dai verbali aziendali (stato `quarantena`, motivo). Una «relazione di notificazione» non è un verbale: resta «da associare».

**Numeri reali** [dati]. 124 verbali in `verbali_noleggio` (118 attivi); 114 ricevute PagoPA (27 agganciate a un verbale, 23 «associate» come oneri/sanzioni senza verbale, 64 non associate).

**Nel nuovo.** *Parziale.* Esiste la scheda per verbale con originale apribile (`skOriginale`, «Apri verbale») e il dettaglio pagamenti; non esistono le correzioni dell'operatore (importo, trasgressore) con audit, il caricamento di un PDF su un verbale, né il ciclo della trattenuta.

---

## 5. `/noleggio/posizione` Posizione auto e driver

**Scopo.** Estratto conto in **partita doppia** di ogni auto e di ogni driver: costi in DARE, prove di pagamento in AVERE, saldo aperto.

**Dati** [codice]. `GET /api/noleggio/posizione?anno=` (+ filtri `targa`, `driver_id`), `/api/noleggio/drivers`; scrive `PUT /api/noleggio/veicoli/{targa}` (assegna driver dal select). Motore unico: `app/services/noleggio/posizione.py`.

**Logica passo per passo** (`costruisci_posizione_noleggio`) [codice].
1. Parte da `get_veicoli` (stesse fatture, verbali, veicoli e collegamenti della pagina 1).
2. **Alias delle fatture**: ogni fattura è citata con `_id`, `id` o `invoice_id`; tutte portano alla stessa chiave `P.IVA|numero fattura normalizzato`. Numeri ambigui fra fornitori diversi vengono scartati.
3. **Prove di pagamento delle fatture** (tre fonti, nell'ordine):
   - **Allocazioni bancarie confermate** (`bank_payment_allocations` con `status` in confirmed/confermata/confermato): prova più precisa, con quota in centesimi.
   - **Prima nota banca con fattura**: è prova **solo se c'è l'estratto conto** (`estratto_conto_id` / `movimento_bancario_id`). Righe con più fatture e senza allocazioni sono scartate come ambigue («non si spartisce a occhio»). Righe senza estratto = **pagamento dichiarato**, mostrato a parte e **non chiude il saldo** (`avere_non_verificato`).
   - **Movimenti di estratto conto** che citano direttamente la fattura.
4. **Spartizione dei pagamenti cumulativi** (`ripartisci_centesimi`, metodo dei resti maggiori): una prova si divide prima fra le targhe della fattura in proporzione ai costi di ciascuna, poi fra le categorie della targa in proporzione ai totali. Nessun centesimo perso; pesi nulli → tutto alla prima quota.
5. **Righe per veicolo**: per ogni record di costo una riga `costo` con DARE = totale (centesimi), `pagato` = quota AVERE, `residuo`. Stato: `storno` se DARE ≤ 0; `pagata` se AVERE ≥ DARE; `parziale` se AVERE > 0; `aperta`. Nota di credito = riga `storno` in AVERE. Ogni prova = riga `pagamento` (stato `verificata` se banca verificata, altrimenti `dichiarata`).
6. **Verbali** (`_righe_verbali_veicolo`): per ogni numero verbale **una sola scheda**. Se il verbale è già riaddebitato in fattura, costo e pagamento stanno nelle righe fattura. Se arriva solo dalla posta: riga costo con **importo verificato** (se non c'è: «importo da verificare», DARE nullo); se c'è prova (ricevuta pagoPA, PayPal, movimento banca, o «pagato documentalmente») → riga `pagamento` con la **fonte della quietanza**. Etichette fonte: PartenoPay, Mooney (anche «paytipper»), PayPal, PagoPA, Banca BPM; se nessuna prova, nessun canale inventato. Dati scheda: data fatto, **driver competente alla data dell'infrazione**, in fattura sì/no, importo riaddebito e importo verificato, trattenute collegate.
7. **Driver della riga** = `driver_alla_data(veicolo, data del costo)`; **il pagamento segue il costo che salda** (un canone di marzo pagato ad aprile pesa su chi aveva l'auto a marzo).
8. **Per driver**: somma DARE/AVERE delle righe + conteggio verbali, verbali aperti, importo verbali (riaddebito se in fattura, altrimenti importo verificato), trattenute. Chiave `__senza_driver__` per «da assegnare».
9. **Driver attuale**: campo `driver`/`driver_nome`; se vuoto lo legge dall'assegnazione aperta dello storico (`al` assente) — bug 28/10: tre auto risultavano «non assegnate» pur con storico aperto.
10. **Candidati da banca**: uscite bancarie (importo < 0) con testo «ALD AUTOMOTIVE / AYVENS / ARVAL / LEASYS / LEASEPLAN / COMUNE DI NAPOLI» che **nessuna relazione spiega** (no `fattura_id`, `ricevuta_pagopa_id`, `verbale_id`, `numero_verbale_collegato`, non usate come prova). Sono una **lista da lavorare**, mai pagamenti attribuiti. «Comune di Napoli» = per verbale, gli altri = per fattura.
11. **Controlli** esposti: auto senza driver (contratto non chiuso), fatture senza pagamento, verbali senza quietanza, verbali senza targa (+ 10 esempi), pagamenti senza documento, pagamenti dichiarati non verificati.
12. Ordine: veicoli con contratto aperto prima, poi saldo decrescente, poi targa.

**Azioni.** «Assegna driver» da select (scrive il driver attuale con `PUT veicoli/{targa}` → vedi storico alla pagina 1).

**Regola**: «dare = costi documentati, avere = prove strutturate; **mai per solo importo**» [codice].

**Numeri reali** [dati]. Non calcolati (dipendono dall'anno). 272 allocazioni bancarie in `bank_payment_allocations` (tutte le fatture, non solo noleggio); 14.001 movimenti di estratto conto.

**Nel nuovo.** *Parziale.* Esiste la riconciliazione per targa (`noleggi_riconciliazione_targa`) e la vista pagamenti PagoPA per verbale; non c'è la partita doppia per auto e per driver, la spartizione dei pagamenti cumulativi, i «pagamenti dichiarati non verificati» né il saldo per driver.

---

## 6. `/noleggio/fascicoli` Fascicoli noleggio

**Scopo.** Un fascicolo documentale **per veicolo** (ID immutabile), con fonti di tutti gli anni e posizione contabile dell'anno scelto.

**Dati** [codice]. Elenco: `GET /api/noleggio/veicoli` (cerca per targa, marca, modello, noleggiatore, contratto, driver). Scheda: `GET /api/noleggio/veicoli/{targa}/fascicolo?anno=`. Collezioni: `noleggio_fascicoli`, `entity_relations`, `documents_inbox`, `audit_log`. Scrittura: `save_vehicle_dossier` (non da questa pagina: da procedure di revisione).

**Logica** (`app/services/noleggio/fascicolo.py`) [codice].
1. Il fascicolo ha id `vehicle:<id del veicolo>`. Il veicolo **deve avere `id`** (409 se manca).
2. Una **fonte** può entrare solo se ha una **prova di identità** strutturata con citazione e posizione:
   - la targa stampata nella fonte coincide con la targa del veicolo **e** compare nella citazione (confronto esatto, non parziale), oppure
   - il numero di contratto stampato coincide con quello del veicolo e compare nella citazione, oppure
   - la fattura citata è **attribuita** al veicolo (targa o contratto presenti nella fattura, oppure collegamento manuale a quella targa) e il suo numero compare nella citazione.
   - Se la fonte cita un'altra targa → rifiutata. Se cita un contratto diverso **senza** targa esatta → rifiutata. Se cita la targa ma un contratto diverso → ammessa con marcatore `contract_conflict` (anagrafica invariata).
   - Un collegamento fattura-veicolo **revocato**, o a un altro veicolo, blocca tutto.
3. **Originale verificato**: per i documenti serve SHA-256 locale = SHA-256 riletto da Drive (`drive_readback_sha256`) + `drive_file_id`. Per le email serve l'id Gmail esadecimale. Una fonte generica resta nel «cestino» del fornitore (non entra).
4. Lettere di recupero crediti: contengono una **dichiarazione datata** (`claimed_amount_as_of`) con ambito `vehicle` o `multiple_vehicles`; se la lettera cita più targhe il totale è del documento, **non di ogni veicolo** (serve riparto esplicito che quadri al centesimo). Resta separata dal saldo contabile («creditor_claim_not_ledger_balance»).
5. **Validazione a lotto, poi scrittura atomica** con transazione: relazioni `contains_source` in `entity_relations` (stato confermato, regola `reviewed_exact_vehicle_reference`), documento in `documents_inbox` (categoria noleggio), record fascicolo con impronta del contenuto (se uguale, nessuna scrittura), voce in `audit_log` con `financial_writes: 0`. Un collegamento **revocato** non si riapre senza nuova decisione esplicita.
6. **Lettura**: fonti storiche (tutti gli anni) + posizione canonica filtrata per anno (pagina 5): fatture/costi, pagamenti, candidati bancari che citano **esattamente** targa, contratto o numeri di fattura, documenti, comunicazioni (email, lettere, lettere di recupero), richieste di recupero, controlli (`revoked_source`, `contract_conflict`, `dated_creditor_claim`, `no_archived_sources`, `unassigned_bank_references`). Link all'originale per ogni fattura e per ogni movimento.
7. Tempi misurati: log `noleggio.fascicolo tempi` (un fascicolo da 53 s fu ottimizzato leggendo le relazioni per chiave).

**Casi limite.** «Il solo nome del file o il solo fornitore non identificano l'auto» (regola scritta nel codice). Nessuna scrittura finanziaria.

**Numeri reali** [dati]. 7 fascicoli; 3 veicoli (su 5 incompleti) non hanno fascicolo.

**Nel nuovo.** *Presente in parte.* `noleggi_veicoli_documenti_elenco` collega ai veicoli i documenti il cui **testo** cita la targa (categorie Auto e noleggio, Assicurazioni, PEC, Riscossione, Verbali, PagoPA); scheda per targa con originali apribili. **Mancano**: prova di identità strutturata (citazione + posizione), controllo SHA-256 riletto, dichiarazioni datate dei creditori con riparto, revoca dei collegamenti, fascicolo per `id` immutabile con audit.

---

## 7. Trasversale noleggio: legami, costi, responsabilità, scadenze, conducente

### 7.1 Come un verbale si lega a veicolo, conducente, contratto, fattura e pagamento [codice]
- **Chiave di identità**: `numero_verbale` (unico per verbale), oppure IUV (18 cifre che iniziano per 0 o 3; `iuv`, `codice_avviso`). Senza numero **né** IUV il documento resta «da revisionare».
- **Lettura del PDF** (`leggi_documento_verbale`, un solo lettore, **mai dal nome del file**): numero (dal testo; il nome file solo se il testo non lo contiene), IUV, targa (`[A-Z]{2}\d{3}[A-Z]{2}`), importo con provenienza (`importo_fonte`) e conflitti risolti, data pagamento, data violazione, ora (`alle ore hh:mm`), articolo CdS e commi, luogo (via/viale/piazza/corso), «obbligato in solido», «società di locazione», **importo ridotto** («entro 5 giorni … pagamento di Euro …») e **ordinario** («dal sesto al sessantesimo giorno» / «entro 60 giorni»), numero registro, data emissione. Se il testo manca (scansione) non c'è lettore AI: il documento resta «da revisionare» e lo legge l'agente (`agenti_proposte`); la conferma del titolare porta numero, IUV, targa, importo come `parsed_metadata`.
- **Tipo di documento**: se è una ricevuta (marcatori ricevuta pagoPA, o parser ricevute positivo) → `import_receipt`; se «modulo comunicazione dati conducente» → `comunicazione_conducente` (documento presente, invio non provato); se «relazione di notificazione» → «da associare»; se bolletta luce/gas, pignoramento presso terzi, targa di auto personale o intestato a una persona senza il nome dell'azienda → **escluso** (`quarantena` + motivo).
- **Veicolo**: `_vehicle_context(targa, data/ora del fatto)`. Targa non in flotta → `targa_in_flotta=False`, `targa_stato=da_verificare` (nessun veicolo creato). Targa non univoca → candidati + `driver_requires_review`. Targa in flotta → `veicolo_id`, `contratto`, `fornitore_noleggio`.
- **Conducente**: **solo** dallo storico `assegnazioni` alla data **e ora** del fatto (`driver_alla_data`). Regole:
  - evento `AAAA-MM-GG` senza ora copre tutto il giorno: se in quel giorno l'auto è passata di mano, i due driver sono **candidati** e non se ne sceglie uno («assegnazioni sovrapposte alla data»);
  - storico che non copre l'istante → `driver=None`, «da assegnare»;
  - riga senza ora = giorno intero (dal 00:00 del `dal` alle 23:59:59 dell'`al`);
  - tutte le persone coperte sono «pool» → «veicolo in pool», nessuno;
  - senza storico o senza data → ripiego sul driver attuale con fonte `driver_attuale` (visibile).
  - La **data di riferimento** è la data/ora della **violazione**, non quella dell'atto redatto; con la sola data atto si ripiega dichiarandolo (`data_evento_verbale` → fonte `data_verbale`). Le date `gg/mm/aaaa` dei vecchi import si convertono in ISO.
- **Contratto**: il veicolo porta `contratto` (numero) e `codice_cliente`; il verbale eredita `contratto` e `fornitore_noleggio` dal veicolo. Una fattura senza targa si lega per contratto (pagina 1, punto 5). Lettere e comunicazioni si legano al fascicolo per contratto o targa esatti (pagina 6).
- **Fattura del noleggiatore**: due campi canonici `fattura_id` e `fattura_numero` + provenienza `fattura_collegamento`. Tutti i campi legacy (`fattura_associata_*`) si **leggono** ancora ma non si scrivono più. Importo, data e fornitore **non si copiano**: si leggono dalla fattura. Il collegamento **non è un pagamento**. Quando la fattura arriva dopo il pagamento, la «nota al consulente» già scritta si completa con il riferimento (`completa_nota_consulente`).
- **Verbale nato da fattura** (`FATTURA_SPESA_NOLEGGIO`): quando arriva il PDF del verbale con lo stesso numero (o `numero_registro`/`numero_atto`) lo **completa** invece di creare un duplicato; se i candidati sono più di uno, o la targa è diversa → «da revisionare».
- **Pagamento**: ordine dei canali (`trova_pagamento_verbale`) e regole:
  1. **PayPal** (`paypal_transactions`): per IUV, per numero verbale nel soggetto/campi collegati, o per **targa + importo ± 2 € (prefiltro)** ma la decisione è **uguale al centesimo**. Deve esserci **un solo candidato**; altrimenti niente. PSP mappato per `paypal_account_id` (Intesa, Mooney/PayTipper).
  2. **Gmail** (ricevute da `noreply-checkout@ricevute.pagopa.it`, `noreply_paytech@mooney.it`, `partenopay@ext.comune.napoli.it`, `partenopay@comune.napoli.it`): ricerca per IUV o numero; parser multi-formato (codice avviso 18 cifre, verbale, targa, ente creditore, PSP, metodo, codice transazione, data, totale); il PDF allegato completa i campi mancanti; il default PSP/metodo dipende dal mittente. Deve esserci **un solo candidato** con importo uguale al centesimo.
  3. **Estratto conto**: servono **un riferimento esplicito** (IUV, numero o targa nella descrizione) **e** importo uguale al centesimo **e** movimento di **uscita** nella finestra **dalla data del verbale a +120 giorni**; **un solo candidato**.
  4. Le due attese sono **indipendenti**: dopo la ricevuta si continua a cercare la banca; dopo la banca si continua a cercare la ricevuta.
- **Applicazione del pagamento** (`applica_pagamento_a_verbale`): l'importo pagato deve essere uguale al centesimo all'importo del verbale (o, per ricevuta pagoPA, compatibile col ridotto/ordinario). Stato: **riconciliato** (prova documentale + banca), **pagato** (solo prova documentale: ricevuta pagoPA, PayPal, id Gmail), **attesa_quietanza** (solo banca). Il bonifico/banca da soli **non** chiudono il verbale. Aggiorna anche la gamba inversa (`verbale_id` su transazione PayPal / movimento / ricevuta).
- **Ricevuta pagoPA → verbale** (`_associate_receipt_to_verbale`): per IUV (anche codice avviso con prefisso `3`, `payment_modules.code`) o numero; compatibilità importo: = importo, oppure = ordinario, oppure = ridotto **ma** se la notifica è provata da PEC e il pagamento è **dopo la scadenza del ridotto**, la ricevuta non chiude. Un solo candidato compatibile. Se il verbale non esiste: la ricevuta resta **«senza verbale»** con alert `RICEVUTA_PAGOPA_SENZA_VERBALE`, e si aggancia da sola all'arrivo del verbale (`aggancia_ricevute_in_attesa`). **Una ricevuta non crea mai un verbale** (decisione 02/10/2026).
- **Bonifico** (`verbali_bonifici`): riconosce solo causali che dicono esplicitamente «verbale n. …», «integrazione verbale», «codice obbligazione» (18 cifre; si completa dal testo se troncato) o un numero CdS (`[ABTZS]\d{11}` seguito da «del», «targa», «not.») con beneficiario Comune/Polizia. Unico candidato per numero o codice obbligazione → scrive la prova in `pagamenti_documentali`; zero → `ATTESA_VERBALE_ORIGINALE`; più → `VERBALE_AMBIGUO`. **Il pagamento non attribuisce mai il conducente.** Auto in flotta → `ambito_verbale=societa_noleggio`.
- **«Pagamento probabile»** (`verbali_pagamento_probabile`): bonifico a un ente (testo con comune/polizia/prefettura/pagopa/città metropolitana/motorizzazione, oppure tutte le parole significative del nome ente del verbale) con **stesso importo al centesimo**, uscita, nella finestra **dalla notifica provata a +60 giorni**, con importo **coerente col termine** (ridotto entro 5 giorni, ordinario dopo). Un candidato = proposta; più = ambiguo. **Non cambia stato, non segna la banca verificata**, scrive `pagamento_probabile.da_confermare`.

### 7.2 Come si calcolano i costi [codice]
- Canoni, pedaggio, bollo, extra, riparazioni, verbali: categorie della pagina 1; totale = imponibile + IVA di riga.
- Verbali: costo per il noleggiatore = riga riaddebito in fattura (spese di gestione/notifica, con IVA); costo della sanzione = importo del verbale **verificato**.
- Posizione: DARE/AVERE in centesimi interi (`Decimal`), spartizione per resti maggiori (pagina 5).
- **Importo atteso del verbale** (`verbali_importo_atteso`, decisione del titolare 02/10/2026): dopo **5 giorni** dalla notifica **provata da PEC** l'importo atteso passa da solo all'ordinario (`importo_ordinario`), se il verbale lo riporta. Il ridotto resta in `importo_ridotto` e nello `storico`. Non si applica se: il verbale è chiuso/pagato; c'è una prova di pagamento (ricevuta, PayPal, quietanza, data pagamento); la notifica non è da PEC; manca l'ordinario; il giro è già stato fatto (`importo_atteso_fonte=ordinario_dopo_5_giorni`, idempotente con claim sul marcatore). Genera l'alert `VERBALE_IMPORTO_ORDINARIO`; l'alert si chiude quando il verbale è pagato o chiuso. Bug corretto: quattro verbali pagati al ridotto avevano `importo` riscritto.
- **Scadenza ridotto** = notifica + 5 giorni di calendario; **solo se cade di domenica o in una festività nazionale slitta** al giorno dopo (il sabato resta feriale) [codice].

### 7.3 Chi risponde: azienda o persona [codice]
- **L'azienda paga** la sanzione (e la spesa di notifica del noleggiatore) per i verbali sulle auto a noleggio.
- **La persona risponde per recupero**: se il verbale ha un `driver_id` (da storico alla data) e risulta **pagato con quietanza**, nasce la **proposta di trattenuta in busta**. Mai alla sola assegnazione del driver; mai con un pagamento dichiarato o con la sola banca (`verbale_pagato_con_quietanza`: stato pagato/riconciliato **e** pagato documentalmente o quietanza ricevuta o ricevuta pagoPA).
- **Veicolo personale** (auto del titolare, non dell'azienda): la multa non entra nei verbali aziendali (nel vecchio: documento escluso).
- **Trasgressore ≠ driver**: il trasgressore (chi è nominato nel verbale) si corregge a parte.

### 7.4 Ciclo della trattenuta (`trattenute_verbali_service`) [codice]
Stati: `proposta` → `confermata` → `comunicata_consulente` → `in_attesa_cedolino` → `recuperata_in_busta` | `non_trovata_nel_cedolino` | `esclusa` | `da_verificare`; `da_applicare` = vecchio nome di proposta.
1. **Nascita** (`proponi_trattenuta_verbale_pagato`, l'unico punto): richiede verbale con `id`, `driver_id` (o CF), quietanza e **importo pagato > 0**. Idempotente per verbale.
2. **Record**: dipendente, matricola, CF, verbale, targa, data infrazione, `importo_da_recuperare` = importo pagato dalla società (se 0, importo verbale), `mese_cedolino_suggerito` = **mese successivo alla data di pagamento** (`mese_successivo`; se la data manca, mese successivo a oggi), nota consulente di default, descrizione «TRATTENUTA VERBALE n - Targa».
3. **Nota al consulente** (`note_presenze_consulente` + foglio presenze HR `attendance_note_presenze`): scritta una volta (id `nota_trattenuta_verbale_<id>`), nel **mese successivo al pagamento**, nel giorno del verbale; contenuto minimo: numero, targa, data **e ora** del fatto, importo pagato, data pagamento, IUV/riferimento prova, conducente alla data, costo di notifica con fattura (se collegata) — altrimenti «verrà addebitato anche il costo di notifica (fattura non ancora collegata)» —; si completa quando arriva la fattura.
4. **Conferma** (solo il titolare, rotta admin): `proposta`/`da_verificare`/`da_applicare` → `confermata`, idempotente; scrive chi/quando/motivo nello `storico` e nell'audit; claim atomico (due conferme = una sola voce).
5. **Rifiuto**: motivo obbligatorio → `esclusa`; ritira la nota al consulente.
6. **Messa in busta** (HR): solo da confermata/comunicata → `in_attesa_cedolino` con mese e anno; **una sola busta** (seconda busta = errore 409).
7. **Verifica sul cedolino** (all'import del cedolino e retroattiva): cerca nel testo del cedolino le parole «trattenuta verbale», «multa», «recupero verbale», «trattenuta dipendente», «addebito auto» (senza campi binari: una sequenza base64 può contenere «multa» per caso). Trovata → `recuperata_in_busta`; non trovata nel mese atteso → `non_trovata_nel_cedolino` + alert `TRATTENUTA_NON_IN_CEDOLINO`. La verifica retroattiva guarda i cedolini dal mese atteso in poi.
- **Dati reali** [dati]: 23 trattenute, **tutte in stato `proposta`**, 23 note al consulente, 0 confermate: il titolare non ha ancora confermato nulla.

### 7.5 Scadenze di notifica [codice]
- **Data di notifica** = data della **PEC** (non la ricezione di una mail). Marker `data_notifica_fonte=pec`; vale la **prima** PEC.
- **Termini**: pagamento ridotto = notifica + 5 giorni (con slittamento festivi, vedi 7.2); ricorso al **Giudice di Pace** = + 30 giorni; ricorso al **Prefetto** = + 60 giorni. Scritti in `scadenze_ricorso` e in ogni voce di `notifiche_pec`.
- **Aggancio PEC** (`aggancia_notifiche_pec`): legge la copia conforme («Verbale n. A… – cronologico Registro n. … data verbale …»), ricava il numero, lo cerca fra i verbali **veri** (non righe `VERB-…`, non quarantena); un solo verbale → registra la notifica (idempotente per id PEC `[upecNNNN]`), aggiorna la scadenza «sconto» dell'attesa `DECISIONE_VERBALE`; zero verbali → resta «da agganciare» (con `crea_verbali=True`, cioè nel giro automatico, nasce un verbale «da notifica» senza originale, `DA_ACQUISIRE_VERBALE`, con importi letti dai documenti); più verbali → ambigua. Giro giornaliero previsto alle 07:10 (oggi ritirato) con esito in `sistema_stato`.
- **Promemoria** (`_schedule_verbale_notifications`): per ogni verbale con data di notifica crea 4 notifiche idempotenti: giorno 0 «verbale ricevuto», +3 «sconto 30% tra 2 giorni», +4 «sconto 30% domani», +5 «sconto scaduto». [dati: 176 in attesa, mai inviate]
- **3 attese per verbale** (`workflow_expectations`): `DECISIONE_VERBALE` (esiti ammessi: pagare ridotto, pagare ordinario, ricorso, reintestazione), `EVIDENZA_PAGAMENTO_VERBALE` (ricevuta pagoPA, bollettino, carta, PayPal, Nexi, Pagobancomat), `RISCONTRO_FINANZIARIO_VERBALE` (movimento bancario, addebito carta, PayPal, Nexi, Pagobancomat). [dati: 95 verbali x 3 = 285, tutte `ATTESO`]
- **Agente «Auto»**: «oltre termine senza prova» = scadenza del verbale, oppure **notifica + 60 giorni**; senza nessuna delle due date il verbale non si valuta (46 verbali oltre termine, 40 non valutabili per mancanza di date) [codice+dati].

### 7.6 Rinomina conducente [codice]
- **Non c'è nel vecchio** un comando «rinomina conducente» per i verbali. Il conducente si cambia in 4 modi: (a) `PUT veicoli/{targa}` con nuovo driver = nuova riga di storico con `dal`=adesso; (b) modifica dell'elenco `assegnazioni` con `dal`/`al` espliciti; (c) `collega-driver-massivo` dallo storico; (d) `collega-targa-driver` dal modale. Il **trasgressore** si corregge con `correggi-trasgressore` (testo 3-200 caratteri, audit con valore precedente). Il verbale già associato **non viene riscritto** da un cambio di driver del veicolo: `collega-targa-driver` riempie solo i verbali **senza** driver; la richiesta storica resta valida («il verbale di marzo va a chi aveva l'auto a marzo»).
- L'assegnazione storica porta nei dati la **fonte**: foglio «Driver per periodo», riga, impronta SHA-256, file Drive, «confermato dal titolare», «fonte_autorita: regole del titolare 25/10/2026» [dati].

**Nel nuovo (sezione 7).** *Parziale.* Presente: lettura PDF dal contenuto, importi a 5/60 giorni/ruolo, esito per scaglione (5 gg, 6-60 gg, oltre 60), ricevute PagoPA agganciate, pagamenti da bonifici, banca con importo e data **solo se unico candidato** (migrazioni con elenco da confermare), conducente scritto dal titolare con periodo e fonte, veicoli personali. **Mancano**: trattenute in busta e nota al consulente; promemoria 5/3/4 giorni; scadenze ricorso (30/60 giorni); `workflow_expectations`; stato di lavoro del verbale; «pagamento probabile» come proposta; importo atteso che passa all'ordinario con alert; quarantena duplicati; priorità «prima completa, poi aggiungi».

---

## 8. `/learning-machine` Learning Machine (e Universale)

**Scopo.** Insegnare al gestionale a **classificare per centro di costo** le fatture dei fornitori (e gli F24), e raccogliere statistiche di apprendimento. Sei schede: Fornitori e keywords, Pattern assegni, Documenti (email), Dashboard, Regole, Universale.

**Dati** [codice].
- Fornitori: `GET /api/fornitori-learning/stats|lista|non-classificati|centri-costo-disponibili`, `POST /salva|riclassifica-con-keywords|classifica-da-contenuto|classifica-ai`, `DELETE /{id}`, `GET /suggerisci-keywords/{fornitore}`, `POST /associa-magazzino`, `/classifica-f24`, `/riclassifica-f24/{id}`.
- Assegni: `GET /api/assegni/learning/stats-avanzate`, `POST /api/assegni/learning/learn`.
- Documenti: `GET /api/learning-machine/dashboard|regole-apprese|documenti|statistiche-feedback`, `POST /feedback|scan`, `DELETE /reset-learning`.
- Universale: `GET /api/learning-universal/status|results|suggestions/{modulo}`, `POST /train/all|apply-suggestions`.
- Collezioni: `fornitori_keywords` (conoscenza per fornitore), `invoices` (campi `centro_costo_id`, `centro_costo`, `centro_costo_nome`, `classificazione_fonte`, `classificazione_confidence`), `f24_unificato`, `assegni_learning`, `documenti_classificati`, `learning_rules`, `learning_feedback`, `learning_results`, `agenti_apprendimenti`.

**Come impara e che cosa memorizza.**
1. **Conoscenza per fornitore** (`fornitori_keywords`): una riga per fornitore con id `fk_<nome normalizzato>`, `fornitore_nome`, `fornitore_nome_normalizzato`, `keywords`, `centro_costo_suggerito`, `centri_costo_ammessi`, `modalita_classificazione` (**sempre «per_contenuto»** nelle nuove configurazioni), `note`, `fatture_count`, `totale_fatture`, date. Nella collezione convivono **due schemi** (pagina: `fornitore_nome`; event bus: `ragione_sociale`) e il codice li accetta entrambi.
2. **Normalizzazione del nome**: minuscolo, tolti i suffissi (` srl`, ` s.r.l.`, ` spa`, ` s.a.s.`, ` snc`, ` srls`, ` unipersonale`, ` di `, ` coop.`, ` onlus`).
3. **Keyword proposte** (`suggerisci-keywords`): frasi dalle descrizioni delle righe, scartando congiunzioni e termini di **documento e logistica** (ddt, bolla, trasporto, spedizione, ordine, fattura, riferimento, colli, resa, pagamento, totale, sconto, iva, listino, contributo conai, spese…), unità di misura e taglie (pz, kg, gr, lt, ml, xl…), mesi. Tiene solo keyword con **più di 3 caratteri**.
4. **Salva** (`/salva`): se manca il centro di costo usa la sentinella «**MISTO_PER_CONTENUTO**» (ogni fattura decisa dal suo contenuto, per fornitori come i grossisti o i marketplace). Conta le fatture e il totale del fornitore. Upsert per nome normalizzato.

**Come decide** (`app/services/learning_machine_cdc.py`) [codice].
- **44 centri di costo** per un bar/pasticceria (ATECO 56.10.30), ciascuno con codice di bilancio (es. B6.1.1 «Caffè e bevande calde»), **percentuali di deducibilità IRES/IRAP e detraibilità IVA** (es. noleggio auto e carburante: 20% IRES, 40% IVA; assicurazione auto 20% / 0%; telefonia 80%; IMU 50%; affitto 0% IVA), lista keyword e fornitori noti. 99 = «Altri costi non classificati». Raggruppati in settori CDC-01 Bar, 02 Pasticceria, 03 Gelateria, 04 Rosticceria, 90 Personale, 91 Consulenti, 99 struttura.
- **Punteggio per contenuto** (`classifica_fattura_per_centro_costo`): per ogni centro somma `len(keyword) × 2` per ogni keyword presente nel testo (descrizione + righe), **parole brevi (≤ 4 lettere) solo come parola intera** («tre» non è «extreme»). Vince il punteggio più alto; `confidenza = min(punteggio / 50, 1)`.
- **Ordine di decisione**: (1) contenuto delle righe; (2) se nessuna keyword e tutte le righe sono beni strumentali sopra 516,46 € (riconoscitore dei cespiti, esclusi auto, immobili, telefoni, servizi) → «15.1 Acquisto beni strumentali» con confidenza 0,65; (3) fornitore noto dalla tabella (confidenza 0,65); (4) keyword nel nome del fornitore (confidenza ≤ 0,6); (5) «Altri costi» (confidenza 0,1).
- **Piccole attrezzature**: se il centro è 5.3 (beni < 516,46 € a deduzione integrale) ma la somma delle righe supera **516,46 €** (art. 102 TUIR) la classificazione è marcata `sopra_soglia_516` con confidenza ≤ 0,4 e nota («verificare se va a cespite»).
- **Con apprendimento** (`classifica_fattura_con_learning`): prima cerca la configurazione del fornitore (nome normalizzato contenuto in uno dei due, o viceversa). Se è «misto» → solo contenuto, limitato ai `centri_costo_ammessi`. Se ha un **centro scelto dall'utente** → vince su tutto (confidenza 0,95, fonte `keywords_personalizzate`). Se ha solo keyword → le aggiunge al testo (fonte `keywords_apprese`, confidenza ≥ 0,6). Altrimenti la **tabella statica**.
- **Decisione «sicura»** (`contenuto_decide_con_margine`): il centro migliore è l'unico che combacia, **oppure** stacca il secondo di almeno il doppio, **oppure** la confidenza supera la soglia (default 0,3). Altrimenti la fattura resta **ambigua**, mai classificata a caso.
- **Azioni di massa** [codice]:
  - **Riclassifica con keywords**: per ogni fornitore configurato, le sue fatture ancora «da classificare» (centro «Altri costi non classificati» o assente) prendono il centro scelto; per fornitori misti solo se il contenuto decide con margine.
  - **Classifica da contenuto** (soglia 0,3, fino a 4.000 fatture): configurazione fornitore prima, poi contenuto solo se «sicuro»; il resto → ambigue.
  - **Classifica con AI** (solo le ambigue, fino a 25-50): manda a Claude righe (massimo 6, 120 caratteri) e elenco centri; risposta JSON `{id, centro_costo_id, confidenza, motivo}`; **applica solo se confidenza ≥ 0,6** e il centro è uno dei 44; altrimenti resta ambigua. Richiede `ANTHROPIC_API_KEY`.
  - **Associa magazzino**: collega i prodotti del magazzino ai fornitori configurati con mappa centro → categoria (caffè, bevande, dolci, gelato, snack, alimentari, utenze, attrezzature, pulizia, packaging).
  - **F24**: sul tributo di **importo maggiore** del modello; ricerca nella tabella `TRIBUTI_F24_MAPPING` (51 codici) o per prefisso (60xx IVA, 10xx ritenute → personale o commercialista, 17xx addizionali, 20xx IRES, 38xx/391/393 IMU o IRAP, sezione INPS → personale, locali → IMU).
- **Scheda «Documenti»** (`learning_machine.py`): classifica email in **23 categorie** (F24, buste paga, fatture fornitori, INPS contributi/FONSI/dilazioni, Agenzia Entrate, rottamazione, verbali multe, noleggio auto, bonifici stipendi, estratto conto, assicurazione, dimissioni, contratti lavoro, TFR, INAIL, TARI, IMU, utenze, legale, HACCP, certificati medici). Punteggio: **+1 per keyword nel testo, +2 se nell'oggetto, +1,5 per keyword apprese**; `confidenza = punteggio migliore / somma dei punteggi × 100`; nessuna keyword → NON_CLASSIFICATO. **Feedback**: la correzione dell'utente cambia la categoria, salva il feedback e aggiunge le keyword date (`keywords_extra`, con contatore) + fino a 3 parole dall'oggetto (lunghe > 4 lettere, alfabetiche) in `keywords_auto`. `reset-learning` (solo admin) **cancella** regole e feedback.
- **Scheda «Pattern assegni»**: `/learn` legge gli assegni con beneficiario, raggruppa per fornitore normalizzato, calcola min/max/medio importo, 5 importi più frequenti, keyword dalle descrizioni, e aggiorna `fornitori_keywords` solo per fornitori con almeno 2 assegni. `stats-avanzate`: totale (esclusi i fogli vuoti del carnet: «Health Score 45,9%» fuorviante), con beneficiario, con fattura, per stato, per tipo associazione, duplicati, `health_score = con beneficiario / totale × 100`. **Non abbina niente** (le funzioni «smart» sono state tolte il 28/09/2026).
- **Learning universale** (`learning_universal.py`): «addestra» su fornitori (conteggio metodi di pagamento e parole nelle ragioni sociali), pagamenti (giorni fattura→pagamento, 0-365, per fornitore con ≥ 3 casi: media, coerenza), movimenti bancari (5 parole più frequenti per categoria → regole con confidenza `min(1, frequenza/10)`), stagionalità corrispettivi (media per mese; picco > 120% e debole < 80% della media), assegni (% collegati). Pattern di pagamento: mensile (media 25-35 gg, 0,9), trimestrale (85-95), annuale (360-370), bisettimanale (13-16), altrimenti irregolare 0,5. «Progresso» = totale documenti / 1.000, massimo 100%. **Applicazione**: `apply-suggestions` (solo admin, audit) categorizza i movimenti bancari **senza categoria** con le keyword delle regole, **solo se confidenza ≥ 0,7 (soglia minima non aggirabile; nan bloccato)** e solo per i `suggestion_ids` scelti. Legge collezioni (`movimenti_banca`, `f24_payments`, `bonifici`, `fornitori`) che nel database attuale **non hanno questi nomi**: il risultato è quasi sempre vuoto [non verificato sui nomi esatti; vedi dati].
- **LearningCervello** (agente): `agenti_apprendimenti` con `occorrenze` e `confidenza = min(1, occorrenze/10)`; suggerisce se `confidenza ≥ 0,6`. Unica regola reale oggi: avviso se ci sono fatture non pagate create da più di **60 giorni**.

**Stati e valori.** Fonte della classificazione di una fattura: `tabella_statica`, `keywords_personalizzate`, `keywords_apprese`, `contenuto_fattura`, `ai`, e (visti nei dati) `profilo_fiscale_fornitore`, `profilo_fiscale_ambiguo` [dati].

**Numeri reali** [dati].
- `fornitori_keywords`: **143** righe, **nessuna con centro di costo scelto e nessuna con modalità** (tutte auto-create, ~3 keyword); le collezioni `documenti_classificati`, `learning_rules`, `learning_feedback`, `learning_results`, `assegni_learning`: **non esistono (0 righe)**.
- Fatture 2.748: 2.428 classificate dalla **tabella statica** (459 finite in «Altri costi non classificati»); 70 dal contenuto (27 in «Altri costi»); 14+14 dal profilo fiscale del fornitore (14 ambigue); **222 senza classificazione**.
- Assegni: 375, tutti «incassato».
- `agenti_apprendimenti`: non presente.

**Nel nuovo.** *Mancante* come pagina e come classificazione per **centro di costo**. Esiste invece, e fa un lavoro diverso, il **motore a regole** (`0322_motore_riconoscimento_a_regole`: tipo documento letto dal contenuto con regole in tabella) e le regole di riconoscimento dei bonifici/banca (`regolebanca`). Non ci sono: i 44 centri con deducibilità/detraibilità, le keyword per fornitore apprese dall'utente, la classificazione AI delle righe ambigue, le percentuali IRES/IVA per centro, lo schema «misto per contenuto», il punteggio con margine «sicura/ambigua». La pagina è in `PAGINE_DA_COSTRUIRE.md` (non spuntata).

---

## 9. `/strumenti` Verifica coerenza

**Scopo.** Un semaforo (OK / ATTENZIONE / CRITICO) sulla coerenza dei dati dell'anno scelto: IVA, F24, banca. Due schede: Riepilogo e Discrepanze.

**Dati** [codice]. `GET /api/verifica-coerenza/completa/{anno}` (la pagina usa solo questa). Altre rotte esistenti: `/iva/{anno}/{mese}`, `/discrepanze/{anno}?severita=`, `/widget`, `/confronto-iva-completo/{anno}` (usata da Dashboard e Gestione IVA, cache 120 s fino a 1.800 s), `/verifica-bonifici-vs-banca/{anno}`, `/riepilogo-giornaliero`. Un errore mostra «Verifica non disponibile: i dati non possono essere dichiarati coerenti» (mai un falso OK).

**Regola generale** [codice]. `_aggiungi_discrepanza` registra una differenza solo se `|trovato − atteso| > 0,01 €`. Stato generale: **CRITICO** se c'è almeno una critica; **ATTENZIONE** se c'è almeno un avviso; altrimenti **OK**. Severità: critical / warning / info.

**I controlli, uno per uno** (`app/services/verifica_coerenza.py`) [codice].
1. **IVA mensile, credito (acquisti)**: per ogni mese 1-12 legge **lo snapshot della liquidazione** (`get_iva_period_snapshot`). Usa la **competenza fiscale completa** (IVA detraibile di tutte le fatture attribuite al mese, anche già usate), non il residuo disponibile. Nota di credito = IVA negativa.
2. **IVA mensile, debito (vendite)**: IVA dei **corrispettivi RT** (da `totale_iva` o `riepilogo_iva`, mai inventata dal lordo; documenti duplicati esclusi per chiave) + **fatture emesse fuori dai corrispettivi** (`ricavi_autonomi`; quelle «da confermare» rendono il mese non verificabile).
3. **Stato del periodo** (`stato_temporale_periodo`): mese futuro = `NON_ANCORA_DOVUTO`; mese corrente = `IN_FORMAZIONE`; mese concluso calcolato = `CALCOLATO`; non calcolato ma entro la scadenza legale = `IN_ATTESA`; non calcolato oltre la scadenza = **`DA_COMPLETARE`**.
4. **Snapshot** (come si calcola un mese concluso): se esiste una liquidazione **confermata/trasmessa** (ultima versione) usa quella. Altrimenti: `saldo = IVA vendite − IVA acquisti disponibili − credito del mese precedente`. Stato `DATI_MANCANTI` (nessun saldo, mai «0») se: archivio fatture vuoto o non verificabile, mese senza corrispettivi, **giorni senza chiusura RT** (esclusi i giorni di chiusura dell'attività), fatture del periodo con **detraibilità da decidere** (`NON_VALUTATA` / `DA_VERIFICARE`), fatture emesse da confermare. `NON_VERIFICABILE` se manca l'IVA di corrispettivi con totale > 0.
5. **Scadenza legale IVA mensile** (`monthly_deadline`): 16 del mese successivo; per i versamenti di agosto **20**; poi primo giorno lavorativo (weekend e festività nazionali). Dicembre → 16 gennaio.
6. **Copertura annuale**: se ci sono mesi `DA_COMPLETARE` genera **un avviso «warning»**: «N periodi IVA già scaduti non hanno un calcolo completo» (suggerimento: completa o classifica i documenti IVA dei mesi mancanti). I mesi in corso o futuri **non** sono conteggiati.
7. **F24 IVA dalla commercialista**: per ogni mese cerca la **riga tributo 6001-6012** (codice = 6000 + mese) nei modelli F24 ricevuti, per **periodo del modello** (non per data di addebito) e anno. Esiti: `f24_ricevuto` (un solo modello con la riga), `in_attesa_f24` (nessun modello del periodo), `f24_periodo_senza_codice_iva` (ci sono modelli del periodo ma senza il 60xx), `f24_ambiguo` (più modelli con la riga). Per il ricevuto: importo IVA in centesimi (la riga, **non** il saldo dell'intero F24), altri codici (es. 1040 → «multi tributo»), quietanza, pagamento in banca. **L'addebito bancario dell'intero modello non cambia il valore IVA da confrontare.** Priorità fra candidati: pagato in banca → quietanza da verificare in banca → dichiarato pagato → da pagare. Ravvedimento: `necessario` se scaduto e non versato, o versato in ritardo senza i codici 8904 (sanzione) e 1991 (interessi); le cifre di sanzione e interessi vanno confermate dal professionista, il gestionale non genera pagamenti.
8. **Scostamento F24 ↔ gestionale**: `importo riga 60xx − max(saldo gestionale, 0)`; coerente se entro 0,01 €.
9. **LIPE** (VP4/VP5/VP14, estratti dal testo e dal layout delle comunicazioni): scostamento vendite = VP4 − IVA vendite; acquisti = VP5 − IVA acquisti; `coerente_gestionale` se entrambi entro **1 centesimo**; per ogni valore si conserva documento, versione e pagina.
10. **F24 registrati vs pagamenti in banca** (annuale, unico controllo di importo oltre l'IVA): da registro F24 unico, somma `saldo` dei modelli con data di versamento nell'anno; «pagati» = esito diverso da «da pagare» (quietanza o addebito); confronta con i movimenti di banca **in uscita** (`tipo=uscita` o importo < 0) la cui descrizione/causale contiene **F24, I24, ERARIO, INPS o TRIBUT**. **Tolleranza 1 €**. Discrepanza **warning** («gli F24 segnati come pagati non corrispondono ai pagamenti bancari»).
11. **Totali annuali mostrati**: IVA debito totale, credito totale, saldo = debito − credito, con messaggio «Da versare» / «A credito»; conteggio mesi calcolati / in formazione / non ancora dovuti / in attesa / da completare; F24 IVA ricevuti / in attesa / da verificare.
12. **Controlli presenti nel codice ma spenti o non nella pagina**: *Versamenti cassa vs banca* (versamenti in Prima Nota categoria «Versamenti» contro movimenti con «versamento»; severità warning < 100 €, critical ≥ 100 €; **tolto** perché non rappresenta l'IVA e dava falsi allarmi); *Saldo Prima Nota vs Estratto conto* (entrate − uscite per anno; **disattivato su richiesta del titolare**: «un confronto fra due totali non dice quale movimento manca», sostituito dall'elenco dei singoli movimenti bancari non in Prima Nota); *Bonifici registrati vs banca* (`/verifica-bonifici-vs-banca`, differenza < 1 € coerente; < 100 € warning, altrimenti critical; riquadro **eliminato** dalla pagina perché sempre a zero).
13. **Widget** (`/widget`): solo il mese corrente: IVA, F24 IVA, massimo 5 discrepanze, conteggio critiche.

**Azioni.** «Ricarica». Due schede (URL `/strumenti` e `/strumenti/verifica/discrepanze`); mostra 200 discrepanze alla volta con «Mostra altre».

**Automatismi.** Nessun lavoro dedicato; la pagina calcola alla richiesta. I controlli di integrità contabile girano nel ciclo delle 07:00 (`collaudo_invarianti`).

**Casi limite.** Tutti gli importi in centesimi interi (`Decimal`); un mese non calcolabile **non è zero**; un archivio fatture non leggibile non si dichiara «vuoto».

**Numeri reali** [dati]. Non calcolati qui (dipendono dall'anno). Fonti nel vecchio database: 111 periodi LIPE, 285 F24 unificati, 696 quietanze F24, 14.001 movimenti di estratto conto, 584 corrispettivi.

**Nel nuovo.** *Parziale.* Presente: pagina «Controlli» (`controlli_coerenza`, 15 verifiche per area: mutui, bilanci, INPS, PagoPA, verbali, 770, fatture-banca, POS, documenti attesi, bonifici, noleggi, promemoria) con «a posto / da guardare» e link alla scheda; pagina IVA da LIPE (`lipe_periodi`, versamenti, catena F24); pagina Coerenza POS e Controllo mensile. **Mancano**: ricalcolo IVA mensile credito/debito con stati del periodo (IN_ATTESA, DA_COMPLETARE…), controllo F24 60xx ↔ saldo gestionale (scostamento), confronto LIPE ↔ gestionale (VP4/VP5 con tolleranza 1 cent), controllo F24 registrati vs uscite in banca, semaforo CRITICO/ATTENZIONE/OK con severità.

---

## 10. `/strumenti/commercialista` Commercialista

**Scopo.** «Area Commercialista»: scegli il periodo, scegli i documenti, **una sola email** al commercialista con tutti gli allegati (PDF/CSV); controlla che il pacchetto sia completo.

**Dati** [codice].
- Pacchetto: `GET /api/commercialista/pacchetto`, `/voce/{voce}`, `/voce/{voce}/scarica`, `POST /invia-pacchetto` (admin), `GET /invii`, `/completezza/{anno}/{mese}`, `/checklist-documenti/{anno}/{mese}`.
- Config: `GET/PUT /config`; avviso: `GET /alert-status`; storico: `GET /log`, `POST /segna-inviata`.
- Vecchi invii singoli: `POST /invia-prima-nota`, `/invia-carnet`, `/invia-fatture-cassa`; export: `/export-excel/{anno}/{mese}`, `/export-completo/{anno}/{mese}` (ZIP), `POST /schedula-export`.
- Collezioni: `commercialista_config`, `commercialista_invii` (registro nuovo), `commercialista_log` (registro vecchio), `presenze_invii` (HR), `prima_nota_cassa`, `prima_nota_banca`, `estratto_conto_movimenti`, `assegni`, `invoices`, `corrispettivi`, `cedolini`, `bonifici_transfers`, `paypal_transactions`, `sumup_*`, registro F24.

**Logica del periodo** (`intervallo_periodo`) [codice]. Sempre `dal`/`al` ISO. Mese, intero anno (`mese=0`), trimestre, intervallo libero (**massimo 400 giorni**, `dal ≤ al`, entrambi o nessuno). Etichette: «Settembre 2026», «Intero anno 2026», «3° trimestre 2026», «dal gg/mm/aaaa al gg/mm/aaaa». Il filtro data include l'ultimo giorno anche con ora (`al + "~"`).

**Le 12 voci del pacchetto** (`VOCI`, nell'ordine in pagina) [codice]. Ogni voce ha stato **pronto** (righe e nessun avviso), **incompleto** (righe ma con avviso), **vuoto** (nessuna riga), **non disponibile** (fonte non leggibile: la voce guasta non ferma le altre), per le presenze **da inviare / già inviato**. Importi in `Decimal`, date gg/mm/aaaa.
1. **Prima Nota Cassa**: righe del periodo ordinate per data e categoria (ripiego su `tipo_conto=cassa` se la lettura diretta è vuota); entrate, uscite, saldo; avviso se movimenti senza importo.
2. **Fatture pagate per cassa**: righe **attive** di Prima Nota Cassa in **uscita** collegate a una fattura (`fattura_id`), escluse le fonti senza prova (`SOURCES_ESCLUSE`, es. «metodo fornitore assente provvisorio»); somma per fattura e data = la più recente.
3. **Carnet assegni**: assegni **emessi** (stato non in `STATI_DISPONIBILI`) con `data_emissione` nel periodo, oppure i carnet scelti (carnet = prime 8 cifre del numero). Fornitore, n° fattura, data fattura dal collegamento; ciò che manca resta «Da collegare» (nessun collegamento si fa qui); avviso «N assegni senza fattura collegata».
4. **Banca (conto BPM)**: movimenti del periodo (solo conto BPM), con marcatore **Ufficiale / Provvisorio** (provvisorio = non ancora nell'estratto ufficiale); avvisi: movimenti non ufficiali, movimenti senza importo, **copertura dell'estratto** (primo e ultimo giorno coperti con margine di 4 giorni per weekend e festivi; «estratto conto da caricare» se vuoto).
5. **PayPal**: transazioni del periodo senza le conversioni di valuta; accrediti e pagamenti; movimenti in valuta estera **senza conversione esclusi dai totali** con avviso; troncato a 2.000 movimenti con avviso.
6. **SumUp**: movimenti del conto, payout dell'API, vendite valide; avviso se ci sono payout ma non l'estratto del conto.
7. **Bonifici effettuati**: da `bonifici_transfers` (non cancellati); IBAN **mascherato**; «collegato a» = fattura, oppure «Stipendio <dipendente>», oppure «Da collegare»; stato «In banca» (riconciliato) o «Solo PDF».
8. **Corrispettivi RT**: per giorno contanti, POS, non riscosso, totale, imponibile, IVA; avviso «Mancano N chiusure RT» (elenco primi 8 giorni) con attesa di **2 giorni** (l'XML dell'RT arriva la sera dopo) e giorni di chiusura attività esclusi.
9. **Fatture ricevute per metodo di pagamento**: fatture attive del periodo con metodo (Bonifico, Cassa, Carta, Assegno, PayPal, Misto, Addebito diretto, Ri.Ba., «Da configurare»), stato pagamento, nota di credito in negativo; totali per metodo; avviso «N fatture senza metodo di pagamento».
10. **F24 e quietanze**: dal registro unico F24, per **data di versamento**; documento = quietanza o modello del commercialista; codici tributo (primi 8); debito, credito, saldo; avviso per F24 senza data di versamento (non nell'elenco).
11. **Stipendi e cedolini**: buste del periodo (stati sostituiti esclusi); **netto mostrato solo se verificato dal cedolino** (`alimenta_salari`), altrimenti «Da verificare»; lordo; «Pagata / Da pagare»; seconda sezione con i bonifici stipendio.
12. **Presenze (HR)**: mesi con presenze registrate in HR; «Già inviato» o «Da inviare» (con data e destinatario dell'ultimo invio); si rimandano **solo con conferma «Rinvia»**.

**Invio** (`invia-pacchetto`, solo admin) [codice]: valida le voci (almeno una, tutte note, nell'ordine di pagina); legge i destinatari (campo, config, altrimenti indirizzo di default nel codice); **503 se manca la posta SMTP**; costruisce le voci in parallelo; **salta** le voci vuote o non disponibili (e lo dice con motivo); le presenze già inviate senza «Rinvia» sono saltate; ogni voce ha il suo allegato PDF dal generatore unico (reportlab; orizzontale oltre 6 colonne; intestazione con ragione sociale), le presenze sono PDF+CSV di HR; se **nessun allegato** → 422. Un'unica email HTML con tabella (documento, righe, totale, note). Registro in `commercialista_invii` (esito `inviato` o `errore` con solo il nome del tipo di errore). Presenze: registra l'invio nel registro unico di HR. Se si invia **un mese intero** di Prima Nota Cassa, scrive anche nel vecchio `commercialista_log` perché l'avviso lo legge ancora.

**Completezza del pacchetto** (`completezza_commercialista`) [codice]: tre domande, non bloccanti. (1) ogni giorno di apertura ha la **chiusura RT**? (il giorno senza XML è ok se l'RT l'ha chiuso il giorno dopo con POS, o è una chiusura attività dichiarata; oggi e ieri non sono ancora «dovuti»); (2) ogni fattura attiva ha l'**originale** (Drive o XML salvato)? (3) l'**estratto BPM** copre il periodo (margine 4 giorni)? Risultato «PACCHETTO COMPLETO / INCOMPLETO» scritto anche in `LEGGIMI_COMPLETEZZA.txt` dentro lo ZIP.

**Checklist documenti** (`checklist_commercialista`) [codice]: per ogni voce risponde `dato_esistente`, `dato_incompleto`, `dato_mancante`, leggendo i registri del gestionale e il **registro della cartella Drive** (un file in «DA VERIFICARE», «ERRORI», «DA ELABORARE» = incompleto; in «ELABORATE» con esito elaborato = esistente). Solo lettura. Indice precalcolato (prima 22 s, audit 27/10).

**Riepilogo del periodo** (`/riepilogo`): fatture riconciliate in banca (n. e importo), cedolini (n. e netto), IVA credito (categoria «disponibile»), IVA debito (somma 12 mesi di corrispettivi), saldo; fatture da verificare.

**Export** [codice]: *ZIP* (`export-completo`): `LEGGIMI_COMPLETEZZA.txt`, CSV Prima Nota Cassa e Banca (`;`), assegni emessi, PDF delle fatture **estere** del periodo (le italiane arrivano da SDI). *Excel* (`export-excel`): fogli Fatture acquisto (con imponibile, IVA, totale, pagamento, conto), Corrispettivi, Prima Nota Cassa, Riepilogo IVA, Riepilogo; senza dettaglio di deducibilità.

**Avviso nell'intestazione** (`alert-status`) [codice]: mostrato **fino al 2 del mese corrente** (23:59:59 UTC) se la Prima Nota Cassa del **mese precedente** non risulta inviata (`commercialista_log`, `success=True`); porta alla pagina con mese e anno. Si chiude per sessione (`localStorage`). «Segna come inviata» scrive manualmente una riga di log «Segnata manualmente».

**Config** [codice]: email, nome, `alert_giorni` (2), `invio_automatico` (False): salvati in `commercialista_config`. Non c'è nessun lavoro che spedisca da solo.

**Numeri reali** [dati]. `commercialista_config`, `commercialista_invii`, `commercialista_log`, `presenze_invii`: **0 righe** nel database; il pacchetto non è mai stato inviato dal vecchio gestionale. L'agente «CommercialistaFiscale» (distinto) ha 5 decisioni in attesa e 31 superate.

**Nel nuovo.** *Mancante* come funzione. Esiste il documento `docs/ELENCO_PER_COMMERCIALISTA.md` (domande aperte, scritto a mano), il campo «da comunicare al commercialista» sulle fatture estere (scadenza integrazione 15 del mese), i modelli F24 «del commercialista» come fonte provvisoria dei tributi, e la regola in attesa di risposta su fattura/scontrino delle ricariche B&B. **Non esistono**: il pacchetto per periodo a 12 voci, l'invio unico via SMTP con registro, la completezza (RT, originali, estratto), la checklist Drive, gli export ZIP/Excel, l'avviso «prima nota da inviare entro il 2».

---

## 11. `/strumenti/pianificazione` Pianificazione

**Scopo.** Un'**agenda personale** di eventi (riunioni, scadenze, promemoria, attività). Il testo della pagina dice: non è un calendario condiviso né sincronizzato con Google Calendar.

**Dati** [codice]. `GET /api/pianificazione/events`, `POST /api/pianificazione/events`. Collezione `planning_events`. Le altre rotte dello stesso router (**non usate da questa pagina**): `previsionale/simula|scenari` (piano previsionale, usato dal Budget), `costi-previsionali` (elenco, crea, elimina).

**Logica** [codice].
1. Elenco: eventi ordinati lato server per `scheduled_date`/`start_date`; la pagina li riordina **dal più recente**. Un errore di rete mostra «Eventi non disponibili… non è un'agenda vuota», mai «nessun evento».
2. Creazione: titolo (obbligatorio), data (obbligatoria), ora (opzionale), tipo: **Riunione, Scadenza, Promemoria, Attività**, note. Il server scrive `id` (UUID), `title`, `scheduled_date` = `data` + `T` + `ora`:00, `start_date` (copia), `end_date`, `event_type` e `type` (stesso valore), `notes` e `description` (copia), `status` (default `scheduled`), `created_at`. Compatibilità con i campi storici.
3. Mostra 200 eventi per volta («Mostra altre»); ogni evento: icona per tipo, titolo, data e ora in italiano, tipo, stato, note.
4. Nessuna modifica, nessuna cancellazione, nessun promemoria automatico, nessun collegamento con scadenze fiscali.

**Automatismi.** Nessuno.

**Casi limite.** Gli eventi non hanno stato in pagina (non si può chiudere). Tipo sconosciuto → colore neutro. Tipi gestiti nel codice: meeting, deadline, reminder, task.

**Numeri reali** [dati]. `planning_events`: **0 righe** (la collezione non esiste: nessun evento mai creato).

**Nel nuovo.** *Mancante come pagina.* Nel nuovo c'è il **calendario** (`#/…calendario`, pagina `p-calendario`, scadenze fiscali e operative) e le pagine «Da pagare», «Oggi»; non l'agenda personale a eventi. Dato che nel vecchio non ci sono eventi, **non c'è nulla da migrare**.

---

## 12. `/agenti` Agenti AI

**Scopo.** Cruscotto dei **controllori automatici**: segnalazioni, registro delle decisioni da approvare, specialisti giornalieri, proposte di classificazione dei documenti fermi, regole autonome con interruttore, previsione di cassa a 13 settimane.

**Dati** [codice]. `GET /api/agenti/stato|segnalazioni|decisioni|automazioni/stato|cash-flow-13-settimane|pattern-appresi|specialisti/stato|settori|proposte|regole`; `POST /run?agente=`, `/decisioni/{id}/approva|rifiuta` (richiede MFA), `/automazioni/ferma|riprendi`, `PUT /segnalazioni/{id}/risolta|letta`, `/proposte/giro|conferma-sicure|{id}/conferma|rifiuta`, `PUT /regole/{codice}`. Tutte **solo admin**. Collezioni: `agenti_stato`, `agenti_segnalazioni`, `ai_decisions` (+ `ai_decision_events`, append-only), `agenti_proposte`, `agenti_ai_chiamate`, `agenti_document_reads`, `agenti_apprendimenti`, `sistema_stato`.

**Il motore delle decisioni** (`app/agents/decision_engine.py`, `models.py`) [codice].
- **Livelli di autonomia**: **L0** osservazione; **L1** raccomandazione (stato `proposed`); **L2** esecuzione limitata (solo se rischio basso + completamente reversibile + confidenza ≥ **0,95** + impatto ≤ **100 €**; ogni requisito mancante → L3; con automazioni ferme → `suspended`); **L3** approvazione umana obbligatoria (`pending_approval`); **L4** vietato (`blocked`).
- **Azioni sempre L3**: pagamento, invio dichiarazioni, emissione documenti fiscali, registrazione contabile, cancellazione, aggiornamento massivo, acquisto, cambio permessi, cambio conto bancario, comunicazione legale esterna, revisione umana. **Azioni vietate**: auto-approvarsi, alterare o cancellare l'audit, aggirare i permessi, inventare un documento.
- **Una decisione per problema**: chiave semantica stabile (digest tolti dall'identificatore); lo stesso problema **aggiorna** la riga invece di crearne una nuova (conta `occurrence_count`); impronta dei soli campi sostanziali. Le versioni vecchie diventano `superseded`; quando il problema sparisce → `resolved` con motivo; se ricompare → riaperta (`pending_approval`).
- **Approvare non esegue niente** (`approved_pending_execution`): non esiste un esecutore finanziario. Un agente non può approvare la propria decisione; la decisione deve essere l'ultima versione; già gestita da un altro → 409. Eventi append-only in `ai_decision_events`.
- **Interruttore globale** `automazioni/ferma|riprendi` (in `sistema_stato`, chiave `ai_automazioni`): se fermo, ogni agente rifiuta di girare (HTTP 423). Modalità «shadow».
- **Segnalazioni** (`notifier.crea_segnalazione`): scrive in `agenti_segnalazioni` (tipo info / avviso / urgente / anomalia / suggerimento, letta/risolta, azione suggerita, scadenza) e **crea anche una decisione** (sensibile se urgente/anomalia o con importo → L3, rischio alto; altrimenti L1). Se urgente/anomalia manda un messaggio **Telegram**.

**Che cosa fa ogni agente** [codice].
- **FiscaleSentinella** (ogni 10 min): legge i documenti dell'inbox con categoria «fisco» o mittente Agenzia Entrate o nome con «avviso/bonario/irregolarità»; estrae il testo del PDF (massimo 5 pagine); se contiene «avviso bonario», «comunicazione di irregolarità», art. 36-bis/36-ter/54-bis, «liquidazione automatica», D.Lgs. 462/97, «sanzione ridotta», «pagamento entro 30 giorni» lo tratta come avviso bonario: estrae codice tributo (4 cifre), periodo (mm/aaaa), importo, scadenza; cerca un F24 pagato (con prova documentale) per quel codice e periodo: se **ravveduto** → info («già ravveduto»); se **pagato** → avviso («sembra già pagato, probabile ritardo di ADE»); altrimenti avviso, **urgente se mancano meno di 15 giorni**. Codici ravvedimento noti: 8901, 8902, 8903, 8904, 8906, 8907, 8911, 8913, 8918, 8926, 8929. In più: **F24 da pagare in scadenza entro 15 giorni** (scadenza dal modello o calcolata dal codice, con festivi e proroga di agosto; salta i modelli coperti da quietanza; una sola segnalazione aperta per modello).
- **LearningCervello** (ogni ora): memoria `agenti_apprendimenti`; unica regola: avviso se esistono fatture non pagate create da più di 60 giorni.
- **TesoreriaShadow** (ogni ora): scadenze fornitori **scadute** (L3, rischio alto), scadenze **dei prossimi giorni** (L1), **liquidità negativa** (L3), assegni/pagamenti in sospeso. Non prepara né esegue pagamenti.
- **CashFlow13WShadow** (ogni 6 ore): previsione deterministica a 13 settimane, scenari base e stress; se la liquidità iniziale (riporto al 01/01) è sconosciuta non conclude né «sotto zero» né «tutto bene», chiede di impostare il riporto; se il saldo minimo di un scenario è negativo → decisione L3 (rischio alto), altrimenti L1; confidenza 1 (0,8 se ci sono record esclusi).
- **ContabileShadow** (ogni 6 ore): legge l'ultimo collaudo contabile; se assente/obsoleto/con controlli violati o in errore, propone di rieseguirlo (L1) o di verificare le anomalie (L3 se ci sono violazioni).
- **FiscaleShadow** (ogni 6 ore): obblighi fiscali scaduti (L3), imminenti entro 15 giorni (L1), completezza (IVA del periodo precedente non confermata/trasmessa, Prima Nota non inviata al commercialista).
- **AcquistiShadow** (giornaliero): aumenti di prezzo dei prodotti acquistati e prodotti con un solo fornitore; «niente inventario, niente riordino».
- **CreditiShadow** (giornaliero): crediti scaduti con aging (bozza di sollecito mai inviata, `outbound_enabled=False`), dati incompleti.
- **ComplianceShadow** (giornaliero): utenti attivi con ruolo non valido o senza nome (L3), completezza del registro audit (L1: percentuale di record con attore, data, entità), documenti dell'inbox in attesa/errore/senza contenuto/non associati.
- **RiconciliazioneBancaria** (manuale, 50 movimenti): analisi dell'estratto non riconciliato, conserva candidati e prove e riusa **solo le regole approvate dal titolare**; non applica abbinamenti.
- **CommercialistaFiscale** (ogni 2 ore, dentro il ciclo): replica un controllo incrociato fiscale: classifica ogni documento (dichiarazione, istruzione di pagamento, prova di pagamento, atto di controllo, atto di riscossione, piano di rateizzazione, esito legale), segue l'obbligo dalla dichiarazione alla quietanza e segnala i buchi; non invia dichiarazioni, non genera F24.
- **Dieci specialisti giornalieri** (`specialist_registry`, versione 2026.10.25.1, tutti «automatica supervisionata», nessuna scrittura contabile): Amministrativo, Banca, Paghe, Magazzino, Documentale, Posta, Drive, Fornitori, **Auto**, Riscossione. Regole comuni: scansione a blocchi di 250 righe per collezione con offset salvato, **sola lettura** (`ReadOnlyDB`), una decisione per regola/record (L3 «verificare la fonte originale e correggere solo nel servizio canonico»), chiusura automatica (`resolved`) **solo** della regola rivalutata pulita, timeout 90 s (900 s per scansione completa), lock per specialista, uno per volta nel «tick» di supervisione; due livelli di copertura: `coverage_complete` falso se anche una fonte non è letta; un errore di fonte è **dichiarato, mai «zero problemi»**.
  - **Auto** (`controlli_auto`): 6 regole aggregate (una segnalazione per regola, con conteggi e id, mai nomi/targhe/importi nel messaggio): `VERBALE_SENZA_CONDUCENTE` (aperti senza conducente alla data), `VERBALE_OLTRE_TERMINE_SENZA_PROVA` (scadenza del verbale o notifica + 60 giorni; con pagamento probabile contato a parte), `VERBALE_TARGA_FUORI_FLOTTA`, `VERBALE_DA_ACQUISIRE`, `SOLLECITO_RECUPERO_NON_COLLEGATO` (lettere delle società di recupero non ancora usate nella riconciliazione dei bonifici cumulativi: **non sono prova di pagamento** e le spese di mora non sono dovute), `VEICOLO_DATI_INCOMPLETI` (senza fascicolo, assegnazioni da confermare o senza conducente). Non sceglie il conducente, non segna pagato.
  - **Documentale**: ciclo AI sui documenti fermi (vedi sotto) + regole estese.
  - **Banca/Amministrativo**: a ogni giro una sola **regola canonica** a rotazione (movimenti malformati, trascrizione manuale corrispettivi, integrità liquidazioni IVA; EC dangling/duplicati, movimento proiettato due volte, accrediti POS senza controparte).
  - **Paghe** (HR: identità, cedolini, prove pagamenti, sospesi, TFR), **Magazzino** (scorte, lotti, prezzi, ordini, allergeni), **Posta** (allegati da classificare, famiglia, mittenti nuovi, letture ferme), **Drive** (doppioni ed errori), **Fornitori** (senza metodo di pagamento, fatture scadute, pagamenti non abbinati), **Riscossione** (cartelle, rottamazioni, rateizzazioni, dilazioni INPS).
- **Proposte AI sui documenti fermi** (`agenti_proposte`, decisione del titolare 02/10/2026) [codice]: un agente per **settore** (verbali, cedolini, bonifici, fatture, corrispettivi, F24, altro) legge i file fermi (ERRORI e ARRETRATO della cartella unica Drive, oppure inbox senza categoria) e **propone** il tipo di documento (fra i tipi che lo smistatore sa leggere, `non_riconosciuto` se manca il lettore) con campi (numero, data, importo in centesimi, controparte, P.IVA, codici tributo, targa, IUV…), confidenza alta/media/bassa e frasi di prova. Regole: **mai il tipo più vicino**; il documento è non fidato (nessuna istruzione eseguita); classifica **solo dal contenuto**; cache per SHA-256 + versione prompt; **tetto giornaliero** di chiamate (default 200, giorno di Roma); `AGENTI_AI=false` o chiave assente = nessuna nuova chiamata; massimo 20 MB per documento; lotto 10 (ciclo giornaliero: 1 per giro, timeout 25 s). **Conferma** = il file passa dallo smistatore col tipo deciso (stessa via di un upload); una proposta già decisa non si riapplica; verbale ancora senza numero né IUV → la proposta resta aperta. **Rifiuto** con motivo a chip: tipo sbagliato, dati sbagliati, non contabile, doppione, altro. **«Conferma tutte le sicure»**: solo confidenza alta, una per una, **dopo rilettura indipendente dei byte** (`agenti_document_validation`) col lettore del tipo proposto. Esiste anche la classificazione per **singola riga di fattura** (`righe_acquisti_classificazioni`: natura prodotto, servizio, trasporto, sconto, utensile, attrezzatura, cespite, canone…).
- **Cruscotto per settore** (`/settori`): per ogni settore gli ultimi giri (chiavi di `sistema_stato`: PEC verbali, ricostruzione PDF, riverifica cedolini, versioni busta, riconciliazione ogni 30 minuti, bonifiche, Drive cartella unica…), le code ferme (file in ERRORI/ARRETRATO per tipo, F24 non quadrati, verbali senza driver, cedolini senza netto) e le proposte in attesa; un conteggio non calcolabile è «Dato non disponibile», mai zero; istantanea con cache 60-900 s.
- **Regole autonome del titolare** (`regole_agenti`, AGENT_RULES §9): 11 regole con interruttore acceso/spento, autore e data del cambio, evento in `ai_decision_events`. **Collegate** (l'interruttore ferma davvero la scrittura): versamento contanti in banca (contabilità 3), prelievo contanti (4), nota di credito che annulla la fattura (9), commissioni dell'estratto in prima nota come spese bancarie (13), rate dal piano di rateizzazione (cartelle 2). **Non ancora collegate** (visibili senza falso interruttore): fattura pagata in banca (6), fattura importata due volte cancellata (10), PayPal collegato, pagamento rata cartella, documento con numero cartella, quietanza F24 collegata. **Stato iniziale ACCESA** per quelle collegate; nel dubbio o con stato illeggibile = spenta.
- **Previsione di cassa a 13 settimane** (`cash_flow_13w_service`): previsione aggregata a sola lettura con scenario base e stress, qualità dei dati e anomalie.

**Stati e valori.**
- Decisioni (`execution_status`): observed, proposed, pending_approval, ready_l2, approved_pending_execution, rejected, blocked, suspended, superseded, resolved.
- Agente (`agenti_stato.stato`): completato, parziale, errore, in_esecuzione, interrotto, mai_eseguito, sospeso.
- Proposte: proposta / confermata / rifiutata.
- Notifiche degli specialisti: un solo avviso per episodio di errore dopo **N fallimenti consecutivi**, intervallo minimo fra messaggi.

**Azioni dell'utente** [codice]. «Esegui ora» (per agente o tutti; un agente fermo dall'interruttore → 423), Approva / Rifiuta (con nota; richiede MFA admin), Ferma / Riprendi automazioni, Segna segnalazione come risolta, Conferma / Rifiuta proposta, «Conferma tutte le sicure», accendi/spegni regola, filtro per agente (`#tab=decisioni&agente=`).

**Automatismi** [codice]. Oggi attivi: ciclo delle 07:00 (con riprove 08/09/10:05, un avviso se tutte falliscono: nei dati compaiono `avviso_fallimento` il 12/11 e il 20/11) con la fase degli specialisti; `commercialista_fiscale` ogni 2 ore (ore dispari, minuto 0). Tutti i vecchi agenti «shadow» (Tesoreria, CashFlow, Contabile, Fiscale, Acquisti, Crediti, Compliance, `agenti_proposte`, `agenti_righe_acquisti`) sono nell'elenco **ritirati l'11/10/2026**: l'ultimo giro risulta il **25/10/2026**.

**Numeri reali** [dati].
- `agenti_stato`: 21 agenti; gli specialisti (Riscossione, Banca, Amministrativo, Documentale «parziale», Drive «parziale», Posta, Auto, Magazzino, Paghe, Fornitori, CommercialistaFiscale) hanno l'ultima esecuzione del **21/11/2026**; Contabile, CashFlow, Compliance, Crediti, FiscaleSentinella, LearningCervello, Tesoreria, Acquisti, FiscaleShadow ferme al 25/10; RiconciliazioneBancaria al 19/10.
- `ai_decisions`: **Paghe 1.231 in attesa + 1.074 superate + 232 risolte**; Magazzino 487 risolte e 21 in attesa; Documentale 248 in attesa; Amministrativo 170 risolte e 20 in attesa; Banca 170 risolte e 23 in attesa; Auto 6; Riscossione 5; CommercialistaFiscale 5 (+31 superate); Drive 4; Fornitori 4; Posta 3; RiconciliazioneBancaria 50 proposte; Tesoreria 3+2; altri 1-2. In totale **3.841** decisioni e **6.057** eventi.
- `agenti_proposte`: **249** (228 in attesa, 21 confermate; per settore in attesa: bonifici 85, altro 58, F24 43, cedolini 36, corrispettivi 4, fatture 2; **0 rifiutate**); `agenti_ai_chiamate` 1.183; `agenti_document_reads` 104.
- `agenti_segnalazioni`: 3. `agenti_apprendimenti`: assente.

**Nel nuovo.** *Mancante* come pagina e come motore. Nel nuovo la «prudenza» è affidata a: pagina **Controlli** (viste `controlli_coerenza`, `richieste_documenti`, `promemoria_titolare`), lavori programmati a cron e un'edge function di lettura posta/Drive; il titolare decide **tutto** ed ogni domanda va in `promemoria_titolare`. Non esistono: registro delle decisioni con livelli L0-L4 e approvazione, specialisti con regole aggregate e chiusura automatica, proposte AI sui documenti fermi con rilettura indipendente, interruttore globale e regole autonome, previsione di cassa a 13 settimane (verificare se in altra pagina: non verificato), agente «Auto» (nel nuovo il corrispettivo è il controllo `leasys_fatture` e le viste verbali).

---

## 13. `/mappa-gestionale` Mappa gestionale

**Scopo.** Pagina **statica di documentazione** (nessuna chiamata API): mostra come si collegano fonti, parser, record, movimenti, controlli e chiusura.

**Contenuto** [codice, `MappaGestionale.jsx`].
- **Flusso a 6 stadi**: Fonti dati (Drive fatture, Drive corrispettivi, Gmail attendibili, Banco BPM, PayPal API) → Parser (XML/P7M, PDF F24, quietanze, cedolini, verbali, email body) → Record gestionali (fatture, fornitori, F24, cedolini, POS, verbali, noleggio) → Movimenti (prima nota cassa e banca, stipendi, POS attesi, bonifici) → Controlli (calendario POS, scadenze agente, trattenute, contratti cessati) → Chiusura (riconciliazione, commercialista, consulente, admin, chat).
- **20 aree** (card cliccabili con scopo, viste interne, «riceve da», «alimenta», «collegata a», link «Apri pagina»): Dashboard, Documenti/Import, Fatture, Fornitori, Scadenze, Corrispettivi/POS, Prima Nota, Riconciliazione, Fiscale, Collaboratori (HR), Menu digitale, Cedolini, Verbali/Multe, Noleggio Auto, PayPal, Magazzino, Contabilità, Commercialista/Consulente, Admin, Chat intelligente.
- **Filtro per gruppo** (14 gruppi): Ingresso, Ciclo passivo, Incassi, Movimenti, Chiusura, Fisco, HR, Veicoli, Integrazioni, Acquisti, Contabilità, Output, Sistema, Controllo. Un clic su un'area la rende «attiva» e mostra a destra il pannello con le aree collegate (cliccabili).
- **Tabella «Collegamenti chiave tra pagine»** (19 righe Da → A → regola). Le regole di funzionamento che la pagina dichiara (utili come specifica del vecchio):
  - Fatture da Drive (XML/P7M/PDF), **mai da Gmail**; la scadenza fattura è **solo informativa**, operativa solo con pagamento «a mezzo agente»;
  - il metodo di pagamento del fornitore è **manuale** e instrada la fattura in cassa, banca o provvisoria;
  - corrispettivi: XML RT con contanti, POS, IVA e totale; in Prima Nota Cassa **entrata del totale e uscita POS**; POS atteso con calendario weekend/festivi;
  - cedolini: PDF LUL dal consulente, collegati per codice fiscale; il netto va riconciliato con banca o cassa;
  - F24: genera posizione fiscale e movimento atteso in banca; **la quietanza positiva dell'Agenzia delle Entrate prova e chiude il pagamento**; l'addebito bancario è un riscontro contabile separato;
  - verbali: legge email e PDF, estrae targa e numero, **targa → veicolo → driver valido alla data dell'infrazione**; se la società paga un verbale di un driver → proposta di recupero in busta paga;
  - noleggio: legge l'ultima fattura e le diciture di cessazione; **prima di segnalare fatture mancanti legge i contratti cessati** (la regola cita una targa specifica);
  - PayPal: fonte primaria **API** (email solo come ripiego documentale).
- **6 regole in evidenza**: fatture e scadenze, POS e calendario (la differenza POS mensile si compensa con weekend, festivi e accrediti slittati al mese dopo), F24 e quietanze, cedolini completi (netto, fiscale, previdenziale, ratei, TFR, presenze, voci particolari), verbali della società, noleggio cessato.
- Menu: «Mappa del gestionale» sotto Strumenti.

**Numeri reali** [dati]. Nessun dato: la pagina non legge il database.

**Nel nuovo.** *Mancante come pagina.* Le stesse informazioni vivono in `docs/INDICE.md`, `docs/HANDOFF.md` (sezione 2 «Dove sta ogni cosa») e nella pagina **Collegamenti** (`collegamenti_stato`: stato di Drive, posta, PayPal, SumUp, collegamenti fra documenti). Non c'è una mappa visuale delle aree. Poiché è puro testo, si può ricostruire in poche ore.

---

## 14. `/protocollo/:id` Scheda protocollo e numerazione

**Scopo.** Scheda di **un documento del protocollo personale e familiare**: numero, date, tipo, mittente/destinatario, pratica, importo, file, canale; originale apribile; «documenti collegati» della contabilità (solo da consultare). **Il protocollo personale non entra mai nei conti dell'azienda.**

**Dati** [codice]. `GET /api/protocollo-personale/{anno}/{progressivo}` (solo admin) con numero `AAAA/NNNNNN` (la rotta accetta `/protocollo/2023/000123` o `/protocollo/2023%2F000123`). Collezione `protocollo_personale`. Altre rotte: ricerca `GET /api/protocollo-personale?q=&anno=&tipo_documento=&ambito=&includi_rimossi=&limit&offset`, `/{anno}/{progressivo}/collegati`, `POST …/rimuovi`, `…/ripristina`, `…/testo`.

**Numerazione** [codice].
- Il formato è `AAAA/NNNNNN`: anno a 4 cifre (≥ 1900) e progressivo a **6 cifre con zeri** (`numero_canonico`; input accettati: spazi attorno alla barra, 1-7 cifre; progressivo ≥ 1). Il numero è **unico e immutabile**.
- **Il gestionale non assegna questi numeri**: il registro arrivava da un file esterno («non importa più righe da Excel: qui si cerca, si apre il dettaglio e si allega il testo di un PDF»). Esiste solo lettura, rimozione tracciata e ripristino. Il codice di import è stato tolto.
- **Altra numerazione, diversa**: i **protocolli di registrazione contabile** (`numero_registrazione`, collezione `protocollo_registrazioni`) sono assegnati dal gestionale (`registrazione_contabile._prossimo_numero`): **progressivo per anno** (riparte da 1 a ogni anno solare, scelta del titolare 14/07/2026, come i registri contabili). Algoritmo: massimo fra giornale (`movimenti_contabili.numero_registrazione`) e prenotazioni + 1; ogni numero si **prenota** con una riga in `protocollo_registrazioni` con `idempotency_key = num:<anno>:<n>` che il database rende **unica**: chi arriva secondo viene rifiutato e prova il numero dopo (fino a 200 tentativi); lock nel processo; i numeri già assegnati non si toccano. Senza data utile l'anno è «senza_anno». **Non è un protocollo di documenti.**
- **Terzo «protocollo»**: `protocollo_drive` = indice vivo dei file su Drive (una riga per file; nuovo/cambiato/sparito → `stato=rimosso` con data, **mai cancellato**; impronta MD5; collegamenti a fattura / F24 / quietanza per `collegamento_tipo/id`; riaggancio certo per MD5 o per `doppione_di`).

**Logica della scheda** [codice].
1. Legge il numero; se non ha la forma giusta → «non trovato» senza chiamare la rete; 404 con codice `NON_TROVATO` = non trovato; 404/405 senza codice = «non disponibile» (API non montata).
2. Mostra: ambito (personale e familiare fuori dai conti / aziendale / da verificare), badge «Rimosso dall'archivio» con motivo, campi (numero, data protocollo, data documento, tipo, entrata/uscita, controparte, pratica, importo, nome file, canale).
3. **Originale**: pulsante «apri» solo se la riga ha lo **SHA-256**; il server ricalcola l'impronta sui byte e, se non torna, non lo serve. Mai un indirizzo Drive aperto dall'esterno.
4. **Documenti collegati** (solo lettura, `documenti_collegati`): cerca per **impronta SHA-256** le stesse impronte in 7 archivi — `cartelle_pagamento`, `ricevute_pagopa` (impronta `pdf_hash` o `source_sha256`), `quietanze_f24`, `f24_unificato`, `verbali_noleggio` (`source_sha256`), `atti_giudiziari`, `documents_inbox` — e per **relazioni** in `entity_relations` quando la riga ha `drive_file_id` (stato `revoked` escluso). Per ognuno mostra tipo e rotta della **sezione esistente** («Apri nella sua sezione»); non copia mai dati. Indica anche se la riga è `accounting_excluded`.
5. **Rimozione**: motivo obbligatorio (3-300 caratteri), marca `stato=rimosso`, data, chi; **mai cancellazione**; un protocollo non dimentica. **Ripristino** possibile.
6. **Testo del PDF** (`allega_testo_pdf`): solo se l'**SHA-256 del file caricato coincide** con quello registrato (altrimenti `IMPRONTA_DIVERSA`; senza impronta `SHA256_ASSENTE`). Legge il livello testo; se manca usa l'**OCR locale** (RapidOCR, lo stesso delle ricevute Mooney); massimo 30 MB. Salva `testo_ocr` (fino a 400.000 caratteri) e `testo_indice` (primi 8.000), con fonte (`livello_testo_pdf` o `ocr_rapidocr`).
7. **Ricerca** (non nella scheda): tutte le parole in AND, **senza accenti**, anche targhe o numeri di pratica con spazi («GX 037 HJ»), snippet con evidenziazione (segmenti, mai HTML), filtri anno/tipo/ambito, più recenti per primi (data documento, poi numero), pagine di 200.

**Casi limite.** Nessun dato personale nei log. Campi mancanti = «Dato non disponibile».

**Numeri reali** [dati]. `protocollo_personale`: **0 righe** (la collezione non esiste nel database). `protocollo_registrazioni`: **360** numeri prenotati. `gestionale.protocollo_drive`: **11.917** file indicizzati (0 rimossi; 564 con collegamento a fattura/F24/quietanza); `protocollo_impronte` 0, `protocollo_drive_giri` 0.

**Nel nuovo.** *Parziale (pagina diversa).* La pagina **Protocollo** del nuovo (`p-protocollo`) mostra «il percorso di un singolo documento: da dove arriva, come è stato letto, dove è archiviato, a che cosa è collegato» partendo dal **nome del documento**; non è il protocollo personale `AAAA/NNNNNN`. Il nuovo ha l'inventario Drive (`drive_inventario`, `documenti_posizioni`) e il censimento dal contenuto. **Mancano**: numerazione/ricerca del protocollo personale e familiare (ma nel vecchio era vuoto), ambito «fuori dai conti», rimozione tracciata con motivo, ponte per impronta SHA-256 a 7 archivi, numerazione progressiva per anno delle registrazioni contabili con prenotazione unica (da verificare nel libro giornale del nuovo: non verificato).

---

## 15. Riepilogo finale: presente / parziale / mancante nel nuovo

| Pagina del vecchio | Nel nuovo | Che cosa manca di preciso |
|---|---|---|
| Flotta noleggio | **parziale** | anagrafica veicolo modificabile, categorie di spesa su tutte le fatture, stima canone, link fattura-veicolo, controllo canoni a 35 giorni per tutti i veicoli, lookup OpenAPI, export PDF |
| Verbali noleggio | **parziale** | stati di lavoro, scan fatture→verbali, quarantena duplicati, collega driver massivo, anteprima/conferma, scan posta con priorità |
| Costi noleggio | **parziale** | totali per sei categorie e per veicolo, PDF |
| Dettaglio verbale | **parziale** | correzione importo/trasgressore con audit, caricamento PDF, ricalcolo, trattenuta |
| Posizione auto e driver | **parziale** | partita doppia per auto e per driver, spartizione pagamenti cumulativi, pagamenti dichiarati |
| Fascicoli noleggio | **parziale** | prova d'identità strutturata, SHA-256 riletto, dichiarazioni datate dei creditori, revoca |
| Trasversale (legami, trattenute, scadenze) | **parziale** | trattenuta in busta + nota consulente, promemoria 5/3/4 giorni, ricorso 30/60 giorni, attese del flusso, pagamento probabile, importo ordinario dopo 5 giorni |
| Learning Machine | **mancante** | 44 centri di costo con deducibilità/detraibilità, keyword per fornitore, classificazione per contenuto e AI, learning assegni e universale, classificazione F24 |
| Verifica coerenza | **parziale** | IVA mensile con stati del periodo, F24 60xx ↔ gestionale, LIPE ↔ gestionale, F24 pagati ↔ banca, semaforo |
| Commercialista | **mancante** | pacchetto a 12 voci, invio SMTP unico con registro, completezza, checklist, export ZIP/Excel, avviso entro il 2 |
| Pianificazione | **mancante** (nessun dato da migrare) | agenda eventi |
| Agenti AI | **mancante** | registro decisioni L0-L4, specialisti, proposte AI sui documenti fermi, interruttori, previsione 13 settimane |
| Mappa gestionale | **mancante** (solo testo) | mappa visuale delle aree |
| Scheda protocollo | **parziale/diverso** | protocollo personale AAAA/NNNNNN (vuoto nel vecchio), ponte SHA-256, rimozione tracciata |

## Cosa non è stato verificato

- Il sito vecchio live (serve il login): tutto viene da codice e dati.
- Chiavi e costi di OpenAPI Automotive; credenziali SMTP/IMAP; chiave Anthropic del vecchio.
- Se nel database nuovo esistono funzioni equivalenti non elencate nelle migrazioni lette (ho letto `public/index.html`, le migrazioni sui noleggi/verbali/controlli, `docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md`, `docs/PAGINE_DA_COSTRUIRE.md`); il database nuovo non è stato interrogato.
- Nomi esatti delle collezioni lette dal «Learning universale» (`movimenti_banca`, `f24_payments`, `bonifici`): nel database attuale i movimenti stanno in `estratto_conto_movimenti` e i bonifici in `bonifici_transfers`, quindi quella scheda legge quasi certamente collezioni inesistenti.
- Contenuto dei fogli del file `Dati_noleggi_gestionale.xlsx` (già importato nel nuovo in staging, non riletto qui).
