# Logiche del vecchio gestionale: contabilità (parte B) e fisco

Vecchio gestionale: «Ceraldi ERP / GestionaleCloud» (codice `/home/user/gestionalecloud`, revisione `57be6c4`, database `lohczjdiawjryuopncwc`). Letto il 21/11/2026.

**Come leggere le etichette**
- **[C]** = letto nel codice.
- **[D]** = visto nei dati reali del vecchio database (solo `select`).
- **[NV]** = non verificato (il sito vecchio non è apribile: serve il login).

**Come sono salvati i dati nel vecchio** [C][D]: una tabella sola, `gestionale.documents` (colonne `collection`, `id`, `data` jsonb). Ogni «collezione» (per esempio `invoices`, `cedolini`) è un valore di `collection`. Il codice usa un'interfaccia tipo Mongo (`find`, `update_one`, `upsert`). Quindi «tabella» sotto vuol dire «collezione».

**Attenzione: due pagine della lista non esistono più come file.** `PianoTributi.jsx` e `Tributi.jsx` sono state tolte il 10/11/2026 [C: commento in `SituazioneFiscale.jsx` e `lib/tributiLegacy.js`]. Le loro rotte (`/situazione-fiscale/piano`, `/situazione-fiscale/tributi-per-codice`) fanno un redirect a `/tributi-cartelle?tab=plan` (pagina «Tributi e cartelle»). Il catalogo `page_catalog.json` le elenca ancora. Le logiche però vivono nel backend (`piano_tributi.py`, `tributi_per_codice.py`, router `/api/f24/piano-tributi` e `/api/f24/tributi`) e sono descritte qui sotto.

## Indice

