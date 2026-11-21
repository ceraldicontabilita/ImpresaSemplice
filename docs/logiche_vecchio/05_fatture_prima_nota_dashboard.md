# Logiche del vecchio gestionale: Dashboard, Fatture, Corrispettivi, Fornitori, Prima Nota

Fonte: codice di `/home/user/gestionalecloud` (backend `app/`, frontend `frontend/src/pages/`) e dati del vecchio database (`lohczjdiawjryuopncwc`, tabella `gestionale.documents`, una riga per documento, `collection` + `data jsonb`).
Marche usate: **[codice]** letto nel codice. **[dati]** visto nei dati. **[non verificato]** dedotto o non controllato.
Data dei conteggi: 21/11/2026. Nessun dato personale riportato.

## Indice

1. Dashboard (`/`, `Dashboard.jsx`, `DashboardHub.jsx`)
2. Inserimento rapido (`/rapido`)
3. Archivio fatture ricevute (`/fatture`)
   - 3.A Come entra una fattura: parser XML, importazione, metodo di pagamento, stato pagata/da pagare, note di credito, ritenute, split payment, IVA detraibile, categorie dei costi
4. Corrispettivi (`/fatture/corrispettivi`)
5. Verifica fatture estere (`/fatture-estere-verifica`)
6. Fatture emesse (`/fatture/emesse`)
7. Righe acquisti (`/fatture/righe`)
8. Fornitori (`/fornitori`)
9. Prima Nota (`/prima-nota`)
10. Pulizia Prima Nota (`/prima-nota/pulizia`)
11. Regole nascoste trasversali (riepilogo)

Dove sta il dato: **tutto** il vecchio gestionale scrive in una sola tabella Postgres `gestionale.documents(collection, id, data jsonb)`. Le «collezioni» (`invoices`, `corrispettivi`, `prima_nota_cassa`, `prima_nota_banca`, `fornitori`, `fatture_emesse`, ...) sono valori di `collection`. [codice: `app/database.py`, `SupabaseRuntimeDatabase`] [dati]

Conteggi totali per collezione [dati]: `invoices` 2.748; `fatture_report_ae` 2.677; `corrispettivi` 584; `prima_nota_banca` 10.766; `prima_nota_cassa` 1.305; `fornitori` 264; `supplier_payment_methods` 242; `fatture_emesse` 25; `fatture_estere_verifiche` 39; `estratto_conto_movimenti` 14.001; `scadenziario_fornitori` 2.473; `ritenute_acconto` 44; `partite_aperte` 4.722; `alerts` 19.749.

---

## 1. Dashboard (`/`)

**Scopo.** Una pagina sola con anno + mese in alto; tutte le cifre si riferiscono al periodo scelto, tranne cassa/banca/SumUp che sono sempre «tutto l'anno con riporto». In cima il riquadro «Da fare oggi» (solo amministratore), sotto le scorciatoie-domanda, poi le card. [codice: `Dashboard.jsx`, riscritta l'11/07/2026]

**Dati letti** (una chiamata per card, in parallelo, con copia di sessione `getConCopia`) [codice]:
| Card | Endpoint | Cache |
|---|---|---|
| Fatturato, Costi, Margine | `GET /api/controllo-gestione/costi-ricavi?anno&mese` | `istantanea` ttl 120 s, max 30 min, persistente |
| Cassa, Banca BPM, SumUp | `GET /api/prima-nota/stats?data_da=AAAA-01-01&data_a=AAAA-12-31` | ttl 60 s |
| IVA (mese) | `GET /api/verifica-coerenza/iva/{anno}/{mese}` | nessuna |
| IVA (tutto l'anno) | `GET /api/verifica-coerenza/confronto-iva-completo/{anno}` | ttl 120 s |
| Scadenze/F24 | `GET /api/scadenze?anno&mese&include_passate=true&limit=30` | nessuna |
| Grafico 12 mesi | `GET /api/dashboard/trend-mensile?anno` | ttl 300 s |
| Fascia energia | `GET /api/dashboard/fascia-energia` (ogni ora) | nessuna, senza database |
| Da fare oggi | `GET /api/alerts/cinque-del-giorno` (solo admin, 403 = riquadro nascosto) | |
| Aggiornamento dati | `GET /api/dashboard/aggiornamento-dati` (ttl 60 s) | |

**Regola generale.** Un dato che non si sa calcolare arriva `null` e si legge «Dato non disponibile». Mai 0,00. Un endpoint che fallisce non mostra zero: compare l'avviso «Sezioni non disponibili (errore, non nessun dato)» con i nomi. [codice]

### 1.1 Fatturato / Ricavi (`ricavi.totale`)
Formula [codice: `controllo_gestione.get_analisi_costi_ricavi`]:
1. Intervallo: `[anno-mese-01, mese successivo-01)`; tutto l'anno `[anno-01-01, anno+1-01-01)`.
2. **Corrispettivi** = somma dell'**imponibile** dei corrispettivi validi (`ricavi_corrispettivi`, `conto_economico_gestionale.py`):
   - validi = `entity_status != deleted` **e** `status` non in `deleted, archived, archiviata` (il campo assente vale «valido»);
   - imponibile del singolo documento: primo valore **> 0** fra `totale_imponibile`, `imponibile`; altrimenti, se `totale == 0` → 0; altrimenti `totale − iva` solo se l'IVA è dichiarata (`totale_iva` poi `iva`); altrimenti il documento **non è leggibile** (contato in `senza_imponibile`, non inventato, mai il lordo).
3. **Vendite autonome** = imponibile delle fatture emesse **non** già nei corrispettivi (`ricavi_autonomi`, vedi §6), con le note di credito in negativo.
4. `ricavi.totale = corrispettivi + autonome.imponibile`, ma **`None` se esiste anche una sola fattura emessa «da verificare»** (proposta non confermata dal titolare, importi illeggibili, data mancante).
5. Mostra anche «di cui corrispettivi», «di cui vendite autonome» (se > 0), numero di fatture da verificare, e la copertura (n. documenti, primo e ultimo giorno).

### 1.2 Acquisti / Costi (`costi.totale`)
`costi.totale = personale + acquisti_merce + altre_uscite`, **`None` se manca il personale**. [codice]
- **Personale** (`costo_personale`): somma del **lordo** delle buste del periodo (`cedolini`, anno int o stringa, `entity_status != deleted`, `status` non in `deleted, archived, archiviata, sostituito`), **più** i contributi INPS aziendali **documentati** (`prospetti_contabili` con `stato=canonica`, un solo `sha256` per mese, componenti con `azienda − dipendente = totale`, stesso `documento_id`; solo i mesi coperti). INAIL e altro **non** entrano. Nessun lordo nel periodo → `None` con motivo («Nessuna busta paga registrata nel periodo»). Il campo `costo_azienda` non esiste su nessuna busta: chi lo sommava mostrava un utile falso. `incompleto` è sempre `true`.
- **Acquisti** (`acquisti_merce`): somma di `imponibile` (se manca, `total_amount − iva`) delle fatture **attive** (filtro §3.A.7) con data di **competenza** nel periodo (primo campo presente fra `data_competenza`, `invoice_date`, `data_fattura`, `data_emissione`; la data di ricezione non sposta il costo), **meno** le note di credito `TD04`/`TD08` (stesso calcolo). Vale per **tutti** i tipi (TD01, TD24, TD26...): prima le TD01 erano escluse per errore.
- **Altre uscite** = **0 fisso**. I pagamenti in Prima Nota **non** sono costi (si conterebbe due volte la spesa e i trasferimenti cassa/banca).

### 1.3 Utile / Margine
`margine = ricavi − costi` (None se uno dei due è None). `percentuale = round(margine / ricavi × 100, 1)` solo se ricavi > 0. `tipo`: `utile` se margine > 0, altrimenti `perdita` (anche a 0). `incompleto = personale.incompleto OR fatture emesse da verificare`: la card dice «senza i contributi datoriali il margine è sovrastimato». [codice]

### 1.4 Cassa
`saldo = riporto al 01/01 + entrate − uscite` dell'anno (`/prima-nota/stats` con `data_da`=01/01, `data_a`=31/12 = «anno intero»). [codice: `stats.py`]
- Filtro righe: `filtro_saldo_prima_nota('prima_nota_cassa')`: `status` non in `deleted, archived, archiviata, DA_VERIFICARE`; `stato != DA_VERIFICARE`; `categoria` non in `POS_DUPLICATO` **né** nelle categorie uscita POS; `source` non in `chiusura_pos_mobile, import_manuale_pos, estratto_conto_sync, metodo_fornitore_assente_provvisorio, manuale_banca_senza_evidenza`.
- Segno: l'importo è sempre positivo, il segno lo dà `tipo` (`entrata` +, `uscita` −). Somme in `Decimal`, arrotondate ai centesimi solo alla fine (HALF_UP). Righe con importo illeggibile saltate e loggate.
- **Riporto** (`riporto_cassa_contabile`): 1) se esiste il riporto **manuale** (`prima_nota_saldi_iniziali`, `tipo=cassa`, `anno`) vince sempre, anche 0; 2) altrimenti calcolato = riporto dell'anno prima (manuale o calcolato) + entrate − uscite dell'anno prima, **solo per anni dopo il 2026** (`ANNO_INIZIO_CONTABILITA = 2026`); 3) per il 2026 e prima, senza manuale: `None` + messaggio «La cassa parte dal 01/01/2026 con il saldo inserito a mano... Inseriscilo con la matita». Riporto sconosciuto → saldo `None`.
- Matita (`RiportoAnnoModal`): `PUT/POST` del saldo iniziale (`set_saldo_iniziale`): `tipo` cassa|banca, `anno`, `importo` (2 decimali), `note`; scrive in `prima_nota_saldi_iniziali` con id fisso `saldo-iniziale-{tipo}-{anno}`, **storico** di ogni modifica (azione, importo precedente, nuovo, autore, data), blocco di concorrenza (`updated_at`, errore 409). «Torna al calcolato» (`delete_saldo_iniziale`) non cancella: mette `importo=None` e registra `torna_al_calcolato`.
- Badge sul riporto: «inserito a mano» / «calcolato».
- Nota SumUp live: se `sumup_cassa_live.applicabile` mostra il dato del giorno senza riscrivere la prova (nel codice è sempre `False`, `conto_pos_separato`).

