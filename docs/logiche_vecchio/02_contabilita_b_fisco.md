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

## 7. Piano tributi (`/situazione-fiscale/piano`)

**Stato della pagina:** `PianoTributi.jsx` non esiste più (tolta il 10/11/2026); la rotta porta a «Tributi e cartelle», scheda «Tributi per mese» [C]. Le API restano attive. Backend: `routers/f24/piano_tributi.py` (130 righe), `services/piano_tributi.py` (1.199 righe), `services/f24_controllo_incrociato.py` (4.647 righe, il registro F24), `services/piano_iva.py`, `services/tributi_attesi.py`, `services/expectation_policy.py`, `services/scadenzario_tributi.py` (termini e ravvedimento).

### Scopo
Il registro F24 vede solo i modelli **arrivati**: un tributo mai arrivato non lo segnala nessuno. Il piano è l'elenco dei tributi che **devono** esserci ogni anno (voci dichiarate dal titolare). Per ogni voce e per ogni periodo apre un'**attesa** che le prove possono solo soddisfare. La griglia dice: atteso, arrivato, pagato. [C]

### Dati letti / scritti
- Letti [C]: voci del piano `piano_tributi`; registro F24 (modelli `f24_unificato`, quietanze `quietanze_f24`, movimenti banca); prospetti paghe canonici `prospetti_contabili` (importi attesi); LIPE; `indice_tributi_ricorrenti`.
- Scritti [C]: `piano_tributi` (voci), `indice_tributi_ricorrenti` (ricorrenze apprese), `tax_obligations` (obblighi, via `sincronizza_obblighi_piano` dal «fiscale» ogni 2 ore). Una `GET` del piano è **sola lettura**: non scrive nemmeno le voci di base.
- Endpoint [C] (solo admin): `GET /api/f24/piano-tributi?anno=` (anni: `2026`, `2024-2026`, `2024,2026`, `tutti`; minimo 2019, massimo 15 anni), `GET /piano-tributi/excel` (scadenzario xlsx, un versamento per riga), `GET /voci`, `PUT /voci/{id}`, `POST /voci`, `GET /indice-ricorrenti`, `GET /stipendi-da-pagare`.

### Voci di base (`PIANO_BASE`, confermate dal titolare il 26/09/2026) [C][D]
Tipi di periodo: `mese` (riga con anno = anno piano + offset; scadenza il 16 del mese dopo), `anno` (scadenza fissa, acconto e saldo con lo stesso codice separati da `versamento_entro`/`versamento_dal`), `versamento` (versato nel mese della scadenza), `manuale` (fuori F24).

| Voce | Gruppo | Codici | Periodo | Obbligatoria |
|---|---|---|---|---|
| Ritenute lavoro dipendente | Erario | 1001 | mese, tutti i 12 | sì |
| Contributi dipendenti | INPS | DM10, RC01 | mese | sì |
| Gestione separata | INPS | CXX | mese | no |
| IVA mensile | Erario | 6001-6012 | mese | no (si versa solo se a debito; rimando a Gestione IVA) |
| Addizionale regionale, rate saldo | Regione | 3802 | mese gen-nov, anno−1 | sì |
| Addizionale comunale, rate saldo | Comune | 3848 | mese gen-nov, anno−1 | sì |
| Addizionale comunale, acconto | Comune | 3847 | mese mar-nov | sì |
| Credito L. 207/2024 | Crediti | 1704 | mese | no (natura credito) |
| Trattamento integrativo | Crediti | 1701 | mese, anno variabile | no (natura credito) |
| Autoliquidazione INAIL | INAIL | P | versamento 16/02 | sì |
| IRES saldo / acconto 1 / acconto 2 | IRES | 2003 / 2001 / 2002 | anno, 30/06, 30/06, 30/11 | sì |
| IRAP saldo / acconto 1 / acconto 2 | IRAP | 3800 / 3812 / 3813 | anno, 30/06, 30/06, 30/11 | sì |
| IMU acconto | IMU | 3918, 3930, 3925, 3916, 3914 | 16/06 (versamento entro 31/08) | sì |
| IMU saldo | IMU | stessi | 16/12 (versamento dal 01/09) | sì |
| COSAP / canone unico | Comune | — | manuale | sì (avviso del Comune) |

Nel DB reale [D]: **20 voci** in `piano_tributi` (19 di base + 1 `storico_sezione_erario_1040`, creata dalle quietanze storiche, non obbligatoria). Tutte attive.

### Logica passo per passo [C]
1. **Calendario** (`scadenza_effettiva`): una scadenza che cade tra il 1° e il 20 agosto passa al **20 agosto**; weekend e festivi scivolano al primo giorno lavorativo. Un solo calendario per piano, scadenzario e verifica del ritardo. Motivi: «proroga di agosto», «giorno festivo». Le scadenze mensili sono `16 del mese dopo`; dicembre cade a gennaio dell'anno dopo.
2. **Giorni di ritardo** = `max(0, data versamento − scadenza effettiva)`. Versare il primo lavorativo dopo un 16 festivo **non è ritardo**.
3. **Registro unito** (`_modelli_con_righe`): ogni modello F24 con le sue righe. Ogni quietanza con righe è unita al suo modello **solo se** il legame esplicito esiste e firma delle righe coincide (sezione, codice, debito, credito). Se nessun modello la copre, la quietanza stesso viene usata come «proiezione di lettura» (mai un F24 inventato). Esclusi dal piano aziendale i F24 intestati con certezza ad altri contribuenti (identità ≠ azienda); senza identità restano «da verificare».
4. **Trova le righe di una voce**: righe con codice nell'elenco (e sezione uguale se specificata; per INAIL `P` e `INAIL` sono lo stesso codice). Per le voci mensili con `anno_offset = −1` (saldi addizionali) una quietanza pagata **prima** dell'inizio del mese non chiude le rate future.
5. **Stato di ogni casella** (`_casella`), per ogni modello trovato (`_stato_da_prove`):
   - quietanza presente → `pagato_quietanza` («Pagato (quietanza)»);
   - solo addebito in banca agganciato, oppure addebito compatibile non agganciato → `da_confermare_banca` («Addebito da confermare»): **la banca non prova il pagamento fiscale**;
   - scadenza passata → `scaduto_non_pagato` («Pagamento da verificare»);
   - altrimenti `da_pagare`.
6. **Doppioni**: due modelli con le stesse righe (codice, anno, mese, importi, ente, matricola) sono la stessa delega; conta il più provato (ordine `pagato`, `pagato_quietanza`, `da_confermare_banca`, `scaduto_non_pagato`, `da_pagare`). Due quietanze con **protocolli diversi** restano due versamenti veri.
7. **Dovuto, pagato, residuo** (per sezione/codice/anno/mese/ente/matricola): `dovuto` = righe dei modelli; `quietanza` = righe delle quietanze. `debito = Σ max(dovuto, quietanza)`; `residuo = Σ max(0, dovuto − max(quietanza, provato))`. Il modello è il dovuto, la quietanza il pagato: non si sommano. Il DM10 e l'RC01 contano come stessa voce (l'RC01 è il DM10 versato in ritardo).
8. **Stato finale della casella**:
   - voce credito: `credito_usato` se c'è un versamento, altrimenti `credito_assente`;
   - voce manuale: `da_verificare_a_mano` («Fuori F24: da verificare»);
   - nessun versamento: se la scadenza è passata → `manca_f24` («Quietanza da acquisire») se obbligatoria, `nessun_f24` («Nessun versamento documentato») se no; se futura → `futuro`;
   - con versamenti: lo **stato peggiore** tra i versamenti; se c'è una quietanza → `pagato_quietanza` se residuo = 0, altrimenti `scaduto_non_pagato`/`da_pagare` («Pagato in parte» come etichetta);
   - due modelli F24 dello stesso periodo con importi diversi, uno quietanzato e uno no → `versioni_f24_discordanti`: **nessun residuo certo** finché la versione vigente non è provata.
9. **Attesa e chiusura anno** (`expectation_policy`): `pagato`, `pagato_quietanza` → SODDISFATTO; `da_confermare_banca`, `da_verificare_a_mano`, `versioni_f24_discordanti` → DA_VERIFICARE; i crediti → NON_APPLICABILE; il resto → ATTESO. **L'anno è chiuso solo se ogni attesa obbligatoria è positiva.**
10. **Importo atteso dalle buste** (`_con_atteso_dalle_buste`): per le voci mensili mette accanto al versato l'importo del **prospetto paghe del consulente** (`prospetti_contabili`, stato canonico, lato debito) per codice/anno/mese e la differenza al centesimo. Mai stimato.
11. **Codici fuori piano** (`_codici_fuori_piano`): ogni codice documentato che nessuna voce copre, per l'anno scelto; la scadenza viene da `scadenza_da_regola` (con fonte). Voce `credito` se tutti i debiti sono 0.
12. **Piano IVA** (`arricchisci_piano_iva`): la LIPE canonica (`quadratura_ok`, non sostituita, senza conflitto di fonti, con `VP14` e segno noto) dà credito iniziale, IVA vendite/acquisti, debito/credito del mese; il codice atteso è 60MM del periodo. Stati speciali `iva_a_credito`, `iva_da_verificare`, `iva_compensazione_comunicata`.
13. **Tributi attesi dalla LIPE** (`tributi_attesi`): «la LIPE vince» sul periodo e sull'importo. Se alla scadenza la quietanza non c'è, **prima di dire «non risulta pagato»** si cerca il tributo in un avviso bonario, una cartella, uno sgravio o una compensazione e si mostra dove sta (stato `IN_ALTRA_POSIZIONE`). Un controllo non eseguito non assolve né condanna: resta «da verificare». Rosso solo con importo noto.
14. **Ricorrenze apprese** (`indice_tributi_ricorrenti`): dalle quietanze reali. Un codice (non ravvedimento, non annuale, debito > 0) con periodi in **almeno 3 mesi** di un anno entra nell'indice; da **6 mesi** è `RICORRENZA_MENSILE_CONFERMATA` (≥3 = candidato). Solo le ricorrenze confermate e non condizionali creano da sole una voce del piano (`origine = quietanze_storiche`). **Non** creano attese mensili: 1012, 1040, CXX (nascono solo dal fatto generatore: liquidazione TFR, parcella, compensi), l'IVA mensile, i codici annuali (2001-2003, 3800, 3812, 3813, 6013, 6099, 3914-3930).
15. **Sincronizzazione degli obblighi** (`sincronizza_obblighi_piano`): per ogni casella **obbligatoria** scrive una riga in `tax_obligations` (tipo `PIANO_TRIBUTI_RICORRENTE`). Stato prudente (`_stato_obbligo`): `PAID` (chiuso con quietanza); `TO_VERIFY` per versioni discordanti o riscontro bancario senza quietanza; `PARTIALLY_PAID` solo se c'è una quietanza e il residuo ≠ 0; scaduta senza prova → `OPEN` (prova non presente in archivio) o `TO_VERIFY` (fonte del dovuto non presente); non scaduta → `FUTURE`. Prima di dire OPEN/TO_VERIFY cerca altre posizioni (avviso, cartella, sgravio) e se le trova scrive `IN_ALTRA_POSIZIONE`. `absence_means_omission = false`: l'assenza non è omissione. Le attese non più obbligatorie diventano `SUPERSEDED`.