1. [Utile obiettivo](#1-utile-obiettivo-contabilitautile)
2. [Previsioni acquisti](#2-previsioni-acquisti-contabilitaprevisioni-acquisti)
3. [Scadenze](#3-scadenze-scadenze)
4. [Gestione IVA](#4-gestione-iva-iva)
5. [Dati ISA](#5-dati-isa-contabilitadati-isa)
6. [Situazione fiscale (hub a schede)](#6-situazione-fiscale-situazione-fiscale)
7. [Piano tributi](#7-piano-tributi-situazione-fiscalepiano)
8. [Tributi (per codice e periodo)](#8-tributi-situazione-fiscaletributi-per-codice)
9. [Scheda F24](#9-scheda-f24-fiscalef24id)
10. [Tributo per codice](#10-tributo-per-codice-fiscaletributicodice)
11. [Revisione dell'utile](#11-revisione-dellutile-contabilitarevisione-utile)
12. [Tributi e cartelle](#12-tributi-e-cartelle-tributi-cartelle)
13. [Ritenute](#13-ritenute-situazione-fiscaleritenute)
14. [Scheda busta paga](#14-scheda-busta-paga-personalecedolini-id)
15. [Fascicoli di riscossione, dilazioni e rateizzazioni (collegati)](#15-fascicoli-di-riscossione-dilazioni-e-rateizzazioni-collegati)
16. [Servizi comuni usati da più pagine](#16-servizi-comuni-usati-da-più-pagine)
17. [Riepilogo «Nel nuovo»](#17-riepilogo-nel-nuovo)

---

## 1. Utile obiettivo (`/contabilita/utile`)

File: `UtileObiettivo.jsx` (13 righe) che monta il componente `components/PianoPrevisionale.jsx` (243 righe). Backend: `routers/pianificazione.py` + `services/piano_previsionale.py` (321 righe) + `services/simulazione_utile.py` + `services/cash_flow_13w_service.py` + `services/conto_economico_gestionale.py`.

### Scopo
Il titolare sceglie un periodo (mese da – mese a) e, se vuole, un **utile obiettivo**. La pagina proietta vendite, acquisti e personale, calcola l'utile stimato e dice se si può spendere di più oppure no. Accanto calcola la cassa a 13 settimane. È una simulazione in sola lettura: non crea ordini, pagamenti o scritture [C].

### Dati letti / scritti
- Letti [C]: `corrispettivi` (ricavi RT), `fatture_emesse` (vendite autonome), `invoices` (costi di acquisto), `cedolini` (+ prospetti contabili per i contributi), `budget` e `budget_mensile`, `scadenziario_fornitori`, `partite_aperte`, prima nota cassa e banca (saldo).
- Scritti [C]: solo `previsioni_scenari` (una riga per scenario salvato, solo admin). Il calcolo non scrive.
- Endpoint [C]: `GET /api/pianificazione/previsionale/simula?scenario=<json>` (calcolo, anche in sola lettura), `POST .../previsionale/scenari` (salva, admin), `GET .../scenari?anno=` (elenco, max 50, dal più recente), `GET .../scenari/{id}`. Esiste anche `POST .../simula` (stesso calcolo, tenuto per compatibilità).

### Logica passo per passo (`calcola_piano`) [C]
1. **Serie reale dell'anno e dell'anno prima** (`serie_annuale`), mese per mese:
   - *Vendite* = ricavi dei corrispettivi (imponibile) + vendite autonome (fatture emesse non già nei corrispettivi). Se un mese ha corrispettivi senza imponibile leggibile, oppure vendite autonome «da verificare», la vendita del mese è `None` (non zero).
   - *Imponibile corrispettivo*: usa `totale_imponibile`, poi `imponibile`; il lordo `totale` non è mai ricavo. Senza imponibile e senza IVA dichiarata la riga è «non leggibile» e si conta a parte.
   - *Corrispettivo valido*: esclude `entity_status = deleted` e `status` in `deleted`, `archived`, `archiviata`.
   - *Acquisti* = imponibile delle fatture attive per **data di competenza** (ordine: `data_competenza`, `invoice_date`, `data_fattura`, `data_emissione`; la data di ricezione non sposta il costo). Se manca l'imponibile: totale − IVA. Le note di credito (TD04, TD08) valgono in negativo.
   - *Personale* = **lordo** delle buste paga del mese (`cedolini.lordo`). I contributi azienda si leggono dai prospetti contabili e entrano solo nei mesi coperti. Se nessuna busta ha il lordo, il costo è `None`, non zero.
2. **Budget** (`leggi_budget`): per ogni mese somma voci `ricavo` e `costo`. Se una voce ha dettaglio mensile (`budget_mensile`) vale quello (se il mese manca o è doppio → `None`); altrimenti importo annuo / 12.
3. **Cassa a 13 settimane** (`calcola_cash_flow_13_settimane`, vedi sotto).
4. **Mesi proiettati** (`proietta_mesi`) da `mese_da` a `mese_a`:
   - Un mese è **chiuso** se (anno, mese) < (oggi.anno, oggi.mese). I mesi chiusi usano il consuntivo documentato (`fonte = consuntivo_documentato`).
   - Un mese aperto usa lo **stesso mese dell'anno prima** per vendite e acquisti (`fonte = stesso_mese_<anno-1>`). Per il personale usa l'**ultimo mese documentato** dell'anno corrente (`ultimo_personale_documentato_AAAA-MM`), se esiste.
   - Si applica la variazione percentuale scelta: `valore × (1 + pct/100)` (vendite, acquisti, personale; limiti −100 … +1000).
   - **Il previsionale non riduce i fatti già documentati**: se il mese ha già un importo reale, `valore = max(previsto, reale)`.
   - L'utente può sovrascrivere un mese aperto (vendite, acquisti, personale, altri costi, ore). Il valore non può essere inferiore al documentato (errore 422). Su un mese chiuso la modifica è rifiutata.
   - *Altri costi* = valore inserito, altrimenti 0.
   - *Costi previsti* = acquisti + personale + altri costi (se uno è `None`, il totale è `None`). *Margine previsto* = vendite − costi.
   - *Costo orario* = personale / ore (solo se le ore sono indicate).
5. **Cassa integrata** (`integra_cassa`):
   - Saldo iniziale = quello scritto dal titolare oppure la liquidità di prima nota (cassa + banca dal 1/1 alla data). Se il riporto di cassa o banca non è noto, il saldo è `None`.
   - Solo i mesi aperti entro **90 giorni da oggi**. Per ogni campo si calcola l'**incremento** = `max(previsto − già documentato, 0)`. Se il mese è futuro e senza documenti, il documentato vale 0.
   - Conversione in cassa: vendite = `incremento × (1 + IVA incassi%)`; acquisti = `incremento × (1 + IVA acquisti%)`; personale = `incremento × quota cassa personale%` (la percentuale va da 0 a 300).
   - Distribuzione **uniforme giorno per giorno** dal primo giorno utile al fine mese; l'ultimo giorno assorbe i centesimi di arrotondamento. Il giorno di cassa = giorno + ritardo (giorni incasso, giorni pagamento acquisti, giorni pagamento personale; default 0 / 30 / 30).
   - Se un parametro (IVA o quota) manca, la riga finisce in «dati mancanti» e il saldo non si calcola.
   - L'esborso aggiuntivo si toglie dal saldo subito e si mette nella settimana 1.
   - Saldo settimanale = saldo precedente + entrate − uscite (documentate + nuove). Minimo = il più basso tra saldo iniziale e saldi di fine settimana.
   - Se resta qualunque «dato mancante», `saldo_integrato`, `saldo_minimo` e `saldo_finale` sono `None`.
6. **Confronto con l'obiettivo** (`confronta_scenario`):
   - `utile operativo = margine + rettifiche operative`.
   - `utile netto = operativo − oneri finanziari netti − imposte del periodo`.
   - `utile scelto` = operativo oppure netto, secondo il tipo.
   - `effetto del costo aggiuntivo` = costo (se operativo o costo 0); se netto = `costo − riduzione imposte` (la riduzione deve essere indicata, anche zero; non è mai presunta, e non può superare il costo).
   - `utile dopo costo = utile scelto − effetto`. `scostamento = utile − obiettivo`. `scostamento dopo costo = utile dopo costo − obiettivo`.
   - `liquidità dopo = liquidità disponibile − esborso aggiuntivo`. `margine di liquidità = liquidità dopo − riserva minima`. La «liquidità disponibile» è il **saldo minimo prima della spesa** della cassa 13 settimane.
7. **Indicazione** (stato, in questo ordine):
   - `fermare_costi_aggiuntivi` se `scostamento dopo costo < 0`;
   - `fermare_per_liquidita` se `margine di liquidità < 0`;
   - `da_completare` se manca qualunque dato (margine non documentato, rettifiche, oneri finanziari, imposte, obiettivo, margine di cassa, ipotesi non confermate);
   - altrimenti `valutare_spesa_utile`.
8. **Correzioni finali**: se il periodo è già concluso, lo stato `valutare_spesa_utile` diventa `confronto_storico`. Se la fine periodo è oltre i 90 giorni, diventa `da_completare` («la cassa non copre la fine del periodo»).
9. **Impronta delle fonti**: SHA-256 di serie attuale, storico, budget e cassa. Serve al salvataggio.

### Cassa a 13 settimane (`cash_flow_13w_service`) [C]
- Orizzonte: 13 settimane dalla data di riferimento (oggi, 7 giorni ciascuna), fino a +90 giorni.
- Fonti dei movimenti previsti:
  1. `scadenziario_fornitori` aperte (non pagate, stato non chiuso): importo = `importo_residuo`, poi `importo_rata`, poi `importo`; direzione **uscita**.
  2. `partite_aperte` con stato `aperta` o `parziale`: `pos_atteso` = **entrata**; `f24`, `stipendio`, `altro` = **uscita**; le fatture fornitore e le note di credito sono escluse (già nello scadenziario).
  3. `fatture_emesse` aperte, solo vendite autonome non nota di credito: **entrata**.
- Un movimento senza data, senza importo, con tipo non classificato o con residuo negativo è **escluso** e conteggiato nella qualità dati (`record_esclusi`). Residuo 0 = ignorato.
- Le scadenze già passate vengono **riportate nella settimana 1** (`scaduti_riportati`).
- **Tre scenari**: base (entrate 100% e uscite 100%), prudente (entrate 70%, uscite 100%), stress (entrate 40%, uscite 110%).
- Anomalie generate: `LIQUIDITA_BASE_NEGATIVA` (alta), `LIQUIDITA_STRESS_NEGATIVA` (attenzione), `LIQUIDITA_INIZIALE_NON_DISPONIBILE`, `DATI_INCOMPLETI`, `SCADENZE_ARRETRATE`.
- Copertura = inclusi / (inclusi + esclusi) in percentuale.

### Azioni dell'utente
- **Mostra la previsione**: chiama `simula` con lo scenario in JSON (con controllo di formato: importi come `70000` o `70.000,50`; mese fine ≥ mese inizio; costo aggiuntivo obbligatorio, anche 0). Nessuna scrittura.
- **Modifica mese per mese** (tabella aperta con «Mostra e modifica i mesi»): campi vendite, acquisti, personale, altri costi, ore. Ogni modifica azzera le due caselle di conferma.
- **Caselle di conferma**: «Ho verificato le ipotesi…» (`ipotesi_confermate`) e «I nuovi flussi sono aggiuntivi alle scadenze già registrate» (`nuovi_flussi_confermati`). Senza la prima, l'indicazione resta `da_completare`. Senza la seconda, la cassa resta senza saldo.
- **Salva nuova versione** (solo admin): nome facoltativo (default «Piano AAAA · mese–mese · tipo obiettivo»). Il server ricalcola e confronta l'impronta delle fonti: se i dati sono cambiati risponde 409 («aggiorna e rivedi»). Idempotente per `id` (UUID scelto dal browser): lo stesso id con contenuto diverso → 409. Dopo il salvataggio la pagina rilegge lo scenario e controlla l'impronta. Scrive `previsioni_scenari` con `risultato` completo, `versione`, `created_by`.
- **Esporta scenario**: scarica il risultato JSON (solo se il calcolo è aggiornato).
- **Riapri uno scenario**: tendina con gli scenari salvati dell'anno; mostra il risultato salvato, con avviso «ricalcola per usare i dati correnti».

### Stati e valori
Stato indicazione: `valutare_spesa_utile`, `fermare_costi_aggiuntivi`, `fermare_per_liquidita`, `da_completare`, `confronto_storico`. Fonte mese: `consuntivo_documentato`, `stesso_mese_AAAA`, `ultimo_personale_documentato_AAAA-MM`, `ipotesi_titolare`. Origine saldo: `prima_nota_registrata`, `ipotesi_titolare`. Tipo utile: `netto`, `operativo`.

### Automatismi
Nessun cron. Versione regole: `PIANO-2026-10-24.1` (piano), `CF13W-003` (cassa).

### Casi limite e regole nascoste
- Mai zero al posto di «non so»: ogni importo mancante è `None` e il testo dice «Dato non disponibile».
- Un mese chiuso non si modifica; una previsione non scende sotto il documentato.
- Il «surplus» rispetto al target non basta per consigliare di spendere (testo fisso).
- Il GET evita il blocco del middleware sui POST per utenti in sola lettura (collaudo 06/11/2026).
- L'IVA del 22% non è assunta: va indicata dal titolare (`iva_incassi_pct`, `iva_acquisti_pct`).

### Numeri reali [D]
`previsioni_scenari`: **0** righe. `budget`: **0**, `budget_mensile`: **0** (quindi il confronto col budget è sempre vuoto). `costi_previsionali`: 0. Dati di base presenti: `corrispettivi` 584, `invoices` 2.748, `cedolini` 2.070, `scadenziario_fornitori` 2.473, `partite_aperte` 4.722.

### Nel nuovo
**Mancante.** Nel menu nuovo la scheda «Previsioni» (s4) è una pagina vuota con il testo «Nessuno: nei documenti letti non ci sono budget, utile obiettivo né dati ISA. Non invento previsioni» (`id: "previsioni"`, `vuota: VUOTA(...)` in `public/index.html`). Mancano: scelta periodo, obiettivo, proiezione mensile, simulazione del costo aggiuntivo, cassa a 13 settimane con tre scenari, salvataggio versioni. Nota: nel vecchio DB budget e scenari sono vuoti, quindi la pagina vecchia non aveva mai dati propri; funzionava solo sui consuntivi.

---

## 2. Previsioni acquisti (`/contabilita/previsioni-acquisti`)

File: `PrevisioniAcquisti.jsx` (395 righe). Backend: `routers/previsioni_acquisti.py` (509 righe).

### Scopo
Dire quanto di ogni **prodotto** si è comprato (per quantità e spesa) e quanto proporre di comprare nelle prossime N settimane, in base allo storico delle fatture. Non guarda le giacenze [C: testo della pagina «non presume il consumo senza giacenze»].

### Dati letti / scritti
- Letti [C]: `acquisti_prodotti` (storico per riga di fattura: `prodotto_id`, `fattura_id`, `fornitore_id`, `quantita`, `prezzo_unitario`, `unita_misura`, `data` = momento di elaborazione), `invoices` (data e fornitore della fattura), `warehouse_inventory` (nome e unità del prodotto).
- Scritti [C]: `POST /popola-storico` scrive righe in `acquisti_prodotti`.
- Endpoint [C]: `GET /api/previsioni-acquisti/statistiche?anno=`, `GET .../previsioni?anno_riferimento=&settimane_previsione=`, `POST .../popola-storico`, `GET .../prodotti`, `GET .../confronto-ordine` (non usata dalla pagina).

### Logica passo per passo [C]
**Righe di base** (`_righe_acquisto`): prende solo le righe con `prodotto_id`. Tre letture in blocco. Una riga entra solo se la sua fattura è **attiva** (`FILTRO_FATTURA_ATTIVA`, esclude copie archiviate) e **non è una nota di credito** (resi). L'anno e la data sono quelli della fattura (`invoice_date`), non `data`. La spesa è `quantita × prezzo_unitario` solo se il prezzo è > 0; senza prezzo la riga non ha costo (`con_costo = false`).

**Raggruppamento per prodotto**: quantità totale (3 decimali), spesa totale, numero acquisti (= numero di righe), elenco fornitori, date, prezzo medio = media semplice dei prezzi > 0 (4 decimali), primo e ultimo acquisto.

**Statistiche** (tab «Statistiche AAAA»):
- Anno scelto e anno prima. Prima 100 prodotti per quantità decrescente.
- `media giornaliera = quantità / 340` (costante **340 giorni lavorativi**), `media settimanale = media giornaliera × 7`.
- `giorni periodo = (ultimo acquisto − primo acquisto)`, minimo 1 (se le date mancano, 340). `frequenza giorni = giorni periodo / numero acquisti`.
- Variazione sull'anno prima: se `q_prec > 0`: `(q − q_prec) / q_prec × 100`; **trend** `↑` se > +5%, `↓` se < −5%, altrimenti `→`. Se non c'è base: trend `nuovo` e variazione `None` (mai +100%).
- `costo_disponibile` = almeno una riga con prezzo; altrimenti la spesa si scrive «Costo non disponibile nei dati XML».

**Previsioni** (tab «Previsioni»): anno di riferimento = **anno globale − 1**. Prime 200 righe per quantità. `media settimanale = quantità / 340 × 7`; `quantità prevista = media settimanale × settimane` (1, 2, 4, 8, 12 nella tendina; il server accetta fino a 52); `ogni quante settimane ordinare = (340/7) / numero acquisti`; `prossimo ordine tra = settimane × 7 giorni` (è solo la frequenza, non una data reale); `costo stimato = quantità prevista × prezzo medio`, `None` se non c'è prezzo; costo totale = somma dei costi noti. Conta anche `prodotti_senza_prezzo`.

**Popola storico** (`popola-storico`): per ogni fattura attiva non nota di credito che non ha ancora righe in `acquisti_prodotti` (idempotente) legge le righe della fattura. Salta le righe che sono servizi (`_is_servizio`). Cerca il prodotto con l'**abbinamento a tre livelli** del gestore magazzino (`_cerca_prodotto_3_livelli`); registra solo se l'abbinamento è `certo`; le altre sono contate in `righe_non_risolte`. Scrive con `fonte = popola_storico`. Una fattura non ferma le altre in caso di errore.

### Azioni dell'utente
- **Tab Statistiche / Previsioni**; **tendina settimane** (solo Previsioni); **Aggiorna** (rilegge); **Popola Storico** (chiama `popola-storico`, poi rilegge e mostra «fatture processate, prodotti registrati»); **ricerca** per nome (filtro locale; con ricerca il costo mostrato è la somma dei soli prodotti filtrati, con avviso «parziale: N prezzi non noti»); **clic su una riga** apre il dettaglio (quantità, prezzo medio, ogni quante settimane, fornitori, primo/ultimo acquisto); **Mostra altre** (+200).

### Stati e valori
Trend: `↑`, `↓`, `→`, `nuovo`. Costo: noto / «Prezzo non noto» / «Non disponibile».

### Automatismi
All'**import di ogni fattura** il gestore magazzino (`services/handlers/magazzino_handlers.py`) scrive la riga di storico (si legge dal docstring del router) [C]. Nessun cron dedicato.

### Casi limite e regole nascoste
- Fino al 27/09/2026 il modulo aggregava su campi che nessuna riga ha (tutto vuoto): ora usa `prodotto_id` e la data della fattura.
- Le copie archiviate delle fatture 2026 (ogni fattura ne ha una) raddoppiavano i totali: sono escluse.
- Le note di credito non sono acquisti.
- Il confronto per ordine (`confronto-ordine`): ±20% rispetto alla media per ordine → «sopra media», «sotto media», «in linea» (non esposta nella pagina).

### Numeri reali [D]
`acquisti_prodotti`: **5.075** righe, 882 prodotti distinti, 4.658 con prezzo > 0. Il campo `data` è sempre del 2026 (data di elaborazione, 09/10/2026). Per anno della fattura: 2025 = 3.059 righe (635 prodotti); 2026 = 2.015 righe (503 prodotti); 2023 = 1 riga. `warehouse_inventory`: 2.805 prodotti. Esempio: una riga «PZ» con quantità 6000 a 212,88.

### Nel nuovo
**Parziale/mancante.** La scheda «Previsioni» è vuota (stesso placeholder del punto 1). Nel nuovo esistono altre pagine su acquisti: `p-righeacquisti` (Righe acquisti), `p-costiacq`, `p-listini`, `p-scorte`, `p-ordini` (ordini con scorte) [index.html]. Mancano: statistiche per prodotto con trend e frequenza, previsione per N settimane con costo stimato, la costante 340 giorni, il popolamento dello storico. Il nuovo ha già i dati di riga (`righe acquisti`) per ricostruirlo.

---

## 3. Scadenze (`/scadenze`)

File: `Scadenze.jsx` (197 righe). Backend: `routers/scadenze.py` (388 righe) + `services/scadenze_unificate.py` (640 righe) + `services/piano_tributi.py` + `services/piano_iva.py` + `services/f24_scadenze_notifiche.py`.

### Scopo
Un elenco unico, per anno, di **tutto ciò che scade**: tributi (F24, IVA, INPS, INAIL, IMU, IRES, IRAP), rate INPS, rate Agenzia Riscossione (AdeR), adempimenti del calendario fiscale e promemoria creati a mano. Dice per ciascuno: dovuto, pagato, residuo, stato e documenti di prova. «Le chiusure dei promemoria non certificano un pagamento» [C].

### Dati letti / scritti
- Letti [C]: registro F24 (`carica_registro`: modelli del commercialista + quietanze + movimenti banca), voci del piano tributi (`piano_tributi`), prospetti paghe (importi attesi), `dilazioni_inps`, `tax_rate_plans`, `tax_rate_installments`, `tax_payments`, `notifiche_scadenze`, `ricevute_pagopa`, `cartelle_pagamento`, `calendario_fiscale`, LIPE (piano IVA), `invoices` (per validare il legame promemoria–fattura).
- Scritti [C]: **solo** `notifiche_scadenze` (i promemoria). Tutto il resto è una proiezione in sola lettura: non scrive pagamenti, F24 o piani.
- Endpoint [C]: `GET /api/scadenze/tutte` (anno, mese, tipo, stato, limit 50, offset), `GET /prossime`, `GET /iva-mensile/{anno}`, `GET /dashboard-widget`, `POST /crea`, `PUT /completa/{id}`, `DELETE /{id}`.

### Logica passo per passo (`carica_scadenze`) [C]
1. Letture in parallelo (massimo 4 insieme).
2. **Righe tributo** — per l'anno scelto e per l'anno prima (perché dicembre scade a gennaio) costruisce la griglia del Piano tributi (vedi pagina 7) e la arricchisce con la LIPE (senza ricalcolare gli XML: «le stime si consultano in Gestione IVA»). Da ogni casella ricava una riga. **Sono scartate** le caselle: di natura credito; con stato `credito_assente`, `credito_usato`, `nessun_f24`; opzionali senza alcuna prova e ancora future.
   - `tipo` = IVA (voce iva mensile) oppure il gruppo se è INPS/INAIL/IMU/IRES/IRAP, altrimenti F24.
   - `pagata/completata` se lo stato è `pagato`, `pagato_quietanza` o `iva_a_credito`. `residuo` = 0 se chiusa, altrimenti il residuo del piano.
   - **Incerta** (`da_verificare`, non conteggiata nel totale) se lo stato è `da_verificare_a_mano`, `da_confermare_banca`, `iva_da_verificare`, `iva_compensazione_comunicata`, se la LIPE è «da verificare», oppure se manca il residuo e lo stato non è «futuro».
   - Porta con sé: documenti (quietanze, modelli F24, liquidazione IVA), `f24_ids`, nota (nota della voce + motivo di slittamento), importo «atteso da buste» (prospetto paghe) con differenza dall'F24.
3. **Codici fuori piano**: ogni tributo documentato ma non in piano diventa una riga. Il modello **DLPI** (rate INPS) non pagato è mostrato ma **escluso dal totale** per non duplicare le rate INPS.
4. **Rate INPS** (`dilazioni_inps`): una riga per rata. `pagata` solo se lo stato è PAGATA **e** tutte le quietanze citate esistono nel registro. Rate «incerte» se il piano ha avvertenze o non quadra, ci sono pagamenti non previsti, c'è un versamento di importo diverso, o è «pagata» senza prova. Etichette: «Pagata (quietanza)», «Rata da verificare», «Pagamento non riscontrato».
5. **Rate AdeR** (piani `tax_rate_plans` + `tax_rate_installments` + `tax_payments`): `pagata` solo se la rata è `PAID_DOCUMENTED`, il pagamento ha prova documentale e l'importo pagato ≥ importo rata. Piano «da verificare» se `requires_review` o se la quadratura ha un valore `false`. Residuo = `max(0, importo − pagato)`; `None` se il piano è da verificare.
6. **Adempimenti** dal `calendario_fiscale` (dichiarazioni, comunicazioni, assemblee, ecc.): tutte le categorie tranne «versamento» (i versamenti sono già nel piano). Non monetarie. «Completato nel calendario» oppure «Adempimento da verificare».
7. **Promemoria** `notifiche_scadenze`: importo in centesimi; `monetaria` se c'è importo o se il tipo è FATTURA/IVA/F24/INPS/INAIL/IMU/IRES/IRAP; `da_verificare` se importo negativo; il legame con una fattura vale solo se la fattura è attiva.
8. **Filtro anno**: una riga con data resta se la data comincia per l'anno scelto; senza data resta se `anno_competenza` coincide. Deduplica per `id` (mai per importo o data).
9. **Calcoli di riga**: `giorni_mancanti = scadenza − oggi (fuso Roma)`; `urgente` = non chiusa e giorni ≤ 3 (comprese le scadute); `da_verificare` = vero anche se manca la data.
10. **Ordinamento**: per data (senza data in fondo), poi per id.
11. **Pannelli «Documenti da verificare»** (sempre su tutti gli anni): ricevute PagoPA non associate (senza `verbale_id`, senza avvisi collegati, stato diverso da `associata`) → link `/riconciliazione/pagopa`; cartelle con `expectation_status = DA_VERIFICARE` → `/situazione-fiscale/ader`; piani con segnalazioni.
12. **Segnalazioni cartella senza piano** (`cartelle_senza_piano`): per ogni cartella aperta il cui numero (solo cifre) non compare in nessun piano di rateizzazione, scrive «manca il piano di rateizzazione o la lettera di accoglimento: finché manca, nessuna rata viene creata». Un piano copre la cartella solo se ne cita il **numero integrale**.

### Selezione e totali (`seleziona`) [C]
- Filtro mese; filtro tipo (`CUSTOM` = solo promemoria); filtro stato: `aperte` (non chiuse, incluse le scadute), `scadute` (aperte con giorni < 0), `da_verificare`, `chiuse`, `tutte`.
- Statistiche: `urgenti` (aperte urgenti), `prossimi_7_giorni`, `aperte`, `da_verificare`, `importi_non_disponibili` (aperte monetarie senza residuo) e **totale residuo** = somma di `max(0, residuo)` delle sole righe aperte, **conteggiabili** e con residuo noto. Le righe «escluso dal totale» dicono «da verificare».

### Azioni dell'utente
- **Filtri**: tipo, stato (default «Aperte, comprese le scadute»), mese, **Aggiorna**.
- **Nuova scadenza** (promemoria): data, descrizione (max 2000), tipo (CUSTOM, IVA, F24, INPS, INAIL, IMU, IRES, IRAP, FATTURA, ALTRO), importo ≥ 0 (opzionale), note. Scrive in `notifiche_scadenze` `{id uuid, completata:false, importo_cents, ...}`. «Non crea fatture o versamenti».
- **Segna come completata** (solo promemoria): imposta `completata = true` e `completata_at`. Non registra pagamenti.
- **Elimina promemoria**: conferma, poi cancella la riga.
- **Apri originale** (quietanza, modello F24, piano INPS/AdeR), **Apri dettaglio**, **Apri collaboratore** (promemoria legati a un dipendente), **Apri fattura** (modale), **Paga** (porta alla scheda della fattura: non paga da sola), **Movimento che l'ha pagata** (link alla banca).
- **Carica altre scadenze** (pagine da 50).

### Stati e valori
Tipo: F24, IVA, INPS, INAIL, IMU, IRES, IRAP, ADER, ADEMPIMENTO, CUSTOM, FATTURA, ALTRO. Origine (`source`): `tributo`, `rata_inps`, `rata_ader`, `calendario`, `custom`. Stati del piano: vedi pagina 7. Priorità promemoria: bassa, media, alta, critica.

### Automatismi [C]
- `check_scadenze_f24_task` (scheduler) e `f24_scadenze_notifiche.py`: livelli di urgenza per giorni rimanenti: **SCADUTA** (< 0), **CRITICA** (0), **ALTA** (≤ 3), **MEDIA** (≤ 7), **BASSA** (≤ 15), **OK**. Manda Telegram ed email (destinatario: configurazioni → utente admin → `ADMIN_EMAIL`; se manca lo registra nei log) e salva le notifiche per la campanella. [NV: se il job è attivo oggi.]
- `check_scadenze_partite_task` (ogni giorno, 7:00): partite aperte scadute → alert `F24_SCADUTO`, `BNK_POS_NON_RICONCILIATO`; gli stipendi e le fatture fornitore **non** generano alert di scadenza (decisione 19/09/2026: le fatture fornitore non hanno scadenza; 548 alert «critical» venivano da un +30 giorni inventato).
- Ciclo giornaliero alle 7:00 Roma e «fiscale» ogni 2 ore (ore dispari, 01-23) con lo specialista `CommercialistaFiscale`, che scrive `tax_obligations` (vedi pagina 7).
- `/dashboard-widget`: conta i modelli F24 distinti con scadenza entro 30 giorni; `urgenza = alta` se ce n'è almeno uno.

### Casi limite e regole nascoste
- L'anno è quello della **scadenza**, non del pagamento.
- Le rate si tengono come obblighi distinti: non si sommano al capitale del piano.
- Un tributo con importo ignoto non vale zero: resta «da verificare» e fuori dal totale.
- `/iva-mensile/{anno}`: dodici righe; periodo non concluso = `NON_CALCOLATO`; dati mancanti = `DATI_MANCANTI`; `da_versare` = saldo > 0; saldo annuale = totale debiti − totale crediti dei mesi calcolati; **non** fa un saldo progressivo (il credito precedente è già nel motore).

### Numeri reali [D]
`notifiche_scadenze`: **14** promemoria, tutti di tipo `UNILAV_CESSAZIONE`, priorità alta, non completati (date da 2018 a 11/2026): cioè nascono dall'arrivo delle comunicazioni di cessazione del lavoro, non da inserimenti a mano. `calendario_fiscale`: 226 righe (25 con categoria 2026, tutte completate; 201 senza categoria, tutte completate). `tax_obligations` 2026: **76** righe (FUTURE 9, OPEN 3, PAID 35, SUPERSEDED 12, TO_VERIFY 17). `dilazioni_inps`: 6 piani (4 IN_CORSO, 2 SALDATA). `tax_rate_plans`: 8; `tax_rate_installments`: 210 (204 EXPECTED, 6 PAID_DOCUMENTED). `cartelle_pagamento`: 27. `ricevute_pagopa`: 114.

### Nel nuovo
**Presente in parte.** Pagina «Calendario e scadenze» (`p-calendario`, vista `calendario_scadenze`, migrazione 0517): un solo elenco con fonti Tributi, Mutui, INPS, Avvisi; stati «scaduta» e «in arrivo»; riepilogo (scadute, entro 30 giorni, in arrivo); filtro per fonte; nasconde le scadute da più di un anno; pulsante «Apri» che porta alla pagina di origine. **Mancano**: anno e mese come filtri, filtro «da verificare» e «chiuse», colonne dovuto/pagato/residuo, adempimenti del calendario fiscale (dichiarazioni, comunicazioni), promemoria creati a mano (nuova scadenza, completa, elimina), rate AdeR, cartelle senza piano, pannello «documenti da verificare», link all'originale in riga, urgenza ≤ 3 giorni, notifiche Telegram/email per livello.

---

## 4. Gestione IVA (`/iva`)

File: `GestioneIVA.jsx` (1.018 righe) + `GestioneIVA.css` + `pages/iva/IvaAuditSections.jsx` (300 righe). Backend: `routers/iva.py` (1.207 righe), `engines/iva_engine.py`, `engines/iva_fatture.py`, `engines/liquidazione_iva_engine.py`, `engines/riepilogo_iva_engine.py`, `services/iva_liquidation_query.py`, `services/iva_f24_verifica.py`, `services/confronto_iva_commercialista.py`, `services/lipe_deposito.py`, `services/fiscal_deadlines.py`, `routers/scadenze.py` (`/iva-mensile`), `routers/verifica_coerenza.py` (`/confronto-iva-completo`).

### Scopo
Gestire l'IVA **per competenza**: ogni fattura di acquisto è attribuita a un mese di liquidazione, si decide quanta IVA è detraibile, si calcola la liquidazione mensile (IVA vendite − IVA acquisti − credito precedente), si **conferma** (l'IVA diventa «utilizzata» e non può essere detratta due volte), si controlla il versamento F24 e si confronta tutto con la LIPE del commercialista. [C]

### Dati letti / scritti
- Letti [C]: `invoices` (fatture ricevute, con i campi IVA), `corrispettivi`, `fatture_emesse` (vendite autonome), `lipe_periodi`, `chiusure_attivita` (giorni di chiusura), F24/quietanze (per il versamento), `iva_comunicazioni`.
- Scritti [C]: `liquidazioni_iva` (una riga per versione), `movimenti_iva_fattura` (audit di ogni cambio), i campi IVA su `invoices` (`periodo_iva_attribuito`, `regola_iva_applicata`, `stato_detrazione_iva`, `iva_utilizzata`, `periodo_iva_utilizzato`, `liquidazione_id`, `importo_iva_utilizzato`, `data_utilizzo_iva`, `disponibile_per_nuovo_calcolo`), `iva_ricalcolo_log`, `storia_fatture` (evento «iva_in_liquidazione»).
- Endpoint principali [C]: `GET /api/iva/fatture`, `/dashboard/{anno}/{mese}`, `/liquidazioni/{periodo}`, `/riepilogo-annuale/{anno}`, `/anomalie`, `/versamento/{anno}/{mese}`, `/confronto-commercialista/{anno}`, `/detraibilita/tabella`, `/detraibilita/confronto`, `/fatture/non-utilizzate`; `POST /liquidazioni/calcola`, `/liquidazioni/{id}/conferma`, `/riapri`, `/rettifica`, `/ricalcola-attribuzione`, `/lipe/importa`, e le azioni per fattura `/fatture/{id}/escludi|includi|rinvia|indetraibile|recupero-annuale|correggi-periodo`.

### Logica passo per passo

**A. Attribuzione del periodo (`attribuisci_periodo_iva`)** [C]. Date: operazione (se la riga ha `data_fine_periodo` vale quella, poi `data_inizio_periodo`, altrimenti data documento), ricezione (SDI, poi `data_ricezione`, poi data documento — **mai** `created_at`, che è la data di import) e registrazione (default = ricezione). Regole in ordine:
1. Anno ricezione > anno operazione → periodo = mese di ricezione (regola **D**, mai retroattivo all'anno prima). Etichetta `OPERAZIONE_ANNO_PRECEDENTE`.
2. Anno ricezione < anno operazione → mese di ricezione (`RICEVUTA_DOPO_IL_15`, prudenza).
3. Stesso mese → mese di ricezione (**A**, `STESSO_MESE`).
4. Ricezione nel mese successivo all'operazione, e **sia ricezione sia registrazione entro il giorno 15** → periodo = **mese dell'operazione** (**B**, `ENTRO_15_MESE_SUCCESSIVO`).
5. Tutti gli altri casi → mese di ricezione (**C**, `RICEVUTA_DOPO_IL_15`).
6. Mancano le date → `None`, regola `DA_VERIFICARE`.
La «regola dei 12 giorni» (fattura emessa oltre 12 giorni dall'operazione) è un controllo sul fornitore e **non cambia** il periodo: genera solo l'avviso `emessa_oltre_12_giorni`.

**B. Stato di detrazione per fattura (`campi_iva_da_fattura`)** [C]:
- Già utilizzata → resta `INSERITA_IN_LIQUIDAZIONE`, il periodo non cambia.
- Periodo non attribuibile o detraibilità non ancora valutata (`iva_detraibile` assente) → `DA_VERIFICARE`. **L'IVA esposta non si presume detraibile**: senza decisione la detraibile è 0 e la fattura resta fuori.
- Dubbio fiscale (`motivo_detraibilita_in_dubbio`): centro di costo `99_ALTRI_COSTI` (indeterminato) o senza regola; detraibilità ridotta con confidenza < **0,6**; riga con percentuale diversa dalla testata; valutazione fiscale «da verificare». Il dubbio solo «analitico» (centro di costo da confermare) **non** blocca l'IVA (il 07/10/2026 teneva fuori 201 fatture su 265).
- Altrimenti `DA_INSERIRE` (o resta `INDETRAIBILE`/`RINVIATA` se già così).
- `iva_detraibile` si scrive **solo** se la detraibilità è stata valutata (mai uno 0 di comodo, che disarmerebbe la guardia del libro giornale).
- La percentuale di detraibilità valida: 0..1 viene portata a 0..100; limiti 0–100. `iva detraibile = IVA esposta × pct/100` arrotondata a 2 decimali.

**C. Selezione per la liquidazione (`seleziona_fatture_per_liquidazione`, periodo `YYYY-MM`)** [C]. Entra solo se `periodo_iva_attribuito == periodo` e **non**: annullata; duplicata; già utilizzata (motivo «Già utilizzata nella liquidazione X»); stato detrazione fuori da {`DA_INSERIRE`, `RINVIATA`}; IVA detraibile ≤ 0 (per una nota di credito vale il valore assoluto). Le **note di credito** (TD04, TD08) entrano col **segno negativo** (`-abs`). Esiste anche la selezione «per competenza» (`seleziona_fatture_per_competenza`): ignora `iva_utilizzata` e il pagamento; esclude annullate, duplicate, indetraibili esplicite e IVA non classificata. Serve a rispondere a «quanta IVA appartiene al mese», non a «quanta posso ancora inserire».

**D. Totali (`calcola_totali`)** [C]:
- `IVA acquisti = somma IVA detraibile con segno delle fatture incluse` (2 decimali);
- `saldo = IVA vendite − IVA acquisti − credito precedente`;
- `saldo > 0` = debito (da versare); `saldo < 0` = credito (riportato).

**E. IVA vendite del mese (`iva_vendite_periodo`)** [C]: corrispettivi RT + IVA delle fatture emesse **fuori dai corrispettivi**.
- Corrispettivi: tolti i cancellati/archiviati; **deduplicati** per `corrispettivo_key` (oppure data|matricola RT|totale); IVA = `totale_iva`, altrimenti somma `imposta` del `riepilogo_iva`; **mai** ricavata dal lordo (se manca resta 0 e il mese è «non verificabile»).
- Giorni senza corrispettivo = giorni del mese senza chiusura RT e non di chiusura attività (`chiusure_attivita`).
- Fatture emesse con scelta «già nei corrispettivi» solo proposta → mese non certo («fatture emesse da confermare»).

**F. Credito precedente (`_credito_precedente`)** [C]: dalla liquidazione **confermata o trasmessa** del mese prima (campo `credito_periodo`). A gennaio, se manca dicembre, dal **rigo VX5 della dichiarazione annuale** dell'anno prima. Altrimenti 0 con fonte `non_disponibile` e il motivo.

**G. Stato di una liquidazione calcolata** [C]: `DA_VERIFICARE` se ci sono fatture con detraibilità da decidere o fatture emesse da confermare; altrimenti `CALCOLATA`. Si salva con versione = massimo + 1.

**H. «Istantanea» del periodo (`get_iva_period_snapshot`)**, usata da scadenze, cruscotto e confronti [C]:
- **Periodo non concluso** (≥ mese corrente) → `NON_CALCOLATO`, tutti gli importi `None`.
- Se esiste una liquidazione confermata o trasmessa → fonte `liquidazione_confermata`, valori definitivi.
- Altrimenti stima. Motivi di non attendibilità: `archivio_fatture_vuoto`, `archivio_fatture_non_verificabile`, `nessun_corrispettivo_nel_mese`, `giorni_senza_corrispettivo`, `detraibilita_da_verificare`, `fatture_emesse_da_confermare`. Con motivi → stato `DATI_MANCANTI`: saldo `None` (se manca l'IVA vendite o gli acquisti, anche questi `None`). Con IVA corrispettivi non verificabile → `NON_VERIFICABILE`.
- Conteggi esposti: fatture del periodo, incluse/escluse per competenza e per calcolo, già utilizzate, detraibilità da verificare/da decidere/verificata.
- Un mese «concluso senza dati» non è «IVA 0 €»: è un mese non caricato.

**I. Scadenza di versamento (`monthly_deadline`)** [C]: nominale = **16 del mese dopo** (dicembre → 16 gennaio). Se cade ad **agosto**, spostata al **20 agosto**. Poi, se cade in weekend o festivo, **primo giorno lavorativo successivo**. Motivi registrati: `differimento_agosto_al_20`, `primo_giorno_lavorativo_successivo`.

**J. Verifica del versamento (`verifica_versamento_iva`)** [C]: cerca nelle righe Erario degli F24 il codice **60MM** (6001 gennaio … 6012 dicembre) con anno di riferimento giusto. Priorità del candidato: pagato in banca → quietanza da verificare in banca → dichiarato pagato → da pagare. Stati: `F24_NON_TROVATO`, `F24_PERIODO_SENZA_CODICE_IVA`, `F24_MULTIPLI_DA_VERIFICARE`, `PAGATO_BANCA` o lo stato dell'evidenza. Calcola lo scostamento F24 − debito della liquidazione. **Ravvedimento necessario** se è scaduto senza versamento, o se versato in ritardo senza codici di ravvedimento. Codici: sanzione **8904**, interessi **1991**.

**K. Riepilogo annuale (`riepilogo_categorie`, `calcolo_annuale`)** [C]. Una fattura appartiene a **una sola** categoria, nell'ordine: utilizzata; indetraibile; rettificata; recuperata in dichiarazione annuale; rinviata; da verificare (stato nullo, `NON_VALUTATA`, `DA_VERIFICARE`, o IVA detraibile assente: in questo caso conta l'IVA del documento, non 0); non utilizzata. «Disponibile» = utilizzata + non utilizzata + rinviata + recuperata. Calcolo annuale: IVA vendite = somma delle liquidazioni confermate (una per periodo: vince TRASMESSA su CONFERMATA, poi la versione più alta); `IVA detraibile annuale = utilizzata + (non utilizzata + rinviata + recuperata)`; indetraibile e rettificata restano fuori; saldo finale = somma debiti − somma crediti.

**L. Anomalie (§18)** [C]. *Bloccanti*: IVA negativa; annullata ma utilizzata; retroattribuzione all'anno prima. *Avvisi*: data operazione o ricezione mancante; stato `DA_VERIFICARE`; emessa oltre 12 giorni; IVA **non utilizzata da più di 2 mesi** (differenza mesi > 2) con IVA > 0.

**M. Conferma di una liquidazione** [C] (`POST /liquidazioni/{id}/conferma`). Rifiutata (409) se: già confermata; ci sono fatture con detraibilità da decidere; ci sono fatture emesse da confermare; le vendite sono cambiate dopo il calcolo (IVA ricalcolata ≠ bozza, salvo override motivato); una fattura inclusa è sparita o già utilizzata in un'altra liquidazione. Poi, **fattura per fattura** e in modo atomico (`iva_utilizzata != true` come condizione), imposta `iva_utilizzata = true`, `periodo_iva_utilizzato`, `liquidazione_id`, `importo_iva_utilizzato`, `stato_detrazione_iva = INSERITA_IN_LIQUIDAZIONE`, `disponibile_per_nuovo_calcolo = false`, e scrive un movimento `UTILIZZO` in `movimenti_iva_fattura`. Se qualunque passo fallisce, compensa: rimette le fatture a `DA_INSERIRE`, cancella i movimenti dell'operazione. Alla fine passa la liquidazione a `CONFERMATA` con `data_conferma` e `confermata_da`.

**N. Riapertura e rettifica** [C]. *Riapri*: solo se confermata o trasmessa; motivazione obbligatoria; libera le fatture (torna `DA_INSERIRE`), scrive movimenti `RETTIFICA`, stato `RIAPERTA`. *Rettifica*: libera le fatture, marca la liquidazione `RETTIFICATA`, crea una **nuova versione** ricalcolata (bozza).

**O. Calcola (`POST /liquidazioni/calcola`)** [C]. Rifiuta se esiste una confermata/trasmessa per il periodo (409: va riaperta). Se c'è una bozza di lavoro la riusa con versione + 1. L'IVA vendite si può sovrascrivere solo con **motivazione obbligatoria** (`iva_vendite_fonte = override_manuale`).

**P. Ricalcolo attribuzione (`POST /ricalcola-attribuzione`)** [C]: rilegge tutte le fatture (o solo un anno) e ricalcola periodo e stato con il motore; **le liquidazioni confermate non si toccano**. Riporta lette/modificate/con periodo/da verificare. Log in `iva_ricalcolo_log`.

**Q. Azioni sulla singola fattura** [C]: tutte richiedono **motivazione** e rifiutano (409) una fattura già utilizzata (va riaperta prima la liquidazione). `escludi` → `ESCLUSA`; `includi` → `DA_INSERIRE`; `rinvia` → `RINVIATA`; `indetraibile` → `INDETRAIBILE`; `recupero-annuale` → `RECUPERATA_IN_DICHIARAZIONE_ANNUALE`; `correggi-periodo` → nuovo periodo (regola `CORREZIONE_MANUALE`, stato `DA_INSERIRE`). Ogni cambio scrive un movimento con valore precedente e nuovo.

**R. Confronto col commercialista** [C] (`confronto_mensile`): dodici righe e tre colonne — gestionale, **LIPE** (documento canonico), F24 versato (codici 6001-6012). Tolleranza gestionale↔LIPE = **0,01 €**; dovuto↔versato = **1,00 €** (soglia del motore incroci). Esiti: `allineato`, `scostamento`, `gestionale_non_calcolabile`, `lipe_assente`. Una LIPE **a credito** non ha F24: l'assenza è corretta. Il caso da segnalare è LIPE a debito senza F24.

**S. Importazione LIPE** [C] (`lipe_deposito`): le LIPE archiviate si leggono e si salvano in `lipe_periodi`, uno per mese. Un periodo la cui aritmetica non torna (`VP6 = VP4 − VP5` e `VP14 = VP6 + VP7 − VP8 − VP9 − VP10 − VP11 + VP12 − VP13`) **non** viene depositato. Una comunicazione ritrasmessa (protocollo più alto) sostituisce la precedente.

### Azioni dell'utente (nella pagina)
- **Periodo**: anno (globale), mese, vista annuale/mensile; link da altre pagine (`?mese=`).
- **Aggiorna tutto**; **Calcola pregresso / Ricalcola attribuzione IVA** (tutto o solo l'anno, con conferma).
- **Calcola** liquidazione del mese; **Conferma** (finestra di conferma con importi e numero fatture); **Riapri** (finestra «danger», motivo fisso «Riapertura manuale confermata»).
- Elenchi: fatture di acquisto del periodo (200 per volta, «Mostra altre»), corrispettivi del periodo (200 per volta), riquadri del mese (attribuita, ricevuta ma di competenza del mese prima, utilizzata, non utilizzata, rinviata, indetraibile), avviso «Liquidazione non calcolabile: dati mancanti» con elenco dei motivi, avviso fatture emesse da confermare.
- Sezioni di controllo (`IvaAuditSections`): scadenze mensili (importi a debito/credito, «non ancora dovuto», «dati da verificare», «importo diverso», «verificare documento», saldo progressivo dichiarato `None`), confronto F24/LIPE dell'anno, riepilogo annuale per categoria, anomalie bloccanti e avvisi.

### Stati e valori
- Stato liquidazione: `BOZZA`, `CALCOLATA`, `DA_VERIFICARE`, `CONFERMATA`, `TRASMESSA`, `RIAPERTA`, `RETTIFICATA`.
- Stato detrazione fattura: `DA_INSERIRE`, `INSERITA_IN_LIQUIDAZIONE`, `DA_VERIFICARE`, `ESCLUSA`, `RINVIATA`, `INDETRAIBILE`, `RECUPERATA_IN_DICHIARAZIONE_ANNUALE`, `RETTIFICATA`, `NON_VALUTATA` (storico).
- Regola attribuzione: `STESSO_MESE`, `ENTRO_15_MESE_SUCCESSIVO`, `RICEVUTA_DOPO_IL_15`, `OPERAZIONE_ANNO_PRECEDENTE`, `CORREZIONE_MANUALE`, `DA_VERIFICARE`.
- Stato di calcolo del mese: `NON_CALCOLATO`, `DATI_MANCANTI`, `NON_VERIFICABILE`, `CALCOLATA`, o lo stato della liquidazione confermata.
- Tipi di movimento IVA: `ATTRIBUZIONE`, `UTILIZZO`, `ESCLUSIONE`, `RETTIFICA`, `RECUPERO_ANNUALE`.

### Automatismi
- Il motore IVA gira **all'import di ogni fattura** (prima del classificatore: l'`iva_detraibile` la scrive poi `handler_classifica_cdc`) [C].
- Il cruscotto (`/dashboard`) e il riepilogo e le anomalie sono in cache (`@istantanea` 300 secondi) [C].
- Nessun cron proprio per la liquidazione: la conferma è sempre manuale [C].

### Casi limite e regole nascoste
- Nessuna fattura entra in due liquidazioni (flag `iva_utilizzata`).
- Una nota di credito riduce l'IVA (fix audit 27/09/2026, punto 8); prima era saltata o sommata in positivo.
- Una fattura mai valutata non finisce più fra le «non utilizzate» a 0 € (punto 7): è IVA «da verificare».
- Un mese con IVA acquisti sconosciuta non mostra «da versare» gonfiato (punto 3).
- `non_utilizzata_da_mesi` usa la soglia **> 2 mesi** (scelta del titolare).
- Il vecchio sito impedisce di calcolare un mese con liquidazione già confermata.

### Numeri reali [D]
- `invoices`: 2.748 righe. Stato detrazione: `DA_INSERIRE` 1.813 (1.733 stesso mese, 60 dopo il 15, 18 entro il 15, 2 anno prima); `DA_VERIFICARE` 713 (671 stesso mese, 24 entro il 15, 13 dopo il 15, 5 anno prima); 222 senza campi IVA (mai attribuite). **Nessuna** fattura ha `iva_utilizzata = true`.
- Periodo IVA attribuito: 2025 = 1.335, 2026 = 1.155, 2019-2024 = 36, nessuno = 222.
- `liquidazioni_iva`: **0** righe (nessuna liquidazione calcolata o confermata). `movimenti_iva_fattura`: 0. `iva_ricalcolo_log`: 2.
- `lipe_periodi`: **111** (2017: 12; 2018: 12; 2019: 9; 2020–2025: 12 l'anno; 2026: 6 mesi, gen–giu). Tutte con `quadratura_ok`; **16** con fonti in conflitto; nessuna sostituita. `iva_comunicazioni`: 13.
- `corrispettivi`: 584. `fatture_emesse`: 25.

### Nel nuovo
**Parziale (scelta diversa, più povera).** Pagina `p-iva` con due viste: «Mesi» e «Credito» (tabelle `lipe_periodi`, `iva_liquidazioni_versamenti`, `iva_credito_catena`). Mostra per mese VP2, VP3, VP4 IVA esigibile, VP5 IVA detratta, VP6, VP14, segno a credito/da versare con esito verificato/incerto, F24 di versamento trovato, versioni discordanti; credito per anno (VL8, VX2, F24 6099, differenza). Il testo dichiara: «Nessun importo è ricalcolato dalle fatture». **Mancano**: attribuzione del periodo per competenza (regole A-D), stato di detrazione per fattura, selezione e totali della liquidazione, calcolo/conferma/riapertura/rettifica, blocco della doppia detrazione, IVA vendite da corrispettivi con giorni mancanti, scadenza legale (16, agosto 20, festivi), ravvedimento IVA (8904, 1991), riepilogo annuale per categoria, anomalie §18, azioni sulla fattura (escludi, rinvia, indetraibile, correggi periodo), confronto a tre colonne con tolleranze. Nota: nel vecchio DB non c'è nessuna liquidazione confermata, quindi la parte «conferma» non ha mai avuto dati; la parte con dati reali è la LIPE, che il nuovo ha già.

---

## 5. Dati ISA (`/contabilita/dati-isa`)

File: `DatiIsa.jsx` (124 righe). Backend: `routers/dati_isa.py` (44 righe), `routers/reports/dashboard.py` (`/fascia-energia`), `services/fasce_energia.py`, `services/enel_bolletta_parser.py`.

### Scopo
Mettere in una pagina i dati utili alla compilazione degli **ISA** (ex studi di settore): acquisti per categoria (vino, materie prime pasticceria/gelateria, semilavorati, caffè in kg e in euro) e **consumi elettrici** per fascia. In più un consiglio «quando conviene produrre» in base alla fascia energetica. La compilazione ufficiale resta al commercialista [C].

### Dati letti / scritti
- Letti [C]: `dati_isa_snapshot` (una riga per anno con `indicatori_acquisti` e `provenienza`), `consumi_energia` (una riga per mese: `f1_kwh`, `f2_kwh`, `f3_kwh`, `totale_kwh`, `potenza_massima_kw`).
- Scritti [C]: `consumi_energia` dal parser delle bollette Enel (via posta). **Nessun codice scrive `dati_isa_snapshot`** (si trovano solo la lettura e un indice unico per anno in `database.py`): gli indicatori d'acquisto non hanno un produttore nel repository [C].
- Endpoint [C]: `GET /api/dati-isa/riepilogo?anno=`, `GET /api/dashboard/fascia-energia`.

### Logica passo per passo
1. `riepilogo`: legge lo snapshot dell'anno e fino a 12 righe di energia ordinate per mese. Totali energia = somma di F1, F2, F3 e totale kWh. `indicatori_disponibili` = lo snapshot ha indicatori; `energia.disponibile` = ci sono mesi.
2. Le card mostrano «Non calcolato» se gli indicatori mancano, mai 0 (`euroDocumentato`). Caffè: `caffe_kg_acquistati` o `caffe_kg`.
3. **Fascia attuale** (`fascia_per_istante`, fuso Roma) [C]: domenica e festivi nazionali → **F3** tutto il giorno; sabato → **F2** dalle 7 alle 23, altrimenti F3; lunedì-venerdì → **F1** 8-19, **F2** 7-8 e 19-23, **F3** 23-7.
4. Azione consigliata: F3 «PRODUCI ORA» (fascia più economica); F1 «CONVENIENTE» (intermedia); F2 «RIDUCI SE POSSIBILE» (più costosa). Tariffe del contratto (€/kWh, senza e con perdite): F1 0,1595 / 0,1755; F2 0,1752 / 0,1927; F3 0,1336 / 0,1470. Calcola anche l'inizio della prossima finestra F3 (ricerca fino a 8 giorni).
5. **Lettura bollette Enel** (`parse_bolletta_enel_testo`): dal PDF estrae le serie storiche F1, F2, F3, Tot, «kW max» (12 valori). Salva solo se le 12 serie sono complete, F1+F2+F3 = totale (tolleranza 1 kWh) e la somma dei 12 mesi = totale annuo. Altrimenti usa il «periodo fatturato» singolo. Salva con `update_one` in upsert per fornitore, anno, mese.

### Azioni dell'utente
Nessuna azione di scrittura: cambio anno (globale), «Mostra riepilogo della pagina». Sola lettura.

### Stati e valori
Fascia: F1, F2, F3. Azione: PRODUCI ORA / CONVENIENTE / RIDUCI SE POSSIBILE.

### Automatismi
La bolletta arriva dal monitor della posta (`email_monitor_service`, riga ~404 chiama `parse_bolletta_enel` + `salva_consumi_enel`) [C]. Il consiglio di fascia non usa il database: funziona anche con il DB giù [C].

### Casi limite e regole nascoste
Le quantità di caffè sono **acquisti documentati, non consumi**: servirebbero rimanenze iniziali e finali (avvertenza fissa). Le avvertenze sono tre: importi dalle fatture; quantità = acquisti; ISA ufficiale da verificare col commercialista.

### Numeri reali [D]
`dati_isa_snapshot`: **0** righe. `consumi_energia`: **0** righe. Quindi nel vecchio sito la pagina mostrava «Non calcolato» e nessun consumo; funzionava solo il consiglio di fascia.

### Nel nuovo
**Mancante.** Solo il placeholder «Previsioni» che dice «non ci sono … dati ISA». Il consiglio di fascia (regole orarie e tariffe) è facile da riportare (nessun dato). Gli indicatori d'acquisto non hanno un produttore nemmeno nel vecchio; nel nuovo si possono calcolare dalle righe acquisti. Il lettore bollette Enel va costruito se il titolare vuole i consumi.

---

## 6. Situazione fiscale (`/situazione-fiscale`)

File: `SituazioneFiscale.jsx` (1.055 righe) + `SituazioneFiscale.css`; componenti `DeclarationDossier`, `CollectionDossier`, `CassettoTaxDocument`, `F24PeriodSummary`, `CatalogoCodiciTributo`. Backend: `routers/fiscal_control.py` (prefisso `/api/fiscal`), `routers/documenti_fiscali.py`, `routers/dichiarazioni_quadri.py`.

### Scopo
Pagina-contenitore a **schede** del fisco: dichiarazioni, F24 e quietanze, cassetto fiscale, dilazioni pagate, riscossione, fascicolo, Agenzia Riscossione, ritenute. Le schede «piano», «tributi», «tributi per codice», «dilazioni INPS», «confronto fonti», «codici tributo», «crosswalk», «diffide INPS», «archivio INPS» sono state **spostate** in «Tributi e cartelle» (redirect). [C]

### Schede visibili (ordine) [C]
`dichiarazioni`, `f24`, `cassetto`, `dilazioni-pagate`, `riscossione`, `fascicolo-riscossione`, `ader`, e le schede incorporate `ritenute`, `dilazioni-pagate`, `fascicolo-riscossione`.

### Dati letti / scritti e endpoint [C]
- Letti: `GET /api/fiscal/declarations` (anno, tipo, raggruppa), `/f24-rows`, `/obligations`, `/cassetto-documents`, `/source-certainty`, `/crosswalk`, `/inps-diffide`, `/inps-archive`, `/collections`, `/ader-snapshots`, `/dilazioni-pagate`, `/dilazioni-inps`, `/declarations/{id}/field-certainty`, `/documenti/tax-codes` (catalogo codici).
- Scritti: `POST /api/documenti-fiscali/upload` (dichiarazione: file + categoria + periodo), `POST /api/documenti-fiscali/upload-f24-commercialista` (modello F24 del commercialista: file + anno + nota), `POST /api/fiscal/collections/{id}/events`, `POST /collections/reconcile-sources`, `POST /ader-snapshots/import|dry-run`, `POST /collection-snapshots/import|dry-run`, `POST /ravvedimento/calculate`, `POST /vat-credit-chain/rebuild`.

### Logica passo per passo (parti rilevanti)
1. **Elenco F24 per documento** [C]: `/api/fiscal/f24-rows?raggruppa=true` rende 200 documenti alla volta con cerca testuale, anno e stato del documento; i totali sono sull'intero elenco, non sulle righe caricate. Righe del registro unico F24, ognuna con modello o quietanza d'origine.
2. **Totali con copertura** (regola AGENT_RULES §4) [C]: un importo ignoto non vale zero. Il totale mostra «subtotale certo X, N importi ignoti».
3. **Versioni delle dichiarazioni** (`resolveDeclarationVersions`) [C]: raggruppa per tipo+anno d'imposta (le LIPE per documento). Un gruppo di una sola versione è `VERSIONE_UNICA`. Con più versioni sceglie la più recente **solo se** tutte sono state controllate (identità del dichiarante provata, codice fiscale, data di presentazione, identificativo), il contribuente è lo stesso, la data più recente è unica **e** la più recente è esplicitamente «integrativa» (`DICHIARAZIONE_INTEGRATIVA_CODICE_…`). Altrimenti `IDENTITA_O_VERSIONE_NON_PROVATA`.
4. **Controllo dei campi** (`/declarations/{id}/field-certainty`) [C]: per ogni dichiarazione legge i campi e dice quali sono certi. Si può lanciare su una dichiarazione o su tutte con barra di avanzamento (completate, fallite).
5. **Filtro stato obblighi** [C]: la lista unica «tributi» ha il filtro stato («da pagare», «pagati con quietanza», …).
6. **Catalogo codici tributo**: ricerca per testo, tipo imposta, contesto d'uso (limite 100).

### Azioni dell'utente
- **Carica dichiarazione** (categoria `automatica` ecc., periodo = anno scelto): acquisisce il PDF; se già presente: «Dichiarazione già presente».
- **Carica modello F24 del commercialista**: «Il modello è registrato come importo atteso. Il pagamento sarà provato solo dalla quietanza AdE».
- **Apri originale** in un visualizzatore unico (endpoint `/api/originale/...`), apri documento Drive, apri PDF del modello.
- **Controlla campi** (singolo o tutti).
- **Filtri** anno, tipo dichiarazione, codice tributo, «solo crediti».

### Stati e valori
Dichiarazioni: `VERSIONE_UNICA`, `VERSIONE_INTEGRATIVA_PIU_RECENTE_SELEZIONATA`, `SOSTITUITA_DA_INTEGRATIVA_PIU_RECENTE`, `IDENTITA_O_VERSIONE_NON_PROVATA`. Stato documento F24 (registro): `QUIETANZA…`, `PAGATO_BANCA`, ecc.

### Automatismi
Il «fiscale» ogni due ore (specialista CommercialistaFiscale) alimenta `tax_obligations`; il giro dei 30 minuti `f24_quietanze_banca` (motore `riconcilia_f24_banca`) riscontra quietanze e addebiti [C].

### Casi limite e regole nascoste
Un F24 «modello» non prova il pagamento; la quietanza sì. Una dichiarazione senza identità provata non vince mai su un'altra. Nessuna scrittura di stato da questa pagina oltre al caricamento di documenti.

### Numeri reali [D]
`fiscal_documents`: 2.175; `fiscal_document_versions`: 2.237; `fiscal_evidence`: 3.448; `fiscal_pages`: 6.489; `fiscal_links`: 1.159; `f24_unificato` 285; `quietanze_f24` 696 (dettaglio in pagina 9); `tax_collection_claims` 58; `ader_position_snapshots` 102; `ader_archive_imports` 114; `inps_dm10_periods` 242.

### Nel nuovo
**Parziale.** Esistono: `p-f24` (elenco versamenti per anno, ricerca, totale versato), `p-770` («770 e dichiarazioni» con righi e riscontro F24), `p-tributi`, `p-cartelle`, `p-inps`, `p-ritenute`. **Mancano**: carico manuale di dichiarazioni e di modelli F24 dalla pagina (il nuovo li legge solo da Drive, cartella «00 DA LEGGERE»), risoluzione delle versioni delle dichiarazioni (integrativa più recente), controllo certezza dei campi, catalogo codici ricercabile (esiste la tabella `codici_tributo`), dossier PDF/ZIP delle posizioni.

---