### 1.5 Banca BPM
- **Saldo = saldo finale dell'ultimo estratto conto ufficiale BPM** (`saldo_da_estratto`, `saldo_banca_estratto.py`), **non** un calcolo. Titolare 06/11/2026: «fa fede l'estratto conto». Ogni PDF ufficiale conserva nel registro `estratti_conto_originali` (campo `saldi_estratto`: IBAN, data/saldo iniziale, data/saldo finale, totale entrate/uscite, n. movimenti, `quadratura=true`) i saldi **solo se i movimenti letti li ricostruiscono al centesimo** (lettore unico `estratto_conto_bpm_parser`; tipo `estratto_conto_banco_bpm`).
- **Riporto** = saldo iniziale del primo estratto dell'anno. Senza estratto: saldo «non disponibile: carica l'estratto conto ufficiale», mai un calcolo spacciato per vero.
- **Entrate/uscite/movimenti** mostrate = righe BPM di Prima Nota Banca dell'anno (conto BPM = `conto_contabile` BPM **oppure** vuoto: le righe storiche senza conto sono tutte BPM). Filtro = `filtro_saldo_prima_nota` banca: stessi stati della cassa **più** `natura` non in `credito_pos, costo` e `source` non in `trasferimento_pos, corrispettivo_pos, corrispettivi_sync` (i crediti POS non sono liquidità).
- Extra mostrati: `estratti_mancanti` (periodi senza estratto fra due caricati), `movimenti_provvisori` (movimenti dopo la data dell'ultimo estratto: n. e netto, **mai sommati** al saldo), link «Apri l'estratto» (`estratto_ufficiale.id`).
- Se il saldo non viene da estratto (non anno intero) mostra «Entrate meno uscite BPM registrate in Prima Nota nel periodo: non è il saldo dell'estratto». [codice]
- Motivo storico: il riporto calcolato dalla Prima Nota dava −916.460,65 € al 01/01/2025 contro un saldo certificato di +3.341,55 € al 31/12/2025. [codice, commenti]

### 1.6 Mastercard SumUp
`saldo = entrate − uscite` delle righe di Prima Nota Banca con `conto_contabile = CONTO_SUMUP_MASTERCARD` (19.01.05). Riporto sempre 0 («conto aperto nel 2026»). Non è il credito verso SumUp. [codice]

### 1.7 IVA
- **Mese**: `verifica_coerenza_iva_tra_pagine` → `get_iva_period_snapshot` (`iva_liquidation_query.py`). `iva_da_versare = max(saldo,0)`, `iva_a_credito = max(−saldo,0)`; `saldo = None` → card «Saldo IVA non calcolabile».
- **Anno**: `saldo_annuale = Σ(saldo_mese + credito_riportato_mese) − credito_apertura_gennaio`; `None` se un mese concluso non è calcolato o nessun periodo è calcolato. Si evita di contare due volte il credito che ogni mese sottrae.
- Snapshot del mese (`get_iva_period_snapshot`), in ordine:
  1. periodo **aperto** (mese corrente o futuro) → `NON_CALCOLATO`, tutto `None`.
  2. se esiste una `liquidazioni_iva` `CONFERMATA`/`TRASMESSA` (versione più alta) → i suoi valori valgono (`fonte = liquidazione_confermata`).
  3. altrimenti calcolo canonico: **IVA vendite** = IVA dei corrispettivi del mese (dedotti i doppioni per `corrispettivo_key`, oppure `data|matricola|totale`; IVA dal campo `totale_iva`, poi dalla somma di `riepilogo_iva[].imposta`, **mai** scorporata dal lordo) **+** IVA a debito delle fatture emesse «non nei corrispettivi» (`iva_a_debito` = |IVA| − IVA in **scissione**, esigibilità `S`); **IVA acquisti** = somma di `iva_detraibile` (con segno: **note di credito negative**) delle fatture con `periodo_iva_attribuito = periodo`, non ancora `iva_utilizzata`, `stato_detrazione_iva` in `DA_INSERIRE`/`RINVIATA`, `iva_detraibile > 0`, non annullate/duplicate; **saldo = vendite − acquisti − credito del mese prima** (credito = `credito_periodo` della liquidazione confermata del mese precedente).
  4. `DATI_MANCANTI` (saldo `None`) se: archivio fatture vuoto o non verificabile; nessun corrispettivo nel mese con giorni scoperti; giorni senza corrispettivo (esclusi i giorni di chiusura attività `chiusure_attivita`); fatture con IVA e detraibilità da decidere (`iva_detraibile` assente, o stato `DA_VERIFICARE`/`NON_VALUTATA`); fatture emesse da confermare. `NON_VERIFICABILE` se un corrispettivo con totale > 0 non ha IVA.
- Nel vecchio, «competenza» e «disponibile» sono due somme diverse: competenza ignora `iva_utilizzata` e il pagamento; disponibile esclude le già usate. Il saldo usa la **disponibile**.
- F24 IVA mensile della commercialista, LIPE (VP4 vendite, VP5 acquisti, VP14), scostamenti: tolleranza 1 centesimo per LIPE; scostamento F24 = `importo F24 − max(saldo,0)`. [codice]

### 1.8 Scadenze / F24
Fino a 8 righe (data, tipo, descrizione, importo, tag «urgente») da `carica_scadenze` (`scadenze_unificate.py`): proiezione in **sola lettura** di scadenze fiscali, modelli F24, quietanze, rate (Piano tributi, calendario fiscale), «nessun pagamento sintetico»; l'anno è quello della **scadenza**. Le fatture fornitore **non hanno scadenza** (decisione del titolare 19/09/2026: «decido io quando pagare»; `data_scadenza = None` all'import). [codice]

### 1.9 Grafico «Andamento anno — entrate per mese»
`GET /api/dashboard/trend-mensile` [codice, `reports/dashboard.py`]:
- **entrate[mese]** = somma di `totale` (**lordo**, IVA compresa) dei corrispettivi validi del mese (`FILTRO_CORRISPETTIVI_VALIDI`), **non** l'imponibile: diverso dalla card Ricavi.
- **uscite[mese]** = somma di `total_amount` (o `importo_totale`) delle **tutte** le fatture il cui `data_ricezione` o `invoice_date` cade nell'anno, mese preso da `data_ricezione` se c'è altrimenti `invoice_date`. **Nessun filtro «attiva»**: le copie archiviate contano due volte; note di credito sommate in positivo. [codice]
- La pagina disegna solo le **entrate**; clic su una barra = sceglie il mese. `iva_debito`, `iva_credito = Σ iva_detraibile`, medie e picchi sono calcolati ma non mostrati.

### 1.10 Riquadri sopra le card
- **Da fare oggi** (`avvisi_in_evidenza.cinque_del_giorno`, max 5 voci, ordine fisso): 1) fonti illeggibili (saldi paghe, scadenze tributi); 2) stipendi in ritardo (scadenza **il 10 del mese dopo**); 3) stipendi da verificare (cedolini senza netto verificato); 4) tributi scaduti senza prova di pagamento (importo ignoto detto, non zero); 5) avvisi critici aperti; poi scadenze entro 7 giorni, tributi da verificare, altri avvisi. Testo senza nomi di persone. «e altre N» porta agli avvisi. [codice]
- **Fascia energia** (`fasce_energia.py`, contratto Enel, validità 01/12/2025–30/11/2026, fuso Europe/Rome): lun–ven F1 08–19, F2 07–08 e 19–23, F3 23–07; sabato F2 07–23, F3 resto; domenica e festivi nazionali F3. Prezzi €/kWh energia: F1 0,1595, F2 0,1752, F3 0,1336 (con perdite 0,1755/0,1927/0,1470). Azione: F3 «PRODUCI ORA», F1 «CONVENIENTE», F2 «RIDUCI SE POSSIBILE»; calcola la prossima F3 (ricerca fino a 8 giorni). [codice]
- **Aggiornamento dati**: ultimo giro, ultimo dato e conteggi di banca, fatture, corrispettivi, cedolini/F24, riconciliazione. [codice]
- **Scorciatoie «Chiedi»**: 6 domande con URL `/dashboard/<slug>?anno&mese` (`quanti-ricavi-ho-registrato`, `quanto-ho-speso`, `quanto-mi-e-rimasto`, `saldo-movimenti-cassa`, `saldo-movimenti-bpm`, `quanta-iva-devo`): mettono la stessa cifra in grande in cima. Utile/perdita: «Utile di X» / «Perdita di X».
- `DashboardHub` aggiunge sotto «Accesso rapido» (carte dei moduli, `moduliRapidi(isAdmin)`) e, su `/dashboard/alerts`, la pagina Alert.

### 1.11 Altri endpoint `/api/dashboard/*` (non usati dalla pagina attuale) [codice]
`/summary` (conteggi anno, cache 60 s), `/kpi`, `/stats` (segnaposto con zeri), `/spese-per-categoria` (top 10 da `estratto_conto_movimenti` uscite, altrimenti per fornitore), `/confronto-annuale` (variazioni % sull'anno prima), `/stato-riconciliazione` (fatture pagate/da pagare con `pagato: true`, salari riconciliati), `/bilancio-istantaneo` (ricavi, costi, IVA, utile lordo). Usano criteri **più vecchi** (senza filtro «attiva», `pagato`): non sono la fonte della Dashboard.

### Casi limite e regole nascoste (Dashboard)
- Tre criteri diversi per le «entrate»: ricavi = imponibile, grafico = lordo, cassa = contanti. Non devono coincidere.
- I ricavi diventano `None` appena una fattura emessa è «da verificare»: la card dice quante.
- Il margine usa il lordo del personale: sempre sovrastimato; la nota lo dice.
- Una scelta dell'anno nell'header riscrive l'URL e viceversa (anno valido 2018..oggi+5).

### Numeri reali [dati]
Fatture attive (non archiviate/storiche): 2025 → 1.335 (609.987,71 €), 2026 → 1.156 (502.053,50 €), pochi anni prima. Corrispettivi (validi) 2025: 356 giornate, 939.412 € lordi; 2026: 228 giornate, 639.977 €. Prima Nota cassa 2026: 221 entrate (190.234,85 €), 545 uscite (171.825,16 €). Riporto cassa 2026 inserito a mano: 3.500,00 € (2 voci di storico). Prima Nota banca 2026: 601 entrate, 1.529 uscite (tutti i conti e tutte le fonti, prima delle esclusioni).

### Nel nuovo
**Parziale, molto ridotto.** Il nuovo ha `dashboard_riepilogo` (migrazione 0156): documenti totali, senza categoria, alert aperti, prima nota 2026 per registro (righe, entrate, uscite) e fatture per stato di pagamento; pagina Alert separata. **Mancano**: selettore mese e anno; fatturato (imponibile corrispettivi + vendite autonome); costi (personale con contributi documentati + acquisti netti delle note di credito); margine e %; saldo cassa con riporto manuale/calcolato e matita; saldo banca da estratto ufficiale con estratti mancanti e movimenti provvisori; SumUp; IVA del mese e dell'anno (con stati `NON_CALCOLATO`/`DATI_MANCANTI`); scadenze/F24; grafico 12 mesi; «Da fare oggi» (c'è «Da fare», non verificato se con lo stesso ordine); fascia energia; scorciatoie-domanda. Il nuovo ha `cassa_riporto_imposta` (riporto a mano) e `finanziaria_riepilogo` altrove (non verificato che coprano lo stesso).

---

## 2. Inserimento rapido (`/rapido`)

**Scopo.** Sette pulsanti grandi per il telefono: scrivere in fretta un incasso, un versamento, un apporto, un acconto, una presenza. Niente calcoli: ogni modulo manda un `POST` e l'endpoint scrive in Prima Nota con il motore unico `scrivi_movimento`. [codice: `InserimentoRapido.jsx`, `app/routers/rapido.py`]

**Dati letti.** `GET /api/rapido/dipendenti-attivi` (collezione `dipendenti` con `attivo=true` o assente, senza `merged_into`; ordinati per `nome_completo`; fallback `GET /api/dipendenti` con `in_carico != false`); `GET /api/rapido/ultimi-inserimenti?limit=5` (ultime 5 righe di `prima_nota_cassa` con `source` che contiene «rapido», per `created_at` decrescente); per «Fatture ricevute»: `GET /api/invoices?limit=100&anno=` e, se fallisce, `GET /api/fatture-ricevute/archivio`. La data predefinita è oggi se l'anno globale è l'anno corrente, altrimenti `AAAA-01-01`. [codice]