### Azioni dell'utente (API)
- **Modifica voce** (`PUT`): attivo, etichetta (120), scadenze `[mese, giorno]` (validate come date reali), mesi 1-12, nota (500), obbligatorio. Un'altra scelta del titolare non viene sovrascritta (le voci di base si aggiungono solo se mai salvate).
- **Nuova voce** (`POST`): codici, periodo (mese/anno/versamento/manuale), mesi, offset anno −1/0, scadenze, obbligatorio. Serve almeno un codice (tranne `manuale`).
- **Scadenzario Excel**: un versamento per riga con link all'originale.
- **Stipendi da pagare**: l'ultimo «Elenco netti» del consulente contro i bonifici già depositati da HR.

### Stati e valori
`pagato`, `da_confermare_banca`, `pagato_quietanza`, `da_pagare`, `scaduto_non_pagato`, `manca_f24`, `nessun_f24`, `futuro`, `da_verificare_a_mano`, `versioni_f24_discordanti`, `credito_usato`, `credito_assente`. Obblighi: `PAID`, `PARTIALLY_PAID`, `OPEN`, `TO_VERIFY`, `FUTURE`, `SUPERSEDED`.

### Automatismi
- Fiscale ogni 2 ore (ore dispari 1-23; 7:00 dentro il ciclo giornaliero) → agente `CommercialistaFiscale` → `sincronizza_indice_tributi_ricorrenti` e `sincronizza_obblighi_piano` [C].
- La persistenza è «responsabilità dell'agente»: la `GET` non scrive.

### Casi limite e regole nascoste
Il codice fa parte della delega e la banca addebita l'intera delega, mai la sola riga (titolare 06/10/2026). Nessun importo è stimato. Una quietanza paga la riga solo con lo stesso periodo, e per l'IMU la casella stampata acconto/saldo prevale sulla data.

### Numeri reali [D]
`tax_obligations` 2026 = 76 (PAID 35, FUTURE 9, OPEN 3, SUPERSEDED 12, TO_VERIFY 17 di cui 9 «fonte del dovuto non presente», 7 «in altra posizione», 1 «versioni F24 discordanti»). `indice_tributi_ricorrenti` = 15. `piano_tributi` = 20 voci. `lipe_periodi` = 111.

### Nel nuovo
**Parziale.** `p-tributi` legge la vista `tributi_dovuto_versato` (una riga per sezione/codice/natura/anno/mese: dovuto, pagato, residuo, stato) più `tributi_fascicolo` e le cartelle (`cartelle_righe_tributi`), con filtri anno/stato e «Come si legge». Il piano (`docs/PIANO_TRIBUTI.md`) dichiara fatte: tributi per codice, scarto 1040, lettore modelli F24 (`f24_modelli`, 279 modelli). **Mancano**: l'elenco delle voci attese per anno (il «piano» con caselle mese per mese e stato `manca_f24`/`futuro`/`nessun_f24`), la modifica delle voci, il calendario con proroga d'agosto, l'importo atteso dalle buste, il legame `IN_ALTRA_POSIZIONE` (c'è solo l'abbinamento alle cartelle per anno, codice e importo), `anno_chiuso`, la tabella `tax_obligations`, lo scadenzario Excel.

---

## 8. Tributi (`/situazione-fiscale/tributi-per-codice`)

**Stato della pagina:** `Tributi.jsx` non esiste più (stessa sorte di «Piano tributi»; redirect a `/tributi-cartelle?tab=plan`) [C]. Backend: `routers/f24/tributi.py` (162 righe), `services/tributi_per_codice.py` (1.184 righe), `services/scadenzario_tributi.py` (831 righe), `services/registro_versamenti_f24.py` (243), `services/termini_recupero.py` (197), `services/tributi_riscossione.py` (196), `services/fascicolo_tributo.py` (857).

### Scopo
Una riga per **codice tributo + periodo** (sezione, codice, anno, mese): che cosa è stato inviato dal commercialista, che cosa è stato pagato (quietanza, ravvedimento, compensazione, banca), che cosa resta. Voce «Tributi per codice» = vista, non un secondo registro; nessuna scrittura [C].

### Dati e endpoint [C] (solo admin)
- `GET /api/f24/tributi?anno=&stato=&sezione=&cerca=` (cache 120 secondi), `/tributi/versamenti?anno=&origine=` (registro versamenti per anno), `/tributi/scadenzario?anno=&stato=&cerca=`, `POST /tributi/scadenzario/aggiorna`, `/tributi/termini`, `/tributi/fascicolo` e `/tributi/fascicolo/voce?chiave=`.
- Collezioni lette: registro F24, `ritenute_acconto`, `scadenzario_tributi`, `piano_tributi`.

