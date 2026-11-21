# 03 · Riconciliazione (parte A): logiche del vecchio gestionale

Data della ricostruzione: 21/11/2026. Solo lettura: codice di `/home/user/gestionalecloud` e dati del vecchio database (`lohczjdiawjryuopncwc`, tabella `gestionale.documents`, una riga per documento, colonna `collection`).

Come leggere le etichette: **[codice]** = letto nel codice. **[dati]** = contato nel vecchio database il 21/11/2026. **[non verificato]** = dedotto o non trovato.

Il sito vecchio live non è apribile (serve il login). Il database invece è vivo: il giro delle riconciliazioni ha girato il 21/11/2026 alle 06:29 [dati].

## Indice

0. Come è fatta la riconciliazione nel vecchio (mappa dei motori)
1. Pagina unificata `RiconciliazioneUnificata.jsx`: schede e dati caricati
   - 1.1 Scheda Riepilogo (dashboard)
   - 1.2 Scheda Banca (movimenti da abbinare, «Conferma», «Escludi», «Analizza anomalie»)
   - 1.3 Il motore che classifica e collega (ordine delle regole, soglie, punteggi)
   - 1.4 «Classifica e collega» (indice manuale delle operazioni)
   - 1.5 Scheda F24
   - 1.6 Scheda Stipendi
   - 1.7 Scheda Documenti
2. `ArchivioBonifici.jsx`
3. `GestioneAssegni.jsx`
4. `RiconciliazionePaypal.jsx`
5. Dove l'audit del nuovo (`AUDIT_FUNZIONI_VECCHIO_NUOVO.md`) è sbagliato o incompleto
6. Cose non verificate

---

## 0. Come è fatta la riconciliazione nel vecchio

**Dati (dal codice `app/database.py` e `supabase_runtime_database.py`):** il vecchio non ha tabelle vere per l'ERP. Ogni «collezione» è un insieme di righe nella tabella `gestionale.documents` (colonne `collection`, `id`, `data` jsonb). Le collezioni che contano qui [dati]:

| Collezione | Righe | Cosa è |
|---|---|---|
| `estratto_conto_movimenti` | 14.001 | movimenti banca (e operazioni carta Nexi con `tipo=carta_credito`) |
| `entity_relations` | 11.496 | relazioni movimento↔documento (prove) |
| `prima_nota_banca` | 10.766 | prima nota banca |
| `invoices` | 2.748 | fatture |
| `bonifici_transfers` | 1.734 | ricevute PDF di bonifico |
| `quietanze_f24` | 696 | quietanze F24 |
| `paypal_transactions` | 487 | transazioni PayPal |
| `assegni` | 375 | assegni (tutti `incassato`) |
| `f24_unificato` | 285 | modelli F24 |
| `bank_payment_allocations` | 272 | quote movimento↔fattura |
| `prima_nota_salari` | 169 | attese di stipendio da cedolino (solo 2025-2026, solo tipo `mensile`) |
| `operazioni_da_confermare` | 158 | coda «Scegli fattura» |
| `proposte_associazione_assegni` | 32 | proposte assegno↔fattura da confermare |
| `bank_operation_manual_index` | 22 | scelte di «Classifica e collega» (tutte «altro») |
| `documenti_non_associati` | 1 | allegati non classificati |
| `regole_riconoscimento_banca` | 0 | regole imparate (nessuna) |

**Motori [codice]**, in ordine di importanza. Ogni motore scrive con gli stessi scrittori, e scrive solo con prove «certe».

1. `riconciliazione_bancaria.riconcilia_movimenti_banca()`: il motore automatico banca↔fatture/F24/POS/versamenti (sezione 1.3).
2. `bank_payment_allocations.reconcile_deterministic_invoice_allocations()`: allocazioni per identità (numero, P.IVA/IBAN, nome), fatture citate, acconti (1.3, passi D-F).
3. `stipendi_bonifici.associa_bonifici_stipendi()`: banca↔stipendi (1.6).
4. `f24_controllo_incrociato.riconcilia_f24_banca()`: quietanze e modelli F24↔addebiti I24 (1.5).
5. `assegni_estratto_conto.sincronizza_assegni_da_estratto_conto()` e `assegni_auto_match.run_auto_match()` (sezione 3).
6. `paypal_*` (sezione 4).
7. `bonifici_pdf_ingest` e `payment_document_links` (sezione 2).

**Chi li fa partire [codice]:**

- Ciclo giornaliero delle 07:00 Europe/Rome (`controlli_giornalieri.FASI`), con riprove alle 08:05, 09:05, 10:05. Le fasi di riconciliazione sono, in ordine: `pos_numia`, `riconciliazioni` (`riconciliazione_automatica.esegui`: SumUp API, SumUp conto, fatture-banca, ritenute, incassi fatture emesse, salari-banca, f24-banca, registrazioni banca, versamenti cassa; ogni passo con tempo massimo 180 s), `cassa_contanti_hr`, poi sette fasi documentali (una per passo: assegni, bonifici_pdf, salari, paypal, cbill_pagopa, soci, allocazioni_fatture_banca; ognuna 1.800 s), `carta` (Nexi), `giroconti`. Ogni fase 07:00 ha un suo timeout; se il processo muore, la ripresa dopo riavvio riparte dalle fasi non concluse.
- Dopo ogni import di un estratto conto: `on_estratto_conto_importato_riprocessa` mette in coda il ripasso (`riprocessa_estratto_conto`). Prima, se ci sono movimenti PayPal, scarica le transazioni PayPal dei mesi interessati.
- PayPal ha un giro suo alle 03:20 e 14:20 (`paypal_automatico.giro_paypal`) [dal testo della pagina e dal codice del servizio; l'orario esatto nello scheduler non l'ho trovato: **[non verificato]**].
- All'arrivo di un cedolino: `on_cedolino_importato_riprocessa`. All'arrivo di un F24: `on_f24_acquisito_riprocessa`.

**Regola generale che attraversa tutto [codice]:** l'importo da solo non basta mai. Servono importo al centesimo più identità (numero fattura, P.IVA/IBAN, nome completo). Il caso dubbio non si decide: finisce in coda per il titolare. Niente si cancella.

**Stato «ufficiale» dell'evidenza [codice, `bank_evidence.py`]:** i motori automatici lavorano solo sui movimenti dell'estratto ufficiale (PDF della banca). Le righe provvisorie (export CSV/lista movimenti online) restano «in attesa estratto ufficiale». Esempio visto [dati]: il movimento del 18/11/2026 «commissioni - comm.sdd» da 1,00 € è ancora non riconciliato, anche se il motore lo chiamerebbe commissione.

---

## 1. Pagina unificata `RiconciliazioneUnificata.jsx`

**Scopo.** Una pagina con cinque schede: Riepilogo, Banca, F24, Stipendi, Documenti. L'indirizzo decide la scheda: `/riconciliazione` = Riepilogo; `/riconciliazione/banca|f24|stipendi|documenti` [codice, `segmentiHub.tabUnificataDaPath`]. La pagina ha anche i rami `assegni` e `paypal`, ma l'hub (`RiconciliazioneHub.jsx`) li intercetta prima: `/riconciliazione/assegni` apre `GestioneAssegni`, `/riconciliazione/paypal` apre `RiconciliazionePaypal`. Quindi nella pagina unificata quei due rami (con «Prelievi Assegno» e il bottone «Incassa assegno») sono codice morto [codice].

**Dati caricati all'apertura (`loadAllData`) [codice]:**

1. `GET /api/operazioni-da-confermare/smart/banca-veloce?limit=50&anno=<anno>` (movimenti, assegni, stats).
2. `GET /api/operazioni-da-confermare/smart/cerca-stipendi` (attese di stipendio).
3. In sottofondo: `GET .../smart/analizza?limit=<n>&anno=<anno>` (i suggerimenti, lenti), `GET /api/documenti-non-associati/lista?limit=100` e `/statistiche`.
4. Gli F24 NON si caricano da soli: solo col bottone «Carica F24 pendenti» (`.../smart/cerca-f24?anno=`).

Il selettore dell'anno globale ricarica tutto. «Carica altri» alza il limite di 25 alla volta.

**Filtri locali (barra «Filtri») [codice]:** data da/a, importo min/max (sul valore assoluto), testo (cerca solo in descrizione e tipo). Valgono solo per le righe già caricate. Con `?ambito=noleggio` la lista si restringe ai movimenti che contengono: `leasys`, `ald automotive`, `arval`, `leaseplan` (campi: descrizione, causale, tipo, fornitore, supplier_name, beneficiario, nome, controparte).

**Deep link [codice]:** `?movimento=<id>` carica `GET .../smart/movimento/{id}` e mostra in alto un pannello con il movimento, l'esito, i link alle contropartite (fattura, Prima Nota Banca), i PDF (estratto con riga evidenziata, quietanze F24, modelli F24) e il componente `RiaggancioMovimentoSelettivo`.

### 1.1 Scheda Riepilogo

**Che cosa mostra [codice]:** quattro righe con «Apri →»: Movimenti della banca da abbinare (`stats.totale_righe`), Stipendi da abbinare (numero di righe di `cerca-stipendi`), Documenti senza movimento (numero di `documenti-non-associati/lista`), F24 da abbinare (nessun numero: «si contano quando si apre»). In alto: «Collegamenti già registrati» = `stats.riconciliati`. Nessun calcolo: solo i numeri già letti.

**Attenzione al testo [codice]:** la riga «Documenti senza movimento» dice «ricevute e documenti di pagamento che non hanno ancora trovato la riga di banca». Non è vero: il numero è quello degli allegati email non classificati (`documenti_non_associati`), non dei documenti senza movimento (vedi 1.7).

**Numeri reali [dati]:** movimenti 2026 non riconciliati (tipo diverso da carta): uscite 298 + entrate 87 = **385**. Riconciliati 2026: uscite 727, entrate 921. Righe «Documenti non associati»: 1. Stipendi pendenti: 90 (48 senza nulla + 29 parziali + 13 «documentato in attesa estratto»).

### 1.2 Scheda Banca

**Dati letti.** `banca-veloce` (query sui movimenti):