**Azioni, una per una** [codice]:
1. **Corrispettivi** (importo, data, nota): controlla `importo > 0`; `POST /api/rapido/corrispettivo` scrive **una entrata in Cassa**, categoria «Corrispettivi», `source = rapido_corrispettivo`, descrizione predefinita «Corrispettivo giornaliero». È un ricavo a mano **fuori** dal registratore: non crea il documento in `corrispettivi` e non passa dal motore POS.
2. **POS serale** (importo anche 0, data, nota): `PUT /api/pos-corrispettivi/chiusura-giornaliera` → `registra_chiusura_pos_reale`. Regole: gestore predefinito Nexi/Numia; il gestore deve essere un circuito attivo (altrimenti 422); data non futura (422); importo ≥ 0. Scrive/aggiorna `chiusure_pos_manuali` (una riga per data + gestore, `fonte_dato`, `stato_dato`, `valori_per_fonte`, `differenza_fonti`), apre il **credito verso il gestore** in Prima Nota Banca (`source = trasferimento_pos`, categoria «Corrispettivi POS», `natura = credito_pos`, conto 15.07.xx, `in_transito`) e aggiorna `corrispettivi.pos_reale_serale`. Importo 0 è esplicito: archivia i trasferimenti sintetici e impedisce il ripiego sul valore XML. Un secondo valore da altra fonte non sovrascrive: si confronta e si conserva entrambi. Ogni modifica va in `pos_chiusure_audit`.
3. **Versamenti banca**: `POST /api/rapido/versamento-banca` scrive **due righe collegate**: **uscita** in Cassa e **entrata** in Banca, stessa data/importo, categoria «Versamento Banca», `source = rapido_versamento`, la riga banca porta `movimento_cassa_id`. (Una sola riga sarebbe stato il vecchio errore.)
4. **Apporto soci**: `POST /api/rapido/apporto-soci`: **entrata** in Banca se `conto_dare = BANCA` (toggle «Destinazione»), altrimenti in Cassa; categoria «Finanziamento soci», `source = rapido_apporto_soci`.
5. **Fatture ricevute**: solo elenco. Mostra le prime 30 fatture dell'anno con `metodo_pagamento` non configurato (`metodoNonConfigurato`: vuoto, `sospesa`, `da_configurare`, `none`, `null`; `misto` è un metodo vero), con fornitore, numero, data, importo. Per ciascuna il pulsante di pagamento (vedi §3).
6. **Acconti collaboratori** (collaboratore, importo, data, nota): `POST /api/rapido/acconto-dipendente` richiede `importo > 0` e `dipendente_id`; scrive **uscita in Cassa**, categoria «Acconti dipendenti», descrizione «Acconto a dipendente <nome dall'anagrafica>», `dipendente_id`, `source = rapido_acconto`.
7. **Presenze** (collaboratore, data, tipo `PRESENTE`/`FERIE`/`MALATTIA`/`PERMESSO`, ore solo se PRESENTE): `POST /api/rapido/presenza` scrive in `presenze_giornaliere` (`tipo`, `ore` predefinite **8**, `source = rapido`). Non fa controlli di doppione.

**Regole del motore di scrittura** (`scritture_contabili._valida` e `_prepara_documento`) [codice]: dati di prova «sandbox» rifiutati; `data` almeno `AAAA-MM-GG`; `importo` > 0 con 2 decimali (HALF_UP, Decimal); `tipo` solo `entrata`/`uscita`; **categoria obbligatoria**; **`source` obbligatorio** (tracciabilità). Alias `amount, date, type, category, description` riempiti; `completa_conti_prima_nota` aggiunge `conto_contabile` (tesoreria: 19.01.01 Banca, 19.03.03 Cassa) e `conto_contropartita` dal piano dei conti CEE; un conto fuori piano è rifiutato. Idempotenza: `operation_hash = sha256(v1|registro|source|campo-prova|valore|target)` se esiste una prova esterna (`operation_id, idempotency_key, estratto_conto_id, movimento_bancario_id, assegno_id, ..., documento_id`); gli inserimenti rapidi **non** hanno prova esterna → nessuna deduplica: due clic = due righe. Dopo la scrittura una riga «automatica» sostituisce eventuali dichiarazioni manuali coincidenti.

**Casi limite.** Messaggio di successo per 3 s; ricarica le ultime 5 dopo 0,5 s. Se l'API `ultimi-inserimenti` filtra su «rapido», la presenza e il POS non compaiono (non scrivono in cassa con quel `source`). Il corrispettivo rapido può contarsi due volte con il corrispettivo XML dello stesso giorno [codice: nessun controllo].

**Numeri reali** [dati]. In `prima_nota_cassa` 2026 le fonti sono `corrispettivo_import` (220 righe), `conferma_provvisori` (463), `auto_metodo_fornitore` (51), `estratto_conto_versamento` (31): **nessuna riga con `source` rapido** nel 2026. Le 83 uscite di cassa 2024 (342.410 €) e le 3 entrate sono storiche. La collezione `chiusure_pos_manuali` ha 296 righe.