### Logica passo per passo (`tributi_per_codice.costruisci`) [C]
1. **Chiave di riga** = (sezione, codice, anno, mese). Per i **codici annuali** (IRES, IRAP, IRPEF, IVA annuale: `_ANNUALI`) il mese è ignorato (la colonna «rata/mese» della quietanza non è un periodo). In questo modo il modello del commercialista e la quietanza dello stesso tributo diventano **una voce**, non due.
2. **Pagamenti** (`_aggiungi_pagamenti`): da ogni quietanza con righe. Per ogni riga a debito:
   - **ravvedimento** se il codice è di ravvedimento o se nella stessa delega c'è un accessorio ammesso per lo stesso anno/mese → somma in `ravvedimento_cents`;
   - **compensazione** se la delega è interamente compensata dai crediti (F24 a saldo zero) → `compensazione_cents`;
   - altrimenti `quietanza_cents`;
   - riga solo a credito → tipo documento `credito` (con l'elenco dei tributi compensati); se la delega ha debiti e crediti, i crediti usati sono elencati.
3. **Modelli del commercialista** (`_aggiungi_modelli`): `inviato_cents` = righe a debito. I modelli di **ravvedimento** (etichettati, o con sanzioni e interessi) non sono del commercialista e si saltano (li racconta la quietanza). Se il modello è «pagato senza una quietanza leggibile riga per riga» (banca o quietanza senza righe) il debito conta come `banca_cents`. Identità del modello: protocollo, oppure data + codice atto + tutte le righe. Righe stesse matricola INPS e stesso ente sono lo stesso documento; matricole o enti diversi sono debiti distinti.
4. **Modelli senza protocollo** (`_aggiungi_modelli_senza_protocollo`): i file archiviati tra le quietanze **senza protocollo** sono trattati come modelli dovuti; esclude le stampe del Cassetto fiscalmente valide, i file revocati e le copie con la stessa identità.
5. **Ritenute attese** (`_aggiungi_ritenute`): ogni ritenuta con periodo (mese del pagamento della parcella) crea una voce 1040 (`atteso_cents`). Una parcella non pagata non ha periodo e resta fuori dal registro.
6. **Chiusura voce** (`_chiudi_voce`): `dovuto = max(inviato, atteso)`; `pagato = quietanza + ravvedimento + banca + compensazione + storico`; `residuo = max(0, dovuto − pagato)`.
   - **1040**: `scarto = pagato − atteso`; con ravvedimento l'eccedenza uguale agli **interessi legali** dalla scadenza al versamento (con tolleranza del 3% o 50 centesimi) è «interessi cumulati» e non è scarto. Se pagato senza atteso → «fatture da associare».
   - **Copie dello stesso modello**: più modelli con stesso importo e stessa identità, con quietanza che paga quell'importo → il dovuto è uno (collaudo 27/10/2026: 14 periodi «scaduti» erano copie).
   - **Fatture che non tornano**: se pagato = modello ma ≠ ritenute attese, vale la quietanza, resta lo scarto segnalato.
   - **Versato due volte**: stesso importo da protocolli diversi → `versato_due_volte_cents`.
7. **Catena DM10 → RC01** (`_collega_catena_dm10_rc01`): un DM10 aperto e un RC01 pagato, stesso periodo e **stessa matricola INPS**, → l'RC01 copre il DM10 (sanzioni civili comprese). Se la matricola non è leggibile, nessuna copertura («da verificare»). Con più matricole la copertura è calcolata matricola per matricola.
8. **Stato della voce**:
   - scarto non spiegato → `NON_TORNA`;
   - residuo > 0: `SCADUTO` se la scadenza è passata, altrimenti `DA_PAGARE`; se c'è solo atteso senza modello → `SCADUTO`/`ATTESO`;
   - residuo 0 (`_stato_da_pagamento`): `SANZIONE`, `INTERESSI` (voci accessorie pagate), `RAVVEDUTO`, `PAGATO_IN_RITARDO` (quietanza con ultimo pagamento oltre la scadenza), `PAGATO`, `COMPENSATO`, `PAGATO_BANCA` («manca la quietanza»), `STORICO_PAGATO`, `CREDITO`, `SENZA_PROVA`.
9. **Completamento col piano**: `completa_attese_1001` aggiunge le voci 1001 mensili **attese dal piano** anche se nessun documento è arrivato (stato `PAGAMENTO_DA_VERIFICARE` se scaduta, `NON_ANCORA_SCADUTO`), senza importo.
10. **Regola dello storico** (`chiudi_storico`): **«pre 2020 considera tutto pagato»** (titolare 28/10/2026). Ogni voce di un anno ≤ 2019 (config `TRIBUTI_STORICO_PAGATO_FINO = 2019-12-31`) ancora aperta si chiude come `STORICO_PAGATO` («Pagato (storico: regola del titolare, senza quietanza)»): dovuto e documenti restano scritti, il residuo va in `storico_cents`.
11. **Dettagli** (`completa_dettagli`): per identica chiave collega le verifiche dello scadenzario (scadenza, giorni di ritardo, stato del ravvedimento, sanzioni e interessi pagati). «Avviso bonario atteso» se il tributo è pagato in ritardo senza ravvedimento o con ravvedimento insufficiente.

### Scadenzario e ravvedimento (`scadenzario_tributi`) [C]
- **Scadenza di legge** per riga: dal modello del commercialista se c'è (conosce le proroghe), altrimenti dalla regola del codice: mensili (1001, 1040, 1038, …) il 16 del mese dopo; IVA 6001-6012 il 16 del mese dopo; trimestrali 6031 (16/05), 6032 (16/08), 6033 (16/11); 6099 → 16/03 anno dopo; 6013 → 27/12; IRES 2001 (30/06), 2002 (30/11), 2003 (30/06 anno dopo); IRAP 3812, 3813, 3800 idem; IRPEF 4033, 4034, 4001. Weekend e festivi → primo lavorativo; 1-20 agosto → 20 agosto.
- **Esiti**: `PUNTUALE`, `RAVVEDUTO`, `RAVVEDIMENTO_INSUFFICIENTE`, `RITARDO_NON_RAVVEDUTO`, `RITARDO_DA_VERIFICARE` (sanzione compresa nel codice, es. IMU, o contributi INPS con sanzioni civili), `SCADENZA_NON_DETERMINATA`, `DICHIARATO_770_SENZA_QUIETANZA`.
- **Sanzione ridotta per fascia (art. 13 D.Lgs. 472/1997)**, secondo la data della violazione:
  - dal **01/09/2024** (D.Lgs. 87/2024, base **25%**): ≤14 giorni = 0,0833% × giorni; 15-30 = **1,25%**; 31-90 = **1,3889%**; fino a 365 = **3,125%**; fino a 730 = **3,5714%**; oltre = **4,1667%**;
  - prima (base **30%**): ≤14 giorni = 0,1% × giorni; 15-30 = **1,5%**; 31-90 = **1,6667%**; fino a 365 = **3,75%**; fino a 730 = **4,2857%**; oltre = **5%**.
- **Interessi legali** pro die, per anno solare su 365 giorni, con il saggio dell'anno: 2010 1%, 2011 1,5%, 2012 2,5%, 2013 2,5%, 2014 1%, 2015 0,5%, 2016 0,2%, 2017 0,1%, 2018 0,3%, 2019 0,8%, 2020 0,05%, 2021 0,01%, 2022 1,25%, 2023 5%, 2024 2,5%, 2025 2%, 2026 1,6% (oltre l'ultimo anno noto vale l'ultimo).
- **Tolleranza del confronto** sanzione/interessi attesi: **50 centesimi o 3%** (il maggiore).
- **Codici di ravvedimento** (costante unica `codici_ravvedimento.py`): sanzioni 8901, 8902, 8903, 8904, 8906, 8907, 8911, 8913, 8918, 8926, 8929; sanzioni sostituti dal 03/07/2023 (Ris. AdE 18/E del 28/04/2023): 8947 (1001, 1002, 1004, 1012, 1701, 1712, 1713), 8948 (1038, 1040), 8949 (1030, 1031), 8950-8951 (3802), 8952-8953 (3847, 3848); l'8906 vale solo per i versamenti storici. Interessi erario 1989-1994; interessi IMU/locali 1507-1512. Per ritenute e addizionali gli interessi **si cumulano al tributo** (280,00 → 280,31).
- **Ravvedimento atteso di un modello non pagato** (`ravvedimento_atteso_modello`): per ogni riga scaduta calcola sanzione per fascia e interessi legali fino ad oggi; le righe INPS/INAIL sono «da verificare» (sanzioni civili), mai stimate.
- Lo scadenzario è persistente (`scadenzario_tributi`, una riga per sezione+codice+periodo), riscritto in modo idempotente a ogni quietanza importata e dal giro dei 30 minuti.

### Registro versamenti e termini di recupero [C]
- `/tributi/versamenti`: per anno, codici dare/avere, deleghe, crediti, mesi mancanti; filtro origine (`posta`, `drive`, `caricato`, `altro`).
- `/tributi/termini`: «entro quando l'ente può ancora chiedere un tributo non trovato». Solo per stati `MANCANTE` e `F24_SENZA_QUIETANZA`. Legge la vista Postgres `verifica.tabulato_tributi_termini` tramite `gc_termini_recupero()` (ricalcolo in sottofondo, circa 5 secondi). Esiti `ANCORA_RECUPERABILE`, `TERMINE_SCADUTO`, `DA_VERIFICARE`; soglia di urgenza **120 giorni**. Senza data determinabile non dice mai «recuperabile». Termini **indicativi**, da confermare col commercialista.
- **Tributi non pagati → cartelle** (`tributi_riscossione`): per categoria (INPS, RITENUTE, ADD_REGIONALE, ADD_COMUNALE, IRAP, IRES, DIRITTO_CAMERALE, INAIL) e anno si cerca in avvisi e cartelle; per i contributi anche il mese. È una segnalazione, non una prova.

### Azioni dell'utente
Filtri anno, stato (tra cui «Aperto»), sezione, ricerca per codice o parola; apertura della quietanza (PDF), del modello F24, della fattura per le ritenute; apertura del fascicolo del tributo (dovuto → quietanze → avviso bonario → cartella → rateizzazione). Nessuna scrittura.

### Stati e valori
`PAGATO`, `PAGATO_IN_RITARDO`, `RAVVEDUTO`, `PAGATO_BANCA`, `COMPENSATO`, `DA_PAGARE`, `SCADUTO`, `ATTESO`, `CREDITO`, `SANZIONE`, `INTERESSI`, `SENZA_PROVA`, `NON_TORNA`, `PAGAMENTO_DA_VERIFICARE`, `NON_ANCORA_SCADUTO`, `STORICO_PAGATO`.

### Automatismi
Giro dei 30 minuti `f24_quietanze_banca` (motore `riconcilia_f24_banca`): scrive pagamenti sul modello e le relazioni. Scadenzario ricalcolato a ogni quietanza importata [C].

### Casi limite e regole nascoste
La quietanza è l'unica prova fiscale; la banca da sola è «manca la quietanza». Una quietanza di un atto (codice atto 9001) non paga la rata di un altro atto uguale. Il modello e la quietanza dello stesso tributo non sono due debiti.

### Numeri reali [D]
`scadenzario_tributi`: **957** righe: PUNTUALE 401, SCADENZA_NON_DETERMINATA 177, RAVVEDUTO 136, RITARDO_NON_RAVVEDUTO 107, RITARDO_DA_VERIFICARE 68, RAVVEDIMENTO_INSUFFICIENTE 49, DICHIARATO_770_SENZA_QUIETANZA 19 (anni 2003-2026). `ritenute_acconto`: 44. `cartelle_pagamento`: 27.

### Nel nuovo
**Presente in buona parte.** `p-tributi` (vista `tributi_dovuto_versato`, 1.133 righe al 12/11/2026 secondo `docs/PIANO_TRIBUTI.md`): dovuto (770, poi modello F24 «provvisorio»), pagato dalle quietanze, residuo, stato, calcolo 1040 con interessi legali (funzione `interessi_legali`), fascicolo (`tributi_fascicolo`), abbinamento cartelle. **Mancano** (per il piano stesso): scadenzario con esiti PUNTUALE/RAVVEDUTO/… e fasce di sanzione, giorni di ritardo, ravvedimento atteso, catena DM10→RC01 e altri codici (1001, addizionali), regola «pre 2020 tutto pagato», termini di recupero, registro versamenti per anno con mesi mancanti, ricorrenze apprese.

---

## 9. Scheda F24 (`/fiscale/f24/:id`)

File: `F24Scheda.jsx` (286 righe) + componenti `ConfermaAddebitoF24`, `CollegaQuietanzaF24`, `RettificaRegioneF24`, `LegendaRegole`. Backend: `routers/fiscal_control.py` (`/api/fiscal/f24-rows`), `routers/bank/riconciliazione_f24_banca.py`, `routers/f24/f24_riconciliazione.py`, `services/f24_controllo_incrociato.py`, `services/f24_proposte_quietanza.py`, `services/f24_payment_evidence.py`, `services/f24_canonico.py`.

### Scopo
Mostrare **un** F24 (modello del commercialista oppure quietanza) con le sue righe tributo, l'originale PDF apribile e il **riscontro con l'addebito in banca**. Sola lettura, tranne la conferma del titolare sull'addebito e il collegamento modello↔quietanza. [C]

### Dati e endpoint [C] (admin)
- `GET /api/fiscal/f24-rows?document_id=&limit=1000` (righe: sezione, codice, descrizione, periodo, debito, credito, protocollo, file, data pagamento, `evidence_state`, `registro_esito`, `registro_motivo`, `pdf_url`).
- `GET /api/f24/quietanze/{id}` (canale d'arrivo, se è una quietanza).
- `GET /api/f24-riconciliazione/quietanze-banca?anno=` (calcolo sul momento, sola lettura).
- `POST /api/f24-riconciliazione/quietanze-banca/{f24_id}/conferma` (admin).
- `GET /api/f24-riconciliazione/modello/{f24_id}/quietanze-candidate`, `POST .../conferma`, `POST .../revoca`.
- `GET /api/f24/{id}` + rettifica regione (componente `RettificaRegioneF24`).

### Logica passo per passo [C]
1. **Righe**: sono quelle del registro unico per l'id. Totali **solo su righe note**: una riga senza debito e senza credito leggibili ha importo ignoto, non vale zero, e il saldo si scrive «subtotale certo X + N righe ignote». `saldo = Σ debiti − Σ crediti`. «Compensato: saldo zero, nessun addebito atteso» se il saldo è 0 e nessuna riga è ignota.
2. **Tipo documento**: è quietanza se `evidence_state` comincia per `QUIETANZA`. Il titolo dice «Quietanza F24 del …» o «Modello F24 del …». **La quietanza positiva prova il pagamento fiscale; il modello da solo no.**
3. **Riscontro bancario** (`riscontri_quietanze_banca`): per ogni pagamento (quietanza o modello) cerca l'addebito F24 in banca (descrizione con `I24`, `F24` o `DELEGA UNIFICATA`):
   - **Finestra**: l'addebito deve cadere **entro 2 giorni lavorativi** dalla data del pagamento (per un modello, la data programmata: finestra bidirezionale, l'addebito può anche precederla).
   - **Importo**: esatto al centesimo = candidato esatto; entro **5,00 €** (500 centesimi) = candidato parziale. Gli addebiti già candidati esatti di un pagamento non sono proposti come parziali di un altro.
   - **DATA INCASSO**: la causale I24 riporta «DATA INCASSO gg/mm/aaaa»; se c'è e ≠ data del pagamento l'addebito è scartato (la banca dice che è un altro versamento).
   - **Livelli**: `CERTO` (un solo addebito esatto, unico per quel pagamento e, quando richiesto, con data incasso uguale); `PROBABILE` (più esatti, oppure esatto senza data incasso); `PARZIALE` (differenza ≤ 5 €, scelto o ambiguo); `NESSUN_MATCH`; `MOVIMENTO_ORFANO` (addebito senza quietanza).
   - **Soglie**: giorni lavorativi 2, copertura dell'estratto 5 giorni, soglia parziale 500 centesimi, tolleranza di aggancio 0 centesimi.
   - Ogni esito porta la **motivazione** a parole (importo, differenza, date, giorni lavorativi, DATA INCASSO).
4. **Gruppi del riscontro** mostrati nella scheda: `riscontrati`, `da_verificare`, `quietanze_senza_addebito`, `quietanze_senza_estratto`, `modelli_da_verificare`, `modelli_non_riscontrabili`, `addebiti_senza_quietanza`, `quietanze_incomplete`, `tributi_ripetuti`, `compensate_saldo_zero`; la scheda filtra le voci che toccano l'id. Una quietanza **compensata a saldo zero** non attende addebito.
5. **Controlli di catena** (`f24_controlli_catena`) aggiungono avvisi, per esempio `COMPENSAZIONE_SALDO_ZERO`.
6. **Alert generati dal giro dei 30 minuti**: `F24_QUIETANZA_SENZA_ADDEBITO`, `BNK_F24_SENZA_QUIETANZA`, `F24_TRIBUTO_VERSATO_DUE_VOLTE`; indizi `POSSIBILE_ERRORE_PERIODO_IMPUTAZIONE`, `POSSIBILE_ERRORE_CODICE_TRIBUTO` (tolleranza ±3,00 €).

### Azioni dell'utente
- **Apri originale** (quietanza o modello): PDF.
- **Conferma questo addebito** (visibile solo per livelli `PROBABILE` o `PARZIALE` con candidati): sceglie il movimento e un **motivo** da elenco chiuso (`causale_senza_data_incasso`, `unico_addebito_compatibile`, `verificato_cassetto_fiscale`, `verificato_home_banking`, `differenza_commissioni`, `altro` con testo ≥ 3 caratteri). Scrive **lo stesso pagamento del CERTO**: pagamento sul modello e relazione `confirmed` con `actor = titolare`, motivo e, per il PARZIALE, la differenza. Movimento non candidato → 409; motivo fuori elenco → 422.
- **Collega la quietanza trovata per tributo e periodo** (solo sui modelli): propone le quietanze che pagano righe del modello per stesso codice e periodo, **anche con importo diverso**, con le righe in comune, la differenza e le righe non trovate; il titolare sceglie e dà il motivo. Non prova la banca. Un legame automatico incompatibile si può **revocare** (anteprima predefinita, mai la quietanza).
- **Rettifica regione** (admin): corregge l'ente regionale di un modello (bozza in locale, anteprima e rilettura).
- Mostra altre righe (200 per volta).

### Stati e valori
Livelli: CERTO, PROBABILE, PARZIALE, NESSUN_MATCH, MOVIMENTO_ORFANO. Esiti del registro: `COPERTO`, `PROBABILE_MANCA_QUIETANZA`, `DA_PAGARE`, `DA_VERIFICARE`, `NON_TROVATO`, `IMPORTO_DIVERSO`. Stato modello: `da_pagare`, `pagato`, `eliminato`; stato pagamento: `PAGATO`, `PAGATO_QUIETANZA`, `DA_VERIFICARE_BANCA`. Stato quietanza: `PAGATO_QUIETANZA`, `QUIETANZA_COMPENSAZIONE_TOTALE`; associazione: `autonoma`, `associata`. Canale d'arrivo: posta, Drive, caricato.

### Automatismi
Giro dei 30 minuti `f24_quietanze_banca` e parte del giro di riconciliazione automatica (`riconciliazione_automatica`, fase `f24_banca`) e delle paghe (`paghe_riconciliazione`) [C]. Importazione F24 dalla posta (`drive_f24_email_import`, `email_f24`) e da Drive.

### Casi limite e regole nascoste
Validazione di un documento: se il saldo non quadra (`validazione.saldo_quadrato` falso) il documento resta fuori dai calcoli. Modelli annullati, stornati o in quarantena non contano. Tre versamenti con stessi importi su protocolli diversi sono tre versamenti.

### Numeri reali [D]
`f24_unificato`: **285** modelli: da_pagare 166 (nessuno stato banca) + 4 (`DA_VERIFICARE_BANCA`), pagato 114 (72 `PAGATO`, 42 `PAGATO_QUIETANZA`), eliminato 1. `quietanze_f24`: **696** (PAGATO_QUIETANZA 629: 526 autonome + 103 associate; compensazione totale 67). Quietanze per anno di pagamento: 2004-2015 poche (2-9), 2016 26, 2017 47, 2018 122, 2019 13, 2020 52, 2021 59, 2022 89, 2023 60, 2024 36, 2025 62, 2026 27, senza data 54. `f24_riconciliazione_alerts`: 374. `f24_email_attachments`: 152.

### Nel nuovo
**Parziale.** `p-f24`: elenco dei versamenti per anno con ricerca (codice tributo o protocollo), totale versato e saldo al centesimo (vista `f24_elenco`); un versamento entra solo se tributi a debito − crediti = saldo. Esistono i modelli letti (`f24_modelli`, `f24_modelli_righe`) e la calcolatrice `hrf24`. **Mancano**: la scheda singola (righe, originale, tipo modello/quietanza), il riscontro con l'addebito bancario a livelli (CERTO/PROBABILE/PARZIALE, finestra di 2 giorni lavorativi, soglia 5 €, DATA INCASSO), la conferma del titolare con motivo, il collegamento modello↔quietanza con proposta, la rettifica regione, gli alert (quietanza senza addebito, addebito senza quietanza, tributo versato due volte). Nel nuovo la banca riconosce l'F24 solo con la quietanza con stesso importo e data incasso (`docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md`, riga «F24 riconosciuto con importo e data della quietanza»).

---

## 10. Tributo per codice (`/fiscale/tributi/:codice`)

File: `TributoCodice.jsx` (302 righe) + `FascicoloVoce` (`components/fiscal/FascicoloTributo`), `FiltroAnnoVista`, `LegendaRegole`. Backend: `GET /api/f24/tributi?cerca=<codice>` e `GET /api/fiscale/incroci` (`services/incroci_fiscali.py`).

### Scopo
Un codice tributo, **anno per anno**: che cosa è stato pagato, con quale quietanza (l'importo versato è un pulsante che apre l'originale), che cosa resta. Per i codici con un dovuto certo altrove sotto c'è l'**incrocio**: IVA mensile 6001-6012 dalla LIPE; IRAP 3800 dalla dichiarazione (rigo IR26); IVA annuale 6099 dalla dichiarazione (rigo VX1). Sola lettura; filtro anno = quello globale (`?anno=tutti` per tutti). [C]

### Logica passo per passo [C]
1. Chiama `/api/f24/tributi` con codice (e anno) e mostra le voci con stato, dovuto, versato (quietanza), residuo, fascicolo (`FascicoloVoce`). Importi con `euroCentesimiOTrattino`: assente = «—».
2. **Incrocio** (`incroci`) — regole nell'ordine:
   - **la LIPE comanda**: entra solo un periodo con `quadratura_ok` e non sostituito; a credito il dovuto è 0; un periodo senza `VP14` letto è «non determinabile»;
   - **un versamento si conta una volta**: prima le quietanze (una per protocollo e saldo); i modelli del commercialista solo se hanno prova di pagamento e nessuna quietanza con righe li copre; un modello predisposto o un addebito solo compatibile non è un pagamento. Esclusi: modelli annullati, stornati, in quarantena, documenti con saldo non quadrato (finiscono in `guardia`);
   - **l'anno sta sulla riga** del tributo, mai sul documento (un F24 IVA di gennaio 2025 pagato a marzo resta di gennaio 2025);
   - **soglia 1,00 €**: sotto è `OK`; sopra `MANCANTE` (niente versato), `PARZIALE`, `ECCEDENTE` (versato oltre il dovuto: ravvedimento o periodo imputato male). Solo MANCANTE e PARZIALE aprono un alert;
   - **indizi** (non alert): `POSSIBILE_ERRORE_PERIODO_IMPUTAZIONE` e `POSSIBILE_COMPENSAZIONE_6099` (±3,00 €).
3. Alert dell'incrocio (`applica_alert`, idempotente via `alert_engine.genera_alert`): codici `ALERT_IVA_MENSILE`, `ALERT_IRAP`, `ALERT_IVA_ANNUALE`, `ALERT_54BIS`; un alert la cui condizione non vale più al giro successivo viene **chiuso** con il motivo. Include il confronto con le **comunicazioni di irregolarità (art. 54-bis)**: i codici 9001 (imposta), 9033/9034/9035 per la LIPE sono stati versati?
4. **Fascicolo del tributo** (`fascicolo_tributo`): la catena «dovuto → quietanze → avviso bonario (36-bis/54-bis) e suoi pagamenti → cartella o avviso di addebito → rateizzazione/rottamazione». Collegamenti per identificativo stampato (codice atto, numero cartella, che nel piano ha 17 cifre contro 20 del ruolo) o per categoria e anno del tributo. Codici F24 di un avviso bonario: 9001 (imposta/sanzioni/interessi; storici 8904, 8906, 8907, 1989); 9002 = interessi di rateazione (si pagano in più, non estinguono). Mappatura rottamazioni: 193/2016, 148/2017, 119/2018.

### Azioni dell'utente
Cambio anno; apertura della quietanza PDF (`ApriOriginale`); link alla **scheda F24** dell'importo; apertura del fascicolo. Nessuna scrittura.

### Stati e valori
Stato voce: come pagina 8. Stato incrocio: `OK`, `MANCANTE`, `PARZIALE`, `ECCEDENTE`, `NON_DETERMINABILE`.

### Automatismi
Il giro degli incroci (`esegui_incroci`) crea e chiude gli alert [C].

### Casi limite e regole nascoste
Il numero con 17 cifre dei piani di rateizzazione e quello a 20 cifre del ruolo non si aggancia da solo (migliorato il 27/10/2026 con il fascicolo). Il 770 documenta il dichiarato, mai il pagato.

### Numeri reali [D]
Dati come pagine 8-9.

### Nel nuovo
**Parziale.** Nel nuovo le righe del tributo sono dentro `p-tributi` (filtro per codice e anno, calcolo 1040), con link all'originale; l'incrocio LIPE↔F24 per l'IVA è in `p-iva` (colonna «F24 di versamento»), l'IRAP/6099 in «Credito». **Mancano** la pagina dedicata a un codice, l'incrocio IRAP 3800 e IVA annuale 6099 come confronto dichiarazione/versato con soglia 1 €, gli alert e gli indizi, la scheda F24 collegata.

---

## 11. Revisione dell'utile (`/contabilita/revisione-utile`)

File: `RevisioneUtile.jsx` (279 righe). Backend: `routers/accounting/revisione_utile.py` (251 righe) + `services/revisione_utile.py` (1.029 righe) + `routers/accounting/bilancio.py` (`_get_conto_economico_data`, `_get_stato_patrimoniale_data`) + `services/ammortamento_cespiti.py`.

### Scopo
Passare dall'utile del **controllo di gestione** (corrispettivi − fatture − personale) a un **risultato rivisto prima delle imposte**, con le rettifiche di fine esercizio, e confrontarlo voce per voce col **bilancio XBRL del commercialista**. Sola lettura sui dati contabili [C].

### Dati letti / scritti
- Letti [C]: conto economico e stato patrimoniale gestionali, `invoices` (±1 anno attorno all'esercizio), `cespiti`, `cedolini` e `tfr_accantonamenti`, `bilanci_commercialista`.
- Scritti [C]: solo `bilanci_commercialista` (import del file XBRL).
- Endpoint [C]: `GET /api/bilancio/revisione/{anno}`, `POST /api/bilancio/revisione/xbrl/file` (da computer, ≤ 10 MB), `POST /api/bilancio/revisione/xbrl/drive` (`drive_file_id` di file o cartella, `dal` per riprendere).

### Logica passo per passo [C]
1. **Utile gestionale** = `utile_perdita` del conto economico gestionale (ricavi − costi); segnala `incompleto` se personale o vendite sono da verificare.
2. **Rettifiche di fine esercizio** (ciascuna con fonte e certezza):
   - **Ratei e risconti dai periodi delle righe XML** (`DataInizioPeriodo`/`DataFinePeriodo`): per giorni di competenza. Fattura dell'anno con periodo nell'anno dopo → risconto attivo (meno costi); fattura dell'anno con periodo nell'anno prima → costo dell'esercizio precedente; fattura di un altro anno con periodo nell'anno → rateo/risconto iniziale (più costi). `risconti attivi finali` = parte futura al 31/12 (anche di fatture degli anni precedenti). Le note di credito invertono il segno. Righe senza periodo valido non spostano nulla. Certezza: documentata.
   - **Storno cespiti** (beni strumentali): il controllo di gestione conta tutta la fattura come costo; il bilancio la capitalizza. Si toglie al massimo l'**imponibile** davvero contato (righe a listino, sconti, fatture a zero non generano utile); gli **acconti** dedotti in righe negative sono costo del loro anno; le fatture **stornate per intero** da note di credito non hanno acquistato nulla e i loro cespiti sono fuori. Certezza: documentata se lo storno è completo, altrimenti «da verificare».
   - **Ammortamenti**: quota già registrata nel piano prevale su quella calcolata; senza data di entrata in funzione la quota non è calcolabile (`da_verificare`).
   - **Variazione rimanenze** = rimanenze iniziali − finali, **solo da inventario dichiarato** nei bilanci del commercialista (anno e precedente, o comparativo). Certezza «dichiarata» o «mancante».
   - **TFR dell'esercizio**: accantonamento dalle buste e dal progressivo; incompleto se manca la quota di qualche dipendente.
3. **Risultato rivisto ante imposte** = utile gestionale + Σ effetti delle rettifiche. Se manca anche una sola rettifica, il valore pieno è `None`; resta visibile il «parziale» (somma delle rettifiche note) e l'elenco `mancanti`. `completo` solo con base gestionale non incompleta **e** tutte le 5 rettifiche note.
4. **Confronto col commercialista** (13 righe): ricavi (A1), altri ricavi (A5, il gestionale non li rileva), acquisti B6+B7+B8 (gestionale rettificato = costi netti + effetto ratei − storno cespiti), acquisti + oneri diversi (B14), salari e oneri sociali (lordo + contributi documentati), TFR (B9c), ammortamenti (B10), variazione rimanenze (B11), oneri finanziari (C, non rilevati), risultato ante imposte, disponibilità liquide al 31/12, fondo TFR, ratei e risconti attivi.
   - **Esito** per riga: `coerente` se `|differenza| ≤ max(1.000 €, 2% del valore del commercialista)`; `scostamento` altrimenti; `non_confrontabile` se manca un lato. La differenza percentuale usa il valore assoluto del commercialista (o 1 se 0).
5. **Carico fiscale**: imposte del commercialista, aliquota effettiva = imposte / ante imposte (solo se ante > 0), IRES ordinaria **24%** come riferimento, costi indeducibili IRES già classificati nelle fatture dell'anno (`imponibile_indeducibile_ires`), IRES teorica = 24% × max(ante, 0). L'IRAP non si stima.
6. **Rilievi del revisore** (ordinati alta → media → bassa → info): bilancio mancante (alta); versioni di bilancio discordanti (alta); controllo di gestione incompleto (media); ogni riga in scostamento (alta se «ricavi» o «risultato ante imposte», altrimenti media); **risconti non rilevati** (rilievo medio se i risconti attivi delle fatture ≥ **500 €** e il commercialista ne ha 0); competenza righe (bassa, effetto ≥ 500 €); cespiti senza ammortamento (media); **cespiti sopravvalutati** (alta: valore cespiti oltre l'imponibile della fattura); acconti da verificare (media); cespiti su fatture stornate (alta); cespiti nel costo (bassa); TFR incompleto (media); carico fiscale elevato (media, aliquota effettiva > **40%**); rettifiche mancanti (info).
7. **Import XBRL** (`leggi_bilancio_xbrl`): legge le voci CE/SP (tassonomia itcc-ci 2018-11-04) per esercizio dal **contesto** di ogni fatto (non dal nome file); accetta anche file firmati `.p7m` (sbusta la firma). L'identità deve essere **solo** la partita IVA dell'azienda (altrimenti 422: «appartiene a …»). Salva con SHA-256 e ID Drive; lo stesso file due volte non crea nulla. Se il file viene dal computer, **prima** l'originale va su Drive (senza originale salvato nessuna voce entra). Da una **cartella** Drive importa tutti i bilanci XBRL e riprende con `dal` («Continua con gli altri file»); scarta i non bilanci e segnala i non scaricati da riprovare.

### Azioni dell'utente
- Cambio anno (globale).
- **Importa da Drive** (link o ID di file o cartella) e **Continua con gli altri file**.
- **Carica dal computer** (`.xbrl`, `.xml`, `.p7m`).
- Lettura delle tabelle: rilievi, rettifiche, confronto, carico fiscale, righe di ratei e risconti (prime 15), cespiti da sistemare.

### Stati e valori
Gravità: alta, media, bassa, info. Esito riga: coerente, scostamento, non_confrontabile. Certezza rettifica: documentata, dichiarata, da_verificare, incompleta, mancante.

### Automatismi
Nessuno [C].

### Casi limite e regole nascoste
Un importo non ricavabile da un documento è `None`, mai zero. Le rettifiche prese dal bilancio del commercialista (rimanenze, imposte) sono **dichiarazioni**, non verifiche. Il file importato serve da riferimento ma non altera nessun dato contabile.

### Numeri reali [D]
`bilanci_commercialista`: **0** righe (nessun bilancio importato nel vecchio DB, quindi il confronto era sempre «Bilancio non importato»). `cespiti`: 20. `cedolini`: 2.070. `tfr_accantonamenti`: 150. `prospetti_contabili`: 103.

### Nel nuovo
**Mancante.** Nel nuovo esistono `p-bilancio`, `p-finanziaria`, `p-controllomese` e `p-hrtfr` (TFR), ma non il prospetto di revisione, le rettifiche (ratei/risconti per periodo di riga, storno cespiti, ammortamenti, rimanenze), né l'import XBRL del bilancio. Il nuovo ha le righe fattura con periodo (`righe acquisti`) e il registro cespiti da cui ricostruire.

---

## 12. Tributi e cartelle (`/tributi-cartelle`)

File: `TributiCartelle.jsx` (222 righe; l'export predefinito è `TributiRegistro.jsx`, 88 righe) + `TributiPositions.jsx`, `CatalogoCodiciTributo`, `ProgressivoIva`, `TaxRecordFields`, `lib/tributiPositions.js`, `lib/minisitoTributi.js`, `lib/minisitoFullsite.js`. Backend: `routers/documenti.py` (`/api/documenti/tributi/registro`, `/minisito-tributi/...`), `services/tributi_html_import.py`, `services/minisito_connected.py`, `services/minisito_erp_connections.py`, `services/minisito_evidence_preview.py`.

### Scopo
Il «minisito» dei tributi: una fotografia documentale (preparata a mano dal titolare in HTML) di **atteso e versato per codice, anno e mese**, piani INPS, cartelle e sgravi, atti e dilazioni, con rimando alle **fonti** (PDF verificati) e ai collegamenti nel gestionale. Le schede sostituiscono «Piano tributi», «Tributi», «Dilazioni INPS», «Confronto fonti», ecc. [C]

### Dati e endpoint [C] (admin)
- `GET /api/documenti/tributi/registro` → `registry_data` (da `tributi_importazioni_html` e `tributi_fonti_html`): righe, pagamenti, fonti, `acts`, `inps_monthly_allocations`, `vat_ledger`, `review_cases`, `enforcement_cases`, `inps_payment_details`, `html_imports`, `html_source_comparisons`. Risposta con `Cache-Control: private, no-store`; 404 se non c'è, 409 se «registro non integro».
- `GET /api/documenti/minisito-tributi/connected` (archivio collegato attivo) e `.../connected/{versione}/{tipo}` (`site` o dati, compressi gzip, verificati con hash).
- `POST /api/documenti/minisito-tributi/preview` (confronto di sole impronte, nessun import, nessun upload).

### Schede [C]
`plan` («Tributi per mese»), `inps` («Rate INPS»), `vat` («Progressivo IVA»), `review` («Controlli»), `case` («Cartelle e sgravi»), `acts` («Atti e dilazioni»), `sources` («Documenti»), `timing` («Scadenze e ritardi»).

### Logica passo per passo (`buildTaxPositions`, lato browser) [C]
Per ogni riga del registro (codice, anno, periodo `M01…M12` oppure `A` annuale) classifica i pagamenti collegati:
1. Un pagamento è **certo** solo se: codice e periodo coincidono (da e a), stessa regione/ente se richiesto, sezione unica, non legato a atto o piano, non fallito, con protocollo e importi interi, con **almeno una ricevuta** con SHA-256 valido e non classificata come «modello» (`F24_MODEL`), **posseduto da una sola riga** e con identità di pagamento unica.
2. `comparabile` solo se l'atteso è noto, non c'è credito, non c'è ambito speciale (recuperi, allocazioni INPS, IVA senza F24), non ci sono pagamenti incerti, non ci sono discordanze (revisioni, problemi, credito da verificare), non ci sono più posizioni, e `pagato` coincide con la somma delle quietanze.
3. **Stati**: `future` (periodo dopo la fotografia), `credit` (credito: origine e utilizzo da confrontare), `paid_origin_pending` (pagato da quietanza, origine da ricostruire), `unknown` (dovuto da documentare), `zero`, `covered` (differenza 0 con quietanze), `excess` (versato maggiore), `shortfall` («Copertura parziale» o «Quietanza da reperire»), `review` («Attribuzione da verificare»).
4. La pagina distingue «importo non documentato» da «importo zero» e dichiara: «Una copia mancante non prova un mancato pagamento».
5. Il **minisito** completo è mostrato in un iframe a sandbox con un protocollo di messaggi (canale + token), che apre prove, originali Drive (con verifica SHA-256 e `X-Originale-Fonte: drive`) e collegamenti ERP. Il pulsante «Confronta» confronta fonti e registri ERP (documenti confrontati, fonti univoche, con più registrazioni, da reperire; scritture finanziarie eseguite = 0).
6. Le revisioni dell'utente (`revision-log`) si salvano come **proposte**: «importi e stati ufficiali restano invariati».

### Azioni dell'utente
Scelta scheda; filtro anno e codice; «Dettagli e prove» su una riga; ricerca testuale (sezioni generiche, 30 voci per pagina); **Aggiorna**; apertura dell'originale verificato; esportazione JSON delle proposte di revisione; «Cerca collegamenti ERP»; «Torna al progressivo IVA».

### Automatismi
Nessuno: i dati sono una fotografia caricata (import HTML di `tributi_fonti_html`) [C].

### Numeri reali [D]
`tributi_fonti_html`: **2.072** righe. `minisito_tributi_snapshot`: 67 righe (26 `data`, 24 `site`, 15 `catalog`, 2 senza tipo). `ader_position_snapshots`: 102. `inps_collection_transcriptions`: 29. `inps_f24_transcriptions`: 14.

### Nel nuovo
**Parziale, con scelta diversa.** Il nuovo non porta l'iframe del minisito; ha pagine native: `p-tributi` (dovuto/versato/stato per codice e periodo, fascicolo), `p-cartelle` («Avvisi e cartelle»: viste riscossione, atti, tributi locali; rate e rottamazioni dai PDF; `riscossione_elenco`, `atti_riscossione`), `p-inps` (versato per anno, dilazioni, diffide, tutte le comunicazioni), `p-770`, `p-iva` (credito). **Mancano**: la logica di certezza del pagamento (6 condizioni su ricevuta e identità), gli stati `covered/excess/shortfall/paid_origin_pending`, il «Progressivo IVA» come scheda, il confronto con i registri ERP, le proposte di revisione esportabili.

---

## 13. Ritenute (`/situazione-fiscale/ritenute`)

File: `Ritenute.jsx` (447 righe), incorporata anche come scheda in «Situazione fiscale». Backend: `routers/ritenute.py` (1.620 righe), `services/scadenzario_tributi.py` (interessi), `services/fiscal_deadlines.py`, `services/alert_engine.py`, `services/telegram_notifications.py`.

### Scopo
Le **ritenute d'acconto** delle parcelle dei professionisti (fatture con `DatiRitenuta` RT01 persone fisiche, RT02 persone giuridiche): per ciascuna il **periodo del 1040**, la scadenza, l'F24 o la quietanza che la versa e lo stato (puntuale, ravveduta, in ritardo). [C]

### Dati letti / scritti
- Letti [C]: `invoices` (XML con `DatiRitenuta`), F24 e quietanze (righe codice 1040), `alerts`.
- Scritti [C]: `ritenute_acconto` (una riga per fattura, id = fattura), `alerts` (codice `RITENUTA_DA_VERSARE`, un avviso per parcella), `sistema_stato` (chiave `ritenute_ricalcolo_confermato`, `ritenute_fatture_allineate_v1`).
- Endpoint [C]: `GET /api/ritenute?anno=`, `GET /ricalcolo/anteprima`, `POST /ricalcolo/applica` (`{impronta}`), `POST /{id}/conferma-pagamento`, `POST /scan?anno=`, `GET /codici-ravvedimento`, `GET /verifica-caso-1040`.

### Logica passo per passo [C]
1. **Estrazione** (`upsert_ritenuta_da_fattura`, all'import di ogni fattura): dal XML (corpo `xml_body_index`) legge tipo (RT01/RT02), aliquota, importo, causale; salva importo in centesimi. Una parcella senza data fattura valida o senza ritenuta non produce riga.
2. **Periodo = mese del PAGAMENTO della parcella** (decisione del titolare 02/10/2026, art. 25 DPR 600/1973: la ritenuta nasce «all'atto del pagamento»). Una parcella di marzo pagata ad aprile va nel 1040 di aprile, versato entro il 16 maggio. La data viene da `data_pagamento_fattura` (vale solo se la fattura è pagata secondo l'unico giudice `e_pagata`; un `data_pagamento` rimasto su una fattura riaperta non conta). **Finché la fattura non è pagata il periodo è vuoto** («in attesa del pagamento»): non si usa mai il mese della fattura.
3. **Scadenza** = `monthly_deadline` del mese di pagamento: 16 del mese dopo (agosto → 20; weekend/festivi → primo lavorativo). Campi: `scadenza`, `scadenza_nominale`, `scadenza_legale`, motivi.
4. **Fonte del periodo**: `mese_del_pagamento`, `in_attesa_pagamento`, `pagata_senza_data`, `confermato_titolare`.
5. **Riconciliazione** (`_riconcilia_ritenuta`): gruppo = ritenute dello stesso periodo.
   - *Senza periodo*: **nessun F24 è collegato**. Si cercano le **quietanze 1040 compatibili** come proposte (finestra: dal mese prima della fattura a 12 mesi dopo; importo uguale o maggiore (1040 cumulativo); posto residuo dopo le ritenute già versate; P.IVA del percipiente uguale se la quietanza la riporta; se esistono righe uguali al centesimo si propongono solo quelle). Stato `da_confermare_titolare`, altrimenti `in_attesa_pagamento`.
   - *Con periodo*: cerca righe 1040 negli F24 e nelle quietanze con anno/mese uguali. Associazione **singola** (importo uguale al centesimo, se nessun'altra ritenuta del periodo ha lo stesso importo) o **aggregata** (somma delle ritenute del periodo = riga 1040: il commercialista le raggruppa, per esempio 210 + 490 per tre parcelle). Una riga senza periodo vale solo per un importo individuale univoco.
   - **Copre** (`_versato_copre`): versato = richiesto al centesimo; oppure ravveduto e l'eccedenza è solo gli **interessi legali** dalla scadenza al versamento (tolleranza 50 centesimi o 3%), Ris. AdE 18/E 28/04/2023 (280,00 → 280,31). Mai un importo «vicino».
   - Più candidati con lo stesso punteggio → `da_verificare_associazione_f24` con l'elenco.
   - Nessuna riga uguale: prende la quietanza 1040 del periodo che copre **almeno** le ritenute del periodo (cumulativa o ravveduta) e segna `fatture_non_tornano` («il 1040 pagato vale, le fatture in archivio non tornano», AGENT_RULES §11). Una riga minore non copre mai.
   - La **conferma del titolare** (`pagamento_confermato_titolare`) vincola il calcolo finché è compatibile.
6. **Stato** (dopo l'associazione): `da_pagare` → «SCADUTA da versare» se oggi > scadenza (`scaduta_da_versare`); `f24_associato_da_pagare` (F24 trovato, nessuna prova di versamento: banca da verificare); con versamento documentato: data ≤ scadenza → `pagata_puntuale`; data > scadenza e codici di ravvedimento (8906, 8948, 1989; dal 2023 anche 8947-8953 per codice) → `pagata_con_ravvedimento`; altrimenti `pagata_in_ritardo_senza_ravvedimento`. `stato_obbligazione`: `APERTA` / `VERSATA`. Stato banca: `VERIFICATA` / `NON_VERIFICATA` (l'addebito prova l'intero modello, non la singola ritenuta).
7. **Avvisi** (`sincronizza_avviso_ritenuta`): un avviso per parcella, tenuto allineato. Aperta: testo con periodo e scadenza («da versare entro il …»; «Scadenza superata: quietanza del 1040 non trovata»; «Più quietanze compatibili»; «indica quando l'hai pagata»; candidati). Versata: l'avviso si chiude (`f24_1040_versato`). Telegram solo per parcelle recenti (**≤ 45 giorni**); un avviso chiuso o ignorato non rinasce. Alla prima scoperta del versamento un messaggio «Ritenuta pagata» (una sola volta, `avviso_versamento_at`).
8. **Elenco** (`GET /api/ritenute`): calcolo su tutte le ritenute (la copertura del 1040 è del periodo di pagamento, anche tra anni diversi); l'anno filtra per **data fattura**; ordine per scadenza decrescente; `da_pagare` scivola in `scaduta_da_versare`; conta per stato; totale importo.
9. **Ricalcolo con anteprima** (regola del titolare: anteprima e OK prima di scrivere): `anteprima` fa lo stesso calcolo in memoria e dice: passano a versata, restano da confermare (con candidati), in attesa pagamento, da verificare, cambiano periodo, cambiano prova (già versate che cambiano quietanza o data), fatture non tornano, avvisi da chiudere/creare/aggiornare; restituisce una **impronta SHA-256** di tutto ciò che verrebbe scritto. `applica` richiede l'impronta: se i dati sono cambiati → 409 con la nuova impronta. Dopo la prima applicazione il ricalcolo resta attivo (`ritenute_ricalcolo_confermato`, con autore, data, storico applicazioni). `scan` è bloccato (409) finché il ricalcolo non è applicato.

### Azioni dell'utente
- **Aggiorna vista**; filtro **Stato**; riquadri per stato (conteggi).
- **Anteprima ricalcolo** e **Applica** (impronta).
- **Confermo** su una quietanza candidata: chiede la data del pagamento (gg/mm/aaaa, facoltativa; deve cadere nel mese del periodo); scrive la dichiarazione del titolare con autore, data, natura `dichiarazione_del_titolare`, ricalcola **solo quella ritenuta** (se il ricalcolo generale non è ancora attivo). La fattura **non** diventa pagata: la ritenuta riceve periodo e scadenza. Quietanza non più compatibile → 409.
- Link «Apri F24», «Apri banca/Prima Nota», «Apri Tributi (cerca 1040)».

### Stati e valori
`da_pagare`, `scaduta_da_versare`, `f24_associato_da_pagare`, `da_verificare_associazione_f24`, `pagata_puntuale`, `pagata_con_ravvedimento`, `pagata_in_ritardo_senza_ravvedimento`, `in_attesa_pagamento`, `da_confermare_titolare`. Tipo ritenuta: RT01 «Ritenuta persone fisiche», RT02 «persone giuridiche». Associazione: singola, aggregata, cumulativa, confermata_titolare.

### Automatismi
All'import di ogni fattura la ritenuta si aggiorna (`aggiorna_ritenuta_dopo_import`); «una volta sola» l'allineamento `ritenute_fatture_allineate_v1`; riconciliazione ritenute esistenti (`riconcilia_ritenute_esistenti`) nei giri fiscali. Ravvedimento: sanzione ridotta e interessi nello stesso F24 (0,083%/giorno fino a 14 giorni, 1,25% entro 30, 1,39% entro 90, 3,125% entro 1 anno, come testo informativo) [C].

### Casi limite e regole nascoste
«Nel dubbio non si scrive» (§11). Il 1040 pagato è pagato anche se le fatture non tornano. Una ritenuta di una parcella non pagata non genera mai un debito F24.

### Numeri reali [D]
`ritenute_acconto`: **44** righe (tutte RT01), per anno fattura: 2019 2, 2021 3, 2022 3, 2023 7, 2024 10, 2025 10, 2026 9. Stati: pagata puntuale 5 (1.861,38 €), con ravvedimento 2 (494,00 €), scaduta da versare 5 (1.846,00 €), F24 associato da pagare 4 (950,00 €), da pagare 1 (210,00 €), in attesa pagamento 4 (920,00 €), **23 senza stato calcolato** (periodo «in attesa pagamento», 6.423,32 €).

### Nel nuovo
**Presente in sola lettura, più semplice.** `p-ritenute` (viste `ritenute_mese` e `ritenute_fatture`): per mese del pagamento: numero fatture, ritenute, versato F24 1040, differenza, scadenza, esito (`Versato, torna`, `Versato con ravvedimento`, `Versato, importo diverso`, `Da versare`, `Da versare, scaduto`), elenco fatture con ritenuta, pagata il. **Mancano**: stato per ritenuta (puntuale/ravveduta/in ritardo senza ravvedimento), candidati di quietanze da confermare con la data del pagamento, ricalcolo con anteprima e impronta, avvisi e Telegram, riga F24 e quietanza per ritenuta, «fatture non tornano», associazione aggregata/singola.

---

## 14. Scheda busta paga (`/personale/cedolini/:id`)

File: `CedolinoScheda.jsx` (304 righe). Backend: `routers/cedolini_scheda.py` (25 righe, admin), `services/cedolino_scheda.py` (186), `services/cedolini_versioni.py`, `services/cedolini_stampe_controllo.py`, `constants/stati_netto.py`, `routers/prima_nota_module` (`PATCH /api/prima-nota-salari/cedolini/{id}/stampa-di-controllo`).

### Scopo
Una busta con il suo **netto** e da dove viene (cella del PDF o Libro Unico), il canale d'arrivo, le **versioni** della stessa busta e la decisione del motore unico; più il pulsante del titolare «associa stampa di controllo». [C]

### Dati letti / scritti
- Letti [C]: `cedolini` (ERP; se manca l'id, archivio HR), `dipendenti`, `prima_nota_salari`.
- Scritti [C]: soltanto con «associa/annulla stampa di controllo» (campi di associazione + storico su `cedolini`, riga in `prima_nota_salari`, archivio HR).
- Endpoint [C]: `GET /api/cedolini/{id}` (404 se non c'è); `PATCH /api/prima-nota-salari/cedolini/{id}/stampa-di-controllo` `{associa, motivo, sha256, dry_run}`; originale via `/api/originale/cedolino/{id}`.

### Logica passo per passo [C]
1. **Chiave busta** = (codice fiscale, anno, mese, tipo, rapporto, componente). Tipo: `mensile`, `tredicesima`, `quattordicesima` (e nei dati anche `tfr`, `sospensione`, `solo_trattenute`). Un'«autonomia documentale confermata» tiene separate parti dello stesso mese.
2. **Netto**: `netto_mese` poi `netto`. Regola della pagina: un importo che il server non ha è **«Dato non disponibile», mai zero**. `netto_fonte`: `cella` (cella graficamente associata a «TOTALE NETTO», «NETTO DEL MESE», «NETTO IN BUSTA»), `non_letto_da_lul` (Libro Unico senza cella) o altro. Il netto **non** si ricava mai da competenze − trattenute (è solo un controllo) né dal nome del file.
3. **Stato del netto** (`stato_netto`): `NETTO_VERIFICATO_DA_CEDOLINO` (l'unico che alimenta Salari e bonifici), `NETTO_NON_PRESENTE_O_NON_LEGGIBILE` (cella vuota → nullo), `MULTIPLE_NETS_DA_VERIFICARE`, `ERRORE_PARSER`.
4. **Versioni dello stesso periodo** (`righe_della_busta`, `decidi`):
   - una sola riga → `unica`;
   - stesso netto → `stesso_netto` (copie: se ne occupa `doppioni_archivio`);
   - netti diversi: se esistono **definitive** (non stampe di controllo) la definitiva batte la stampa; se restano netti diversi → `da_decidere` («senza prova di sostituzione: decide il titolare; il numero Variante non prova una rettifica»); altrimenti vince la riga con il punteggio migliore (`vincitore`), le altre sono perdenti.
   - **Stampa di controllo**: la bozza del consulente (Zucchetti «Elaborazione Versione … di controllo»), riconosciuta **dal testo** del PDF (regex), mai dal nome del file. Senza testo non è una bozza provata.
   - **Variante N**: etichetta letta dal testo; **non** prova una rettifica.
   - Una riga **intoccabile** (non si sostituisce): pagata, o con riga di Prima Nota salari pagata; una stampa associata e superata dalla definitiva si unisce.
5. **Stampa di controllo associata** (decisione 20/11/2026): una stampa di controllo **non crea lo stipendio da pagare**. Se il consulente non manda la definitiva, il titolare può farla valere come **busta provvisoria** in partitario HR e Prima Nota salari; quando arriva la definitiva (stesso dipendente/periodo/netto), la supera da sola (`definitiva_che_supera`: non stampa, attiva, netto verificato, non copia, non in attesa di scelta). Non si può annullare se c'è un pagamento collegato. Non si può associare dalla copia HR.
6. **Pulizia delle stampe** (`cedolini_stampe_controllo`): regola del 27/09/2026: se esiste la definitiva identica (CF, periodo, netto), la stampa va nel Cestino (o in `DOPPIONI` se Drive nega); a gruppi di 25 per giro; senza definitiva la stampa resta.
7. **Badge**: «Sostituita da un'altra versione» (status `sostituito`), «Stampa di controllo», «Vale come busta provvisoria», «Rettificata», «Da decidere», «Pagata» / «Non risulta pagata».

### Azioni dell'utente
- **Apri originale** (PDF) della busta e di ogni versione.
- **Associa stampa di controllo / Annulla associazione**: motivo **obbligatorio**; prima l'**anteprima** (`dry_run`: effetti elencati: righe nuove o esistenti di Prima Nota salari con importo, identità ambigue da verificare, stato archivio HR), poi **Conferma**. L'impronta SHA-256 del documento impedisce di confermare su un documento cambiato.
- **Completa i passi rimasti**: se l'associazione è registrata ma un passo (archivio HR o Prima Nota salari) non è riuscito, ripete la stessa scelta.
- Storico delle associazioni e storico del netto (da → a).

### Stati e valori
Esiti versioni: `vincitore`, `da_decidere`, `stesso_netto`, `unica`. Stati busta: `status` nullo/`attivo`, `sostituito`, `archiviata`, `deleted`. Canale: `drive`, `caricato`. Eventi storico associazione: `associa`, `revoca`, `supera_associazione`.

### Automatismi
Archivio versioni (`cedolini_versioni`, lotti da 50, chiave stato `cedolini_versioni`): applica le decisioni, ricalcola i marcatori. Smistatore Drive: legge le buste dal PDF e pulisce le stampe di controllo. Prima Nota salari si allinea (`salari_sync`).

### Casi limite e regole nascoste
Il netto si legge solo dalla cella: «cella vuota → valore nullo, mai zero». Una busta può avere più righe con netto diverso senza segno per scegliere → decide il titolare. Il PDF non viaggia nella scheda: si apre a parte.

### Numeri reali [D]
`cedolini`: **2.070** righe. Per tipo e canale: mensili da Drive 1.580, da upload 122; quattordicesime 129+2; tredicesime 111+7; TFR 37+13; sospensioni 16; solo trattenute 10; **sostituiti 34**; archiviati 2. Canale `drive` quasi totale. Pagati: 70 mensili Drive + 12 caricati (e pochi altri). Con `varianti_da_decidere` valorizzato: circa 111 righe (73 mensili Drive, 14 tredicesime, 15 TFR, ecc.). `prospetti_contabili`: 103; `tfr_accantonamenti`: 150; `dipendenti`: 54.

### Nel nuovo
**Parziale.** `p-cedolini` («Paghe (netti)»): tabella dipendenti × mesi con il netto (importo che apre il cedolino), chip «manca», «fine contratto», «fuori»; eventi del rapporto (`rapporto_eventi`); `hrtfr`, `fascpaghe`, `hrmens` per altre viste. Il nuovo ha anche l'abbinamento `abbina_cedolini_pagamenti` (livelli esatto, somma, finanziamento, lontano). **Mancano**: la scheda singola della busta (periodo, tipo, canale, fonte del netto, variante), il confronto fra versioni con l'esito `vincitore`/`da_decidere`, la stampa di controllo come busta provvisoria (associa/annulla con anteprima e motivo), la pulizia delle stampe quando arriva la definitiva, lo stato del netto a quattro valori come etichetta in pagina.

---

## 15. Fascicoli di riscossione, dilazioni e rateizzazioni (collegati)

Le schede sono dentro «Situazione fiscale» (`FascicoloRiscossione.jsx`, 87 righe; `DilazioniPagate.jsx`, 92 righe; scheda `ader`, scheda `riscossione`) e alimentano «Scadenze» (pagina 3).

### Fascicolo di riscossione (`GET /api/f24/tributi/fascicolo`, cache 300 s) [C]
Panoramica di **avvisi bonari, rateizzazioni e rottamazioni** con cartelle e tributi (`fascicolo_tributo.panoramica`): per ogni posizione la catena dovuto → quietanze → avviso bonario → cartella → piano. Dettaglio di un tributo: `/tributi/fascicolo/voce?chiave=`. Regola del 27/10/2026: un tributo non va guardato solo contro le cartelle. Collegamenti per identificativo stampato o per categoria e anno; sola lettura.

### Cartelle di pagamento (`cartelle_pagamento.py`) [C][D]
La cartella è un fatto autorevole e crea subito l'attesa «da pagare» (`CARTELLA_DA_PAGARE`, owner `fiscale`). La soddisfa solo una **ricevuta di pagamento con lo stesso IUV e lo stesso importo al centesimo**; stesso IUV e importo diverso → `DA_VERIFICARE`. **Termine = 60 giorni dalla notifica**; la data di notifica non sta nel PDF: finché il titolare non la dice, la scadenza resta vuota (mai inventata). Ogni riga di ruolo porta numero del verbale e targa: il verbale si aggancia solo se è uno e la targa coincide; altrimenti candidati. Numero cartella «CARTELLA DI PAGAMENTO N. xxx xxxx xxxxxxxx xx/xxx»; codice avviso pagoPA 18 cifre «1800…». L'originale si conserva una volta per SHA-256. Dati: 27 cartelle; `cartelle_notifiche_pec`: 33.

### Dilazione INPS (`dilazioni_inps.py`) [C][D]
La PEC INPS (`inpscomunica@postacert.inps.gov.it`, oggetto «Sede INPS 5100, matricola …, Dilazione amministrativa») porta nell'`Allegato.zip` la lettera di accoglimento con il piano: numero rata, quota capitale, interessi, totale, scadenza, e le coordinate F24 (sede, causale `RC01`, matricola, periodo da/a). Il piano **crea le attese**, una per rata. La soddisfa la quietanza F24 con stessa sede, causale, matricola e periodo **e** importo della rata al centesimo, versata dopo la domanda. Rate di pari importo si abbinano in ordine di scadenza, un pagamento per rata; **niente si abbina per solo importo**. Stati rata: `PAGATA`, `DA_PAGARE`, `SCADUTA_NON_PAGATA`, e «versamento di importo diverso» (rata aperta con il versamento accanto). Alert `DILAZIONE_INPS_RATA_NON_PAGATA`. Dati: **6 piani** (4 in corso, 2 saldati), **7 istanze** (6 accolte, 1 presentata da verificare). In `/api/fiscal/dilazioni-inps` le istanze sono unite al piano per `dilazione_id`; un accoglimento senza la domanda è `PIANO_SENZA_ISTANZA` («istanza originale non trovata», la domanda non si ricostruisce).

### Rate AdeR e rottamazioni (`tax_rate_plans`, `tax_rate_installments`, `tax_payments`) [C][D]
Piano con numero di riferimento, rate (`number`, `due_date`, `amount_cents`), quadratura (flag per voce: se un valore è `false` o `requires_review` il piano è «da verificare»), pagamento collegato con `documentary_evidence`. Rata `PAID_DOCUMENTED` solo con prova e importo ≥ rata. Dati: 8 piani (4 da rivedere), **210 rate** (204 attese, 6 pagate con prova), 12 pagamenti, 16 allocazioni, `tax_collection_claims` 58, `tax_collection_events` 30. Importazione degli snapshot del portale (`/ader-snapshots/import|dry-run`): 102 fotografie.

### Dilazioni pagate (`GET /api/fiscal/dilazioni-pagate`; `dilazioni_pagate.py`) [C][D]
**Pagamenti rateali dichiarati**: ogni riga con data, importo in centesimi (1…9.007.199.254.740.991), anno di riferimento (1900-2100), ente e causale **originali**, linea di origine; senza ricostruire un secondo registro. Base = `EXPLICIT_USER_CONFIRMATION` (conferma esplicita dell'utente, con autore e fonte). `dilazioni_pagamenti_dichiarati`: **22** righe.

### Cartelle senza piano e alert [C]
In «Scadenze»: cartella aperta senza piano di rateizzazione nei documenti → segnalazione «manca il piano… nessuna rata viene creata». L'allineamento per pagamenti `ricevute_pagopa` (114) e multe/verbali è in «Riconciliazione PagoPA».

### Nel nuovo
**Parziale.** `p-cartelle` («Avvisi e cartelle»: avvisi, cartelle, rate e rottamazioni letti dai PDF; ente, rateizzazione, scadenza, residuo; tab riscossione/atti/locali) e `p-inps` → «Dilazioni» (domande, accoglimenti, revoche; ogni rata cercata tra gli F24 INPS: «Rate scadute senza F24 trovato»). `p-pagopa` e verbali (`p-verbali`) esistono. **Mancano**: l'attesa «cartella da pagare» chiusa dalla ricevuta con stesso IUV e importo, i 60 giorni dalla notifica, il fascicolo a catena (dovuto → quietanza → avviso → cartella → piano), la quadratura dei piani AdeR con `requires_review`, i pagamenti rateali dichiarati con conferma esplicita e il segnalatore «cartella senza piano».

---

## 16. Servizi comuni usati da più pagine

| Servizio | Regola in breve | Pagine |
|---|---|---|
| Registro F24 unico (`f24_controllo_incrociato.carica_registro`) | Modelli del commercialista + quietanze + movimenti banca; copie della stessa quietanza = un pagamento; quietanza revocata/in quarantena esclusa; saldo non quadrato → fuori | 3, 7, 8, 9, 10, 13 |
| Calendario scadenze (`termine_effettivo`, `monthly_deadline`) | 16 del mese dopo; 1-20 agosto → 20 agosto; weekend e festivi → primo lavorativo | 3, 4, 7, 8, 13 |
| Tasso legale + ravvedimento (`scadenzario_tributi`) | Saggi per anno, fasce di sanzione ridotta, tolleranza 50 cent o 3% | 8, 13 |
| Stato pagamento fattura (`stato_pagamento_fattura.e_pagata`, `STATI_CHIUSI`) | Unico giudice di «pagata» | 1, 13 |
| `expectation_policy` | Attesa: ATTESO, DA_VERIFICARE, SODDISFATTO, SUPERATO, NON_APPLICABILE; un'attesa si chiude solo con prova; l'assenza non è omissione | 3, 7, 15 |
| Fonte comune ricavi (`conto_economico_gestionale`) | Corrispettivo valido, imponibile, personale = lordo cedolini; mai zero al posto di «non so» | 1, 4, 11 |
| Alert engine (`alert_engine`) | `genera_alert` idempotente, `risolvi_alert`, `aggiorna_dettaglio_alert` | 4, 9, 10, 13 |
| `lipe_periodi` | LIPE canonica (VP2…VP14), `quadratura_ok`, sostituzione per protocollo | 3, 4, 7, 10 |

---

## 17. Riepilogo «Nel nuovo»

| # | Pagina vecchia | Nel nuovo | Esito |
|---|---|---|---|
| 1 | Utile obiettivo | Scheda «Previsioni» vuota | **Mancante** |
| 2 | Previsioni acquisti | Scheda «Previsioni» vuota (esistono Righe acquisti, Costi, Listini, Scorte, Ordini) | **Mancante** |
| 3 | Scadenze | `p-calendario` (Tributi, Mutui, INPS, Avvisi) | **Parziale** |
| 4 | Gestione IVA | `p-iva` (LIPE mese per mese + catena del credito) | **Parziale** |
| 5 | Dati ISA | nessuna | **Mancante** |
| 6 | Situazione fiscale | pagine separate `p-f24`, `p-770`, `p-tributi`, `p-cartelle`, `p-inps`, `p-ritenute` | **Parziale** |
| 7 | Piano tributi | `p-tributi` (per codice/periodo, senza griglia attesi) | **Parziale** |
| 8 | Tributi (per codice) | `p-tributi` | **Presente in buona parte** |
| 9 | Scheda F24 | `p-f24` (elenco), nessuna scheda singola né riscontro banca a livelli | **Parziale** |
| 10 | Tributo per codice | dentro `p-tributi` e `p-iva` | **Parziale** |
| 11 | Revisione dell'utile | nessuna | **Mancante** |
| 12 | Tributi e cartelle | `p-tributi` + `p-cartelle` + `p-inps` | **Parziale** |
| 13 | Ritenute | `p-ritenute` (sola lettura, per mese) | **Presente, più semplice** |
| 14 | Scheda busta paga | `p-cedolini` (netti per mese) | **Parziale** |
| 15 | Fascicoli/dilazioni | `p-cartelle`, `p-inps` (Dilazioni) | **Parziale** |

**Cose da sapere prima di costruire** (visto nei dati vecchi):
- Mai usate nel vecchio DB: liquidazioni IVA (0), budget (0), scenari previsionali (0), bilanci XBRL (0), `dati_isa_snapshot` (0), `consumi_energia` (0). La logica c'è nel codice, ma non ha mai avuto dati: nel nuovo si può costruire sui dati veri senza copiare i vuoti.
- Con dati veri nel vecchio: quietanze F24 (696), modelli F24 (285), scadenzario tributi (957 righe), LIPE (111 mesi), ritenute (44), cedolini (2.070), tax_obligations 2026 (76), dilazioni INPS (6 + 7), rate AdeR (210), cartelle (27).

**Non verificato [NV]:** il sito vecchio non è apribile (nessun login). Non so se oggi i lavori pianificati `check_scadenze_f24_task` e il giro `f24_quietanze_banca` sono attivi in produzione; non ho confrontato a video le schermate. I testi della pagina sono quelli del codice React. Ho letto solo l'inizio di `SituazioneFiscale.jsx` (righe 1-350) e non ogni funzione dei componenti `DeclarationDossier`, `CollectionDossier`, `CassettoTaxDocument` e `F24PeriodSummary`.