1. Filtro base: `tipo != carta_credito` (le spese carta Nexi non entrano: si controllano con l'estratto carta).
2. `riconciliato != true`, e non «ignorato» (`FILTRO_NON_IGNORATO`: `ignorata`, `ignorato`, `escluso_dalla_coda` diversi da true).
3. Anno: `data` che inizia con l'anno.
4. Ordinati per data decrescente, `limit`.
5. In più restituisce gli assegni non `incassato|annullato|stornato` e non `confermato` (max 50), le fatture non pagate con `metodo_pagamento` diverso da vuoto/contanti (max 50), i conteggi `non_riconciliati`/`riconciliati`/`totale`.

La colonna «Nominativo» mostra, nell'ordine: `ragione_sociale`, `fornitore`, `dipendente`, `nome_estratto`. La colonna «Stato» sceglie l'etichetta così [codice]:

1. Se il motore ha dato una `decisione`: `automatica` + `registrazione_persistita` = «Collegamento registrato»; `automatica` senza = «Tipo riconosciuto · da collegare»; `proposta` = «Proposta da verificare»; altro = «Da decidere».
2. Altrimenti, se `associazione_automatica` e c'è un suggerimento: «Match: <nome> <importo>».
3. Se è un accredito POS aperto: motivo POS (vedi sotto).
4. Se `dati_incompleti` o `stato=vuoto`: «Dati incompleti».
5. Altrimenti «Da riconciliare».

**Motivi POS mostrati [codice, `motivoAccreditoPos`]:** `accredito_pos_non_quadrato` → «POS gg/mm: banca X – atteso Y = Z»; `evidenza_senza_attesa` → «accredito X, manca la chiusura POS del giorno»; `attese_pos_ambigue` → «più crediti POS per lo stesso giorno, da scegliere».

**Azioni dell'utente.**

- **Bottone principale** (cambia testo secondo la decisione): «Vedi prova» (decisione `automatica`: apre l'estratto), «Scegli candidato» (`proposta`), «Risolvi differenza» (`ambigua`), «Conferma» (nessuna decisione). Se i suggerimenti non sono arrivati: «Analisi…» (disabilitato). Se l'analisi ha superato 20 s: «Riprova analisi» (rilegge quel solo movimento con `GET smart/movimento/{id}`).
- **«Conferma» / scelta (`handleConferma`) [codice]:**
  1. Se il tipo è `stipendio` e la riga non ha `movimento_id` (è una attesa di stipendio): confronta `importo_busta` con `importo_bonifico`. Se differiscono per più di 0,01 € chiede la modalità: Acconto / Saldo / Più bonifici (multiplo); se non differiscono usa `saldo`. Poi `POST smart/riconcilia-stipendio {stipendio_id, modalita}`. Il backend rifiuta con 409 se la modalità manca o è `errore`; cerca i bonifici col motore stipendi (1.6) con `allow_partial = modalità in {acconto, multiplo}`. Se non trova nulla risponde «Nessun bonifico col nome del dipendente trovato: la riga resta in attesa (mai pagato senza riscontro bancario)».
  2. Per movimenti: se c'è un solo suggerimento lo usa. Per tipo fattura (`fattura`, `fattura_sdd`, `fattura_bonifico`) con più suggerimenti: se la quadratura è `verificata` prende tutti con le loro quote; altrimenti chiede di scegliere le fatture e di scrivere la quota di ciascuna (multi-selezione). Per gli altri tipi con più candidati: ne chiede uno solo.
  3. Per tipi non-fattura serve esattamente un candidato; altrimenti errore «Selezione obbligatoria».
  4. `POST smart/riconcilia-manuale {movimento_id, tipo, associazioni, categoria}`.
- **`riconcilia-manuale` (backend) [codice]:**
  - **Fatture:** serve almeno una fattura; se sono più di una, ognuna deve avere la quota. Se il movimento è già riconciliato con le stesse fatture risponde `idempotent`; con fatture diverse 409. Poi `validate_bank_invoice_allocations` (regole in 1.3-I) e `persist_bank_invoice_allocations` con attore `riconciliazione_ui`. Quindi: quote in `bank_payment_allocations`, fattura (`payment_allocations`, `importo_pagato`, `importo_residuo`, `pagato`, `stato_pagamento` = `pagata` o `parzialmente_pagata`, metodo, data), scadenza (rate), partita aperta, riga di Prima Nota Banca, relazione in `entity_relations`, movimento (`riconciliato`, `fattura_id(s)`, `allocazioni_fatture`). Tutto in una transazione con controllo di concorrenza (revisioni).
  - **Altri tipi:** esattamente un candidato con id; il movimento non deve essere già riconciliato (409). Scrive solo sul movimento: `riconciliato=true`, `tipo_riconciliazione=manuale`, `data_riconciliazione`, e `stipendio_id` o `f24_id`. Il vecchio ramo «fattura singola» (che segna la fattura pagata e crea la riga di Prima Nota) esiste nel codice ma non è raggiungibile: i tipi `fattura`, `fattura_sdd`, `fattura_bonifico` passano sempre dal percorso a quote. **Nota:** `stipendio_id`/`f24_id` scritti così non aggiornano la riga stipendio né l'F24 (nessun saldo, nessuna prova): è una etichetta sul movimento [codice].
- **«Escludi dalla coda» (`handleIgnora`)**: chiede il motivo con 5 scelte (Duplicato, Già pagato, Non pertinente, Movimento non bancario, Da verificare) più testo libero obbligatorio. Per «Duplicato» chiede anche l'id del movimento da conservare (obbligatorio). `POST smart/ignora` scrive su `estratto_conto_movimenti` **e** su `prima_nota_salari` (stessa chiave `id`): `ignorato=true`, `escluso_dalla_coda=true`, `motivo_ignoramento`, `codice_motivo_ignoramento`, `ignorato_at`; per duplicato anche `duplicate_of_id`, `duplicate_fingerprint`, `duplicate_archived_at`. 404 solo se non trova né il movimento né la riga stipendio. Il movimento resta nel database (la fonte bancaria non si cancella). La scrittura su `prima_nota_salari` è voluta: serve al bottone «Escludi» della scheda Stipendi [codice]. Nel database nessun movimento è mai stato escluso (0 righe) [dati].
- **«Analizza anomalie»** (`GET smart/analizza-anomalie?anno=`): sola lettura, ultime 500 righe (escluse carte). Tre controlli: `fingerprint_duplicato` (stessa impronta già vista in questo elenco), `riconciliato_senza_target` (riconciliato ma senza nessuno dei campi di collegamento: `fattura_id`, `invoice_id`, `fattura_ids`, `allocazioni_fatture`, `documento_id`, `cedolino_id`, `stipendio_id`, `f24_id`, `f24_ids`, `f24_riconciliato_id`, `quietanze_f24_ids`, `tributo_id`, `paypal_transaction_id`, `prima_nota_banca_id`, `prima_nota_id`, `assegno_id`, `operation_id_giroconto`, `giroconto_operation_id`), `allocazione_non_quadrata` (somma delle `quota_cents` diversa dall'importo, differenza in centesimi). La pagina mostra le prime 20.
- **Movimenti con «PRELIEVO ASSEGNO» nella descrizione sono nascosti dall'elenco** (filtro nel frontend e in `unisciAnalisi`) [codice].

**Cosa fa `analizza` (la parte lenta) [codice]:** `analizza_estratto_conto_batch(limit, solo_non_riconciliati, anno)` con timeout 20 s. Se scade, restituisce i movimenti senza suggerimenti con `analisi_non_disponibile`. Passi:

1. Esclude i movimenti già presenti in Prima Nota Banca o Cassa (`estratto_conto_id`).
2. Esclude i prelievi assegno il cui assegno è già elaborato (stato `incassato`, oppure fattura collegata e confermato): confronta le ultime 8 cifre del numero.
3. Regola dei provvisori: una riga provvisoria coperta dall'estratto ufficiale è una copia e si scarta; oltre l'ultimo giorno coperto dall'ufficiale la riga provvisoria resta (è l'unica traccia).
4. Gli accrediti POS NUMIA con giorno (`NUMIA-xxx DEL gg/mm/aa`) NON stanno in coda: si contano a parte (`accrediti_pos_numia_esclusi`) e si verificano nella Coerenza POS. Restano visibili in coda solo quelli già segnati con un motivo POS.
5. Precarica dipendenti (500), F24 non pagati (500), assegni (1000), fatture non pagate (1000, tolte `pagata`/`sospesa`), fornitori con metodo (500). Poi analizza ogni movimento con la sequenza di regole di 1.3 (versione «con cache») e aggiunge il contratto decisionale (`semanticizza_risultato`): tipo, regola, evidenze, `decisione`, quadratura.

**Come si calcola la `decisione` [codice, `semanticizza_risultato`]** (il «contratto» che la UI usa):

- `movimento_cents` = valore assoluto dell'importo in centesimi; `allocato_cents` = somma di `quota_cents` (o dell'importo) dei suggerimenti; `quadra` = ci sono candidati, il movimento è > 0 e le due cifre sono uguali.
- Nessun candidato e la causale è classificata dal motore a regole (`classify_bank_movement`) → `automatica`, quadratura «non applicabile».
- Ci sono candidati, il motore ha detto `associazione_automatica` e quadra → `automatica`, quadratura «verificata».
- Esattamente un candidato → `proposta`; se non quadra, `motivo_blocco = importo_non_quadrato`, quadratura «errore».
- Altrimenti → `ambigua`: `candidati_multipli` se ci sono candidati, `target_non_identificato` se non ce ne sono.
- `richiede_conferma = decisione != automatica`. L'importo mostrato è firmato (`importo_firmato`).

**Stati e valori [codice+dati].** `tipo_riconciliazione` sui movimenti riconciliati [dati]: `commissione_ignorata` 1.340; `accredito_pos_trasferimento` 907; (assenza di tipo, sono i 375 assegni) 375; `paypal_evidenze_univoche` 224; `automatico_fattura_identita` 154; `stipendio_nome_importo_entro_residuo` 102; `f24_tributi` 72; `addebito_nexi_quadrato` 58; `fattura_match_completo` 44; `manuale_allocazione` 6; `rimborso_nota_credito` 6; `incasso_fattura_emessa` 4; `giroconto` 4; `fattura_numero_importo_esatti` 2. Nei dati 1.724 movimenti 2024-2025 hanno `evidenza_senza_attesa` (accrediti POS senza chiusura): restano non riconciliati.

**Coda «Scegli fattura» (`operazioni_da_confermare`) [dati]:** stato `da_confermare` 32 (soggetto_pagante_diverso 15, fatture_multiple_causale 12, pagamento_antecedente_fattura 3, acconti_ambigui 2, riallineamento_pagamento_fattura 2), `superata` 124. Una proposta si chiude da sola come `superata` quando il suo movimento diventa riconciliato (`chiudi_proposte_superate`). Questa coda è scritta dal motore (1.3) ma **non è mostrata nella scheda Banca di questa pagina** [codice: nessuna chiamata a `operazioni_da_confermare` nel frontend della pagina]. Dove la si guarda nel vecchio: **[non verificato]** (probabilmente la pagina «Scegli fattura»).

### 1.3 Il motore che classifica e collega (ordine esatto delle regole)

Ci sono **tre livelli** che si sovrappongono. L'ordine è importante.

#### A. Classificatore a parole (`bank_reconciliation_rules.classify_bank_movement`, regola v. 2026.08.11.1) [codice]

Testo = descrizione_originale + descrizione + causale + beneficiario + ordinante, in maiuscolo. Il **primo** schema che combacia vince; nessun punteggio. Ordine:

| # | Schema | Tipo e categoria | Campi estratti |
|---|---|---|---|
| 1 | `INC.POS`, `INCASSO POS`, `ACCREDITO POS`, `NUMIA-` | `incasso_pos` · «Incasso POS» | circuito (AMEX, INTER, BNCMT, BANCOMAT, PAGOBANCOMAT), giorno vendita (`DEL gg/mm`), terminale (PDV/TERM) |
| 2 | `VERS. CONTANTI`, `VERSAMENTO CONTANTI` | `versamento_contanti` | |
| 3 | `SPESE - RILASCIO CARNET ASSEGNI` | `commissione_bancaria` · «Spese carnet assegni» | |
| 4 | `INT. E COMP. - COMPETENZE` | `commissione_bancaria` · «Competenze bancarie» | |
| 5 | `COMMISSIONE/I`, `COMM. SU BONIFICI` | `commissione_bancaria` · «Commissioni bancarie» | |
| 6 | `SDD`, `ADDEBITO DIRETTO SDD` | `fattura_sdd` · «Addebito diretto SDD» | mandato, creditore |
| 7 | `I24 AGENZIA ENTRATE`, `PAG.TO TELEMATICO` | `f24` · «Pagamento F24» | |

Se nessuno combacia, la regola è «bank.unclassified.v1». Importante: questo classificatore NON dà esito su stipendi, giroconti, PayPal, assegni, carta: quelli sono nei passi B e C.

#### B. Sequenza di analisi per movimento (`analizza_movimento_con_cache`) [codice]

Il testo è `descrizione_originale` oppure `descrizione`/`causale`. Si ferma al primo caso che scatta. L'azienda stessa (nomi che contengono `CERALDI`, `CERALDI GROUP`, `CERALDI GROUP S.R.L.`/`SRL`) non è mai un fornitore né un beneficiario.

1. **Prelievo assegno** (`PRELIEVO ASSEGNO`, `PREL.ASS.`, `PREL. ASS.`, `PREL ASS`, `PRELIEVOASS`, o regex `NUM: nnn`): tipo `prelievo_assegno`, «Prelievo assegno». Estrae il numero (lettore unico, zero iniziale compreso) e lo cerca nel registro assegni con **numero esatto** (non più le ultime 8 cifre). Se l'importo assegno = importo movimento entro 0,01 € → `associazione_automatica`, suggerimento `assegno`. Altrimenti resta da confermare con nota «Importo assegno X vs movimento Y».
2. **Incasso POS** (parole: `POS WORLDLINE`, `POS NEXI`, `INCASSO POS`, `ACCREDITO POS`, `VERSAMENTO POS`, `AMERICAN EXPRESS`; oppure `INC.POS CARTE CREDIT`, `INCAS. TRAMITE P.O.S`, `NUMIA…(PGBNT|INTER)`) **e importo > 0** → `incasso_pos`, automatico, senza conferma.
3. **Commissione POS** (`AMERICAN EXPRESS` rimasto, cioè addebito) → `commissione_pos`, automatico.
4. **Commissione bancaria** (`INT. E COMP. - COMPETENZE`, `COMM.SU BONIFICI`, `COMMISSIONI`, `SPESE - COMMISSIONI`) → `commissione_bancaria`, automatico.
5. **F24** (`I24 AGENZIA ENTRATE`, `PAG.TO TELEMATICO`): cerca nella cache gli F24 non pagati con importo entro **1 €**. Suggerisce i primi 5. Diventa automatico solo se ne trova **uno solo** e l'importo coincide entro **0,01 €**. Nota: il campo letto è `importo_totale` e l'elenco è `f24_unificato` con `pagato != true`: nei dati reali `importo_totale` non esiste (vedi 1.5), quindi questo passo di fatto non trova mai nulla [dati+codice].
6. **Stipendio**: estrae il nome dopo «VOSTRA DISPOSIZIONE … FAVORE», «VS.DISP. … FAVORE», «A FAVORE DI:», «FAVORE:». Scarta nomi che finiscono con SRL/SPA/SNC/SAS/SCARL/COOP/LTD/GMBH/AG/INC/LLC/SAGL ecc. Cerca il dipendente con **fuzzy `token_sort_ratio` ≥ 80** (migliore). Se lo trova: `stipendio`, automatico, suggerimento tipo `dipendente` con `match_score`. Importante: questo passo identifica il dipendente ma **non** sceglie il cedolino; il vero abbinamento è il motore stipendi (1.6).
7. **SDD/fattura da leasing** (solo se SDD o importo < 0, e il testo contiene `Leasys Italia`, `ARVAL SERVICE LEASE`, `Ald Automotive Italia`): tipo `fattura_sdd`. Prima cerca riferimenti espliciti: numeri fattura in causale (5-12 cifre, «saldo fatture n1 n2 …») più il campo `numero_fattura` del movimento. Se tutti i numeri citati corrispondono a fatture non pagate **dello stesso fornitore** (stessa P.IVA o nome), propone le fatture con la quota = residuo (`quota_cents`). Se la somma dei residui = importo al centesimo → automatico; altrimenti nota «Riferimenti trovati ma differenza di N centesimi». Se non ci sono riferimenti, propone le prime 5 fatture non pagate il cui `supplier_name` contiene il nome del leasing (nessun automatismo).
8. Qualunque altro movimento resta `non_riconosciuto`. Nota: nella versione «con cache» (quella usata dalla pagina) **non** ci sono più i passi «bonifico con numeri fattura nella causale» e «SDD generico»: questi sono nella versione singola `analizza_movimento` (usata solo per il pannello del movimento richiesto) [codice].

Nella versione singola `analizza_movimento` (per `GET smart/movimento/{id}`): stesso ordine, ma: F24 cerca solo F24 non pagati con importo esatto; stipendi cerca cedolini `pagato != true` del dipendente per `periodo` decrescente e prova combinazioni (fino a 3 elementi, somma al centesimo, massimo 10 combinazioni) se nessuno quadra; SDD generici (`ADDEBITO DIRETTO SDD` o leasing) cercano le fatture del fornitore **antecedenti** alla data e le combinazioni di somma (singola, coppie, terne al centesimo), con automatico solo se c'è **una sola** combinazione; bonifici con numeri fattura in causale cercano le fatture per numero (regex) e, se la somma coincide, sono automatici. Numeri fattura letti da pattern: `FT|FAT|FATT|FATTURA|N. <numero>`, `RIFER|RIF <numero>`, `nnn/nnnn`, «saldo fatture n n n», `fattura n° <5-12 cifre>`; lunghezza minima 3.

#### C. Motore automatico di scrittura (`riconcilia_movimenti_banca`, ogni ripasso/ciclo) [codice]

Per ogni movimento non riconciliato dell'**estratto ufficiale** (max 5.000 per giro; con `movimento_ids` solo i nuovi), in ordine di data. Prima del ciclo: sincronizza gli assegni (sezione 3) e chiude le proposte «da_confermare» il cui movimento è già riconciliato.

Passi per movimento (importo assoluto; salta se 0):

1. **Commissioni ignorate (`is_commissione`)**: la descrizione contiene `COMMISSIONI`, `COMM.`, `SPESE TENUTA`, `CANONE`, `BOLLO`, `IMPOSTA`; **oppure** l'importo è uno di 0,75 · 1,00 · 1,10 · 1,50 · 2,00 · 2,50 · 3,00 (entro 0,01) e ≤ 3,00 €. Esito: `riconciliato=true`, `tipo_riconciliazione=commissione_ignorata`, nessun collegamento. È la regola più larga: 1.340 movimenti [dati]. Attenzione: una uscita da 1,00 € qualsiasi (non una commissione) viene chiusa così; e la parola `CANONE`, `BOLLO` o `IMPOSTA` in una causale di fornitore la chiude senza fattura.
2. **Pagamento cumulativo con più numeri fattura** (solo uscite, non F24, causale con la parola fattura/FT/INV o ≥ 2 riferimenti strutturati con `/` o `-`):
   - Legge fatture aperte (non pagate, non sospese; più quelle «in attesa di riscontro banca»).
   - Prende quelle il cui numero è citato esplicitamente (lettore prudente: numero con separatori liberi e zeri iniziali, lunghezza compatta ≥ 4; numeri di 1-2 cifre solo dopo FATTURA/FATT/FAT/FT/INV/DOC; per numeri compositi ammette il solo progressivo finale di almeno 4 cifre dopo una parola documentale). Salta i fornitori con metodo contanti/cassa.
   - Serve **almeno 2** fatture. Quote = residuo (`_quota_aperta_fattura`: residuo se presente, altrimenti totale pagabile - pagato; il «totale pagabile» è netto della ritenuta).
   - Collega solo se: somma delle quote = importo al centesimo **e** stesso fornitore (P.IVA, altrimenti nome) **e** il fornitore compare nella causale **e** l'elenco è completo (ogni riferimento dichiarato dopo «FATTURE/FATT/FT/INVOICE» è trovato e aperto; nessuno mancante, nessuno già chiuso).
   - Altrimenti: blocca il match singolo e crea (una volta sola per movimento, idempotente) una proposta `fatture_multiple_causale` con motivo (somma residui, stesso fornitore sì/no, riferimenti mancanti/chiusi) e un avviso «RIC_MATCH_AMBIGUO».
   - Metodo scritto: «Bonifico», o «Assegno N.xxxx» se la causale cita un assegno.
3. **Fatture per singolo movimento** (solo uscite, non F24, nessun match multiplo):
   - Candidate: fatture non pagate/«in attesa riscontro» con `importo_totale|total_amount` entro ±0,01 **oppure** tra 50% e 200% dell'importo **oppure** con piano rate. Max 500.
   - **Punteggio** per ogni candidata:
     - importo: residuo = importo (±0,01) → **+10**; oppure importo = una rata del piano XML e importo ≤ residuo → **+10**; oppure totale entro ±10% dell'importo → **+5**; altrimenti **+2**;
     - fornitore (nome nella descrizione, tolte le forme societarie, parole > 3 lettere; ≥ metà delle parole oppure 1): match esatto **+5**; fuzzy (`ratio` ≥ 80, o `partial_ratio` ≥ 90, o `token_set_ratio` ≥ 80) **+3**;
     - numero fattura citato nella descrizione (varie forme, ≥ 3 cifre senza zeri, ≥ 4 solo cifre) **+5**;
     - numero estratto con `extract_invoice_number` contenuto nel numero fattura (o viceversa) **+5**;
     - data movimento entro 7 giorni dalla scadenza fattura **+2**;
     - data: se il pagamento precede la fattura di più di 5 giorni o la segue di oltre 400 giorni **-5**.
     - Fornitori con metodo contanti/cassa/cash/contante: esclusi del tutto.
   - **Filtro duro** (il punteggio da solo non basta): una candidata passa solo se ha una delle tre prove, sempre con importo al centesimo:
     - *Forte*: importo uguale a totale pagabile, residuo o una rata **e** (fornitore leggibile **e** numero fattura citato esplicitamente) **oppure** numero assegno uguale tra banca e fattura.
     - *SDD*: la causale contiene SDD, non è un collettore (PayPal, Nexi, NUMIA), quota aperta = importo al centesimo, fornitore leggibile (anche solo il primo token ≥ 3 lettere, non SRL/SPA/SNC/SAS), data fattura entro **0-62 giorni prima** del movimento, e soggetto pagante coerente.
     - *Pagamento diretto*: strumento RiBa, bonifico o SDD/RID (`classifica_strumento_bancario`), quota aperta = importo, fornitore leggibile, data fattura da 0 a **400 giorni** prima, soggetto coerente.
   - **Soggetto pagante** (`soggetto_pagante_coerente`): se la causale dichiara un soggetto diverso dal fornitore della fattura (es. «ALFA PAYMENTS EUROPE» per «Alfa Forniture»), l'abbinamento non è automatico: va in coda `soggetto_pagante_diverso`. Eccezione: i collettori di gruppo dichiarati (es. «AMAZON PAYMENTS EUROPE S.C.A.» vale per ogni società Amazon) e gli alias in anagrafica.
   - **Pagamento antecedente**: se importo e fornitore coincidono ma il movimento precede la fattura di 1-31 giorni (strumento diretto), va in coda `pagamento_antecedente_fattura`, mai automatico. Nel motore canonico qualsiasi pagamento con data movimento < data fattura è rifiutato e proposto.
   - **Ordine delle decisioni:** se resta una sola candidata con punteggio ≥ 10 → collega (regola `identita_unica`). Se restano più candidate, con SDD sceglie la fattura **antecedente più vicina** solo se la distanza è unica. Se più candidate ammesse: prende quelle con punteggio ≥ 10; se ce n'è una sola e la data è plausibile (tra -5 e +180 giorni) collega (regola `parziale_singolo`); altrimenti crea la proposta `fatture_multiple` (max 10 candidate, ordinate per data decrescente, punteggio mostrato).
   - **Scrittura canonica** (`_abbina_fatture_canonico` → `persist_bank_invoice_allocations`): una sola scrittura che aggiorna fattura, scadenza, partita aperta, movimento, Prima Nota e relazione con lo stesso `operation_id`. Se rifiuta (quote non quadrate, fattura assente, quota oltre il residuo) crea una proposta `quadratura_non_verificata`.
   - **Assegno nella causale** (`ASSEGNO N. nnn`, `ASS. N. nnn`, `CHQ nnn`): scrive/aggiorna la scheda assegno con stato `incassato` e metodo «Assegno N.xxx».
   - **Differenza importo**: se movimento e importo atteso della fattura (rata XML compatibile, altrimenti residuo/totale) differiscono per più di 0,05 € si apre l'avviso «RIC_DIFFERENZA_IMPORTO».
4. **Rimborso di nota di credito** (entrate): ordinante coerente col fornitore della nota (TD04/TD08), importo al centesimo, rimborso da **0 a 62 giorni** dopo la nota. Un solo candidato si applica; più note dello stesso fornitore e importo si chiudono in ordine di data. Scrive riga Prima Nota «Nota credito fornitore» e ritira la riga Cassa provvisoria (soft-delete).
5. **Accredito POS NUMIA** (entrate): `riconcilia_accredito_pos_ec`. Giorno di vendita = data scritta nella causale. Cerca il «trasferimento POS» del giorno nella Prima Nota Banca (circuito NUMIA, mai SumUp; se non c'è, il credito aperto dall'XML). Serve **esattamente un candidato**; zero = `evidenza_senza_attesa`, più di uno = `attese_pos_ambigue` (movimento non riconciliato, «da verificare»). Gli accrediti dello stesso giorno (bancomat, carte, Amex arrivano separati) si sommano; si riconcilia quando |accreditato - atteso| ≤ **0,01 €** (la vecchia tolleranza 2% è tolta). Se non quadra: `accredito_pos_non_quadrato` con differenza.
6. **Versamento contanti** (entrate con `VERS`, `VERSAMENTO` o `CONTANTI`): cerca in Prima Nota Cassa una riga `Versamento Banca` di uscita, stessa data, importo ±0,005, non riconciliata. Se c'è esattamente una, la riconcilia e crea (o aggiorna) la riga in dare di Prima Nota Banca; se ce ne sono più, dubbio.
7. **Esito:** se un passo ha agganciato, il movimento diventa `riconciliato`, `tipo_riconciliazione=<match_type>` (`fattura_match_completo`, `fattura_match_parziale`, `fatture_multiple_causale`, `rimborso_nota_credito`, `versamento`), con `dettagli_riconciliazione`. Se non agganciato né bloccato: avviso «RIC_NON_RICONCILIATO» e, per le uscite, controllo del pagamento cumulativo (`RIC_PAGAMENTO_MULTIPLO`: somma di 2-3 fatture aperte dello stesso fornitore riconosciuto nel movimento, al centesimo; solo segnalazione).

#### D. Allocazioni per identità (`reconcile_deterministic_invoice_allocations`, ciclo 07:00) [codice]

Tre passi sui movimenti non riconciliati (tutti, a pagine di 1.000 per id; con tempo massimo 140 s e ripresa):

- **D1. Distinte SDD con riferimenti**: movimento classificato `fattura_sdd` con riferimenti «saldo fatture n» (5-12 cifre). Ogni numero deve trovare **una sola** fattura aperta con data ≤ data movimento; la quota è il residuo. Se tutto torna: `validate` + `persist` con attore `automatic_import`.
- **D2. Identità univoca (`_reconcile_unique_identity_matches`)**: solo uscite (non TD04/TD08, non classificate come altro che SDD). Si prende il **residuo esatto** (totale pagabile meno quote esistenti) uguale al movimento (meno l'eventuale commissione documentata BNL). La data movimento deve essere tra la data fattura e **data fattura + 370 giorni**. Prove, in ordine di forza: **3** = numero fattura (≥ 5 caratteri) nel testo del movimento (`numero_fattura+importo`); **2** = IBAN (≥ 15) o P.IVA (≥ 8) nel testo (`iban_o_piva+importo`); **1** = parole del fornitore nel testo (`fornitore+importo`: serve 1 parola se il nome ne ha una, oppure almeno 2). Con la sola prova 1, se il soggetto pagante in causale non coincide col fornitore, diventa proposta `soggetto_pagante_diverso` (priorità 0). Si sceglie la prova più forte; se due candidate hanno la stessa priorità: ambiguo, nessuna scrittura. Seconda unicità: se la stessa fattura è la migliore per due bonifici, nessuno dei due si applica. Attore `automatic_identity:<regola>`.
- **D3. Fatture citate in causale (`reconcile_cited_invoices`)**: la causale parla di fatture (FATTURA/FATT/FT/FVL) e cita numeri. Il bonifico paga le fatture nominate **dello stesso fornitore** (IBAN, P.IVA, parole o nome intero) se la somma dei residui fa l'importo al centesimo. Più bonifici dello stesso fornitore («si aggancia a bonifico del…») si sommano in gruppo, in ordine di data, entro **30 giorni** dal primo, finché la somma dei bonifici = somma delle fatture. Le fatture si pagano dalla più vecchia; una fattura emessa **dopo** il bonifico che dovrebbe pagarla annulla tutto. Un numero che corrisponde a due fatture, o un totale che non torna, non collega niente.
- **D4. Acconti (`reconcile_acconti_fornitore`)**: più bonifici allo stesso fornitore che sommano **al centesimo una sola** fattura aperta la pagano. Beneficiario = fornitore della fattura; bonifici dopo la fattura ed entro **90 giorni**; **2-4** bonifici; massimo 12 bonifici candidati per fattura; ogni bonifico < residuo. Univoca da entrambi i lati: una sola combinazione per la fattura e nessun bonifico conteso da un'altra fattura; altrimenti proposta `acconti_ambigui`.

Numeri reali [dati]: `bank_payment_allocations` 272 quote; attori: `automatic_identity:fornitore+importo` 140, `receipt_ref+invoice_number+supplier+registered_original+exact_sum` 57 (da ricevute bonifico PDF), `automatic_riconciliazione:identita_unica` 44, `fatture_citate` 18, `acconti_fornitore` 6, recupero documentale verificato 5, manuale UI 1. L'ultimo giro `fatture_banca_giro` (21/11/2026 06:29): 10.703 movimenti esaminati, 0 allocati, 0 rinviati, stato «completo».

#### E. Altri riconoscimenti che toccano i movimenti [codice]

- **Nexi** (`nexi_carta.py`): le spese carta non entrano nell'estratto banca. L'addebito mensile (`NEXI`, `CARTASI`, `CARTA SI`) si riconcilia con la somma delle operazioni della carta del periodo, tolleranza **0,01 €**; senza estratto Nexi, avviso «Estratto conto Nexi mancante». 58 `addebito_nexi_quadrato` [dati].
- **Giroconti** (`giroconti_conti_propri.py`): un giroconto fra conti del titolare è un solo movimento collegato (né costo né ricavo). Cerca la gamba opposta sull'altro conto entro **3 giorni**; se manca ma l'estratto dell'altro conto non copre le date → avviso «scarica l'estratto di <conto>»; se nessun conto proprio può essere la provenienza → «giroconto: conto di provenienza non trovato». Parole «DIVISIONE UTIL», «DIVIDEND», «UTILE SOCI» NON sono giroconti. Riconoscimento nel motore categorie: `GIROCONTO`, `MASTERCARD SUMUP`, `BON.DA CERALDI GROUP`.
- **Soci** (`finanziamenti_soci.py`): quattro soci (Vincenzo Ceraldi, Giuseppina Pane, Antonietta/«Antonella» Ceraldi, Valerio Ceraldi). Entrata col nome completo di un socio = **apporto**. Uscita verso un socio solo se la causale dice rimborso/restituzione/finanziamento (`RIMBORS… FINANZIAMENT|SOC`, `RESTITUZ`, `FINANZIAMENT`) = **rimborso**; gli stipendi ai soci dipendenti non sono rimborsi e il motore stipendi li esclude.
- **Incassi di fatture emesse** (`incassi_fatture_emesse.py`): bonifico in entrata che cita una fattura nostra (serie FPR, FPA, FEP, AFA). «Acconto/anticipo» e importo < residuo = acconto (la fattura resta aperta, «acconto ricevuto, saldo da incassare»); il saldo al centesimo la chiude. Rimborsi/storni non sono incassi. Fattura citata ma non nel gestionale: movimento in attesa e promemoria «manca la fattura n…». Importi in centesimi, nessuna tolleranza.
- **Categorie del movimento** (`categorizzazione_movimenti.categorizza_movimento_bancario`): vedi 1.4.

**Identità dei nomi [codice, `identity_matching`]:** il nome si confronta per «token» (minuscolo, senza accenti, forme societarie normalizzate, parole bancarie scartate come «bonifico», «stipendio», «favore»). `identita_coincide` richiede almeno 2 token e tutti uguali; accetta il nome **troncato dalla banca** se almeno 2 token interi coincidono e ogni token in più è l'inizio (≥ 3 lettere) di un token dell'altra parte. `nome_presente_nel_testo`: tutti i token del nome (≥ 2) compaiono nel testo.

#### F. Regola «movimento già attribuito» [codice, `bank_reconciliation_state.attribuzioni_movimento`]

Prima di usare un movimento per saldare una fattura si controlla che non sia già di un altro debito. È «attribuito» se ha: un'altra fattura, un documento di altra collezione, un campo di un altro dominio (F24: `f24_id`, `f24_ids`, `quietanze_f24_ids`, `tributo_id`; stipendio: `cedolino_id`, `stipendio_id`, `dipendente_id`, `acconto_id`; socio; giroconto; PayPal; pagoPA), un `tipo_riconciliazione` di altro dominio (`f24_tributi`, `giroconto`, `finanziamento_socio`, `stipendio_nome_importo_entro_residuo`, `commissione_ignorata`, `addebito_nexi_quadrato`, `paypal_*`), categoria giroconto/trasferimento, un assegno diverso; oppure se qualcuno punta a lui (altre fatture, F24, cedolini, buste paga, acconti dipendenti, bonifici PDF associati a stipendi/soci/altre fatture, righe di Prima Nota di altri documenti, scelte dell'indice manuale con categoria cedolino/f24/verbale/corrispettivo_pos/commissione_bancaria/trasferimento, relazioni `entity_relations` verso un debito). Fornitore, noleggio, «altro» da soli NON lo escludono.

#### G. Decisione sulla commissione documentata [codice]

Solo per righe BNL da PDF ufficiale: se il testo dice «di cui X per Commiss/Spese» (una sola volta) e 0 < X < importo, il totale addebitato = quota fatture + commissione. Nessuna tolleranza: senza originale ufficiale identificato (hash) non si deduce alcuna commissione.

#### H. Regole imparate dal titolare [codice+dati]

`regole_riconoscimento_banca` (collezione, **0 righe**): una regola ha `pattern` (frammento di causale ripulito da riferimenti RIF/CRO, date, importi, codici lunghi, trattini; si tiene il frammento stabile più lungo, minimo 4 caratteri), `entita_tipo` (fornitore o categoria), `categoria`. Rifiuta i pattern fatti solo di parole bancarie generiche (`_PAROLE_GENERICHE_BANCARIE`: COMMISSIONE, SPESE, BONIFICO, SDD, FAVORE, ecc.). Vince sempre sulle parole chiave. Eliminare una regola non cambia i movimenti già assegnati. C'è anche `bank_supplier_rules` (riferimento bancario ≥ 8 caratteri → fornitore) che, a «riprocessa», collega movimenti non riconciliati dell'anno quando c'è una fattura del fornitore con importo al centesimo e data ≤ movimento (la più recente; ambigue se due hanno la stessa data) [codice, 0 righe nel database: non è tra le collezioni elencate].

### 1.4 «Classifica e collega» (indice manuale delle operazioni)

**Dove sta:** `VerificaMovimentiBanca.jsx` (`/riconciliazione/movimenti-banca`), finestra «Classifica e collega», backend `app/routers/prima_nota_module/operation_index.py`. Non è nella pagina unificata ma la pagina «Analizza anomalie» rimanda lì.

**Lista [codice].** `GET /api/prima-nota/indice-operazioni?anno=&tipo=&stato=&search=&limit=&offset=`. Esclude `carta_credito`. Stati di riga (calcolati in questo ordine): `riconciliato_banca` (movimento `riconciliato=true`), `collegato_indice` (c'è una scelta con documento), `classificato` (scelta senza documento), `da_classificare`. Il filtro per stato è applicato **prima** della paginazione. Ogni riga ha `recognized` = «che cosa dice la causale da sola» (`_natura_riconosciuta`):

1. Se è un bonifico in entrata che cita una nostra fattura emessa (serie FPR/FPA/FEP/AFA, non rimborso) → «Incasso fattura emessa» (`acconto` se c'è la parola); chiede al motore incassi cosa farebbe (`valuta_movimento`): `collega`, `mancante` («la fattura citata non è nel gestionale: va caricata»), `da_verificare`, `ignora`; se il movimento è provvisorio dice «si collega quando arriva l'estratto ufficiale»; se l'incasso è stato stornato dal titolare «va abbinato a mano».
2. Altrimenti `categorizza_movimento_bancario(descrizione)`: se riconosce una categoria la mostra, e «ha bisogno di documento» solo se non è `Commissioni bancarie` o `Prelevamento Banca` (le uniche due `CATEGORIE_SENZA_DOCUMENTO`: la banca stessa è la prova).

**Categorie riconosciute dalla causale (`categorizza_movimento_bancario`) [codice].** Parole intere (confini di parola; es. `IREN` non scatta in `IRENE`). **Se scattano due categorie diverse il movimento è «ambiguo» e non ha categoria.** Prima si applicano le regole imparate (0 nel database). Gruppi:

| Categoria | Parole |
|---|---|
| F24 | `F24`, `F 24`, `MOD.F24`, `MOD F24`, `DELEGA F24`, `I24 AGENZIA ENTRATE`, `PAGAMENTO F24`, `VERSAMENTO F24` (+ codice tributo se nel registro: 4 cifre 2xxx-6xxx dei codici erario, o `DMxx` INPS) |
| Commissioni bancarie | `COMMISSIONI`, `COMMISSIONE`, `COMM.SU`, `COMM.SDD`, `COMM.BON`, `SPESE E COMM`, `SPESE BANCARIE`, `SPESE TENUTA CONTO`, `CANONE CONTO`, `CANONE MENSILE C/C`, `CANONE TRIMESTRALE C/C`, `IMPOSTA DI BOLLO`, `IMPOSTA BOLLO`, `IMP.BOLLO`, `I.BOLLO`, `BOLLO C/C`, `INTERESSI PASSIVI`, `INT.PASSIVI`, `INTERESSI DEBITORI`, `INT.DEB`, `COMPETENZE TRIMESTRALI`, `COMPETENZE BANCARIE`, `COMM. BON`, `COMM.FISSA`, `RILASCIO CARNET`, `IMP. BOLLO`, `CANONE CARTA`; la sola parola `COMPETENZE` (descrizione intera) |
| Utenze | `ENEL`, `ENI GAS`, `ENI SPA`, `A2A`, `EDISON`, `SORGENIA`, `HERA SPA`, `ACEA`, `IREN`, `TELECOM ITALIA`, `TIM`, `TIM SPA`, `VODAFONE`, `WINDTRE`, `WIND TRE`, `FASTWEB`, `ACQUEDOTTO` |
| Fatture | `SALDO FATTURA`, `SALDO FT`, `PAGAM.FATT`, `PAGAMENTO FATTURA`, `PAGAMENTO FORNITORE`, `ADD. FATT`, `ADD.FATT`, `ASSICURAZ`, `POLIZZA`, `PREMIO ASSICURATIVO`, `CANONE LOCAZIONE`, `AFFITTO`, `LOCAZIONE UFFICIO`, `LOCAZIONE NEGOZIO`, `AMAZON PAYMENTS EUROPE`. Mai il solo «BONIFICO». |
| Corrispettivi POS | `INC.POS CARTE CREDIT`, `INCAS. TRAMITE P.O.S`, `INCAS.TRAMITE P.O.S`, `INCASSO TRAMITE POS`; e `NUMIA-<circuito> DEL gg/mm/aa` (solo con circuito e giorno), `REMUNERAZIONE DCC` |
| Assegni | `PRELIEVO ASSEGNO`, `VOSTRO ASSEGNO`, `ADDEBITO ASSEGNO` |
| Rateizzazioni AdE | `CBILL AGENZIA DELLE ENTRATE` (rate di cartelle e avvisi, non F24) |
| Tassa automobilistica | `CBILL REGIONE CAMPANIA` |
| Addebito carta di credito | `SPESA CON CARTA DI CREDITO NEXI`, `ADDEBITO NEXI` |
| Versamento Banca | `CONTANT` + `VERSAMENTO` o `VERS. CONTANT`; uno STORNO di versamento NON lo è (resta «Storno versamento», da verificare) |
| Prelevamento Banca | `PRELIEVO`/`PRELEV` + (`BANCOMAT`, `CONTANT`, `SPORTELLO`, `ATM`) |
| Pagamento PayPal | la parola `PAYPAL` (ma se c'è anche una parola di commissione vince «Commissioni bancarie») |
| Rata mutuo | `MUTUO N. nnn[n] nn/nn.. RATA` |
| Giroconto | `GIROCONTO`, `MASTERCARD SUMUP`, `BON.DA CERALDI GROUP` |

**Categorie dal collegamento o dalla natura (`categoria_dal_collegamento`, `categoria_entrata`) [codice]:** `socio_id` → «Finanziamento soci»; uscita con fattura (e senza dipendente) → «Fatture»; uscita con dipendente (e senza fattura) → «Stipendi»; entrata con «TORTA/TORTE» → «Acconti clienti»; entrata con «RIMBORS/RESTITUZION/AMAZON» → «Rimborso» (mai se hanno entrambe). **Gli stipendi NON si riconoscono dalla causale** (le parole `ADD.TOT`/`VS.DISP.` non danno categoria): li abbina solo il motore stipendi.

**Il backfill (`backfill_categorie_banca`)** dà la categoria ai movimenti senza, nell'ordine: 1) motore stipendi; 2) categoria dal collegamento/entrata; 3) parole chiave (con regole imparate prima); 4) `assegna_fornitori_da_fatture`. Scrive `categoria`, `categoria_auto=true`, motivo e data. Mai su movimenti che hanno già un `fornitore_id`. Sui dati: categorie più frequenti: vuota 4.001 (+ 71 con la parola «(vuota)»), Corrispettivi POS 2.303, Commissioni bancarie 2.197, Stipendi 726, Versamento Banca 613, Assegni 479, Fatture 263, Pagamento PayPal 252, Giroconto 252, F24 161, Rata mutuo 133 [dati].

**Finestra «Classifica e collega» [codice].**

1. Passo 1: scegli la natura tra 10 categorie: Fornitore (senza fattura), Fornitore/fattura, Cedolino/collaboratore, F24, Noleggio/veicolo, Verbale, Corrispettivo/POS, Commissione bancaria, Trasferimento interno, Altro. Le prime sette richiedono un dato preciso («target»); le ultime tre no.
2. Passo 2 (con target): elenco candidati `GET .../indice-operazioni/{id}/candidati?category=&search=&limit=50`. **Non confronta importo, data o verso con il movimento**: prende gli ultimi 500 documenti della collezione per data decrescente e li filtra solo col testo cercato (campi di ricerca per categoria: ragione sociale/partita IVA/CF per fornitore; fornitore, P.IVA, numero fattura per fattura; nome/CF/periodo per cedolino; periodo/CF per F24; targa/marca/modello/driver per noleggio; numero verbale/targa per verbale; data/matricola per corrispettivo). Per le fatture mostra il «metodo di pagamento del fornitore» come informazione. Il pulsante «Vedi le fatture» (solo per fornitore) apre le fatture di quel fornitore e permette di passare alla categoria «fattura» con la fattura già scelta.
3. «Applica anche ai N simili»: compare solo per le tre categorie senza documento. «Simili» = stesso anno, stesso verso (`tipo`), `riconciliato != true`, senza scelta attiva, stessa **famiglia di causale** (`famiglia_causale`: se c'è « - », la parte prima; altrimenti la parte prima dei «:»; numeri e riferimenti rimossi; maiuscolo). Si vedono prima numero e primi 8 esempi.
4. Salvataggio `PUT .../indice-operazioni/{id}`: `category` valida, `target_id` obbligatorio se la categoria lo richiede (404 se non esiste nella collezione), `expected_version` per il controllo di concorrenza (409 «La scelta è stata modificata: ricarica la riga»), nota ≤ 500 caratteri. Scrive `bank_operation_manual_index` con `id = bank-operation-index:<movimento>`, `status` = `linked_index` o `classified`, `version` +1, storico delle versioni precedenti, e (se c'è target) una relazione `entity_relations` `manually_indexed_as` con stato `confirmed`; se il target cambia, revoca la relazione precedente. Per i «simili» scrive le stesse decisioni senza target con `applied_from_movement_id`.
5. **Non cambia niente di contabile:** risposta `source_unchanged: true`, `payment_status_changed: false`. Il movimento resta `riconciliato=false`, la fattura non diventa pagata, nessuna Prima Nota [codice+dati: i 22 movimenti hanno tutti `altro`/`classified`].

### 1.5 Scheda F24

**Che cosa mostra (dall'alto in basso) [codice].** (a) `AvvisoBonarioF24`; (b) `RiscontroQuietanzeBanca`; (c) `TabellaAnalisiF24`; (d) l'elenco «F24 Pendenti» (`cerca-f24`).

**(d) Elenco «F24 pendenti» [codice+dati].** `GET smart/cerca-f24?anno=` (il parametro anno viene ignorato; limit 20, ordinato per `data_scadenza` decrescente). Query: `f24_unificato` con `riconciliato != true`. Tutti gli F24 hanno `riconciliato=false` [dati: 285 su 285], quindi l'elenco prende i **20 più recenti** a prescindere dal fatto che siano pagati (114 hanno `pagato=true`, 116 una quietanza). Il totale è `totali_f24`: somma dei valori `importo_totale` (o `importo` se manca) in Decimal; importo ignoto non entra nella somma e si conta in `importi_ignoti`; saldo zero = «compensato» (resta visibile, nessun addebito atteso); risposta con `completo=false` se ci sono ignoti. **Problema reale [dati]:** nessun documento F24 ha i campi `importo_totale`, `data_scadenza`, `contribuente`, `periodo`, `importo` (i dati stanno in `dati_generali`, `totali` e nelle sezioni). Quindi l'elenco mostra «importo da verificare sul modello», scadenza vuota e totale non noto. Inoltre `pdf_url` non esiste: il bottone «Vedi PDF» chiede di caricare il PDF dall'Import. Il bottone «Paga con Banca» e «Conferma N» sono **disabilitati** («Fase 0: serve il movimento bancario»). `POST smart/conferma-f24` richiede `movimento_id` per ogni operazione (409 altrimenti), verifica che il movimento esista, e scrive su `f24_unificato`: `riconciliato=true`, `status=pagato`, `pagato_manualmente`, `metodo_pagamento`, `tipo_riconciliazione=manuale`, `movimento_bancario_id`. Ma il frontend non manda mai `movimento_id`: la funzione è inutilizzabile dalla pagina.

**(c) Tabella «Analisi F24 — scadenze, ravvedimenti e duplicazioni» [codice, `f24_analisi.py /tabella`]:** una riga per modello F24 attivo (max 2.000). Calcoli:

- **Periodo di competenza**: il (mese, anno) più frequente tra le righe non rateizzate (`periodo_riferimento`); se mancano, dai dati generali.
- **Scadenza naturale** = **il 16 del mese successivo** al periodo (dicembre → 16 gennaio).
- **Data di pagamento** = data dell'**addebito bancario** (`data_pagamento_effettivo`), mai la data stampata sulla quietanza.
- **Giorni di ritardo** = max(0, pagamento - scadenza). Stato: `pagato_nei_termini` (ritardo ≤ 0), `pagato_in_ritardo` (> 0), `non_pagato` (nessuna data e oggi > scadenza), `in_scadenza` (nessuna data e oggi ≤ scadenza), `periodo_ignoto`. Se risulta pagato ma senza data: `pagato_data_da_verificare`. Se c'è solo la quietanza: `quietanza_presente_da_verificare_banca`; se solo «pagato manualmente»: `dichiarato_pagato_da_verificare_banca`.
- **Importi discordanti**: modelli con stesso contribuente, scadenza e posizioni (firma obblighi) ma saldo diverso. Il modello con quietanza collegata resta; gli altri senza pagamento sono «versione discordante da controllare». Senza quietanza la proposta è l'importo minore (indizio, non prova). Il titolare conferma con «Escludi il modello da X» (`POST /api/f24-riconciliazione/commercialista/{id}/escludi-versione`): l'originale resta conservato e non si somma.
- **Tipo versamento**: `regolarizzazione` se compare la causale INPS `RC01`; `ravvedimento` se ci sono codici di sanzioni/interessi; altrimenti `ordinario`.
- **Ravveduto**: F24 del commercialista pagato con un ravvedimento non è «non pagato» (etichetta «Originale · pagato con ravvedimento», con link a F24 ravvedimento e quietanza).
- **Possibile duplicazione**: coppie ordinario ↔ RC01 sullo stesso periodo (`rileva_doppio_pagamento`).
- Filtri: ricerca per codice tributo/causale/periodo/file; ordine per periodo o «un rigo per codice»; casella «solo anno». Statistiche: n. modelli, in ritardo, possibili duplicazioni.

**(b) Quietanze ↔ addebiti I24 [codice, `f24_controllo_incrociato`].** Quietanza e addebito sono due prove dello stesso pagamento e restano due record. Il motore a livelli (ciclo 07:00 e dopo ogni arrivo):

- Un pagamento = il suo protocollo telematico (due copie della stessa quietanza sono un pagamento).
- Candidati addebiti: causale con `I24`, `F24` o `DELEGA UNIFICATA`; dedotti i doppioni tecnici (stesso riferimento operativo completo data-ora-microsecondi e stesso importo: si tiene la copia ufficiale/collegata).
- **Finestra:** addebito entro **2 giorni lavorativi** (con festivi) dalla data del pagamento (per un modello, ±2 giorni lavorativi perché la data del modello è programmata). Se la causale dice «DATA INCASSO gg/mm/aaaa» deve essere uguale alla data della quietanza.
- **Livelli:** **CERTO** = importo uguale al centesimo, un solo addebito, causale con DATA INCASSO uguale (l'unico che scrive); **PROBABILE** = importo e data uguali ma senza DATA INCASSO, oppure più addebiti compatibili (si mostrano tutti); **PARZIALE** = differenza entro **5,00 €** (500 centesimi), con differenza mostrata e nota «da verificare con il commercialista»; **NESSUN_MATCH**; **MOVIMENTO_ORFANO** (addebito senza quietanza). Mai per solo importo.
- **Scritture del CERTO:** sulla quietanza `riscontro_banca` + `movimento_bancario_id`; sul movimento `quietanze_f24_ids`, `quietanza_f24_protocollo`, `quietanza_f24_riscontro=RISCONTRATO_BANCA` (il movimento NON diventa `riconciliato`: resta «registrazione contabile da completare»); relazione `entity_relations` `settles_f24_receipt` (stato `confirmed`; per gli altri livelli `pending`); chiude gli avvisi. Alert: `F24_QUIETANZA_SENZA_ADDEBITO`, `BNK_F24_SENZA_QUIETANZA`, `F24_TRIBUTO_VERSATO_DUE_VOLTE`.
- **Modelli senza quietanza:** si confrontano con gli addebiti liberi (non già reclamati da una quietanza): saldo del modello = importo, data programmata ±2 giorni lavorativi. Due modelli sullo stesso addebito: tutti e due da verificare. Modello senza data di versamento o senza saldo: non confrontabile, dichiarato.
- **Conferma del titolare** su PROBABILE/PARZIALE: la stessa scrittura del certo, relazione `confirmed` con attore titolare, motivo da chip («La causale non riporta la data d'incasso: è l'addebito di quella delega», «È l'unico addebito di delega compatibile per data e importo», «Verificato sul Cassetto fiscale», «Verificato sull'home banking», «La differenza è di commissioni o arrotondamento della banca», «Altro (scrivi tu)», quest'ultimo con testo). Una conferma già scritta non viene sovrascritta dai ricalcoli; se diventa incompatibile con identità/importi/fonte correnti → da verificare.
- Gruppi mostrati: Riscontrati; Da verificare; Addebiti senza quietanza; Quietanze senza addebito; Periodi senza estratto; Modelli F24 da verificare; Modelli con dati incompleti; Quietanze illeggibili; Stesso tributo in più deleghe; Compensate a saldo zero.

**(a) Avviso bonario [codice].** Per ogni riga di un avviso (codice tributo, periodo, importo) controlla F24, quietanze, addebiti e (per i codici da sostituto d'imposta: 1001, 1002, 1004, 1012, 1040, 1712, 1713, 3802, 3847, 3848, DM10, INPS, RC01) i cedolini HR del periodo. Esiti per riga: `COPERTO`, `PROBABILE_MANCA_QUIETANZA` («addebito presente, quietanza assente: non vale come pagato»), `DA_PAGARE`, `NON_TROVATO`, `IMPORTO_DIVERSO` (confronto al centesimo, tolleranza 0). Azioni: PAGA, CHIEDI_CORREZIONE (versamento con codice/periodo sbagliato), INTEGRATIVO_770, DA_VERIFICARE, PAGATO_CON_CODICE_ATTO, VEDI_CARTELLA; indizi di errore (periodo, codice) con soglia 300 centesimi. Sola lettura.

**Numeri reali [dati]:** 285 modelli (170 «da_pagare», 114 «pagato», 1 «eliminato»); 116 con quietanza; 72 con pagamento verificato in banca; 46 «verificato=false». Quietanze 696: 192 con riscontro CERTO. Movimenti I24/F24: 192 con `quietanza_f24_riscontro = RISCONTRATO_BANCA`, 30 senza. `riconciliazioni_match` tipo f24: 60 (`prova_f24_canonica`). 72 movimenti `tipo_riconciliazione=f24_tributi`.

### 1.6 Scheda Stipendi

**Dati letti [codice].** `GET smart/cerca-stipendi` (limit 20 di default; la pagina non passa parametri, quindi **20 righe**) su `prima_nota_salari` con `riconciliato != true` e `ignorato != true`, ordinate per data decrescente, leggendo a pagine di 200 finché ha 20 righe visibili. Scarta:
- le **attese senza busta** (`attesa_senza_busta`): la riga non ha cedolino esistente (né per id né per chiave CF-anno-mese-tipo), non è riconciliata, non ha bonifici collegati né `importo_bonifico` > 0, non nasce da HR. Si contano in `senza_busta` e non si mostrano (la bonifica le ritira per id). 
- le righe senza nome e senza importo.
Descrizione generata: «Stipendio <nome> - mm/aaaa · busta € X · bonifici trovati € Y» (oppure «netto busta non letto dal PDF»).

**Come nasce una riga stipendio (attesa) [codice, `salari_sync`].** Da ogni cedolino con codice fiscale, competenza civile leggibile e netto > 0: chiave (CF, anno, mese, tipo). Perimetro: da dicembre 2022 (13ª 2022 dentro, 14ª 2022 fuori) [commento]. Tipi: mensile, tredicesima, quattordicesima, acconto, sospensione, solo_trattenute. Più cedolini con la stessa chiave si uniscono solo con prova documentale di «stessa busta»; copie con netti diversi → «da verificare», mai scritte. Netto 0 o negativo: non è un dovuto. Nei dati [dati] le 169 righe sono solo `mensile` e solo 2025-2026, `source = cedolino_v2`.

**Come si abbina cedolino ↔ bonifico (`associa_bonifici_stipendi`) [codice].** Si applica ai movimenti in uscita non riconciliati e non «confermati manualmente», ogni ciclo e a mano col pulsante.

1. **Prima di tutto:** arricchisce i nomi delle righe da cedolino; riallinea la competenza dei bonifici già collegati; recupera relazioni mancanti; stacca i bonifici che sono rimborsi soci.
2. **Esclusioni sul movimento:** le righe con «COMM» nei primi 30 caratteri (commissioni); i rimborsi soci (`classifica_finanziamento_ec`); «BENEFICIARI VARI/DIVERSI» (distinta, non una persona).
3. **Identità del dipendente** (`classifica_destinazione_dipendente`), in ordine: movimento già marcato salario/dipendente; **causale che cita una fattura** (`fattur`, `FPR`, `FT n`) senza parola retributiva → NON è stipendio; poi **IBAN** del dipendente = IBAN del beneficiario; **codice fiscale** nel testo; **nome** del beneficiario che coincide per identità; nome completo presente nel testo; nome troncato in «FAVORE …». Se IBAN e CF puntano a persone diverse → «conflitto», nessuna scelta. IBAN e CF vincono sul solo nome. Ultimo gradino: **cognome univoco** solo se il beneficiario («FAVORE COGNOME NOME») comincia col cognome e la causale non dice altro (TFR, fattura, fornitore…). Più persone con lo stesso nome → ambiguo.
4. **Esclusioni «non stipendio» (HR)**: dure (sempre): TFR in ogni grafia, `fattur`, `FPR`, `FT n`, `prestit`, `finanziament`, `COMM. SU`, `dividend`, `utili`, `nota spese`, `CERALDI GROUP`, `AZIENDA AGRICOLA`, `S.S.`; morbide (cedono se la causale ha «stipendi/salari/tredicesim/quattordicesim/mensilit/retribuz»): `rimbors`, `fornitor`, `per conto di`, `consulenz`, `occasional`, `ritenut`, `caparra`, `ristrutturazion`, `lavori`.
5. **Candidati busta (`_candidati_univoci`)**: righe non riconciliate della stessa persona (se l'identità è già risolta dall'anagrafica, un omonimo con altro id è escluso; altrimenti nome compatibile) con residuo > 0 e almeno 2 token nel nome.
   - **Periodo**: quello dichiarato dal titolare sul movimento (`competenza_dichiarata`, «MM/AAAA») vince su tutto; poi quello scritto in causale («MM/AAAA» con mese 1-14, oppure nome del mese + anno, «tredicesima», «quattordicesima»). **Senza periodo la data del bonifico non decide**: vale solo la busta il cui residuo è **esattamente** l'importo del bonifico (es. il saldo di 430 dopo un acconto di 1.000). Con più buste dello stesso residuo il bonifico resta da attribuire. Se non c'è residuo esatto, l'acconto va sull'unica busta aperta del dipendente (se ne ha più di una, non si sceglie).
   - **Importo**: ≤ residuo (importo - residuo ≤ 0,009). Un bonifico maggiore del residuo non si abbina. Con `allow_partial=false` (modalità `saldo`) l'importo deve essere uguale al residuo; con `acconto` o `multiplo` può essere minore.
   - Il residuo = `importo_busta` (o `importo`) - `importo_bonifico` già collegato.
6. **Un solo candidato** (esattamente 1): il movimento diventa `riconciliato=true`, `tipo_riconciliazione=stipendio_nome_importo_entro_residuo`, `stipendio_id`, `dipendente_id`, categoria «Stipendi». La riga stipendio: `importo_bonifico` aumenta, `saldo = busta - pagato` (0 se chiusa), `data_pagamento`, `pagato_con=bonifico`, `riconciliato = (|saldo| ≤ 0,009)`, `stato_bonifico` = `riconciliato` o `parzialmente_riconciliato`, `movimenti_bancari_ids` (aggiunge), evidenze. Relazione `allocates_salary_payment`. Più candidati: `match_ambigui_ignorati`, nessuna scrittura.
7. **Acconti e saldi:** sono quindi più bonifici sulla stessa busta, uno alla volta, finché `pagato = busta`. Lo stato intermedio è `parzialmente_riconciliato`.

**Il bonifico PDF verso lo stipendio [codice, `bonifici_pdf_ingest.seleziona_salario_univoco`].** Per le ricevute PDF (non estratto): serve identità (nome completo o IBAN), importo > 0 e ≤ residuo documentabile (qui il residuo usa il maggiore tra «documentato dal PDF» e «riconciliato dalla banca»: le due prove dello stesso pagamento non si sommano), periodo dalla causale, altrimenti **finestra di pagamento dal 20 del mese di competenza al 15 del mese dopo**. Se la causale nomina chiaramente un altro dipendente → nessun match. Un solo candidato. Scrive solo `stato_bonifico = documentato_attesa_estratto_conto` sulla riga: il pagamento è certificato solo con l'estratto.

**Pulsante «Conferma» (modalità):** vedi 1.2. **Pulsante «Escludi dalla coda»:** vedi 1.2 (scrive su `prima_nota_salari`). Link a «Busta paga» (originale cedolino).

**TFR [codice].** Una causale con TFR non è mai stipendio (esclusione dura): il classificatore le dà `tipo_retribuzione: tfr`, ma il motore stipendi non le abbina a buste; il TFR ha un suo registro (`tfr_acconti.py`: acconto TFR scala il TFR maturato dell'anagrafica e scrive il giornale). Quote e anticipi TFR nelle buste: `tfr_quote_buste.py`, `tfr_anticipo_busta.py` **[non letti a fondo]**. Alert degli stipendi: la fase `stipendi` di ogni mattina segnala il cedolino non coperto dai pagamenti entro il **giorno 10 del mese successivo** (`CED_NON_PAGATO`); i pagamenti coprono i cedolini dal più vecchio, le persone non si compensano fra loro.

**Numeri reali [dati]:** 169 righe: 79 riconciliate; 29 parziali; 13 documentate (attesa estratto); 48 senza nulla. 102 movimenti `stipendio_nome_importo_entro_residuo`. Bonifici PDF: 49 `associato_salario`, 21 `documento_associato_attesa_banca`.

### 1.7 Scheda Documenti

**Che cosa è davvero [codice].** Non collega un documento a un pagamento. È la coda degli **allegati email non classificati** (`documenti_non_associati`): per ogni allegato il sistema guarda **nome file e oggetto della mail** e propone un tipo. L'utente sceglie una collezione e il sistema **crea un record nuovo** in quella collezione con il PDF dentro. Nessun movimento di banca è coinvolto.

**Elenco (`GET /api/documenti-non-associati/lista?limit=100`):** documenti con `associato` assente/false. Filtro mittenti: se esistono mittenti attivi in `mittenti_email`, resta solo chi ha `email_from` che contiene uno dei pattern, **oppure** una categoria già classificata (`f24`, `cedolino`, `busta_paga`, `fattura`, `estratto_conto`, `quietanza`, `bonifico`, `verbale`, `cartella_esattoriale`). Ordine per `downloaded_at` decrescente.

**Proposta «intelligente» (`genera_proposta_associazione`) [codice]:** SOLO da nome file + oggetto, in minuscolo. Anno: regex `20(1[5-9]|2[0-9])`. Mese: parola del mese italiano. Tipo, nell'ordine: `verbale|multa|sanzione|infrazione|polizia` → verbali (+ targa `AA 000 AA`, importo dopo «€/euro»); `cartella|esattoriale|riscossione|ader|equitalia` → cartelle; `f24|tribut|agenzia entrate|iva|ires|irpef` → f24; `busta paga|cedolino|stipendio|retribuzione` → cedolini; `fattura|invoice|ft_|ft-` → fatture. Entità: «ceraldi group», «s.r.l.», «s.p.a.», «Nome Cognome». Cerca fino a 5 record esistenti della collezione suggerita con lo stesso anno. **Questo classifica dal titolo: è l'opposto della regola del titolare del 19/11/2026 (il tipo si decide solo dal contenuto).**

**Collezioni di destinazione:** `invoices` (Fatture Ricevute), `f24_unificato`, `payslips` (Cedolini), `verbali_multe`, `cartelle_esattoriali`, `estratto_conto_movimenti` (Estratti), `bonifici`, `quietanze`, `contratti`, `certificati_medici` (il vecchio `payslips` e altre non coincidono con le collezioni reali del database, che usa `cedolini`; **[non verificato]**).

**Azioni [codice]:**
- **Apri PDF:** `/api/originale/documento/{id}`.
- **Associa** (`POST associa {documento_id, collezione_target, crea_nuovo=true, campi_associazione}`): copia il PDF in un record nuovo `{id uuid, pdf_data, pdf_filename, pdf_hash, source=associazione_manuale, documento_originale_id, created_at, ...campi}`. I campi sono un JSON libero più anno/mese della proposta. Il documento è marcato `associato=true`, `associato_a`, `associato_id`, `associato_at`. Esiste anche «aggiungi a record esistente» (`record_esistente_id`: aggiorna `pdf_data`, `pdf_filename`, `pdf_hash`) ma la pagina non lo usa. Senza PDF: 400.
- **Annulla associazione** (lista «Documenti associati di recente»): `POST de-associa`: elimina il record creato **solo se** `source=associazione_manuale` e `documento_originale_id` = il documento; toglie i campi `associato*`.
- **Elimina** (cestino): `DELETE /api/documenti-non-associati/{id}` cancella davvero il documento (**vietato dalle regole del nuovo**).
- Statistiche: totale, associati, da fare, per categoria.

**Numeri reali [dati]:** 1 documento in tutta la collezione, 0 associati. La scheda è praticamente vuota.

---

## 2. `ArchivioBonifici.jsx` (`/riconciliazione/archivio-bonifici`)

**Scopo.** Archivio delle **ricevute PDF di bonifico** lette dalla banca (collezione `bonifici_transfers`): ogni bonifico si collega a uno stipendio o a una fattura, e si cerca il movimento corrispondente nell'estratto conto.

**Dati.** `GET /api/archivio-bonifici/transfers?search=&year=&ordinante=&beneficiario=`, `/transfers/count?anno=`, `/stato-riconciliazione?anno=`. Anno = filtro manuale oppure anno globale.

**Schede (hash `#tab=`):** «Da associare» (non associati e non doppioni) e «Associati». «Associato» = `salario_associato` o `fattura_associata` o `destinazione_automatica` o stipendio già in HR (`hr_deposito.esito` = `arricchito`/`depositato`). Un bonifico con esito HR `duplicato` non è né l'uno né l'altro [codice].

**Scheda di ogni bonifico:** beneficiario, importo, data, causale intera, riga «COLLEGATO A / DA COLLEGARE» (stipendio o fattura), «In banca» se `riconciliato`, CRO/TRN, riferimento interno, PDF, nota, elimina.

**Azioni dell'utente [codice].**

- **«Riconcilia» con la banca** (`POST /riconcilia?background=true` + polling ogni 2 s, max 60 tentativi): per ogni bonifico non riconciliato (max 10.000) contro i movimenti dell'estratto (max 50.000):
  - ricevute in entrata → passo canonico (`associa_transfer_documento`, che non le sposta se già collegate);
  - altrimenti `trova_movimento_bancario_univoco`: nome (beneficiario o `dipendente_nome`) **completo presente nella descrizione** del movimento + importo assoluto **uguale al centesimo** + movimento in uscita (`tipo=uscita` o importo < 0) + data movimento entro **±3 giorni** dalla data del bonifico + movimento non riconciliato e non già usato in questo giro. Serve **esattamente un candidato**. Un bonifico già collegato a un altro movimento non si riassegna.
  - Scrittura (`_registra_match_bancario`): sul bonifico `riconciliato=true`, `stato_riconciliazione=riconciliato_estratto_conto`, `movimento_estratto_conto_id`, evidenze `[nome_completo_in_causale, importo_esatto, data_compatibile]`; sul movimento `riconciliato=true`, `tipo_riconciliazione=bonifico_pdf_nome_importo`, `bonifico_transfer_id`, `stipendio_id`; propagazione alle fatture collegate; se il bonifico ha uno stipendio: `importo_bonifico` = importo, `saldo=0`, `riconciliato=true`. **Attenzione [codice]:** questo ramo chiude lo stipendio **per intero** (saldo 0) anche se il bonifico era un acconto.
- **Eliminazione** `DELETE /transfers/{id}` (con conferma; nel vecchio cancella davvero).
- **Nota** `PUT /transfers/{id}` `{note}`.
- **«Sincronizza IBAN»** `POST /sync-iban-anagrafica`: copia nell'anagrafica dipendenti gli IBAN letti dai bonifici (risposta: collaboratori aggiornati, bonifici analizzati).
- **Disassocia salario** `DELETE /disassocia-salario/{id}` (doppia conferma): se l'associazione era del nuovo tipo «ripartizione» annulla l'esito in HR; toglie `operazione_salario_id`, `dipendente_id`, `dipendente_nome`, `confermato_manuale`…; stato `non_riconciliato`. Lavora sia su `bonifici_transfers` sia su `archivio_bonifici` (storico).
- **Associa fattura** (menù «fatture compatibili» `GET /fatture-compatibili/{id}` e `POST /associa-fattura?bonifico_id&fattura_id&collection`):
  - Se il bonifico è destinato a un dipendente (classificazione 1.6) → 409 «può essere associato solo a un salario».
  - **Compatibilità forte (automatica):** importo uguale al centesimo (della fattura **netta della ritenuta d'acconto**: `totale_pagabile_al_fornitore`), **numero fattura citato in causale**, e identità fornitore (beneficiario ≈ fornitore, oppure fornitore nella causale). Punteggio 100.
  - **Candidato per scelta del titolare:** senza numero in causale bastano identità del fornitore + importo al centesimo; l'elenco li mostra con punteggio **60** e l'associazione è accettata solo perché sceglie il titolare (con evidenze «importo_esatto», «identita_fornitore»). Altrimenti 409.
  - Preselezione fatture: attive, non pagate, importo (totale/totale/importo_totale) entro ±0,004 oppure con ritenuta > 0; max 500; ordinate per punteggio.
  - Un bonifico già associato a un'altra fattura: 409 «Disassocia prima».
  - Il collegamento **non segna la fattura pagata**: scrive `fattura_associata`, `fattura_id(s)`, evidenze, `auto_associated`, e sulla fattura `bonifico_associato`, `bonifico_id`; il pagamento si prova solo col movimento bancario (relazione `documents_invoice_payment`).
- **Disassocia fattura** `DELETE /disassocia-fattura/{id}`: rimuove i campi, toglie `bonifico_ids` dalle fatture, revoca le relazioni.
- **Ripartizione salari** (`POST /ripartizione-salari/{id}`): anteprima poi conferma della ripartizione di un bonifico su più cedolini di un dipendente (identificato dal nome/causale con la scala CF → nome → cognome); scrive in HR e marca il bonifico `associato_salario` con `ripartizione_salari_versione=1`.

**Automatismi (arrivo del PDF) [codice].** `importa_pdf_bonifico` / `processa_inbox_bonifici` / `riprocessa_bonifici_pendenti` (fase 07:00 `bonifici_pdf`, tempo massimo 1.500 s, fino a 2.000 per giro). Per ogni ricevuta `associa_transfer_documento`, **nell'ordine: verbale → stipendio → fattura; mai più destinazioni**:
- Ricevuta in entrata (`lato_ricevuta=beneficiario`): tratta come incasso/giroconto/rimborso col movimento (importo + data + ordinante).
- **Distinta riepilogativa** («ADDEBITO RIEPILOGATIVO», beneficiario «BENEFICIARI DIVERSI/VARI»): non si associa da sola; è l'addebito del totale, non chi riceve.
- Verbali: `associa_bonifico_a_verbale`.
- Stipendio: `seleziona_salario_univoco` (1.6).
- Fatture: `seleziona_fatture_bonifico`: una fattura certa solo con numero, centesimi e fornitore; una distinta multi-fattura se **ogni numero è scritto nella causale**, tutte dello stesso fornitore coerente con il beneficiario, e la somma = importo al centesimo; numeri duplicati → sospeso. Con più fatture compatibili singole → nessuna.
- Chiave di deduplicazione del bonifico (`build_dedup_key`): CRO/TRN o riferimento interno; altrimenti hash di IBAN (o nome), importo, data, causale (50 caratteri). Accrediti del 2023 non registrati (decisione del titolare 26/09/2026).
- Dopo l'import di un estratto, `porta_bonifici_futuri_in_hr` porta in HR i bonifici con identità certa.

**Stati [dati].** `stato_riconciliazione`: `documentato` 1.664, `associato_salario` 49, `documento_associato_attesa_banca` 21. Esito HR: `in_coda` 565, `non_stipendio` 401, `depositato` 273, `non_dipendente` 160, `duplicato` 18, `arricchito` 13, `dati_incompleti` 3. **`riconciliato` è `true` su 0 bonifici su 1.734**, anche se 573 hanno `movimento_estratto_conto_id`: la pagina quindi non mostra mai «In banca» e la percentuale riconciliati vale 0 % [dati+codice]. 70 con `salario_associato`, 54 con `fattura_associata`, 132 ricevute in entrata, 293 del 2026.

---

## 3. `GestioneAssegni.jsx` (`/riconciliazione/assegni`)

**Scopo.** Registro degli assegni: carnet, compilazione, collegamento a fatture, riscontro con l'estratto conto, foto.

**Dati [codice].** `GET /api/assegni?anno=&stato=&search=` (ordine per numero decrescente) e `GET /api/assegni/stats?anno=`. Anno: `data_emissione` o `data` o `anno_creazione` o `anno` che iniziano con l'anno; i moduli senza date si guardano da `created_at`. Soft delete: `entity_status != deleted`. Viste: assegni singoli o carnet da 10 (calcolati dal backend: numero da `…1` a `…0`).

**Stati [codice, `constants/stati_assegno.py`].** `vuoto` (Valido), `compilato`, `emesso`, `parzialmente_assegnato`, `assegnato`, `incassato`, `annullato`, `stornato`, `scaduto`. Disponibili: `vuoto`, `compilato`. Un numero «consumato» (tutti gli altri) non torna mai disponibile né si elimina. Riscontro banca mostrato: «Incassato da EC», «Da rientrare in banca», «Incasso da verificare», «Stornato».

**Regole di un assegno [codice].**
- **Genera carnet** (`POST /genera`): da 1 a 100 numeri progressivi a partire dal primo; numero continuo (`0208770985`) o `prefisso-suffisso`; larghezza fissa (zeri iniziali conservati; se supera la larghezza: errore); numeri già esistenti → 400, nessun salvataggio parziale; stato `vuoto`; salva `carnet_id`, banca, IBAN, `anno_creazione`. Il numero canonico ha 10 cifre (zero iniziale rimesso se la banca lo perde).
- **Fornitori mai pagabili con assegno** (detto dal titolare 18/07/2026): `amazon`, `abc acquedotto`, `acquedotto`, `acqua bene comune`, `fastweb`, `paypal`, `enel`, `leasys`, `arval`. Escluse le loro fatture dal modale e dal matcher.
- **Modifica** (`PUT /{id}`): se l'assegno è già riscontrato in banca sono bloccati importo, banca, conto, data emissione, fattura(e), movimento (409), e, se ha fatture, anche beneficiario, P.IVA, numero e data fattura. Non si cambia `stato` a mano verso annullato/stornato (hanno azioni proprie); da uno stato consumato non si torna a vuoto/compilato. Con importo e un riferimento (beneficiario, P.IVA o numero fattura) un assegno `vuoto` diventa `compilato`. Poi scrive lo **storico** (campo per campo) e chiama `prepara_intento_assegno`.
- **Intento di pagamento** (`prepara_intento_assegno`): memorizza «pagherò questa fattura con assegno». Se manca la P.IVA la cerca per nome identico nell'anagrafica (un solo fornitore). Cerca le fatture con importo entro ±0,005 non pagate e attive; **punteggio** `_score`: 0 se importo diverso, se anno diverso, se P.IVA o numero fattura sono contraddittori o se la data fattura è diversa; **100** numero + (P.IVA o nome); **95** numero + P.IVA; **90** P.IVA + nome; **80** solo numero; altrimenti 0. Se una sola fattura compatibile → collega; più di una → «ambiguo» (registrato, nessuna scrittura); nessuna → «in attesa XML». Un riferimento esplicito incompatibile non è compensato da altri indizi.
- **Collega fatture** (`PUT /{id}/fatture-collegate`, modale «Collega fatture»; max **4** fatture): sostituisce l'intero set. Regole: tutte dello stesso fornitore (P.IVA), quote ≠ 0, **somma delle quote = importo assegno al centesimo**, **ogni quota = importo aperto della fattura al centesimo** (residuo, altrimenti totale), le note di credito (TD04) non ricevono allocazioni positive, l'assegno non può far superare il totale della fattura (capienza che conta gli altri assegni in attesa). Effetti: sulla fattura `metodo_pagamento=assegno`, `metodo_pagamento_previsto=assegno`, `assegni_collegati[{assegno_id, numero, quota, banca_confermata=false}]`, `stato_finanziario=in_attesa_estratto_conto`; **dichiara il pagamento** in Prima Nota Banca come `dichiarato_titolare` (attesa del solo riscontro), se l'assegno non è già confermato in banca; sull'assegno `fatture_collegate`, `importo_assegnato`, beneficiario/P.IVA dalla fattura, `stato` = `assegnato` se somma = importo (±0,005) altrimenti `parzialmente_assegnato`. Le vecchie fatture tolte dal set tornano a «da pagare» e la dichiarazione si ritira; storico. Se già addebitato in banca, completa anche fattura/estratto/Prima Nota.
- **Emetti** (`POST /{id}/emetti`): non per `vuoto`, né per annullato/stornato/scaduto/incassato; imposta `emesso` e `data_emissione` (default oggi). «Attende il riscontro dell'estratto conto».
- **Incassa** (`POST /{id}/incassa`): senza `movimento_estratto_conto_id` non incassa: resta `emesso`, `in_attesa_estratto_conto`. Con il movimento: conto coerente (banca, IBAN o conto, `conto_id`), estratto **ufficiale**, numero assegno nella causale uguale, **importo uguale al centesimo** (409 `IMPORTO_DIVERSO`); poi `stato=incassato`, `incassato_confermato_banca=true`, data incasso = data del movimento; Prima Nota riconciliata; fattura con `metodo_pagamento_effettivo=assegno` e evento `FATTURA_PAGATA`; movimento `riconciliato=true`, `riconciliato_con=assegno`.
- **Annulla** (`/annulla`, motivo ≥ 3 caratteri): non se già addebitato; le fatture tornano aperte; il numero resta consumato; storico. **Storna** (`/storna`): idem, `stato_finanziario=stornato_da_verificare`, nessun pagamento creato. **Elimina** (`DELETE /{id}`): solo se la regola `can_delete_assegno` lo ammette (non emessi, incassati, né collegati a fatture); è un soft delete. **Elimina moduli vuoti** (`DELETE /clear-generated?stato=vuoto`): solo i moduli senza importo/beneficiario/movimento/fatture; per id, non in blocco.
- **Foto** (`POST /{id}/upload-foto`): scatto live da fotocamera (mai da galleria), salvata come file. **Foglio assegno** (`/compila`, `/supporto/precompilazione`): precompila dalla fattura e registra l'emissione.

**Abbinamento automatico assegni ↔ fatture (`assegni_auto_match`, 4 livelli) [codice].** Assegni con importo > 0, non annullati, non cancellati, **senza fatture collegate**; fatture aperte per P.IVA (vincolo rigido: l'assegno senza P.IVA va nei «non trovati», salvo che la P.IVA si ricavi dal beneficiario dall'anagrafica). Tolleranza **±0,005 €**; max 4 rate. Solo le fatture che l'assegno **cita** (campo `numero_fattura` o testo di causale/note) sono candidate (`_assegno_cita_fattura`). Niente si chiude per solo importo.
- **L1**: 1 assegno = 1 fattura con residuo uguale (o una rata MP02 dichiarata e capiente). Se più candidate: se una sola dichiara l'assegno (modalità MP02) vince; altrimenti ambiguo. I duplicati storici identici (stesso numero, P.IVA, residuo) si riducono alla più vecchia.
- **L2**: da 2 a 4 assegni **dello stesso importo**, stesso fornitore, **stesso carnet**, finestra tra primo e ultimo ≤ **125 giorni** (≈ 4 mesi), somma = residuo di una fattura (tolleranza ±0,005 × N). Se più fatture quadrano: ambiguo.
- **L3**: da 2 a 4 assegni di importi **diversi**, stesso fornitore, finestra **60 giorni**, somma = residuo di una fattura univoca (prova combinazioni da 4 a 2).
- **L4**: 1 assegno = 2-4 fatture dello stesso fornitore, somma dei residui = importo (prende le 10 fatture con residuo maggiore); più combinazioni → ambiguo.
- `dry_run` (anteprima) di default; `POST /auto-match/conferma` conferma una proposta. Idempotente.
- Elenco «ambigui» (`GET /ambigui`): i casi ambigui dell'auto-match **più** le proposte scritte dal giro dell'estratto conto (`proposte_associazione_assegni`). Sceglie il titolare: `POST /{id}/risolvi-ambiguo {fattura_ids}` (importo = residuo, rata XML MP02 con scarto massimo 1 centesimo, oppure somma delle fatture, tutto al centesimo).
- «Riprocessa collegamenti» (`POST /riprocessa-collegamenti`, prima anteprima poi `conferma=true`): ripete intenti + auto-match.
- **Learning** (`POST /learning/learn`): analizza gli assegni già associati e salva pattern per fornitore (range importi tipici, frequenza, pattern descrizione → fornitore, combinazioni) in `assegni_learning` e `fornitori_keywords`; **non abbina né cancella** (le vecchie funzioni «Smart» con 5 € di tolleranza e la «Pulizia» con `delete_one` sono state tolte il 28/09/2026). Statistiche `/learning/stats-avanzate`.

**Riscontro con la banca (`sincronizza_assegni_da_estratto_conto`, ogni ciclo e dopo ogni import) [codice].** È il vero cuore e **non è descritto dall'audit del nuovo.** Movimenti in uscita (o importo < 0) la cui descrizione/causale contiene «ASSEGNO» (o campo `numero_assegno`/`assegno_numero`), esclusi «RILASCIO CARNET»; anche provvisori. Per ciascuno:

1. Numero canonico dal testo; se il campo strutturato e il testo non coincidono: nessun numero → errore «Numero assegno non riconosciuto».
2. Cerca le schede con lo stesso movimento o lo stesso numero. Servono **conto coerente** (banca, IBAN/conto, `conto_id`; un conto mancante da una parte non contraddice) e **una sola** scheda compatibile; altrimenti `identita_da_verificare` e si marca `riscontro_banca_da_verificare`.
3. Se l'assegno è `vuoto`, annullato, stornato, scaduto, o già legato a un altro movimento → da verificare (salvo il caso in cui il vecchio movimento era provvisorio e questo è ufficiale).
4. Se il movimento è provvisorio (non ufficiale): in attesa dell'estratto ufficiale, nessuna scrittura.
5. **Importo diverso** (assegno ≠ addebito oltre 0,005): `DA_VERIFICARE` con differenza e fatture candidate; nessuna modifica automatica.
6. Se la scheda non esiste, la **crea** (`rilevato_da_banca=true`, `documento_da_recuperare=true`, numero e importo dalla banca; foto, beneficiario e fattura da recuperare) e segnala «ASSEGNO_BANCA_NON_REGISTRATO». **Tutti i 375 assegni del database sono nati così** [dati].
7. **Ricerca della fattura** (in ordine, la prima che trova): fatture già collegate all'assegno (anche più di una: se le quote delle fatture sommano all'importo si riallinea la scheda, mai ridotta alla prima fattura); riga di Prima Nota Banca con importo ±0,005 che porta il numero assegno **e** una fattura (una sola); fattura che dichiara in XML lo stesso numero di assegno (campo metodo pagamento) con residuo o rata uguale e data compatibile (fattura da **550 giorni prima a 7 giorni dopo** il movimento); poi proposte.
8. **Mai collegamento per solo importo**: se non c'è prova, le fatture aperte con residuo uguale (data compatibile come sopra) o rata MP02 (scarto 0 o 1 centesimo) diventano **proposte** `estratto_conto_importo_ambiguo` / `estratto_conto_rata_xml_mp02` (confidenza 0,5), e le combinazioni di 2-4 fatture dello stesso fornitore con somma al centesimo diventano proposte `estratto_conto_combinazione_somma_esatta` (max 40 fatture candidate, max 20 combinazioni; con più di 40: «troppe fatture, da verificare»). Il titolare conferma da «ambigui».
9. Se la fattura trovata ha un fornitore diverso (P.IVA contraddittoria, senza il prefisso IT) → da verificare.
10. **Chiusura:** l'assegno diventa `incassato` (`incassato_confermato_banca=true`, `movimento_estratto_conto_id`, `confermato=true`), le fatture `riconciliato` e `stato_finanziario=riconciliato` con riga di Prima Nota Banca (idempotente per `assegno:<id movimento>:banca_uscita`), il movimento `riconciliato=true`, `riconciliato_con=assegno`, `assegno_id`, `assegno_numero`; assorbe le righe «dichiarate dal titolare»; relazione `entity_relations`.
11. Prima del giro completo: normalizza i numeri («208770369» = «0208770369») e unifica gli assegni doppi (due export della banca).

**Numeri reali [dati].** 375 assegni, tutti `incassato`, tutti `rilevato_da_banca` e `documento_da_recuperare`; 71 con fatture collegate (70 con livello `REGOLA_TITOLARE_GIORNI_PRECEDENTI`, 1 `EC_UNIVOCO`); 304 senza fattura. 32 proposte da confermare (21 `importo_ambiguo`, 11 `rata_xml_mp02`). Movimenti con categoria «Assegni»: 479. **Il livello `REGOLA_TITOLARE_GIORNI_PRECEDENTI` non è nel codice** (nessuna riga del repository lo contiene): probabilmente scritto da uno script una tantum o da una versione precedente **[non verificato]**.

---

## 4. `RiconciliazionePaypal.jsx` (`/riconciliazione/paypal`)

**Scopo.** Vedere le transazioni PayPal, il loro stato di collegamento a una fattura, la prova bancaria (addebito o accredito sul conto) e collegare a mano un pagamento a un addebito.

**Dati letti [codice].** `GET /api/paypal-statements/dashboard`, `/transactions?solo_pagamenti=true&limit=1000&anno=`, `/report`, `/statements` (fonti), `/bank-movements?limit=5000&anno=`, `/api/paypal-api/status`. La pagina **non sincronizza né riprocessa** all'apertura: lo fa il giro automatico (03:20 e 14:20 secondo il testo della pagina). Schede: Transazioni, Movimenti banca, Fonti.

**Stato fattura mostrato per transazione [codice, `_stato_collegamento_fattura`].** `non_associata` (nessun link); `associata_validata` se il link ha `match` in {`manuale_validato`, `fornitore_numero_importo_esatti`} **e** evidenze `numero_fattura` + `importo` + una prova fornitore (P.IVA/CF, denominazione, email); oppure `match=fornitore_importo_data_univoci` con evidenze `importo` e `data_entro_120_giorni` + prova fornitore; altrimenti `da_rivalidare` (vecchi link da importo o nome approssimativo: non si cancellano ma non si espongono come certi).

**Come si associa la transazione a una fattura [codice, `paypal_invoice_matching` e `paypal_reconciliation_links`].**
1. Solo pagamenti riusciti: si scartano stato P/V/D/Pending/Reversed/Denied, `balance_affecting=false`, righe T02 (conversioni valuta), pagoPA, importi non negativi.
2. Candidate: fatture non già legate a un'altra transazione PayPal e non pagate (salvo «pagate per dichiarazione» in attesa di prova).
3. **Prove:** identità del fornitore = P.IVA/CF, **o** denominazione (≥ 2 token concordanti, senza forme societarie), **o** email uguale; **numero fattura** (se PayPal lo espone, deve coincidere; se non lo espone vale la data entro **120 giorni**); **importo uguale al centesimo**; valuta uguale quando entrambe note. `associabile` = identità + (riferimento o data) + importo + valuta. Punteggio: P.IVA 60, denominazione 45, email 50, numero 30, importo 20, valuta 5, data 5.
4. Più candidate: se non c'è riferimento esplicito o i due punteggi migliori sono uguali → «fatture_ambigue», nessun collegamento.
5. Collegata la fattura, `finalizza_transazione_paypal_se_completa` la chiude **solo quando PayPal, fattura e banca sono tutti legati**: serve un movimento di estratto **ufficiale** con `paypal_transaction_id` uguale, riconciliato. Solo allora `_applica_pagamento_banca` (metodo «PayPal», data = data movimento): fattura `pagata` o `parziale`, riga Prima Nota Banca (idempotente per movimento+fattura), scadenze, partita aperta, evento `FATTURA_PAGATA`, e archiviazione delle copie tecniche della riga Prima Nota. Nessuna fattura è pagata senza il riscontro bancario.

**Come si abbina PayPal ↔ banca (`_auto_riconcilia`) [codice].**
- **Pagamenti PayPal in euro** (`_pagamenti_paypal_in_euro`): una riga per pagamento; per i pagamenti in valuta estera si usa la gamba EUR collegata (T02 con `paypal_reference_id` = id pagamento, stesso segno); il prelievo verso la banca (T04xx) non è un acquisto.
- **Accrediti** (`_accrediti_paypal`): «BON.DA PayPal Europe» in banca = prelievo del saldo (T04xx negativo lato PayPal) oppure, se il prelievo non è nel report, l'incasso/rimborso positivo (mai entrambi: non contare due volte).
- Movimenti banca: descrizione che contiene «paypal», solo estratto ufficiale, deduplicati; non riconciliati e senza `paypal_transaction_id`.
- **Punteggio** (`_score_match_banca`, **soglia 70**): segno coerente +10; **importo esatto al centesimo** +55 (obbligatorio); **riferimento PayPal in causale** (id transazione/riferimento ≥ 8 caratteri) +100; data: stessa +30, ≤ 3 gg +24, ≤ 7 gg +15, ≤ 10 gg +5, per gli accrediti fino a **20 giorni** +5. Oltre 10 giorni (20 per gli accrediti) senza riferimento esplicito: scartato. Uscite con uscite, entrate con entrate (usa il segno).
- **Biunivoco:** si applica solo se il migliore arco del movimento è unico e anche per la transazione il migliore è quel movimento. Eccezione: più coppie con lo stesso importo e lo stesso numero di movimenti e transazioni, **tutte** le coppie compatibili: si abbinano **in ordine di data** (evidenza `importi_uguali_in_ordine`). Parità non risolvibile: ambiguo, lasciato.
- Scrittura: sulla transazione `riconciliato_banca`, `movimento_banca_id`, `riconciliazione_banca_score`, evidenze; sul movimento `riconciliato=true`, `tipo_riconciliazione=paypal_evidenze_univoche`, `paypal_transaction_id`. Poi tenta la chiusura della fattura (sopra). Prima con `conferma=false` mostra solo l'anteprima.

**Azioni dell'utente.**
- **«Riprocessa <anno>»** (`POST /api/paypal-statements/riprocessa?anno=`): riesegue intera catena (fatture → banca → fatture → ricevute pagoPA/Mooney) senza duplicati. Mostra «Associate N · finalizzate N · ambigue N».
- **«Collega a un addebito in banca»** (solo per transazioni senza prova): `GET .../transazione/{id}/candidati-banca` mostra gli addebiti **uscita**, estratto **ufficiale**, non riconciliati, senza `paypal_transaction_id`, **importo uguale al centesimo** all'importo EUR del pagamento, data da **3 giorni prima a 20 dopo** la transazione; **la descrizione NON deve citare PayPal** (un pagamento finanziato dal conto può avere il nome del commerciante); ordinati per vicinanza di data, max 20. «Collega questo» (`POST .../collega-banca {movimento_id}`) è valido solo per un movimento fra i candidati (409 altrimenti): scrive evidenze `scelta_titolare` + `importo_al_centesimo`, `riconciliazione_banca_manuale=true`, `tipo_riconciliazione=paypal_scelto_dal_titolare` e tenta la chiusura della fattura.
- **Descrizione utente** (`PUT .../transactions/{id}/descrizione`, autosalvataggio).
- Link alla email Gmail associata (`.../cerca-gmail`, `auto_cerca_gmail`), `.../associa` (collegamento manuale a una fattura).

**Automatismi [codice].** `giro_paypal`: (1) sincronizza l'API PayPal in modo incrementale se ci sono le credenziali; se ha aggiornato riesegue la catena sul periodo; (2) `_auto_riconcilia` banca; (3) `riprocessa_collegamenti_paypal` (fatture); (4) ricerca in Gmail (max 40 ricerche). Anche: all'arrivo di un estratto con righe PayPal, sincronizza prima le transazioni dei mesi interessati; all'arrivo di una fattura cerca la transazione già importata (`collega_fattura_paypal_appena_importata`); le ricevute pagoPA/Mooney arrivate prima del pagamento lo trovano al giro.

**Numeri reali [dati].** 487 transazioni: 2022 (104), 2023 (84), 2024 (84), 2025 (138), 2026 (77); con prova banca: 45, 42, 40, 60, 47. Con fattura collegata: 15 in tutto (tutte con `match = fornitore_importo_data_univoci`: nessuna ha numero fattura). 20 sono pagoPA (2025: 12, 2026: 8). Movimenti banca `paypal_evidenze_univoche`: 224.

---

## 5. Dove l'audit del nuovo (`AUDIT_FUNZIONI_VECCHIO_NUOVO.md`) è sbagliato o incompleto

Letto il 21/11/2026. Confronto con codice e dati del vecchio.

1. **«Gli stipendi non hanno etichetta: il vecchio li lascia Da classificare apposta»** (2.3): vero per la categoria da parole, ma incompleto. Nel vecchio gli stipendi sono riconosciuti da un motore a parte con regole precise (1.6): IBAN → CF → nome → cognome univoco, periodo dalla causale, importo ≤ residuo, acconti e saldi, esclusioni TFR/fatture/soci. L'audit dice solo che «il nuovo fa di più perché la parola è nella causale»: nel vecchio la parola «stipendio» **non** basta mai, e ha un'esclusione per la parola «fattura». Non confrontabile.
2. **«Escludi dalla coda: effetto collaterale su prima_nota_salari»** (2.11): non è un effetto collaterale. È voluto: la scheda Stipendi usa lo stesso bottone per escludere una attesa di stipendio. Non esiste rischio di collisione di id (ids diversi: `EC-…` e uuid).
3. **Scheda F24 della Riconciliazione**: l'audit descrive solo «Classifica F24». Non descrive il vero lavoro: tabella d'analisi (scadenza naturale = 16 del mese dopo, ritardo, ravvedimenti, importi discordanti, doppi pagamenti RC01), riscontro quietanze↔addebiti a livelli con finestra di 2 giorni lavorativi e soglia 5 €, conferma del titolare con motivi a chip, avviso bonario. Il nuovo li copre solo in parte (vedi «Nel nuovo»).
4. **Assegni (2.15-2.16):** l'audit elenca i 4 livelli ma **omette** il motore principale: il riscontro con l'estratto (identità per numero canonico + conto coerente + importo al centesimo), la creazione della scheda dal movimento, le prove per trovare la fattura (Prima Nota con numero assegno, XML MP02 con numero assegno, finestra 550/7 giorni), le proposte (importo ambiguo, rata MP02 con scarto 1 centesimo, combinazioni di somma) e la regola «mai per solo importo». Non menziona che nel vecchio **tutti i 375 assegni nascono dalla banca** e che 304 non hanno fattura. «Livelli 2-4 costruiti» nel nuovo: nel vecchio L2-L4 sono vincolati dal fatto che l'assegno **citi** la fattura (numero), non solo dal fornitore e dalla somma: il nuovo `assegni_gruppi_proposte` (P.IVA + somma + finestra 150 giorni) è più permissivo e non usa questo vincolo. Inoltre il vecchio L2 vale per «finestra 4 mesi (125 giorni)» e «stesso carnet», L3 per «60 giorni»: il nuovo usa 150 giorni per tutti.
5. **PayPal (2.18):** l'audit dice «Nel nuovo manca il collegamento manuale». Vero. Ma non dice la cosa più importante: nel vecchio la chiusura della fattura richiede la **catena PayPal + fattura + banca ufficiale** e il collegamento transazione↔fattura usa 120 giorni e il numero fattura quando c'è; il punteggio banca ha soglia 70 e il match è biunivoco; i candidati manuali ammettono addebiti **che non citano PayPal**. Il nuovo `aggancia_paypal_banca` (netto = -importo, data da -1 a +7 giorni, descrizione che contiene «paypal», un solo candidato) è molto più semplice e solo per i prelievi verso la banca.
6. **Archivio bonifici:** l'audit (2.12) cita solo la voce «Bonifici» del nuovo e la «distinta», non descrive la pagina vecchia: associazione a salario/fattura/verbale con ricevute PDF, punteggio 100/60, fatture nette della ritenuta, ripartizione su più cedolini, sincronizzazione IBAN, e il dato che nel vecchio `riconciliato` non è mai stato scritto (0/1.734).
7. **Scheda Documenti:** non è citata. È un classificatore da nome file/oggetto (contrario alla regola del titolare del 19/11/2026) e quasi vuota (1 documento): non va importata.
8. **Stime «89 righe su 360 riconoscibili con le parole»:** coerente con il codice, ma l'audit non dice che il vecchio riconosce una natura **solo** se scatta **una** categoria: due parole in conflitto (per esempio «COMMISSIONI … PayPal», risolta a favore delle commissioni) fanno «ambiguo», nessuna categoria.
9. **«Il motore del vecchio non confronta importo, data o verso»** (2.6): corretto per la finestra «Classifica e collega»; ma i motori automatici sì, e molto (1.3). Il nuovo ha un solo motore (`banca_aggancia_automatici`: importo al centesimo + numero o nome nella causale, un solo candidato, dal 2026).

## 6. Cose non verificate

- Dove si vede nel vecchio la coda `operazioni_da_confermare` («Scegli fattura»): non l'ho trovata nella pagina unificata.
- Orari esatti dello scheduler PayPal (03:20 e 14:20): citati dal testo della pagina e dal commento; non ho trovato la riga dello scheduler.
- Origine del livello `REGOLA_TITOLARE_GIORNI_PRECEDENTI` (70 assegni).
- `tfr_quote_buste.py` e `tfr_anticipo_busta.py` non letti a fondo.
- Il sito vecchio live non è apribile: nessuna schermata vista in questa ricostruzione.
- Le collezioni di destinazione della scheda Documenti (`payslips`, `verbali_multe`, ecc.) non coincidono con tutte quelle del database vivo: non ho verificato quali esistano davvero.

---

# Nel nuovo (riepilogo per pagina)

Fonti nel nuovo: `public/index.html`, `supabase/migrations/` (582 file), `docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md`. Non ho toccato il database nuovo: i giudizi sotto vengono dal codice e dai nomi delle funzioni **[dedotto, non provato sui dati]**.

**1.1 Riepilogo.** *Parziale.* Nel nuovo c'è la pagina «Riconciliazione banca» (`#p-riconc`, vista `banca_movimenti_spiegati`: 2.032 movimenti 2026, 357-360 da chiarire) e «Da collegare» (`#p-collegare`). Manca: un riepilogo unico con i quattro numeri (banca, stipendi, documenti, F24).

**1.2-1.3 Banca, classifica e collega.**
- *Presente in forma più semplice:* collegamento fattura↔movimento con importo al centesimo e un solo candidato (`banca_candidati`, `banca_aggancia_automatici`, `banca_collega`, `banca_scollega`), movimento ≥ 2026 e fattura ≤ data movimento, esclusione dei fornitori «non si paga»/«cassa»; riconoscimento della natura (vista `banca_movimenti_spiegati`, regole in `0348`, `0377`, `0577`); regole del titolare (`banca_regola_salva`, `banca_regola_anteprima`, `banca_regola_annulla`).
- *Mancano:* (a) il **punteggio** a punti (+10/+5/+2, fornitore +5/+3, numero +5, scadenza +2, -5 per date lontane) e la distinzione fra prove *forte*, *SDD*, *pagamento diretto*; (b) la finestra SDD 0-62 giorni e quella 400 giorni; (c) **soggetto pagante** («Amazon Payments Europe» come collettore del gruppo, alias fornitore); (d) coda «Scegli fattura» (soggetto diverso, pagamento antecedente, più fatture) con motivi; (e) pagamenti **cumulativi** con più numeri in causale e distinte con elenco completo; (f) **fatture citate** e gruppi di bonifici entro 30 giorni; (g) **acconti** (2-4 bonifici che sommano una fattura, 90 giorni); (h) identità per IBAN/P.IVA/numero con priorità 3/2/1; (i) commissione documentata BNL nella quadratura; (j) **nota di credito**↔rimborso (0-62 giorni); (k) la regola larga «commissione ignorata» (0,75-3,00 € e parole COMM./CANONE/BOLLO/IMPOSTA): non va copiata alla lettera perché chiude senza documento; (l) controllo «movimento già attribuito ad altro debito» (`attribuzioni_movimento`); (m) «Escludi dalla coda» con motivo e `duplicate_of`; (n) «Analizza anomalie» (fingerprint duplicato, riconciliato senza collegamento); (o) incassi di fatture emesse con acconto/saldo/fattura mancante; (p) giroconti con gamba sull'altro conto entro 3 giorni; (q) nel finestra «Classifica e collega»: le 10 nature con documento collegabile, «simili», concorrenza `expected_version`, relazione `manually_indexed_as`. L'audit li pone come B1/B2 (non costruiti).

**1.5 F24.** *Parziale.* Nel nuovo: pagina F24 con i versamenti letti da quietanze (saldo al centesimo), pagina Tributi, `f24_controlla_delega`, `leggi_f24_quietanze`, `f24_ravvedimento_calcola`, riconoscimento F24 nella vista «spiegati» (stesso importo e DATA INCASSO uguale alla data di versamento). Mancano: tabella d'analisi con scadenza naturale (16 del mese dopo) e giorni di ritardo, stato «pagato in ritardo», importi discordanti con escludi-versione, doppi pagamenti DM10↔RC01, livelli CERTO/PROBABILE/PARZIALE con **soglia 5 €** e finestra 2 giorni lavorativi, conferma del titolare con motivi a chip, avviso bonario riga per riga. Non copiare l'elenco «F24 pendenti» (nel vecchio è guasto, vedi 1.5).

**1.6 Stipendi.** *Parziale.* Nel nuovo: «Riconciliazione stipendi» (`#p-riconcstip`: dovuto dai cedolini, pagato dai pagamenti approvati nel partitario con prova), `pagamento_stipendio_conferma`, `partitario_associa_bonifico`. Mancano: abbinamento **automatico** bonifico↔busta con la scala IBAN → CF → nome → cognome univoco, periodo da causale, «residuo esatto se non c'è periodo», acconti/saldi/multiplo con stato `parzialmente_riconciliato`, esclusioni (TFR, fatture, soci, «beneficiari vari»), finestra 20-15 delle ricevute PDF, alert del 10 del mese. Per il TFR: non verificato.

**1.7 Documenti.** *Non da importare.* Il vecchio è un classificatore da titolo (vietato dal 19/11/2026). Nel nuovo `#p-riconcdoc` (collegamenti, documenti attesi, ricevute di bonifico non trovate tra i movimenti) è già più ricco e legge per contenuto.

**2 Archivio bonifici.** *Parziale.* Nel nuovo `#p-bonifici` elenca i bonifici letti dai PDF e dice «Trovato in banca» se il codice MB compare tra i movimenti. Mancano: associazione a verbale/stipendio/fattura con punteggio e netto-ritenuta, riconciliazione col movimento per nome + importo + ±3 giorni, ripartizione salari su più cedolini, sincronizzazione IBAN dei dipendenti, distinte riepilogative da non associare.

**3 Assegni.** *Parziale buona.* Presenti: carnet, emissione, compilazione, annullo, storno, rettifica, associazione e dissociazione fattura, foto, storico, riconciliazione con banca, registro e carnet (`assegni_*`, `assegno_*`), livelli 2-4 (`0570`, non automatici), «Assegni transitati in banca». Mancano: **vincolo di citazione** nei livelli 2-4 e le finestre 125/60 giorni; **intento di pagamento** con punteggio (100/95/90/80) e collegamento tardivo quando arriva l'XML; **MP02** (rata dichiarata assegno, scarto di 1 centesimo); proposte `importo_ambiguo` e `combinazione_somma_esatta` con limiti (4 fatture, 40 candidate, 20 combinazioni); lista «ambigui» con `risolvi-ambiguo`; elenco dei fornitori mai pagabili con assegno (da verificare se presente come metodo «non si paga»); learning per fornitore (già giudicato da decidere dall'audit).

**4 PayPal.** *Parziale.* Presenti: estratti PayPal letti, `aggancia_paypal_banca` (solo prelievi/accrediti), `banca_collega_paypal` (chiude fattura = PayPal = banca), `aggancia_fatture_estere` (5 giorni prima / 30 dopo), generazione estratto mensile. Mancano: stato per transazione (associata validata / da rivalidare / non associata), punteggio banca con soglia 70 e **biunivocità**, gambe valuta (T02) e importo EUR, accrediti T04 vs incasso, collegamento manuale a un addebito che non cita PayPal (finestra -3/+20 giorni), «Riprocessa anno», unificazione fonti duplicate, link Gmail alla ricevuta.