**Nel nuovo.** **Parziale.** C'è «Inserisci»: un modulo unico (registro cassa/banca/sumup/carta, entrata/uscita, data da 01/01/2026, importo 0,01–1.000.000, metodo, categoria e descrizione obbligatorie) via `prima_nota_inserisci`. Mancano: il versamento in banca come coppia collegata cassa+banca; la chiusura POS serale con credito verso il gestore (`chiusure_pos_manuali`); l'apporto soci con scelta cassa/banca; l'acconto con nome automatico dall'anagrafica; le presenze (stanno nell'HR); l'elenco «ultimi 5 inserimenti»; l'elenco delle fatture senza metodo con pulsante di pagamento. [dal confronto con `docs/AUDIT_AREA_1_INSERIMENTO_DASHBOARD.md` e `public/index.html`: `salvaInserimento`]

---

## 3. Archivio fatture ricevute (`/fatture`)

**Scopo.** Elenco di tutte le fatture di acquisto attive di un anno (anno globale) con filtri, statistiche, stato di pagamento a parole e azioni di pagamento. [codice: `ArchivioFattureRicevute.jsx`, `fatture_module/crud.py`]

**Dati letti.** `GET /api/fatture-ricevute/archivio?anno&mese&fornitore_piva&stato&search&limit=6000`; `GET /api/fatture-ricevute/statistiche?anno`; `GET /api/fatture-ricevute/fornitori?con_fatture=true&limit=500`; dettaglio `GET .../fattura/{id}`, allegati, documenti-pagamento, `view-assoinvoice` (foglio ASSO leggibile dall'XML), storia; blocco «Omaggi Acquaviva» (`/omaggi/acquaviva`, registro cumulativo ricalcolato dagli XML). [codice]

### 3.1 Come si costruisce l'elenco (`elenco_fatture_archivio`)
1. Legge **solo** la collezione `invoices` (la vecchia `fatture_passive` è consolidata; nessuna seconda sorgente).
2. Filtro base: **fattura attiva** = `status` non in `archived, archiviata, deleted` **e** `stato_import` non in `archivio_storico, collisione_identita_da_verificare` **e** `entity_status != deleted` **e** `deleted != true` (campo assente = attiva) **e** cedente diverso dalla nostra P.IVA (le emesse stanno in `fatture_emesse`). Filtri facoltativi: P.IVA (regex), nome, stato, ricerca testuale (numero, nome, P.IVA).
3. Ordina per `invoice_date` decrescente, max 20.000 righe lette.
4. **Deduplica** (`_dedupe_invoices`): due documenti con la stessa chiave contabile sono la **stessa** fattura solo se condividono l'originale (hash/ID sorgente); altrimenti restano **entrambi** con `duplicate_review_required = true` (collisione visibile). Fra duplicati veri vince il punteggio più alto, poi la data di aggiornamento.
5. Toglie i DDT (campi `tipo/document_type/tipo_documento/document_role` = «ddt», «documento di trasporto», «delivery note»; mai da numero/data/importo).
6. **Normalizza** (`_normalizza_da_invoices`): legge entrambi gli schemi (inglese `total_amount/invoice_number/...`, italiano `importo_totale/numero_documento/...`). Importo totale = `total_amount` o `importo_totale`. Imponibile = primo non nullo fra `taxable_amount, imponibile`; IVA = `vat_amount, iva`. Se l'imponibile manca, o è 0 con totale ≠ 0, resta **vuoto** (`importi_da_verificare = true`): vietato `totale/1,22`. **Nota di credito (TD04/TD08)**: totale, imponibile e IVA in **valore assoluto negativo**. `tipo_documento` predefinito TD01. Anno = `anno` o anno della data documento.
7. Filtra anno/mese **dopo** la normalizzazione (anno di `data_documento` o campo `anno`; mese = prefisso `AAAA-MM`).
8. Aggiunge `payment_evidence` (proiezione delle prove: assegni, bonifici PDF, movimenti banca/cassa) con 3 letture in blocco.
9. Aggiunge `fornitore_metodo_pagamento` leggendo `fornitori` per P.IVA (`partita_iva`/`piva`/`vat_number`): vale `normalizza_metodo_pagamento(metodo_pagamento)` poi, solo se vuoto, `metodo_pagamento_predefinito` (campo storico). Un doppione senza metodo non cancella il metodo del record buono. Se manca il nome fornitore sulla fattura lo prende dall'anagrafica.

### 3.2 Stato «pagata / da pagare» (un solo posto: `stato_pagamento_fattura.py`)
Lo stato storico stava in **cinque campi** (`stato`, `stato_pagamento`, `payment_status`, `pagato`, `paid`): 639 fatture pagate (311.838,20 €) non avevano `pagato`, quindi apparivano non pagate. Ora:
- Parole «pagata»: `pagata, pagato, paid, saldata, saldato, quietanzata, quietanzato, chiusa, chiuso, closed`. Annullata: `annullata, stornata, cancelled, canceled, deleted, eliminata...`. Parziale: `parziale, partial, parzialmente_pagata`. Da pagare: `da_pagare, non_pagata, non_pagato, unpaid, aperta`.
- `conflitto_pagamento`: vero se `verifica_pagamento_richiesta`, **oppure** un alias positivo (booleano o parola) convive con una parola «parziale/da pagare», **oppure** `importo_residuo > 0`, **oppure** `0 < importo_pagato < totale pagabile`. Eccezione: pagamento dichiarato dal titolare in attesa di riscontro (`in_attesa_riscontro_banca` + `pagamento_dichiarato_titolare`) non è un conflitto.
- `e_pagata` = non annullata, non in conflitto, e (un booleano `pagato`/`paid` vero **oppure** una parola «pagata» in uno dei tre campi stato).
- `stato_pagamento()` restituisce uno solo: `annullata`, `da_verificare` (conflitto **o** nessun campo dice niente: **non** si inventa `da_pagare`), `pagata`, `parziale`, `da_pagare`.
- `FILTRO_PAGATE` e `FILTRO_NON_PAGATE` sono la stessa regola come query. `status` (stato del documento) e `stato_finanziario` (stato della riconciliazione) **non** sono stato di pagamento.
- **Totale pagabile al fornitore** (`totale_pagabile_al_fornitore`): totale documento; se la somma delle rate XML è minore del totale e la differenza coincide con la ritenuta d'acconto (tolleranza 0,05 €), si paga il **netto delle rate**; una distinta incompleta senza ritenuta non riduce il debito.

### 3.3 Badge di pagamento in elenco (`descriviPagamento`, ordine di priorità) [codice]
1. Conflitto di allocazione → «Conflitto da verificare» (rosso).
2. Prova di pagamento `confirmed` (verde) / `documented` / `missing, pending_bank, conflicting` (giallo): assegno «Assegno n. X», bonifico «Bonifico · rif.», altrimenti «Banca · riscontro EC» o «Prova da riscontrare».
3. `prima_nota_cassa_id` → «Cassa · Prima Nota» (verde). `prima_nota_banca_id` + `riconciliato` → «Banca · riscontro EC» (verde); senza riconciliazione → «Banca · da riscontrare» (giallo).
4. Stato storico «pagata» senza prova → «Pagamento da verificare» (giallo).
5. Metodo del fornitore: contanti/cassa → «Previsto: Cassa»; bonifico/banca/sepa/rid/sdd/addebito → «Previsto: Banca» (grigio, non prova nulla).
6. Altrimenti «Non documentato».

### 3.4 Filtri, statistiche, selezione
- Filtri (nell'hash dell'URL, deep link): anno globale (non modificabile qui), mese, fornitore (tendina + testo che filtra anche l'elenco), stato, ricerca con ritardo 400 ms. Stati: `importata` (= non pagate, `FILTRO_NON_PAGATE`), `anomala`, `pagata`, `senza_metodo` (filtro nel browser: fornitore senza metodo valido).
- **Anomala** = importo totale ≤ 0 o assente (se il campo manca) **oppure** numero fattura vuoto. Nelle statistiche anomala = importo 0, numero mancante o importi da verificare.
- Statistiche: n. fatture, importo totale (somma firmata, le note di credito sottraggono), fornitori unici (chiave P.IVA, o nome normalizzato se manca), anomale. Il server calcola anche pagate/da pagare/importi.
- 200 righe per blocco («Mostra altre 200»). Selezione multipla → `POST /api/fatture-ricevute/export-selezione` (PDF o Excel). Export Excel del periodo con gli stessi filtri (`senza_metodo` applicato lato server). Deep link `?invoice_id=` evidenzia la riga 4 s; se l'anno è diverso avvisa e propone «Vedi la fattura adesso».
- Totali incoerenti: se `totali_coerenti = false` la riga dice «Totali XML incoerenti · contabilità da verificare»; se `controllo_totali.criterio` è `sconto_merce_iva_a_carico` scrive «Sconto merce X · IVA a nostro carico»; se `arrotondamento_xml` «Arrotondamento documentato nell'XML» (vedi 3.A.3).

### 3.5 Azioni sulla riga
- **Vedi**: apre `ModalFattura` (foglio ASSO, allegati, documenti di pagamento, storia).
- **Pagamento** (`ScegliPagamentoFattura`), tre tasti solo sulle fatture non pagate, non riconciliate, non in conflitto, importo > 0 e non nota di credito, senza cassa/banca già collegate:
  - **Cassa**: apre una conferma con data (oggi) → `POST /api/prima-nota/provvisori/conferma` metodo cassa: entra in Prima Nota Cassa per l'intero importo, riga «Fatture» (uscita), riferimento `FATT-{id}`.
  - **Banca**: cerca il movimento reale in estratto conto (`AssociaBonificoFattura`; `GET .../candidati-bancari`; `POST .../riconcilia-con-estratto-conto` con numero fattura e importo **al centesimo** obbligatori).
  - **Assegno**: registro assegni (`AssociaAssegnoFattura`), crea l'attesa in banca.
  - Fuori da questi tre: `POST .../paga-manuale` (pagamento manuale atomico), `POST .../cambia-metodo-pagamento` (cambia `metodo_pagamento` della fattura, tiene `metodo_pagamento_precedente`, `metodo_pagamento_modificato_manualmente`, aggiorna lo scadenzario, e con `aggiorna_fornitore` anche l'anagrafica).
- **Sposta** Cassa↔Banca (`POST /api/prima-nota/sposta-movimento`): motivo obbligatorio a scelta («Pagata in contanti», «Pagata con bonifico o carta», «Registrata nel registro sbagliato», «Metodo del fornitore cambiato», «Altro»); copia la riga nel registro di arrivo e **marca** l'originale come spostata, mai cancella; se il movimento è solo nell'estratto conto lo copia e marca l'originale.

### 3.6 Numeri reali [dati]
`invoices` 2.748 documenti: 2.640 `status=imported`; 102 `archived/archiviata/deleted`; 119 `archivio_storico`; tipi: TD01 2.362, TD24 259, TD04 62; 47 con ritenuta. Attive per anno: 2025 → 1.335 (609.987,71 €), 2026 → 1.156 (502.053,50 €), 2024 → 18, 2019–2023 → 18. Stato pagamento (attive): `da_pagare` + `sospesa_metodo_fornitore_mancante` **1.360**; `pagata/pagata` 518; `pagata/riconciliato` 272; `in_attesa_banca` 175; `da_verificare` 94 + 8; `da_pagare/in_attesa_estratto_conto` 33; `da_pagare/provvisoria` 21; `stornata` 19; `pagata/rimborsata_banca` 6. Il campo `metodo_pagamento` copiato sulla fattura all'import vale `sospesa` in **2.108** righe (è una fotografia dell'import, non il metodo corrente del fornitore): la pagina legge il metodo **dal fornitore**. Righe totali 13.429. Fornitori: 151 banca, 66 cassa, 25 misto, 22 senza metodo.

### 3.7 Nel nuovo
**Parziale.** Il nuovo ha l'elenco per mese (`fatture_elenco`, `fatture_mesi`: numero, data, controparte, nota di credito, totale, imponibile, IVA, righe con «da riepilogo IVA»), ricerca, dettaglio, e nel Dashboard il conteggio per stato di pagamento. **Mancano** nel nuovo: filtri per stato/senza metodo/anomale, statistiche (fornitori unici, anomale), selezione multipla con export PDF/Excel, i tre pulsanti di pagamento (cassa con data, banca con candidati, assegno), cambio metodo, spostamento cassa↔banca con motivo, badge di prova di pagamento a più livelli, `payment_evidence`, controllo `totali_coerenti`/sconto merce/arrotondamento, omaggi Acquaviva, deep link alla fattura.

---

## 3.A Come entra una fattura (parser, importazione, regole fiscali)

Questa sezione vale per Archivio fatture, Righe acquisti, Fornitori, Fatture estere e per la Dashboard. [codice: `fattura_elettronica_parser.py`, `fatture_upload.py`, `fattura_totali.py`, motori IVA]

### 3.A.1 Parser XML FatturaPA
- Toglie BOM, caratteri nulli, **tutti** i namespace e i prefissi dei tag (`<p:Tag>`), prova codifiche utf-8, latin-1, iso-8859-1, cp1252. Usa `defusedxml` (blocca XXE). La busta firmata `.p7m` (anche in base64) è aperta prima (`extract_xml_from_p7m`). Un `.zip` è espanso.
- **Più fatture in un file**: ogni `FatturaElettronicaBody` è una fattura (`parse_fattura_xml_multi`); la prima è il risultato, le altre in `_altri_body`, tutte importate (priorità all'esito `imported`; un file con una fattura di altro anno e una dell'anno attivo risulta `imported`).
- Campi letti: numero (con `strip`: «  13719» = «13719»), data, `TipoDocumento` (+ descrizione dalla tabella TD01–TD27, vedi sotto), divisa, `ImportoTotaleDocumento`, `Causale[]`, `DatiFattureCollegate`, `DatiOrdineAcquisto`, **`DatiDDT`** (numero, data, righe: servono alle differite), `DatiContratto`, **righe** (`NumeroLinea`, `TipoCessionePrestazione`, descrizione, quantità, UM, prezzo unitario e totale, aliquota, `Natura`, `CodiceArticolo[]`, `ScontoMaggiorazione[]`, periodo inizio/fine, `AltriDatiGestionali[]`), **riepilogo IVA** (aliquota, natura, imponibile, imposta, arrotondamento, riferimento normativo, **`EsigibilitaIVA`**: I immediata, D differita, S scissione), **rate di pagamento** (tutti i blocchi `DatiPagamento` e `DettaglioPagamento`: condizioni, modalità MPxx, importo, scadenza, termini, beneficiario, istituto, IBAN; totale rate; `pagamento_rate_coerente` = |somma rate − totale| < 0,05), allegati PDF in base64 (`has_pdf`), **`DatiRitenuta.ImportoRitenuta`** (somma dei valori assoluti → `importo_ritenuta`, altrimenti `None`).
- Totali: `imponibile` = Σ `ImponibileImporto` dei riepiloghi; `iva` = Σ `Imposta`; `somma_righe` = Σ `PrezzoTotale` per controllo.
- **Non letti** [codice: assenti nel parser]: `DatiBollo` / bollo virtuale (nessun campo, nessun costo dedicato), `DatiCassaPrevidenziale` (cassa previdenziale dei professionisti), `ScontoCassa`. Il bollo resta dentro il totale documento (differenza imponibile+IVA ≠ totale) e viene trattato dal controllo totali come scarto.
- TipoDocumento riconosciuti: TD01 Fattura; TD02 Acconto su fattura; TD03 Acconto su parcella; TD04 Nota di credito; TD05 Nota di debito; TD06 Parcella; TD16 Integrazione reverse charge interno; TD17 Integrazione/autofattura servizi estero; TD18 Integrazione beni intracomunitari; TD19 Integrazione beni art.17 c.2; TD20 Autofattura regolarizzazione; TD21 Autofattura splafonamento; TD22 Estrazione beni da deposito IVA; TD23 Estrazione con versamento IVA; TD24 Differita lett. a; TD25 Differita lett. b; TD26 Cessione beni ammortizzabili; TD27 Autoconsumo/cessioni gratuite. Un codice fuori tabella genera l'alert `FAT_TIPO_AMBIGUO` ma la fattura si salva.

### 3.A.2 Pipeline di importazione (`process_xml_bytes` → `import_parsed_invoice` / `process_fattura_to_db`)
Ordine dei passi [codice]:
0. Busta p7m → XML. 1. Decodifica. **1bis.** Se l'XML è una **chiusura di cassa RT** (`e_chiusura_rt`) va al motore dei corrispettivi, non è una fattura. 2. Parse. **2bis.** Se il cedente ha la **nostra P.IVA** (`FISCAL_COMPANY_ID`) è una **fattura emessa**: va in `fatture_emesse` (§6), mai fra le passive. 3. Più body: ogni body è importato.
4. **Filtro anno attivo** (solo ingest automatico da Drive, `applica_filtro_anno`): una fattura di un anno diverso dall'«anno di importazione attivo» entra come `stato_import = archivio_storico` (sola consultazione: niente Prima Nota, partite, giornale, IVA, magazzino, alert, costi; sta nei filtri come «non attiva»); se è dell'anno prima registra anche un **debito dell'anno precedente** (`debiti_anno_precedente`, nessun costo né IVA) da chiudere col bonifico dell'anno attivo. Data illeggibile → resta attiva. Upload manuale e PEC/SDI: nessun filtro anno.
5. **Chiave contabile** `invoice_key = numero|P.IVA|data` (`generate_invoice_key`). Se esiste: stesso originale (`decidi_stessa_chiave`) → 409/`duplicate` (e aggiorna solo i metadati di provenienza); originale diverso → la nuova copia entra come **collisione di identità** (`stato_import = collisione_identita_da_verificare`, bloccata, con alert, senza assegni, Prima Nota, nota di credito).
6. **Fornitore** (`ensure_supplier_exists`), ordine di ricerca: P.IVA (tutte le varianti con/senza IT) → codice fiscale (solo se non c'è P.IVA diversa) → nome esatto normalizzato (senza prefisso: un omonimo con altra P.IVA **non** si aggancia). Guardie: **cedente = cessionario** (autofattura, TD16–TD27, XML con anagrafiche scambiate) → nessun fornitore creato; P.IVA non plausibile (11 cifre IT, formati UE per le estere) → nessun fornitore. Se esiste: completa **solo i campi vuoti**; un valore XML diverso da uno già presente va come **proposta** in `supplier_update_proposals` (`status = da_confermare`), mai sovrascritto; alert `FORN_INATTIVO_USATO` se disattivo; `FORN_DATI_INCOERENTI` se la P.IVA italiana non ha 11 cifre. Se non esiste lo crea (`source = auto_from_invoice`, `metodo_pagamento = None`, nota «configurare metodo pagamento», qualità anagrafica `dati_incompleti`/`campi_fiscali_mancanti`) e apre l'alert «Configura metodo pagamento per X» (priorità alta, link `/fornitori?piva=`). IBAN dall'XML solo se formalmente valido.
7. **Metodo di pagamento della fattura** = **solo dal fornitore** (mai dal documento). Se il fornitore non ha metodo: `metodo_pagamento = "sospesa"`. Il metodo scritto nell'XML (MPxx) resta come **proposta** (`metodo_pagamento_xml_proposto`: un solo metodo canonico, oppure `misto` se più; `..._richiede_conferma` se diverso dal fornitore), mai come pagamento; anche `modalita_pagamento_xml`, `condizioni_pagamento_xml`, `iban_pagamento_xml`.
8. **Scadenza: nessuna** (`data_scadenza = None`): decisione del titolare 19/09/2026, «decido io quando pagare». Le condizioni di pagamento dell'XML e le date stampate non guidano niente; le fatture fornitore non generano l'alert `FAT_DA_PAGARE_SCADUTA`. Il piano rate resta come dato dell'originale.
9. Documento `invoices` con: campi inglesi **e** italiani speculari (`invoice_number/numero_fattura`, `invoice_date/data_fattura`, `total_amount/importo_totale`, `supplier_name/cedente_denominazione`, `supplier_vat/cedente_piva`, `anno`), `status = imported`, `stato_import = attivo`, `stato_pagamento = da_pagare`, `stato_classificazione = da_classificare`, `stato_finanziario` secondo il metodo del fornitore (banca → `in_attesa_estratto_conto`; cassa con più rate → `provvisoria_rate`; cassa → `da_pagare`; misto → `provvisoria`; altro → `da_verificare`), `xml_raw`, `content_hash` e `content_hash_canonico`, `xml_body_index`, `stato_derivati = da_ricalcolare`.
10. **Assegni**: se c'è un assegno compilato in attesa per quel fornitore/importo, la fattura si lega all'intento (`collega_intento_assegno_a_fattura`).
11. **Prima Nota automatica per metodo del fornitore** (`auto_registra_prima_nota`, regola del titolare 07/10/2026), solo se: fattura **non** già pagata, **una sola rata** (un piano a più rate resta provvisorio), P.IVA presente, la data fattura è **dopo** la «data limite» del report del titolare (`data_limite_dichiarazioni`: fino all'ultima operazione del suo report «Fatture ricevute» comanda il report, non il metodo), il fornitore esiste ed **non** ha `esclude_cassa_banca` né `cessato` (in quel caso la fattura resta fiscalmente valida con `esclusa_da_cassa_banca`). Poi:
    - **cassa** → movimento in Prima Nota Cassa **subito**, alla **data della fattura**, `source = auto_metodo_fornitore`, `fonte_data = data_fattura`; la fattura diventa pagata (`pagato, paid, stato_pagamento = pagata, payment_status = paid, stato_finanziario = pagata, importo_pagato = totale, importo_residuo = 0`) e parte l'evento `fattura.pagata` una sola volta. Non si fa per note di credito o importi negativi (un'entrata di cassa automatica sarebbe un rimborso inventato).
    - **banca** → cerca nell'estratto conto un'**uscita** con importo **al centesimo** (±0,004), finestra data fattura −5 giorni / +240 giorni, non già riconciliata (un movimento paga **una** fattura), evidenza ufficiale, **numero fattura esplicito e nome fornitore nella descrizione** (o evidenza SDD con fornitore+importo+data). Se la ricerca dà **esattamente un** candidato forte → fattura pagata e riconciliata (`pagata_banca`, `metodo_pagamento = bonifico`, `riconciliato_automaticamente`, `match_score 1.0`); altrimenti una **riga provvisoria** in Prima Nota Banca = l'attesa dell'estratto (`in_attesa_estratto_conto`, `provvisorio`).
    - **assegno** collegato o previsto → pagamento dichiarato, una sola riga di attesa in banca col numero assegno.
    - **misto** o metodo non riconosciuto → resta **provvisoria**; **metodo mancante** → `sospesa_metodo_fornitore_mancante`, `decisione_pagamento_richiesta`, alert `FAT_MP_NON_DEFINITO`, **nessun ripiego su Cassa**.
12. **Nota di credito** (`_collega_nota_credito`): se TD04/TD08 con `DatiFattureCollegate`, cerca l'originale (stesso fornitore, `invoice_number = IdDocumento`, non nota di credito) e collega nei due sensi: `fattura_collegata_id` sulla nota; `note_credito_collegate` e `importo_netto = totale originale − Σ note collegate` sull'originale. Se l'originale non c'è la nota resta non collegata (non blocca). Nelle Righe acquisti lo stato è `collegata`, `trovata_da_collegare`, `da_recuperare`, `riferimento_assente`.
13. **Evento `fattura.created`** (event bus), con 4 effetti: crea la **partita aperta** (`partite_aperte`, scadenziario fornitori), alert fornitore, audit, **righe magazzino** (giacenze). Poi: classificazione per centro di costo e IVA detraibile (3.A.5), `_registra_in_partita_doppia` (libro giornale, `movimenti_contabili`), riscontro anticipo pendente, **pagamento dichiarato dal titolare** (report del titolare arrivato prima dell'XML), **riprocessamento dell'estratto conto** dopo l'import, **collegamento PayPal**, **Ritenute** (proiezione e calcolo, §3.A.6).
14. `stato_derivati = allineato` o `errore` con la lista `derivati_errori` (`prima_nota`, `nota_credito`, `evento_fattura_created`, `pagamento_dichiarato_titolare`, `riconciliazione_banca`, `riconciliazione_paypal`, `ritenuta`, `libro_giornale`).

### 3.A.3 Quadratura dei totali (`fattura_totali.verifica_totali`)
Atteso = imponibile + IVA − sconto merce + rettifica arrotondamento; coerente se |totale documento − atteso| ≤ 0,01 e base − sconto ≥ 0.
- Una riga con `TipoCessionePrestazione = SC` (sconto merce) **positiva con IVA a carico**, e quadratura delle righe per aliquota/natura coi riepiloghi (numeri di linea unici, stessi gruppi, differenze ≤ 0,01), è dedotta dalla merce **solo se** il lordo non quadra già e il totale confermato dal documento coincide con la sottrazione: `criterio = sconto_merce_iva_a_carico`, `imponibile_contabile = imponibile − sconto`, l'IVA fiscale resta intera.
- L'`Arrotondamento` del documento meno quelli dei riepiloghi vale solo se il totale lo conferma: `criterio = arrotondamento_xml`.
- `ScontoMaggiorazione` è già dentro `PrezzoTotale`: non si sottrae due volte. Dati non numerici → `totali_coerenti = false`, criterio `dati_non_validi`.

### 3.A.4 IVA di acquisto: periodo e detraibilità
- **Periodo IVA attribuito** (`iva_engine.attribuisci_periodo_iva`): data operazione = `data_fine_periodo` (o `data_inizio_periodo`) delle righe se presente, altrimenti data documento; data ricezione = ricezione SDI reale → `data_ricezione` → data documento (**mai** la data di import); regole: **D** ricezione in anno successivo → mese di ricezione; ricezione in anno precedente → mese di ricezione; **A** stesso mese → quello; **B** ricezione nel mese successivo **e** (ricezione e registrazione) entro il giorno **15** → mese dell'operazione; **C** in tutti gli altri casi → mese di ricezione. Date mancanti → `DA_VERIFICARE`. Il controllo «12 giorni» (fornitore che emette tardi) è solo documentale, non cambia il periodo.
- **Stato detrazione** (`campi_iva_da_fattura`): `INSERITA_IN_LIQUIDAZIONE` se `iva_utilizzata`; `DA_VERIFICARE` se periodo non attribuibile, o detraibilità non valutata, o dubbio fiscale; altrimenti `DA_INSERIRE` (`INDETRAIBILE` e `RINVIATA` si conservano). `iva_detraibile` si scrive **solo** se classificata (mai 0 di comodo: disarmerebbe il blocco del libro giornale). Dubbio fiscale: centro `99_ALTRI_COSTI`, o detraibilità < 100 % con confidenza < 0,6, o riga con percentuale diversa dalla testata.
- Note di credito entrano nella liquidazione col **segno negativo**.

### 3.A.5 Categorie dei costi (centri di costo, `learning_machine_cdc.py`)
Dopo l'import `handler_classifica_cdc` classifica la **testata** e **ogni riga** (la stessa fattura può avere bevande, detergenti e manutenzione): punteggio = Σ lunghezza delle parole chiave presenti nelle righe/descrizione × 2 (il contenuto pesa il doppio del fornitore); confidenza = min(punteggio/50, 1); senza contenuto: bene strumentale riconosciuto → `15.1` conf 0,65; fornitore noto → conf 0,65; parole chiave nel nome fornitore → min(score/60, 0,6); altrimenti `99_ALTRI_COSTI` conf 0,1. Il «piccolo bene» `5.3` sopra 516,46 € (soglia art.102 TUIR) abbassa la confidenza a 0,4 con avviso «va a cespite». Le **configurazioni dell'utente** (`fornitori_keywords`, 143) prevalgono sulla tabella statica; il profilo fiscale del fornitore (`profilo_fiscale`) adatta la scelta. Riga da verificare se `99_ALTRI_COSTI` o confidenza < 0,6; fattura `da_verificare` se IVA indecisa, righe da verificare, o imponibile non allocato > 0,05.
Centri (codice · detraibilità IVA · deducibilità IRES): 1.1 Caffè e bevande calde 100/100; 1.2 Bevande fredde e alcolici 100/100; 1.3 Materie prime pasticceria; 1.8 Materie prime cucina; 1.4 Semilavorati; 1.5 Gelati e granite; 1.6 Prodotti confezionati (tutti 100/100); 2.1 Energia, 2.2 Gas, 2.3 Acqua, 2.4 Rifiuti (100/100); 3.1 Affitto locale e 3.2 Condominio (IVA **0**, IRES 100); 4.0 Personale (fuori campo IVA); 5.1/5.2/5.4 Manutenzioni (100/100); 5.3 Piccole attrezzature; 6.1 Noleggio auto (IVA **40 %**, IRES **20 %**, tetto annuo **3.615,20 € per contratto**, 70 % se assegnata); 6.2 Carburante (40/20); 6.3 Assicurazione auto (IVA 0, IRES 20); 6.4 Manutenzione auto (40/20); 7.1 Commercialista, 7.2 Consulente lavoro, 7.3 HACCP (100/100); 7.4 Medico competente (IVA 0); 8.1 IVA periodica (IRES 0); 8.2 IMU (IRES 50 %); 8.3 TARI; 8.4 Diritti camerali; 8.5 SIAE; 9.1/9.2 Assicurazioni (IVA 0); 10.1 Telefonia (IRES 80 %, IVA da valutare); 11.1 Commissioni POS, 11.2 Spese bancarie (IVA 0); 11.3 Interessi mutuo; 12.1 Pulizia; 13.1 Imballaggi; 14.1 Omaggi (valore unitario ≤ 50 €); 15.1 Beni strumentali (ammortamento, IRES 0 in corrente); 99 Altri costi. Il cumulo annuo del limite (noleggio) legge le fatture già classificate dello stesso contratto.

### 3.A.6 Ritenute d'acconto, split payment, reverse charge, bollo
- **Ritenuta**: `importo_ritenuta` letto dall'XML; il fornitore si paga al **netto** (3.2); la ritenuta va in F24 (codice 1040). L'import alimenta la proiezione `ritenute_acconto` (`upsert_ritenuta_da_fattura` e poi `ricalcola_ritenuta_fattura` dopo la ricerca del pagamento). Stati nei dati [dati]: `pagata_puntuale` 5, `pagata_con_ravvedimento` 2, `scaduta_da_versare` 5, `f24_associato_da_pagare` 4, `in_attesa_pagamento` 4, `da_pagare` 1 (44 righe in tutto).
- **Split payment (scissione)**: letto come `EsigibilitaIVA = S` nei riepiloghi. Per le **fatture emesse** l'IVA scissa **non** è IVA a debito (la versa l'ente): `iva_a_debito = |IVA| − IVA_scissa`. Per le ricevute non c'è una regola dedicata nel percorso fatture [codice].
- **Reverse charge**: TD16–TD19 sono riconosciuti e descritti; `Natura` (N6.x) è conservata sulle righe e sui riepiloghi; le autofatture (cedente = cessionario) non creano fornitore. Non c'è un motore di doppia registrazione IVA (acquisti/vendite) nel percorso fatture: la gestione è nel libro giornale. [non verificato oltre]
- **Bollo**: nessuna lettura (3.A.1).

---

## 4. Corrispettivi (`/fatture/corrispettivi`)

**Scopo.** Elenco delle chiusure giornaliere del registratore telematico (RT) dell'anno globale, con quadratura dei pagamenti, IVA per aliquota, fatture emesse del giorno e dettaglio. [codice: `Corrispettivi.jsx`, `invoices/corrispettivi.py`, `corrispettivi_parser.py`, `corrispettivi_helpers.py`]

**Dati letti.** `GET /api/corrispettivi?anno&limit=2500` (collezione `corrispettivi`, esclusi `entity_status = deleted` e `status` in `deleted, archived`; ordine per data decrescente; senza filtro anno usa l'anno corrente). A ogni riga si aggiungono `fatture_emesse`, `riga_somma_fatture`, `totale_giorno_con_fatture` (da `fatture_emesse`); se manca l'XML di un giorno con fatture compare una riga «Nessun corrispettivo RT in archivio per questo giorno». [codice]

### 4.1 Come si legge un file COR10 (`parse_corrispettivo_xml`)
1. Pulizia namespace; trasmissione (progressivo, formato, dispositivo = **matricola RT**, P.IVA/CF esercente, data/ora). **Data** = `DataOraRilevazione` (solo la parte data), altrimenti `DataOraTrasmissione`, altrimenti oggi.
2. **Riepilogo IVA** (un blocco per aliquota/natura): base fiscale = `ImportoParziale` **se presente** (è già netto di resi e annulli; uno zero esplicito vale), altrimenti `Ammontare`. `Imposta` è forzata a 0 se c'è `Natura` o `VentilazioneIVA = SI`. Lordo riga = base + imposta. Salva anche `ammontare_xml`, `annulli_xml` (`TotaleAmmontareAnnulli`), `resi_xml`.
3. **Pagamenti** da `Totali`: `PagatoContanti`, `PagatoElettronico`, `NumeroDocCommerciali`. Formati legacy: se entrambi sono 0 legge i `Pagamento` (tipo con POS/CARTA/ELETTRONICO → elettronico, altrimenti contanti); se ancora 0 e c'è `ImportoTotale`, tutto contanti (non per i periodi inattivi).
4. **Non riscosso**: conta **solo** le voci che l'RT scrive (`NonRiscossoServizi/Fatture/DCRaSSN/Omaggio`, `PagatoNonRiscosso`), cercate prima in `Totali`, poi nei riepiloghi, mai in entrambi. Se stanno nei riepiloghi (basi nette) non diventano credito: la giornata resta «da verificare». Mai calcolato come `lordo − (contanti + POS)`.
5. **Totale** = contanti + elettronico + non riscosso dichiarato (se 0: lordo dei riepiloghi).
6. **Quadratura** (`_motivo_scarto_giornata`): quadra se `contanti + POS + non riscosso = lordo riepiloghi` al centesimo, oppure se `... − annulli lordi = lordo` (l'RT di Ceraldi, matricola 99MEY026532, lascia gli annulli **dentro** i pagamenti; annullo lordo = (annulli+resi) × (1 + aliquota/100), con aliquota 0 se natura/ventilazione).
   - **Annulli nei pagamenti** (`annulli_nei_pagamenti`): il venduto vero è il lordo dei riepiloghi; **contanti = lordo − POS − non riscosso** (lo scontrino annullato non è denaro in cassa); i valori stampati restano in `pagato_contanti_rt`/`pagato_elettronico_rt`. Se i contanti risultano negativi → scarto.
   - Annulli maggiori dell'eccedenza dei pagamenti → registrata, contanti = venduto − POS, la parte non spiegata (`annulli − eccedenza`) è «da verificare».
   - **Venduto > pagamenti senza voce che lo spieghi** (titolare 05/11/2026): la giornata si **registra** col venduto e l'IVA del file; la differenza è `differenza_da_verificare`, né non riscosso, né credito, né cassa; la pagina la colora (confronto con lo scontrino cartaceo). Prima 57 giornate 2025–2026 erano scartate (anche per 1,20 €).
   - Pagamenti oltre il venduto più gli annulli → **scartata** con `motivo_scarto` (`MOTIVO_NON_RISCOSSO_NON_QUADRATO` / `..._NON_DICHIARATO`).
   - Voci non supportate (`ScontoApagare`, `PagatoTicket`, `BeniInSospeso`, `TotaleDaFattureRT`, non riscosso nei riepiloghi, annulli senza `ImportoParziale`) → `componenti_fiscali_da_verificare`, `quadratura_pagamenti_status = NON_VERIFICABILE`, scarto «componenti fiscali non supportate».
7. Stato quadratura pagamenti: `NON_VERIFICABILE` (componenti non supportate o nessun riepilogo/pagamenti), `ERRORE` (scarto), `DA_VERIFICARE` (differenza), `VERIFICATA`. Stato IVA: `VERIFICATA` se ogni riepilogo ha `Imposta` **scritta** e `imponibile + IVA = totale`; `ERRORE` se non quadra; `NON_VERIFICABILE` se l'imposta manca (**mai scorporata dal lordo**). `iva_source = XML_STAMPATO` o `NON_DISPONIBILE`.
8. **Chiave** `corrispettivo_key = PIVA_data_matricola_progressivo` (maiuscolo, senza spazi, `/` → `-`); se troppo corta usa un hash md5 del file. Versione parser `corrispettivi_xml_v5_differenza_da_verificare`. Tutti gli importi sono salvati anche in centesimi interi (`*_cents`).

### 4.2 Ingresso, deduplica e scritture (`ingest_corrispettivo_parsed`)
- File accettati: XML singolo, bulk, ZIP, CSV (import CSV AdE provvisorio), inserimento **manuale provvisorio** (`POST /manuale`, `stato = provvisorio/manca_xml`, `source` in `manuale_serale, manuale, manual_entry`) e la chiusura RT dalla cartella unica Drive (`e_chiusura_rt`).
- Se il parser ha `motivo_scarto` la giornata **non si registra** (azione `scartato`, motivo mostrato; il file resta fra gli errori).
- **Anti-doppione a 4 livelli** (`_find_existing_corrispettivo`, esclusi cancellati/archiviati): 1) stessa chiave XML; 2) stessa data + stessa matricola (se la riga trovata non è un'altra chiusura con la sua chiave); 3) stessa data + totale ±0,01; 3b) l'XML promuove la chiusura **manuale serale** provvisoria dello stesso giorno anche con totale diverso (prima i contanti entravano due volte: 310 + 300); 4) la «giornata senza documento» (chiusura storica) dello stesso giorno con gli stessi contanti. Una chiusura XML vuota non sostituisce nulla.
- Promozione manuale → XML: `stato = definitivo_xml`, `totale_xml`, `data_import_xml`; restano `totale_manuale` e `data_inserimento_manuale`. Una giornata storica senza documento superata dall'XML entra come riga propria e la vecchia si **ritira** dopo (l'incasso non manca mai).
- Inserimento atomico per chiave (`find_one_and_update` con upsert `$setOnInsert`): due upload simultanei non creano due documenti. Poi: archivia le dichiarazioni manuali del giorno, cancella le righe di Prima Nota del corrispettivo, ricrea le scritture, `_check_coerenza_pos` (confronto elettronico/accredito Nexi, non bloccante), libro giornale.
- **Scritture in Prima Nota** (`registra_corrispettivo`, modello POS del 18/07/2026 e 07/08/2026):
  - **Cassa**: **una sola entrata** = `pagato_contanti` (categoria «Corrispettivi», `source = corrispettivo_import`, dettaglio contanti/elettronico/matricola/n. documenti, imponibile e IVA del file o `None`). Se i contanti sono 0 **nessuna** riga. Se nessuna quota è dichiarata (RT legacy) il totale va tutto in cassa «non scomposto». Idempotente per `corrispettivo_id` o data + matricola. Se l'origine è XML sostituisce la chiusura serale scritta a mano coincidente per importo/direzione/data (altrimenti proposta).
  - **POS**: l'**XML non genera mai** un'uscita POS per circuito (non sa quanta parte sia Numia e quanta SumUp). Se esiste una chiusura reale del terminale, per **ogni circuito** una riga in Banca «Credito verso <gestore> — POS gg/mm/aaaa» (`source = trasferimento_pos`, `natura = credito_pos`, `in_transito`, conto di credito 15.07.xx, `trasferimento_id` per circuito). Senza chiusura reale: stato `attende_chiusura_pos_reale` **e**, per decisione del titolare 02/10/2026, il credito si apre comunque dall'elettronico XML sul gruppo 15.07 «circuito non noto» (`senza_chiusura_terminale`, `fonte_credito = xml`); la chiusura del terminale lo sostituisce se i totali coincidono al centesimo, altrimenti resta con la differenza; l'accredito in banca lo chiude. L'accredito dell'estratto **non** crea mai un'entrata: riconcilia il credito del giorno.
  - `corrispettivi` riceve `prima_nota_id`, `prima_nota_cassa_id`, `prima_nota_banca_id`.

### 4.3 Che cosa mostra la pagina [codice]
- Riepilogo (a scomparsa): **Totale** = Σ `totale` (o imponibile+IVA); **Pagato cassa** = Σ `pagato_contanti`; **Pagato POS** = Σ `pagato_elettronico`; **IVA** e imponibile: per riga, imponibile = `totale_imponibile` o somma `ammontare/imponibile` delle righe; IVA = `totale_iva` o Σ `imposta`; caso legacy (vecchi record con `totale_iva` > 50 % del totale e senza righe) = `totale_iva` è in realtà l'imponibile e l'IVA si ricava per differenza. L'etichetta «IVA 10 %» è fissa (bar/pasticceria).
- **Badge di controllo giornata** (`controlloGiornata`): `annulli` (annulli nei pagamenti, importo annulli); `annulli_da_verificare`; `alta` (differenza da verificare ≥ **50 €**, rosso); `da_verificare` (< 50 €, giallo); «Quadra» solo se `VERIFICATA`; altrimenti «Non verificabile». Filtri: Tutte / «Da controllare con lo scontrino» / «Con annulli». Deep link `#selected=<id>`.
- **Dettaglio**: dati generali (data, matricola, P.IVA, n. documenti), pagamenti, IVA, spiegazione del controllo, **fatture emesse del giorno** («compresa nel corrispettivo» in verde non si somma; «in più del corrispettivo» in giallo si somma; riga «Corrispettivo X + fattura n Y = Totale giorno Z»), provenienza (file, SHA-256, parser, stato), riepilogo per aliquota (aliquota %, natura, imponibile, imposta, totale).
- **Azione**: per le fatture «in più» non incassate/acconto, 3 tasti **Contanti / Carta (POS) / Bonifico** (`POST /api/invoices/emesse/{id}/metodo-incasso`, solo admin): il metodo NON si legge mai dalla fattura (titolare 06/11/2026); fonti in ordine: scelta del titolare sulla fattura → anagrafica `fornitori` per P.IVA (`cassa/contanti`→contanti, `banca/bonifico`→bonifico, `carta/pos`→carta) → «da definire». Cambio rifiutato se esiste un incasso registrato. Contanti: entrata in Cassa del giorno **solo** con la conferma del titolare «non nei corrispettivi»; carta: con gli incassi POS; bonifico: in attesa di riconciliazione bancaria.
- Altri endpoint della famiglia [codice]: `GET /periodo`, `/totals`, `DELETE /{id}` (soft), `hard-delete(+bulk)`, `elimina-duplicati`, `cleanup-duplicati-forte`, `GET/POST/DELETE /chiusure` (giorni di chiusura attività: ferie/ristrutturazione, non «giorni non caricati»), `GET /manuali-senza-xml`, `POST /aggiorna-stati-mancanti`, `POST /normalizza-pagamenti`, `POST /import-csv`.

### 4.4 Casi limite
Più chiusure RT nello stesso giorno sono righe distinte (chiave = id, mai la sola data). Il lordo `totale` non è mai un ricavo (Dashboard usa l'imponibile). `stato_import = archivio_storico` o `status` archiviata esclude dai calcoli. Un file senza imposta resta registrato ma «NON_VERIFICABILE» per l'IVA e rende non attendibile il mese nella liquidazione.

### 4.5 Numeri reali [dati]
584 documenti totali; validi: **2025 → 356 giornate** (311 senza quadratura calcolata, 38 `DA_VERIFICARE`, 7 `VERIFICATA`; 940.000 € lordi circa, IVA ~85.400 €); **2026 → 228 giornate** (203 senza stato, 22 `DA_VERIFICARE` per 69.236,49 €, 3 `VERIFICATA`; 639.977 € lordi; IVA ~58.180 €). Tutte `stato = definitivo_xml`. Prima Nota cassa 2026: 220 entrate `corrispettivo_import` (190.192,10 €). Prima Nota banca 2026: 385 crediti `trasferimento_pos` (694.031,78 €), 101 `chiusura_credito_pos` (189.931,17 €), 101 `accredito_payout` (188.407,58 €). `pos_chiusure_audit` 557, `chiusure_pos_manuali` 296.

### Nel nuovo
**Parziale.** `corrispettivi_elenco`/vista `corrispettivi` (sola lettura dal 2026): data, progressivo, cassa, venduto, IVA, contanti, elettronico, non riscosso, resi, annulli, con totali. **Mancano**: quadratura dei pagamenti e i 4 stati/badge, contanti = lordo − POS con annulli, differenza «da verificare» con soglia 50 €, il dettaglio per aliquota, la provenienza (file/sha/parser), le fatture emesse del giorno con la riga «corrispettivo + fattura = totale giorno» e il metodo di incasso, i giorni senza RT, il filtro «da controllare», la generazione automatica della Prima Nota (cassa contanti + credito POS per circuito) e la chiusura POS serale.

---

## 5. Verifica fatture estere (`/fatture-estere-verifica`)

**Scopo.** Coda di controllo delle fatture di fornitori **esteri** che arrivano solo come **PDF via email** (lo SDI è solo italiano) e vengono lette da un'AI: il titolare conferma o corregge e, per ogni fornitore, si costruisce un rating di affidabilità della lettura. [codice: `FattureEstereVerifica.jsx`, `fatture_estera_verifica.py`, `process_fattura_estera_pdf`]

**Dati.** `GET /api/fatture-estere/da-verificare` (invoices con `verifica_ai = in_attesa`, max 200, per `created_at` decrescente); `GET /verificate` (`verifica_ai` in `confermata`/`corretta`, per `verifica_ai_at`, limite 50–200, con stato pagamento e candidati PayPal); `GET /affidabilita`; scrive `invoices`, `fatture_estere_verifiche`, `partite_aperte`. [codice]

**Logica di ingresso.**
1. Il PDF arriva dalla posta (`email_gmail_estera`) o da Documenti. `process_document_from_base64(..., document_type="fattura")` (estrattore AI, stessa chiave API degli altri documenti) restituisce numero, data, fornitore (denominazione, P.IVA, codice fiscale, indirizzo), cliente, totale, imponibile, IVA, descrizione righe.
2. Se l'estrazione fallisce o mancano numero **e** totale: nessuna fattura creata, il PDF resta solo archiviato (meglio che dati inventati). Importi non obbligatori: `parse_amount(required=False)`.
3. **Esclusione** se il fornitore sembra italiano: P.IVA che inizia per `IT` o di 11 cifre → `fattura_italiana_pdf` («arriva come XML dallo SDI»).
4. Importata con la pipeline condivisa `import_parsed_invoice` (stessa deduplica, stesso fornitore con validatore P.IVA **estera**, stessa Prima Nota provvisoria, stesso event bus), `tipo_documento` vuoto, `divisa` EUR, nessuna riga/riepilogo IVA; poi marcata `verifica_ai = in_attesa` con `documento_inbox_id` e alert `FAT_ESTERA_DA_VERIFICARE` (link `/fatture-estere-verifica`).

**Azioni.**
- **Conferma / Correggi** (`POST /{id}/verifica`): si possono correggere `invoice_number, invoice_date, supplier_name, supplier_vat, imponibile, iva, total_amount` (importi con parser dei numeri italiani; il totale è obbligatorio). Se un campo non è toccato resta quello dell'AI. Esito `confermata` (nessuna correzione) o `corretta` (con `verifica_ai_campi_corretti`). Cambiando numero/P.IVA/data si ricalcola `invoice_key` e `anno`. Se cambia il totale e la partita aperta non ha pagamenti (`residuo = importo_originale`) si aggiorna la partita. Si scrive una riga in `fatture_estere_verifiche` (fattura, P.IVA, nome, esito, campi corretti, data). Poi **ricalcolo contabile**: ri-esegue classificazione e IVA detraibile; se il conto di costo o il totale della scrittura del libro giornale non tornano più, **storna** la registrazione (mai corretta sul posto) e la **ri-registra**. Quindi tenta il collegamento PayPal automatico.
- **Collega PayPal** (`POST /{id}/collega-paypal`): sulle verificate senza pagamento si propongono i pagamenti PayPal **candidati** (importo al centesimo); il titolare sceglie la transazione. Errore 409 `PAYPAL_NON_COLLEGABILE` con motivo.
- **Stato pagamento delle verificate** (`_stato_pagamento_verificata`): `paypal` («PayPal · addebito in banca trovato» o «collegato · addebito da trovare»); `cassa` («Pagata in cassa»); `banca_dichiarata` (movimento da trovare), `carta`, `banca` (movimento collegato); `pagata`; altrimenti `da_collegare` («Pagamento da collegare»). Il bonifico si cerca nell'estratto conto.
- **Affidabilità**: per fornitore (P.IVA) `totale` verifiche, `corrette` = quelle con esito `confermata`, `percentuale_corrette = round(100 × corrette / totale, 1)`.

**Numeri reali** [dati]: 39 fatture con `verifica_ai = confermata`, 0 in attesa, 0 corrette; 39 righe in `fatture_estere_verifiche`, tutte `confermata`.

**Nel nuovo.** **Parziale.** `fatture_estere_elenco` mostra per anno fornitore + paese, numero, data, totale in valuta, tipo (beni/servizi), partita IVA estera, imponibile, IVA o inversione contabile, **proposta per il commercialista con scadenza di integrazione**, data di ricezione, pagamento PayPal/banca/da agganciare, anomalie, originale su Drive. È una lettura diversa (integrazione/autofattura per il commercialista) e **non** ha: conferma/correzione dei campi letti dall'AI, rating di affidabilità per fornitore, ricalcolo e storno del libro giornale dopo la correzione, scelta del pagamento PayPal fra i candidati. [non verificato se il lettore AI esiste nel nuovo]

---

## 6. Fatture emesse (`/fatture/emesse`)

**Scopo.** Le fatture che Ceraldi **emette** (il cedente ha la nostra P.IVA): archivio, aggancio al corrispettivo, decisione «già nei corrispettivi sì/no», incassi, clienti. [codice: `FattureEmesse.jsx`, `invoices_emesse.py`, `fatture_emesse.py`, `incassi_fatture_emesse.py`, `foglio_corrispettivi_fatture.py`]

**Dati.** `GET /api/invoices/emesse?anno` (collezione `fatture_emesse`, solo attive, senza `xml_raw`/`righe`, per data+numero decrescente, riepilogo: n., totale, per stato aggancio, corrispettivi da confermare, con IVA a debito, acconti da incassare); `GET /clienti`; `GET /incassi/promemoria`; `GET /{id}/vista` (foglio leggibile ASSO) e `?scarica`; XML originale; `GET /elenco-senza-scontrino?anno&mese`. [codice]

### 6.1 Come si registra (`registra_fattura_emessa`)
1. Riconosciuta all'import (cedente = nostra P.IVA, `IT` ignorata). Senza numero o data → errore.
2. `id = id_fattura_emessa(numero, data)` stabile (stessa fattura da un'altra copia = stesso id). `cerca_doppione`: stesso id + stesso `sha256` → doppione; stesso numero e data ma **cliente o totale diversi** → conflitto, **nulla sovrascritto**, errore a parole.
3. Cliente: anagrafica `clienti` (`salva_cliente`, id da P.IVA/CF/denominazione).
4. **Scontrino dalla causale** (`scontrino_da_xml`): cerca nella causale e nelle descrizioni righe una **data** (formati `gg/mm/aaaa`, `gg-mm-aaaa`, `gg.mm.aaaa`, «12 gennaio 2026») **e** un **numero** `NNNN-NNNN` (es. «scontrino 0123-0456»), ma il numero solo se compare la dicitura («scontrino/scontino/sc.../corrispettiv»). Se la dicitura manca la data non vale («DATA BUONO 12/12/2023» non è uno scontrino).
5. Esito dallo scontrino: `con_scontrino` (data **e** numero) → già nei corrispettivi, `pagato = true`, `stato = incassata_con_scontrino`; `ambigua` (dicitura senza numero/data) → proposta «sì, da confermare»; `senza_scontrino` → proposta «no, da confermare».
6. Salva imponibile, IVA, totale, righe, riepilogo IVA, causale, modalità e **tutte** le rate di pagamento, hash, file. Poi `aggancia_corrispettivo` e l'avviso `segnala_emessa` (attesa decisione).

### 6.2 «È già nei corrispettivi?» (`stato_corrispettivi`, ordine di precedenza)
1. Dichiarazione del titolare (`corrispettivo.dichiarazione_titolare`) → vale, `confermato = true`.
2. Corrispettivo scelto a mano (`scelto_da_titolare` + `corrispettivo_id`) → sì, confermato.
3. Vendita autonoma documentata (`confermata` + documento prova + motivo + chi) → no, confermato.
4. Scontrino con data **e** numero nell'XML → sì, confermato (fonte XML).
5. Dicitura senza numero/data → proposta **sì** (non confermata).
6. Nessuna dicitura → proposta **no** (non confermata).
Le proposte valgono **già nei calcoli** (se «no»: IVA a debito e ricavo), ma la fattura resta fra le «da verificare» finché il titolare non conferma. Testi: «già nei corrispettivi: non aumenta ricavi né IVA» / «non nei corrispettivi: genera IVA a debito e ricavo».
- **Effetti sui numeri**: ricavo = imponibile e IVA a debito = |IVA| − IVA scissa (`EsigibilitaIVA = S`), con segno negativo per TD04/TD08; fatture con importi illeggibili, data mancante o IVA ignota sono «da verificare» e rendono ignoto il periodo (Dashboard ricavi `None`, IVA del mese `DATI_MANCANTI`).

### 6.3 Aggancio al corrispettivo (`_aggancio_calcolato`)
Mai riscritto se `scelto_da_titolare`. Senza scontrino data+numero → `DA_VERIFICARE` («manca riferimento esplicito allo scontrino»). Con scontrino: cerca i corrispettivi di quel giorno: **uno** → `SODDISFATTO` (collegata, `corrispettivo_id`, totale); **più** → `DA_VERIFICARE` con candidati; **nessuno** → `ATTESO` («corrispettivo non arrivato»). Una fattura `autonoma` → `NON_APPLICABILE` («vendita autonoma documentata»). Scrittura con lock e `versione_incassi` (compare-and-set).

### 6.4 Azioni dell'utente [codice]
- **Già nei corrispettivi: Sì / No** (`POST .../gia-in-corrispettivi`, solo admin): scrive `gia_in_corrispettivi`, `incide_su_ricavi = !valore`, `corrispettivo.dichiarazione_titolare`, riga di `storico`, senza quote: aggiorna anche `pagato/stato_pagamento/stato` (sì → `pagata/incassata_con_scontrino`; no → `non_pagata/da_incassare`). Rifiutato se «sì» ma esiste già un incasso in contanti in Prima Nota Cassa per quella fattura (andrebbe stornato prima: si conterebbe due volte). Ripetere la stessa scelta non scrive.
- **Scegli il corrispettivo** (candidati da −3 a +3 giorni dallo scontrino; `POST .../corrispettivo`): vince sempre su ogni aggancio automatico.
- **Vendita autonoma con prova** (`POST .../vendita-autonoma`): richiede documento in `documents_inbox` (non cancellato), motivo e conferma esplicita «ho verificato l'assenza del corrispettivo»; rifiutato se è già nei corrispettivi (409). Scrive `vendita_autonoma`, `gia_in_corrispettivi = false`, `incide_su_ricavi = true`, `corrispettivo.NON_APPLICABILE`, storico.
- **Metodo di incasso** (contanti/carta/bonifico): vedi §4.3.
- **Storno incasso** (`GET /{id}/incassi/{mov}/storno` anteprima, `POST .../storna` con motivo): storna l'**intero** movimento (tutte le fatture che salda), riprendibile; richiede admin.
- **Riconciliazione incassi** (`POST /incassi/riconcilia?anteprima=true|false`): collega i bonifici in **entrata** alle fatture citate in causale (numero fattura riconosciuto come serie/progressivo/anno: «FPR 18/25»; rifiuta note di credito e suffissi; acconto se la causale contiene `ACCONT*`/`ANTICIP*`; rimborso `RIMBORS*/STORN*/RESTITU*`). Alert `INC_FATTURA_EMESSA_MANCANTE` / `..._DA_VERIFICARE`; `promemoria` = fatture citate ma mancanti.
- **Elenco mensile senza scontrino** per il commercialista (`/elenco-senza-scontrino`, e `POST .../comunicato` registra l'invio, non la conferma fiscale). `POST /riallinea`: rete di sicurezza (passive sbagliate, agganci aperti).
- Scarica fattura leggibile / XML.

### 6.5 Stato di incasso (`stato_incasso`, sempre ricalcolato dalle quote)
`non_applicabile` (TD04, TD08, TD27); `dato_non_disponibile` (totale illeggibile); dovuto = totale cliente senza IVA scissa; con quote: `incassata` (residuo 0: «Incassata in cassa/banca») o `acconto_ricevuto_saldo_da_incassare`; senza quote: `incassata_al_banco` se è nei corrispettivi, altrimenti `da_incassare`.

### 6.6 Numeri reali [dati]
25 fatture emesse. 2022: 1 (6.492,50 €, IVA 1.170,78), 2023: 3 (15.010,30 €), 2025: 19 di cui 15 `incassata_con_scontrino` e collegate (2.742,20 €) e 4 `da_verificare`, 2026: 2 `incassata_con_scontrino` (45,00 € in stato `ATTESO`, 45,30 € `SODDISFATTO`). 8 fatture (1 del 2022, 3 del 2023, 4 del 2025) risultano `DA_VERIFICARE` per il corrispettivo (quindi la card ricavi della Dashboard mostrerebbe «Dato non disponibile» sul totale se cadono nel periodo).

### Nel nuovo
**Parziale/molto ridotto.** Elenco `fatture_emesse` (numero, data, cliente, tipo, totale, marcatura «storico» prima del 2026). **Mancano**: lettura dello scontrino dalla causale, la decisione sì/no «già nei corrispettivi» con proposta/conferma e storico, l'aggancio al corrispettivo del giorno, la vendita autonoma con prova, i metodi di incasso, gli incassi da bonifico e storno, i clienti, l'elenco mensile senza scontrino per il commercialista, la vista leggibile, l'impatto sui ricavi e sull'IVA a debito.

---

## 7. Righe acquisti (`/fatture/righe`)

**Scopo.** Tutte le **righe** delle fatture di acquisto in un'unica lista in sola lettura, con classificazione (natura, categoria, conto, centro di costo, destinazione) proposta dall'AI o confermata dal titolare, e collegamento agli articoli di Lotti. Nessun secondo archivio: le righe si ricostruiscono ogni volta da `invoices.linee`. [codice: `RigheAcquisti.jsx`, `righe_acquisti.py`, `agenti_proposte.py`, `righe_acquisti_lotti.py`]

**Dati.** `GET /api/righe-acquisti?anno&fornitore&testo&natura&conto&metodo&stato_ai&anomalie&skip&limit≤200`; `GET /classificazione/stato` (admin); `POST /classificazione/giro?limit` (admin, 1–50); `POST /classificazione/{riga}/decisione`; `GET /prodotti-lotti?q`; `GET /proposta-categoria?categoria`; `GET/PUT /regole-categoria`; `POST /{riga}/prodotto-lotti`; `GET /{riga}/proposta-lotti`. [codice]

**Logica passo per passo** (`costruisci_righe`):
1. Legge **tutte** le fatture attive (`FILTRO_FATTURA_ATTIVA`, senza XML/foto), ordinate per `invoice_date` decrescente. Nessuna deduplica per hash (solo il filtro «attiva»).
2. Per ogni riga `linee[i]`: `id = {fattura_id}:{numero_linea o indice+1}`; descrizione originale (`descrizione_originale` o `descrizione`), descrizione normalizzata (minuscolo, senza accenti/punteggiatura), codici articolo, fornitore, P.IVA, numero e data fattura, anno, tipo documento, ordini/contratti/DDT della fattura, quantità, UM, prezzo unitario, sconti/maggiorazioni, **imponibile** (`prezzo_totale` o `imponibile`), **aliquota IVA**, natura IVA, **imposta = imponibile × aliquota / 100** (solo se c'è aliquota e **non** c'è `Natura`; totale = imponibile + imposta, altrimenti totale = imponibile), valuta, **piano di pagamento dichiarato** (rate XML con descrizione MP01 Contanti ... MP23 PagoPA; se mancano le rate usa `modalita_pagamento_xml`), `metodo_previsto` (`metodo_pagamento` della fattura, quindi spesso «sospesa»), `metodo_effettivo`.
3. **Classificazione** (`_classificazione_linea`): `CONFERMATA` se la riga ha `classificazione_confermata`; `PROPOSTA` se ha `proposta_ai`/`classificazione_ai`; altrimenti `DA_VERIFICARE`. I campi sono natura, categoria, conto, centro di costo, destinazione operativa, confidenza, spiegazione, regola, versione. Le decisioni vere stanno nella collezione `righe_acquisti_classificazioni` e si sovrappongono alle righe (`sovrapponi_classificazioni`).
4. **Anomalie** per riga: `descrizione_assente`; `hash_originale_assente`; `identita_documentale_da_verificare` (collisione o revisione duplicati); `nota_credito_<stato>` se la nota non è collegata; `identita_riga_ambigua` (stesso id riga ripetuto: la `chiave_visuale` aggiunge `#occorrenza-N`).
5. **Nota di credito** (`_stato_nota_credito`): `collegata` (c'è `fattura_collegata_id`); `trovata_da_collegare` (stesso fornitore + numero normalizzato = `IdDocumento` della fattura collegata, anche con più candidati: prende la più recente); `da_recuperare` («carica o recupera la fattura X del Y; la nota resta DA_VERIFICARE»); `riferimento_assente` (nessun `DatiFattureCollegate`).
6. Filtri (tutti sull'insieme costruito): anno, fornitore (nome o P.IVA), testo (descrizione, numero fattura, ordini, codici articolo), natura (natura IVA/natura/categoria), conto (conto/centro/destinazione), metodo di pagamento (codice o descrizione fra i `pagamenti_dichiarati`), stato AI, solo anomalie. Paginazione 200; il pulsante «carica altre» passa `skip`. Conteggi `da_verificare` e `anomalie`.

**Classificazione AI** (`agenti_proposte.giro_righe_acquisti`, versione prompt 1): lavora a lotti, salva solo **proposte**, **mai scritture contabili**; un client unico con timeout, ritentativi, tetto giornaliero (`AGENTI_AI_TETTO_GIORNALIERO`, default 200 chiamate, giorno di Roma), cache per SHA-256 + versione prompt, `usage` in `agenti_ai_chiamate`; spento con `AGENTI_AI=false` o senza chiave. Nature ammesse: prodotto, ingrediente, servizio, trasporto, sconto, arrotondamento, utensile, attrezzatura, cespite, pulizia, cancelleria, canone, consulenza, spesa, reso, altro. L'impronta della riga è deterministica; l'identità-regola evita di estendere una scelta a tutto un fornitore.

**Azioni.**
- **Decisione** (`POST /classificazione/{riga}/decisione`: azione conferma/correggi/rifiuta, motivazione, correzione, regola fiscale): scrive il record di classificazione; errori 404 (proposta non trovata) e 400 (non applicabile).
- **Collega a un articolo di Lotti** (`POST /{riga}/prodotto-lotti`): in un gesto solo: 1) scrive la conferma dell'articolo (`articoli_fattura.conferma_articolo`, unico scrittore di `nome_mapping`: da lì Lotti popola magazzino, FIFO e lotti); 2) conferma la classificazione della riga (natura, categoria, destinazione, conto, centro: ogni campo lo corregge il titolare; se non lo tocca conto e centro vengono dalla **regola per categoria**, altrimenti **restano vuoti**, mai un valore plausibile); 3) **estende** la stessa conferma alle altre righe dello **stesso fornitore con la stessa descrizione esatta** che non hanno ancora una decisione umana (max 500). Flag «non è un cespite» (shopper, buste, materiale di consumo): letto dai due punti che creano cespiti da una fattura.
- **Regole per categoria** (`PUT /regole-categoria/{categoria}`): conto e centro di costo per categoria di Lotti; partono **vuote**, le dice il titolare (la collezione `righe_acquisti_regole_categoria` ha 0 righe nei dati). La proposta (`proponi`) suggerisce categoria e natura **dal nome** (materiale di consumo non alimentare né ammortizzabile: imballi → conto 55.01.09, ecc.) e resta una proposta.

**Numeri reali** [dati]: **13.429 righe** nelle 2.491 fatture attive 2025–2026 (e pochi anni prima); `agenti_proposte`: 228 in stato `proposta`, 21 `confermata`; **nessuna riga** nei dati porta `proposta_ai` o `classificazione_confermata` dentro `linee` (le decisioni vivono a parte); `righe_acquisti_regole_categoria` e `righe_acquisti_classificazioni`: 0 righe nell'estratto controllato. Quindi quasi tutte le righe sono `DA_VERIFICARE`.

### Nel nuovo
**Parziale.** `fatture_righe` (500 righe recenti): descrizione, quantità, UM, prezzo unitario, aliquota IVA, totale, con ricerca per descrizione. **Mancano**: filtri (anno, fornitore, natura, conto, metodo, anomalie), imposta calcolata e natura IVA, piano di pagamento dichiarato, stato nota di credito, anomalie, classificazione (proposta AI, conferma, correzione), regole per categoria, collegamento a Lotti e propagazione alla stessa descrizione dello stesso fornitore, link all'originale.

---
