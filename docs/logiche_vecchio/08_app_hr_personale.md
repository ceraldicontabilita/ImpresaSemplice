# App del PERSONALE del vecchio gestionale (`frontend_hr` + `app/hr`): logiche di funzionamento

Data analisi: 21/11/2026. Solo lettura: nessuna modifica al codice vecchio né ai database.

**Come leggere le etichette.**
- **[codice]** = letto nel codice di `/home/user/gestionalecloud` (frontend_hr/src, app/hr, app/services).
- **[dati]** = visto nel vecchio database (progetto `lohczjdiawjryuopncwc`, schema `hr`, solo SELECT). Solo conteggi e nomi di campi: nessun dato personale.
- **[non verificato]** = non provabile da qui (il sito live ha il login e non lo abbiamo; l'ambiente Render può avere un database diverso da quello letto).
- **Nel nuovo** = confronto con `/home/user/ImpresaSemplice` (`public/index.html`, `public/portale.html`, `supabase/migrations/`, `docs/`): **presente / parziale / mancante**.

Frasi corte, perché il titolare legge dal telefono.

---

## Indice

0. Com'è fatta l'app (rotte, ruoli, archivio, modalità «solo PDF», schermate morte)
1. Landing (`/hr/`)
2. Accesso: portale con PIN, accesso amministratore, ruoli
3. Pannello di controllo (dashboard) e Avvisi & Scadenze
4. Anagrafica (scheda, cessazione, PIN, orario contrattuale, riduzione orario, export per anno)
5. Presenze (foglio mensile a due righe)
6. Ferie & Permessi (calendario, richieste, saldi)
7. Turni (settimana, configurazione, generatore, sostituzioni, onomastici)
8. Timbrature (sede, GPS, validazione)
9. Missioni
10. Documenti (fascicolo, carico automatico, attestati HACCP, posta)
11. Assunzione & Contratti (CCNL, modelli, iter firma)
12. TFR (situazione, simulatore, acconti, liquidazione, netto/lordo)
13. 13ª e 14ª
14. Paghe: Archivio paghe / Cedolini & Bonifici, Bonifici da associare, Posizione collaboratore, Fascicolo mensile, Bonifici effettuati
15. Archivio completo salari (HR workspace)
16. Calcola F24
17. Diagnostica e Impostazioni
18. Portale del dipendente (tutte le schede)
19. Automatismi di sistema (scheduler, bus eventi, UNILAV, dimissioni, malattia, posta)
20. Cose che nel vecchio non esistono più o non sono collegate
21. Riepilogo «Nel nuovo»: che cosa manca, in ordine di importanza
22. Numeri reali (vecchio database)

---

## 0. Com'è fatta l'app

**Montaggio.** [codice] `app/hr/main.py` è una sotto-applicazione FastAPI montata a `/hr` dentro GestionaleCloud. Il frontend è Vite con `base /hr/`, servito da `frontend_hr/dist`. Le API stanno sotto `/hr/api/...`.

**Rotte del frontend** [codice, `main.jsx`]:
- `/hr/` = Landing.
- `/hr/portale` = Portale collaboratori (PIN).
- `/hr/dipendenti` e `/hr/dipendenti/:page` = gestione, solo `admin`.
- `/hr/dipendenti/turni` = `admin` oppure `responsabile_turni`. Il responsabile non può aprire nient'altro.

**Pagine del menu** [codice, `App.jsx`]: `hr-workspace` (Archivio completo salari), `dashboard`, `diagnostica`, `anagrafica`, `presenze`, `ferie-permessi`, `turni`, `missioni`, `timbrature`, `paghe-bonifici`, `bonifici-da-associare`, `posizione-dipendente`, `fascicolo-mensile`, `calcola-f24`, `mensilita-aggiuntive` (13ª e 14ª), `tfr`, `documenti`, `assunzione`, `bonifici-banca`, `impostazioni`. Voci del menu a cassetto in 4 gruppi: Persone e contratti / Presenze e organizzazione / Paghe e pagamenti / Panoramica e impostazioni.

**Caricamento dati per pagina** (`PAGE_DATA`) [codice]: la pagina chiede solo le liste che le servono (dipendenti, ferie, turni, missioni, documenti, stats, ordine). Se una lista non arriva, mostra l'errore «Alcuni dati del personale non sono disponibili» e il bottone «Riprova».

**Ruoli e token** [codice]:
- Il token è un JWT in `localStorage` (`pt_token`, `pt_role`, `pt_name`). Un 401 riporta al portale.
- Ruoli validi: `dipendente`, `responsabile_turni`, `admin` (`RUOLI_VALIDI`).
- L'admin non ha un PIN in HR: entra con la sessione del Gestionale (`GET /hr/api/auth/session`, cookie ERP) e riceve un token HR di 7 giorni, legato al `sid` della sessione ERP (il logout del Gestionale lo revoca).
- Il responsabile turni può chiamare solo 21 rotte elencate in `_ROTTE_RESPONSABILE_TURNI` (anagrafica in lettura, ordine, ferie in lettura, tipi turno, assegnazioni, config turni, onomastici, chiusura pomeridiana, `POST /presenze/batch`). Sulla lista dipendenti perde IBAN, email, telefono, stipendio, data di nascita, indirizzo, codice fiscale.

**Archivio dati** [codice, `db_supabase.py`]: ogni «collection» è una tabella `hr.app_<nome>` con una sola colonna `doc jsonb`. I filtri si applicano in Python (operatori `$in $ne $gt $or…`). Cache in memoria per tabella con firma (conteggio + xmin), rinfrescata ogni 15 s. Conseguenza: nessun vincolo, nessun indice, nessuna chiave esterna; la «verità» sta nel codice, non nello schema. Le tabelle vive nel vecchio database sono 44 `hr.app_*` [dati].

**Modalità «solo archivio PDF»** [codice `archivio_pdf.py`, `main.py`]: un interruttore (`sistema_stato.chiave = hr_solo_archivio_pdf`) fa rispondere 409 a quasi tutte le operazioni finanziarie («HR conserva solo i PDF originali: importi e saldi non sono gestiti») e un trigger Postgres toglie gli importi dalle tabelle (`cedolini, paghe_mensili, pagamenti_esiti, bonifici_da_associare, pagamenti_storico, bonifici, acconti_dipendenti, conciliazioni, eccedenze_pagamenti, payroll_recovery, tfr_*`). [dati] Interruttore **spento** il 27/10/2026 (autorizzazione del titolare). Resta **attiva** la policy `hr_contabilita_documentale` (partitario documentale in sola lettura, da dicembre 2022; i fascicoli HR da luglio 2018). Effetto visibile nei dati: `app_cedolini` ha 977 righe ma solo 25 con `netto`; `app_paghe_mensili` ha 598 righe e **0** con `importo_busta`. [non verificato] se i trigger «toglie importi» sono ancora installati.

**Schermate dell'admin che in pratica non si aprono più** [codice]: per l'admin cinque pagine vengono sostituite da `PayrollAuditPage` (vedi §14): `fascicolo-mensile`, `posizione-dipendente`, `paghe-bonifici`, `bonifici-banca`, `bonifici-da-associare`. Quindi `ArchivioPaghePage` («Cedolini & Bonifici»), `BonificiDaAssociarePage`, `PosizioneDipendentePage`, `BonificiContabPage`, `MiniHRPage`, `ContabilitaPagheArchivio` sono raggiungibili solo da un non-admin (che però non entra) o con la modalità PDF accesa. Le descrivo comunque perché contengono le regole dei conti.

**Scadenzari** [codice]: `scadenze_scheduler` (ogni 24 ore, primo giro 45 s dopo l'avvio) e `paghe_scheduler` (ogni 6 ore, primo giro dopo 6 ore; si ferma se la modalità solo-PDF è accesa). Dettagli al §19.

**Nel nuovo (struttura)**: la parte del personale c'è ed è divisa in `s11` (persone), `s12` (retribuzioni), `s13` (portale), `s22` (archivio salari e controlli) [codice `index.html` r. 8990-9025]. Cambia l'architettura: tabelle Postgres vere con vincoli e RLS, funzioni `security definer`, nessun ruolo `responsabile_turni`, nessun JWT HR (il titolare entra dal login del nuovo gestionale).

---

## 1. Landing (`/hr/`)

**Scopo.** Pagina di benvenuto con 6 schede-collegamento: Ferie & permessi, TFR, Timbrature geolocalizzate, Turni automatici, Cedolini & Bonifici, Documenti & contratti. [codice `Landing.jsx`]

**Dati.** Nessuno: testi fissi.

**Logica.** Nessuna. Sono link (`<Link>`), accessibili con la tastiera (audit WCAG 14/09/2026).

**Casi limite.** I testi promettono «Residui calcolati in automatico per ogni collaboratore» (ferie): nel codice questo calcolo vero non è collegato a nessuna schermata (vedi §6).

**Nel nuovo.** Non serve: il menu di sezione fa da ingresso. **Presente** (diverso).

---

## 2. Accesso: portale con PIN, accesso admin, ruoli

**Scopo.** Far entrare il dipendente con un PIN personale e l'admin senza un secondo PIN.

**Dati letti/scritti.** [codice] Letti: `dipendenti` (campi `pin_hash`, `pin_lookup`, `pin_updated_at`, `ruolo_app`, stato rapporto). Scritti: `audit_log` (accesso al portale con IP). Lockout in memoria.

**Logica passo per passo** [codice `auth_dipendenti.py`, `pin_login.py`, `login_lockout.py`]:
1. `GET /api/auth/dipendenti-attivi` (pubblico) dà i nomi da mostrare nel selettore «Tocca il tuo nome». Per ogni persona solo il nome (se omonimi: «Nome C.», poi «Nome Cognome») e una **chiave opaca** di 32 esadecimali = HMAC-SHA256 dell'id con il segreto HR, dominio `hr-portale-login-v1:`. Compaiono solo persone **in forza**, con PIN, non admin.
2. `POST /api/auth/pin-login` con `{dipendente_id: chiave, pin}`. Tre rami: chiave+PIN (usato dal portale), nome scritto+PIN (cerca per sottostringa nel nome completo; accetta solo se **una sola** persona ha quel PIN valido), niente ramo admin.
3. Formato PIN: solo cifre ASCII, **4-8 cifre** per l'impostazione; il login per nome accetta 4-12.
4. Controllo PIN: bcrypt (`$2…`); i PIN vecchi SHA-256 non salato restano validi in lettura; ogni PIN nuovo è bcrypt + `pin_lookup` (HMAC-SHA256 con il segreto JWT) per trovare la persona in un colpo.
5. **Un PIN = una persona**: `imposta_pin` rifiuta un PIN già usato da un altro dipendente in forza («Questo PIN è già di un altro dipendente attivo»).
6. Lockout: **5 tentativi sbagliati** nella finestra di 300 s → blocco di **300 s** per IP (429, «riprova tra N s»). Un login riuscito azzera.
7. Token: JWT con `role = ruolo_app`, `auth_method = pin_dipendente`, `pin_version` (HMAC di hash PIN + data reset). Durata **7 giorni** (`ACCESS_TOKEN_EXPIRE_MINUTES = 10080`).
8. A ogni chiamata la sessione segue l'anagrafica: un PIN resettato, un cessato o un ruolo cambiato chiudono anche i token già emessi (`sessione_dipendente_corrente`, `pin_version`).
9. L'admin: nessun PIN in HR, mai (`ruolo_app == admin` non entra da qui). Passa da `GET /auth/session`.

**Azioni dell'utente.** Il dipendente tocca il nome → tastierino PIN → entra. Rientro automatico: il portale resta aperto fino alla scadenza del token (richiesta del titolare: «ridigitare era scomodissimo»). La pagina riverifica la scadenza a ogni ritorno in primo piano e con un timer alla scadenza esatta.

**Stati e valori.** `ruolo_app`: `dipendente`, `responsabile_turni`, `admin`. `pin_impostato` (vero/falso) mai il PIN.

**Automatismi.** Alla cessazione il PIN viene tolto (`rimuovi_pin`) subito, anche se l'iter a valle fallisce.

**Casi limite.** Omonimi con lo stesso PIN → nessun accesso. Un cessato non si logga mai, qualunque PIN abbia salvato. La stessa persona vale per il tablet Lotti (firma HACCP): `trova_dipendente_per_pin` cerca per impronta, poi (PIN migrati) prova l'hash di ogni dipendente in forza e salva l'impronta.

**Numeri reali.** [dati] 44 schede; 24 con `pin_hash`; 1 solo utente in `app_users` (ruolo admin); nessun `ruolo_app = responsabile_turni`.

**Nel nuovo.** **Parziale.** Presente: PIN personale (6 cifre, bcrypt `crypt`), unico fra gli attivi (`dipendente_pin_genera` lo genera casuale e lo mostra una volta), sessione 30 minuti rinnovata a ogni uso con token conservato come impronta sha256, blocco dopo 10 PIN sbagliati in 15 minuti (globale), il PIN apre solo la persona attiva (`0374`, `portale.html`). **Manca**: ruolo `responsabile_turni` con accesso ristretto; selettore «tocca il tuo nome» (nel nuovo il PIN da solo identifica la persona); scelta del PIN da parte del titolare (nel nuovo si genera); verifica che un PIN non sia stato resettato; lockout per IP (nel nuovo è globale: 10 errori bloccano tutti); registro degli accessi in `audit_log`; revoca dei token alla cessazione (nel nuovo la sessione di 30 minuti scade da sola e il PIN non entra più se `attivo = false`).

---

## 3. Pannello di controllo (`dashboard`) e Avvisi & Scadenze

**Scopo.** Prima pagina dell'admin: numeri del giorno, avvisi aperti, richieste da approvare, buste con residuo.

**Dati letti** [codice `DashboardPage`, `get_dashboard_stats`, `PayrollOutstandingCard`]: `dipendenti`, `ferie_cloud`, `missioni_cloud`, `presenze_cloud`, `alerts` (solo moduli `dipendenti` e `cedolini`), `paghe_in_attesa()`, `GET /hr/api/minihr/payroll-dashboard`.

**Logica passo per passo.**
1. Intestazione: «N collaboratori nel periodo da dicembre 2022» (admin: `scopeCount` dal riepilogo paghe; altrimenti il numero di dipendenti).
2. Scorciatoie: Archivio completo salari, Calcola F24, Fascicolo e pagamenti, Archivio paghe, TFR, Presenze, Turni.
3. Cinque riquadri:
   - COLLABORATORI = `scopeCount` (admin) o `dipendenti.length`; sottotitolo «da dicembre 2022» o «N attivi».
   - PRESENTI OGGI = `count(presenze_cloud where data = oggi e stato = "presente")`. Attenzione: il confronto è sul campo `stato`, quindi conta le righe con ore o P, non chi ha timbrato.
   - FERIE IN ATTESA = richieste `ferie_cloud` con `stato = in_attesa`.
   - MISSIONI IN ATTESA = `missioni_cloud` `in_attesa`.
   - AVVISI & SCADENZE = alert aperti con modulo `dipendenti` o `cedolini`.
4. Sesto riquadro (admin): «SALDI DA PAGARE». Somma i **residui positivi** per persona (`max(0, dovuto - pagato)`), senza compensare persone fra loro e senza ripartire buste. Calcolato da `dashboard_summary`: `complete` è vero solo se nessuna posizione ha motivi di incertezza (`NO_PAYROLL_DATA`, `UNKNOWN_PAYSLIP_AMOUNT`, `REFUND_DETAILS_PENDING`, `PAYMENT_CONFIRMATION_PENDING`). Con dati incompleti mostra comunque il residuo «registrato» e dice quante schede sono da completare. Una scheda senza importi non è mai uno zero.
5. Per i non-admin: «BUSTE DA PAGARE (anno)» e tabella «Buste con residuo» (correnti e storiche).
6. Elenco avvisi (max 12), ordinato per data decrescente; per le dimissioni la data è la decorrenza. Avviso dimissioni mostra «Decorrenza gg/mm/aaaa · UNILAV entro gg/mm/aaaa» e il testo completo in una sezione apribile.
7. Due liste: «Ferie/Permessi da approvare» (prime 5) e «Missioni da approvare» (prime 5) con avatar, tipo, giorni, data.

**Azioni dell'utente.** «Segna gestito» su un avviso: chiede conferma («Archivia soltanto l'avviso: non esegue l'adempimento e non modifica il collaboratore») → `POST /alerts/{id}/risolvi` → `stato = risolto`, `risolto = true`, `resolved_at`, `resolved_by = admin`. Gli avvisi risolti **non si cancellano**: restano nell'archivio (filtro `stato=risolto`).

**Stati e valori.** Avvisi: `severita` (`critical`, `warning`, `info`), `stato` (`aperto`, `risolto`), `modulo` (`dipendenti`, `cedolini`), `codice` (catalogo `ALERT_CATALOG`). Colori: critical/critico/alto = rosso; warning/media = giallo.

**Codici avviso del personale** [codice `alert_engine.py`]:
| Codice | Gravità | Quando nasce | Chiusura |
|---|---|---|---|
| `DIP_DIMISSIONI_RICEVUTE` | critical | arriva il Modulo Recesso (dimissioni telematiche) | dipendente cessato o avviso risolto |
| `DIP_CONTRATTO_IN_SCADENZA` | warning | contratto a termine con `data_fine_contratto` entro **30 giorni** | rinnovo o cessazione |
| `DIP_PERIODO_PROVA_IN_SCADENZA` | warning | fine prova (`data_inizio` + giorni di prova) entro **7 giorni**, da `employee_contracts.additional_data.periodo_prova` | esito registrato |
| `DIP_INCOMPLETO` | warning | creato senza CF o IBAN | campi completati |
| `DIP_IBAN_MANCANTE` | warning | senza IBAN | IBAN valorizzato |
| `DIP_DUPLICATO` | warning | stesso CF o stesso nome+cognome | conferma o unione |
| `DIP_CESSATO_FLUSSI_ATTIVI` | warning | cessato manualmente ma con cedolini degli ultimi 60 giorni o partite stipendio ancora aperte | verifica utente |
| `DIP_CONTRATTO_MANCANTE` | info | nessun contratto | contratto inserito |
| `CED_CONTESTATA` | warning | il dipendente contesta una busta dal portale | gestita |
| `CED_NON_PAGATO` | critical | stipendio non pagato entro il 10 del mese successivo | pagamenti coprono |
| altri `CED_*` | warning/info | tipo non riconosciuto, dipendente non trovato, duplicato, dati economici incompleti, TFR non aggiornato, match banca ambiguo, incoerenza con le presenze | vari |
`genera_alert` è **idempotente** (non duplica un alert aperto) e un codice non in catalogo sparisce in silenzio con una riga di log. Gli UUID dei movimenti banca dentro il messaggio vengono tradotti a lettura in «bancario del gg/mm/aaaa di € X «descrizione»».

**Automatismi.** Gli alert di scadenza nascono dal job giornaliero (§19). La dashboard non ne genera.

**Casi limite.** Una sezione intera di `alerts` è condivisa con la contabilità: HR filtra a `MODULI_HR = [dipendenti, cedolini]`. «PRESENTI OGGI» conta una riga per persona-giorno, non le persone distinte (nel modello vecchio coincide).

**Numeri reali.** [dati] `hr.app_alerts` = 9 righe, **tutte** `DIP_DIMISSIONI_RICEVUTE` in stato `risolto`. Nessun alert aperto.

**Nel nuovo.** **Parziale.** Presente (`hrcontrolli`, scheda «Pannello di controllo»): collaboratori attivi, senza PIN, richieste di assenza in attesa, missioni programmate; elenco «Da guardare» con pagamenti stipendi da chiarire, cedolini doppi, contratti scaduti, richieste da decidere, documenti senza persona, sedi senza posizione. **Manca**: i 3 allarmi di scadenza (contratto a termine entro 30 giorni, fine prova entro 7 giorni, riduzione orario in scadenza); l'avviso «dimissioni ricevute → UNILAV entro 5 giorni» con checklist (vedi §19); «presenti oggi»; l'archivio degli avvisi risolti con «gestito il…»; il conteggio «saldi da pagare» con la regola «incompleto, mai zero»; il riquadro delle buste con residuo storico.

---

## 4. Anagrafica

**Scopo.** Fonte unica di chi lavora in azienda (anche per Lotti/HACCP): scheda, stato del rapporto, PIN, orario contrattuale, riduzione orario, export.

**Dati letti/scritti** [codice]: `dipendenti`, `orari_contrattuali`, `dipendenti_ordine`, `audit_log`; tramite eventi: `employee_contracts`, `richieste_assenza`, `partite_aperte`, `alerts`. Campi della scheda (`DipendenteCloud`): nome, cognome, matricola, codice fiscale, data di nascita, sesso, CF azienda, residenza e domicilio (regione/provincia/comune), cittadinanza, titolo di studio, email, telefono, indirizzo, ruolo, luogo di lavoro, contratto, data assunzione, data fine contratto, IBAN, livello, ore settimanali, gruppo/reparto, note, `lotti_operatore`.

**Logica passo per passo.**
1. Lista: `GET /dipendenti` esclude le schede unite (`merged_into`). `_vista_dipendente` costruisce la forma per la UI: stato normalizzato, **ruolo = `ruolo` oppure `qualifica_unilav` oppure `mansione`** (mai un default), **contratto = `contratto` oppure `tipo_contratto`** (mai «Indeterminato» inventato), `ultimo_giorno_lavoro_presenze` con la fonte, `pin_impostato` (mai il PIN).
2. **Stato del rapporto** (`stato_rapporto.py`, decisione del titolare 14/09/2026: un solo concetto): `stato` vale solo `attivo` o `cessato`. In forza = non unito, `non_in_forza_manuale` non vero, nessuna cessazione documentata nel passato, `attivo` e `in_carico` non falsi, stato non in `{cessato, dimesso, archiviato, inattivo, disattivo}`. La data di fine si cerca in ordine: `data_fine_rapporto`, `data_cessazione`, `data_dimissione`, `data_cessazione_prevista`. Un cessato ha data, motivo (`dimissioni`, `licenziamento`, `fine_contratto`, `risoluzione_consensuale`, `altro`) e riferimento (numero modulo dimissioni o protocollo UNILAV).
3. **Ultimo giorno di lavoro** (`rapporto_presenze.py`): priorità `data_fine_rapporto` → `data_cessazione` → `data_dimissione` → `dimissioni.ultimo_giorno_lavoro` → `dimissioni.data_decorrenza − 1 giorno` → `data_cessazione_prevista`. Le dimissioni «da verificare» o con tipo «revoca» non contano.
4. Salvataggio scheda (`PUT`): scrive **solo i campi inviati** (`exclude_unset`), mai lo stato. CF, CF azienda e sesso in maiuscolo; `nome_completo = "COGNOME NOME"`. (Errore storico del 14/09/2026: un modulo che non mostrava matricola/nascita/indirizzo li azzerava.)
5. Creazione (`POST`): nome o cognome obbligatorio; nasce `stato = attivo`, `attivo = in_carico = true`, `ruolo_app = dipendente`, `lotti_operatore = true`.
6. **Cessa rapporto** (`POST /cessa`): data (gg/mm/aaaa) + motivo + riferimento + note → scrive `stato=cessato`, `attivo=false`, `in_carico=false`, tre campi data (compatibilità), `cessato_il`; toglie il PIN; lancia l'evento `DIPENDENTE_CESSATO`. L'iter (`on_dipendente_cessato`, **idempotente**): 1) revoca PIN; 2) termina i contratti `attivo/in_corso` con data fine = data cessazione; 3) **rifiuta** le richieste di assenza `pending/in_attesa/inviata` con `data_inizio ≥ cessazione` (`rifiutata_automaticamente`, motivo «Dipendente cessato»); 4) annulla le partite aperte di tipo stipendio; 5) risolve gli alert aperti sul dipendente (tranne `DIP_CESSATO_FLUSSI_ATTIVI`); 6) se manuale e restano cedolini degli ultimi 60 giorni o partite aperte, apre `DIP_CESSATO_FLUSSI_ATTIVI`; 7) scrive l'audit. Lotti si adegua da solo (entro 10 minuti).
7. **Riattiva**: rimette `attivo`, toglie i campi di cessazione, e conserva la cessazione precedente in `cessazioni_precedenti` (data, motivo, riferimento, `riattivato_il`).
8. **Elimina scheda**: cancella davvero (`DELETE`) con una conferma. Il testo avvisa «non è una cessazione».
9. **PIN**: «Imposta/Reimposta PIN» 4-8 cifre (unico fra gli attivi); «Togli PIN». Disabilitato per i cessati.
10. **Orario contrattuale** (sezione dentro la scheda, `orario_contrattuale.py`): profilo settimanale con validità. Regole: `dal` obbligatorio, `al` facoltativo (vuoto = senza fine, `al ≥ dal`); `tipo` = `full_time` o `part_time`; per il part-time **percentuale 1-99** obbligatoria; **tutti e 7 i giorni obbligatori**; per ogni giorno `minuti` interi 0-1440 e `riposo` (vero = giorno di riposo settimanale, minuti 0; un feriale a zero ore **non** è riposo); almeno un giorno con ore > 0; `minuti_settimanali` = somma. Orari attivi **non sovrapponibili** per lo stesso collaboratore (controllo dentro un blocco fra istanze: «Orario in modifica da un'altra richiesta: riprova», 409). Un profilo **non si cancella**: si archivia con chi, quando e motivo (`stato = archiviato`). Modifica = sovrascrive i campi e accoda lo storico `{il, autore, prima}`. Senza profilo valido a una data: «orario non impostato» e il foglio presenze non si compila per quel giorno (nessun default inventato). Se due profili attivi coprono la stessa data → errore «archiviane uno».
11. **Riduzione orario** (bottone «⏱️ Riduzione orario»): tabella per tutti i collaboratori con `attiva`, ore/giorno, paga oraria, data inizio, data fine → `POST /riduzioni-orario` (scrive `dipendenti.riduzione_orario`). Per chi viene **attivato ora** genera un contratto «riduzione_orario» (accordo di solidarietà) con `ore_settimanali = ore_giorno × 6`, che entra nell'iter firma. Vigilanza: `GET /riduzioni-orario/scadenze?giorni=30` elenca le riduzioni attive con fine entro N giorni o già scadute (`giorni_alla_scadenza`, `scaduta`).
12. **Esporta per anno**: scelta di collaboratori (spunte; senza spunte = tutti quelli in elenco) e anni (2022-oggi; nessuno = tutti) e formato (`zip` = Excel + partitario unico + .md + .json; `unico` = un solo Excel con tutti; `xlsx`; `md`; `json`) → `GET /hr/api/minihr/export-anni`. Contiene scheda, partitario mese per mese e link ai documenti.
13. Link diretto `…/anagrafica?dip=<id>` apre la scheda (usato da Lotti e da Presenze).
14. Elenco: filtro «In forza / Cessati / Tutti». Per ogni riga: avatar, ruolo, contratto con data assunzione, stato (per i cessati «cessato dal… · motivo · rif.»), PIN («PIN ok», «PIN da impostare», «PIN disattivato») e «operatore Lotti» / «non firma in Lotti». Azioni: Fascicolo (va a Documenti filtrato), Modifica, Cessa/Riattiva, Elimina.

**Stati e valori.** `stato` ∈ {attivo, cessato}. Nei dati reali compare anche `da_verificare` (7 schede, campo `stato_rapporto_da_verificare`): non è fra gli stati «non in forza», quindi `e_in_forza` lo conta **in forza** e la vista (`riepilogo_stato`) lo restituisce come `attivo`. Il titolare le vede quindi tra gli «In forza» (fino a 20 su 44) anche se la loro posizione è da verificare: regola nascosta. `ruolo_app` ∈ {dipendente, responsabile_turni, admin}. Contratto in lista: Indeterminato, Determinato, Part-time, Apprendistato.

**Automatismi.** Evento di cessazione (sopra); alert di creazione (`DIP_DUPLICATO` per CF o nome identici, `DIP_INCOMPLETO`, `DIP_IBAN_MANCANTE`) e risoluzione quando si aggiornano IBAN/CF (`on_dipendente_created`, `on_dipendente_updated_risolvi`); deduplica schede (`dipendenti_dedupe.py`): chiavi CF normalizzato e nome+cognome normalizzati, punteggio di completezza (campi pesanti: CF, IBAN, mansione, livello, contratto, assunzione, telefono, email, indirizzo, importi, progressivi, TFR, ultimo cedolino); unisce prendendo i campi non vuoti del record più ricco e **riaggancia** cedolini, presenze e verbali al record tenuto (`merged_into` sull'altro).

**Casi limite e regole nascoste.**
- Un cessato mantiene l'IBAN: nessuna cancellazione.
- `ruolo` da UNILAV: se il ruolo manuale è vuoto, la UI mostra la qualifica UNILAV.
- «Ordine dei dipendenti»: la lista delle presenze/turni segue `dipendenti_ordine.lista`; chi non c'è va in fondo (posizione 9999). Si riordina trascinando nella vista griglia dei Turni.
- `non_in_forza_manuale` e `hr_hidden` (menu «Gestione» del portale, §18) nascondono senza toccare le date del rapporto.
- Il responsabile turni vede la lista **senza** campi sensibili.

**Numeri reali.** [dati] 44 schede: 13 `attivo`, 24 `cessato`, 7 `da_verificare`. 21 con oggetto `dimissioni`, 19 con `data_cessazione_prevista`, 14 con data assunzione e contratto compilati (gli altri vuoti), 20 con `lotti_operatore = false`. 0 con `riduzione_orario`, 0 con `data_fine_contratto`. 0 orari contrattuali: **la tabella `hr.app_orari_contrattuali` non esiste** nel database letto (la collection nasce al primo salvataggio). [non verificato] se in produzione sia stata creata.

**Nel nuovo.** **Parziale.**
- Presente: elenco in forza/cessati/tutti, scheda con ruolo, contratto, assunzione, codice fiscale, PIN (generato), «dipendente_nuovo», cessazione e riattivazione (`0361`); contratto e rapporto letti dalle UNILAV (vista `anagrafica_collaboratori`: `contratto_manuale` ha la precedenza, altrimenti l'ultima comunicazione; `contratto_scaduto_il`); storico del rapporto (UNILAV, `0573`).
- **Mancano**: motivo e riferimento della cessazione (nel nuovo `dipendente_cessa(id, data)` scrive solo la data); iter di cessazione (rifiuto richieste future, chiusura contratti, annullo partite, apertura alert flussi attivi); campi scheda (email, telefono, IBAN, indirizzo, residenza/domicilio, luogo di lavoro, gruppo, ore settimanali, livello, note, cittadinanza, titolo di studio); `lotti_operatore` (chi firma in Lotti); orario contrattuale a 7 giorni con validità e archivio; riduzione orario e vigilanza scadenza; export per anno (zip/xlsx/md/json); deduplica con unione; ordine personalizzato; cancellazione scheda (voluta: il nuovo non cancella); stato «da verificare».

---

## 5. Presenze (foglio mensile)

**Scopo.** Foglio presenze del mese per tutti i collaboratori visibili: ore lavorate e voci (ferie, permessi, malattia…), controllo contro il foglio del consulente, invio al commercialista.

**Dati letti/scritti** [codice]: `presenze_cloud` (scrittura), `presenze` (Libro Unico storico del consulente, sola lettura), `ferie_cloud`, `turni_cloud` e `assegnazioni_turni_cloud`, `orari_contrattuali`, `dipendenti`, `presenze_invii`, `impostazioni.email_commercialista`, `presenze_compilazioni`, note dei verbali (`note_presenze_consulente`), `documenti_cloud` (eventi del rapporto).

**Modello di una giornata** (`PresenzaCloud`, dal 06/11/2026) [codice]: **due righe** per collaboratore.
- Riga «**Ore lavorate**»: `ore_ordinarie_min` e `ore_straordinarie_min`, **minuti interi** 0-1440 (a video HH:MM). Vuoto = `null`, mai uno zero inventato.
- Riga «**Altre voci**»: lista `voci` = `[{codice, minuti|null}]`. `minuti = null` = giornata intera o ore non indicate.
- Altri campi: `stato` (`presente`, `assente`, `giustificato`, `null`), `giustificativo` (codice del giorno), `note`, `entrata`/`uscita` (HH:MM), `ore_lavorate` (ore decimali, compat.), `fonte`, `tipo_ore`, `festivita`, `validata`, `solo_nota`, `differenza_foglio`.

**Legenda dei codici** (`presenze_legenda.py`; copia identica nel frontend, un test confronta le due liste) [codice]:
| Codice | Significato | Durata | Colonna riepilogo |
|---|---|---|---|
| P | Presente | presenza | Lav. |
| AS | Assente | giornata | Altro |
| F | Ferie | giornata | Ferie |
| PE | Permesso | parziale | Perm. |
| PN | Permesso non retribuito | parziale | P.n.r. |
| M | Malattia | giornata | Malat. |
| R | ROL | parziale | ROL |
| CH | Chiuso | giornata | Altro |
| RS | Riposo settimanale | giornata | Riposi |
| X | Cessato — fuori rapporto | giornata | Altro |
| FNL | Festività non lavorata | giornata | Altro |
| AI, FE, RL, MA, MO, AH | codici del consulente (Zucchetti): assenza ingiustificata, ferie, ROL, malattia, malattia ospedaliera, assenza per assunzione/dimissione | AI,FE,MA,MO,AH giornata; RL parziale | equivalenti: AI→AS, FE→F, RL→R, MA e MO→M |
**Durata**: `giornata` = assenza dell'intero giorno, **azzera** ore ordinarie e straordinarie, salvo che la stessa richiesta mandi ore; `parziale` (PE, PN, R, RL) si **somma** alle ore e non le tocca; `presenza` = P.

**Logica passo per passo.**
1. **Visibilità nel mese** (`visibileNelMese`): una persona compare nel mese se non è unita, la data di assunzione non è dopo l'ultimo giorno del mese e (se ha un ultimo giorno di lavoro) quel giorno è ≥ primo del mese, altrimenti se è «attiva». Chi sparisce finisce nel riquadro «Non in forza in questo mese» (mostra l'ultimo giorno, la fonte e il link all'anagrafica) se aveva rapporto nel mese precedente o l'ultimo giorno è entro 12 mesi.
2. **Giorno fuori rapporto**: dopo l'ultimo giorno di lavoro la cella è **X** e non si modifica. Il server rifiuta (409) di scrivere fuori dai periodi del rapporto, a meno di codice `X`/`AH`. «In forza quel giorno» è un solo punto: `in_forza_il` sui **periodi documentati** (UNILAV, recesso, con i buchi fra due assunzioni; solo se mancano si usano le date della scheda; una cessazione in scheda dopo l'ultimo periodo lo chiude comunque).
3. **Codice del giorno** (`codice_del_giorno`, identico a `codiceGiorno` della UI): con ore lavorate (ordinarie o straordinarie > 0) e giustificativo diverso da X → **P** (nel futuro: vuoto, **mai «presente» in un giorno futuro**). Un'assenza di giornata intera (anche fra le voci) prevale e si porta al codice della griglia (FE→F). Senza ore, senza codice, stato `presente` → P. Altrimenti il codice salvato; stato `assente` → AS.
4. **Cella derivata** se non c'è presenza salvata: ferie/permesso/malattia/ROL approvati o in attesa nel periodo `ferie_cloud` (tipo `Permesso`→PE, `Malattia`→M, `ROL`→R, altro→F). **I turni NON diventano presenze** (decisione esplicita); entrano solo con «Consolida da turni», «Compila dal contratto» o l'import del foglio.
5. **Scrittura di un giorno** (`POST /presenze/batch`): upsert per (persona, giorno) con **merge per campo**: si scrivono solo i campi presenti nella richiesta; per togliere un valore lo si manda a `null` o `voci: []`. Prima di scrivere si valida **tutto il batch** (nessun batch a metà). La riga diventa `fonte = manuale`.
   - Se si manda un codice senza voci: «P» toglie le assenze di giornata intera e tiene le parziali; un codice di giornata intera lascia **solo** quel codice (una malattia sostituisce le ferie); un parziale toglie le assenze di giornata intera e si aggiunge se manca.
   - Un codice di giornata intera azzera ore e mette `ore_lavorate = 0`, stato `assente` per AS/AI, altrimenti `giustificato`.
   - Se cambiano entrata/uscita e non arrivano ore, le ore si ricalcolano: `(uscita − entrata)` in minuti (oltre mezzanotte con `% 24h`); orari non leggibili → durata **non disponibile**, non zero.
   - Un giorno solo nel Libro Unico storico viene copiato come base prima della modifica (ore e voci storiche non si perdono).
   - `tipo_ore` si calcola sempre dalla data, solo se il giorno è lavorato: **festivo** (festività del calendario HR, anche il patrono), **domenicale** (domenica), **feriale**. Il sabato per HR è feriale. Festività: fisse nazionali, Pasqua, Pasquetta, **San Gennaro 19/09**.
   - La «differenza col foglio del consulente» si chiude da sola se il dato manuale ora coincide.
   - Ogni scrittura passa da `scrivi_giorno`: lock per (persona, giorno), id deterministico `presenza-<id>-<data>` (la chiave primaria rifiuta il secondo inserimento anche fra due istanze), lo storico delle componenti precedenti in `storico_scritture`.
6. **Fonti e possesso della riga** (`fonte`): `manuale`, `foglio_consulente`, `contratto` (compilazione), `consolidamento_turni`, `timbratura`, `certificato` (malattia). Solo le righe con fonte `contratto` sono «automatiche» e si riallineano; chiunque altro scriva ne prende possesso e la compilazione non la tocca più.
7. **Compila dal contratto** (`presenze_da_contratto.compila_mese`, bottone primario): per ogni collaboratore visibile nel mese e per ogni giorno **fino a oggi (ora di Roma)** e dentro il rapporto:
   - se il giorno ha già un dato (manuale, assenza, certificato, foglio, Libro Unico storico, ferie/permessi approvati o in attesa) **non si tocca**; se è diverso dal piano si elenca fra i **conflitti** (es. «c'è F (a mano), il contratto direbbe P»);
   - se ci sono **turni** assegnati: valgono i turni; il turno «Riposo» → **RS**; un turno «Ferie» o «Malattia» **non si scrive** (conflitto «turno di assenza: da registrare a mano»); un turno di lavoro dà ore = durata del turno (oltre mezzanotte con 24h − inizio + fine); **ordinarie = min(durata, ore del contratto del giorno; 0 se è giorno di riposo del contratto)**, il resto è **straordinario**; durata non leggibile → conflitto;
   - altrimenti vale l'**orario del contratto** di quella data: riposo → RS; **festività** → FNL (se il giorno ha ore previste; se è a zero ore, salta); feriale a zero ore → non scrive niente; altrimenti P con le ore del giorno;
   - senza orario valido quel giorno: «orario non impostato» (elencato per persona come «Orario non impostato (questi giorni non si compilano): 01-14/09»);
   - **ferie approvate** sul giorno → il giorno è un'assenza del titolare (conservato o, se la riga era automatica, annullato in «solo nota»); ferie **in attesa** → conflitto «richiesta in attesa»; una timbratura reale con P vale e conta come conservata;
   - ogni giro **riallinea** le righe ancora automatiche al piano corrente (con storico); se il piano non vale più (ferie approvate, fuori rapporto, orario tolto) la riga diventa «**solo nota**» con `compilazione_annullata = motivo` (mai cancellata);
   - il secondo giro non crea righe nuove (idempotente); `dry_run` conta senza scrivere. Esito salvato in `presenze_compilazioni` (`compilazione-AAAA-MM`: totali, conflitti, orario non impostato).
   - Totali: `nuovi`, `riallineati`, `invariati`, `conservati`, `assenze`, `conflitti`, `orario_non_impostato`.
8. **Consolida da turni** (bottone secondario): fino a oggi, per ogni assegnazione del mese crea una riga: turno «Riposo» → RS (giustificato), «Ferie» → F, «Malattia» → M, altro → P (`origine = consolidamento_turni`). Non sovrascrive niente («giorno già scritto» → saltato).
9. **Importa foglio del consulente** (PDF «LUL Controllo» o «Libro unico»): anteprima (`dry_run = true` per difetto) che dice per persona e mese quanti giorni scriverebbe e quanti saltano. Regole [codice `presenze_foglio_import.py`]: abbinamento **solo per codice fiscale** (mai nome o matricola); si scrivono **solo giorni vuoti** (`fonte = foglio_consulente`); un giorno già manuale **non si tocca** e la differenza si registra nella riga (`differenza_foglio`) e si segnala; un giorno già scritto da un foglio precedente non si riscrive; valore illeggibile → il giorno non si scrive; il PDF deve cominciare con `%PDF`, max 30 MB; idempotente. Il bottone di conferma dice «Conferma: scrivi N giorni e registra N differenze e chiudi N avvisi». Ore del foglio «4,40» = 4 h 40 min (280), non 4,4: minuti oltre 59 = illeggibile.
10. **Pennello**: scegli un codice (tutti tranne X) e trascina un rettangolo (più giorni e più persone) sulla riga «Altre voci»; con «Applica a tutti i collaboratori» le righe non contano; shift+clic chiude il rettangolo sull'ancora precedente; soglia di trascinamento 6 px; ore della voce nel campo «Ore della voce (HH:MM, vuoto = giornata)». Per «M» chiede il **protocollo INPS** del certificato (nota `Malattia · Protocollo INPS: …`). Salta i giorni fuori rapporto. Finché il mese non è caricato, pennello e editor sono fermi.
11. **Tocca una cella**: «Ore lavorate» apre l'editor di ore ordinarie e straordinarie (HH:MM, accetta `4:40`, `4,40`, `4.40`, `4`); «Altre voci» apre l'editor con elenco voci, scelta del codice e ore.
12. **Esporta e invia**: PDF (griglia giorno per giorno, una pagina), CSV (separatore `;`, BOM, direttiva `sep=;`), Stampa, «Vedi riepilogo» (tabella per persona: Lav., Ferie, Perm., P.n.r., Malat., ROL, Riposi, Altro, Tot. + totale azienda + dettaglio periodi), «PDF commercialista» (riepilogo + periodi di assenza, A4 verticale), «Invia» (email con PDF + CSV + note dei verbali), ✎ per cambiare l'email del commercialista (salvata in `impostazioni`, mai richiesta a ogni invio). Il riepilogo conta le **celle** per colonna (cella senza codice = Altro). I periodi sono sequenze consecutive dello stesso codice (il riposo settimanale non compare); le voci parziali con ore diventano periodi a parte; le ore del periodo si scrivono **solo se ogni giorno le ha**.
13. **Invio al commercialista**: se il mese risulta già inviato (da HR o dall'Area Commercialista dell'ERP: registro unico `presenze_invii`) chiede conferma di rinvio. Destinatario: corpo → impostazione salvata → env `COMMERCIALISTA_EMAIL`. Senza SMTP risponde «Email non configurata su Render». L'email accoda anche le **note per il consulente** (trattenute dei verbali pagati: la nota del verbale pagato nel mese M compare nel foglio del mese M+1, nel giorno del fatto).
14. Riquadri sotto la griglia: «Differenze col foglio del consulente», «Non in forza in questo mese», «Malattie del mese» (periodi consecutivi di M/MA/MO per persona con il **protocollo** estratto dalla nota; «protocollo mancante» in rosso), «Invii al commercialista» (data, destinatario, allegati).
15. Contatori in alto: PRESENTI (codice P), ASSENTI (AS), MALATTIA (M), FERIE·PERMESSI·ROL (F+PE+R). Conta le celle del mese visibili (stesso calcolo della griglia).

**Automatismi.** Nessun lavoro pianificato scrive le presenze. Le righe possono nascere da: timbratura (§8), certificato di malattia letto dalla posta (§19), compilazione, consolidamento, import foglio.

**Casi limite e regole nascoste.**
- Una riga «solo nota» (verbale pagato, segnalazione INPS, compilazione annullata) **non è una presenza**: non nasconde il giorno del Libro Unico; se il Libro Unico ha il giorno, la riga sintetica cade e porta la nota.
- Il Libro Unico storico (`presenze`) è letto come «fonte = foglio_consulente, origine = libro_unico_storico».
- Righe vecchie con le sole ore decimali (`ore_lavorate`): lette come minuti; lo 0 predefinito non diventa «zero ore lavorate».
- L'email del commercialista e la lista invii restano in HR.

**Numeri reali.** [dati] `hr.app_presenze_cloud` = **25 righe**, tutte di **ottobre-novembre 2026**, nel formato **vecchio** (campi `ore_lavorate`, `entrata`, `uscita`, `giustificativo`: 3 «P» a ottobre, 3 «P» a novembre, 2 «AS», 1 «X», 16 senza codice), nessuna con minuti. `app_presenze` (Libro Unico storico) = 0; `app_presenze_invii` = 0; `app_presenze_compilazioni` non esiste. **Il foglio presenze del vecchio gestionale non è mai stato usato davvero**; i dati storici delle presenze (6.490 giorni dal Libro unico) sono nel NUOVO database.

**Nel nuovo.** **Parziale** (`0367`, `0418`, `0421`, `0496`; `hrpresenze`).
- Presente: foglio del titolare con **una voce per persona e giorno** (11 voci: presente, assente, ferie, permesso, permesso non retribuito, malattia, ROL, chiuso, riposo settimanale, festività non lavorata, assenza ingiustificata), nota, periodi fino a 62 giorni (`presenza_imposta_periodo`); stampe di controllo dello studio lette dai PDF (`presenze_consulente`, `presenze_consulente_leggi`) con confronto e «Codici dello studio»; malattie del mese; registro invii (`presenze_invii_registra`); ferie approvate scritte nel foglio (`richiesta_assenza_decidi`, esclusi riposo/chiuso/festività).
- **Mancano**: ore ordinarie e straordinarie in minuti; voci multiple con ore (PN 2:00); tipo ore feriale/domenicale/festivo; compilazione dal contratto e dai turni (richiede l'orario contrattuale, che manca); consolidamento da turni; codice «X» e blocco fuori rapporto; pennello a rettangolo; protocollo INPS nella cella; riepilogo per il commercialista (tabella e PDF) e invio email con allegati e note dei verbali; CSV/PDF/stampa del foglio; conflitti e `differenza_foglio` con chiusura automatica; `fonte` e storico delle scritture di ogni giorno; calendario festività con San Gennaro.

---

## 6. Ferie & Permessi

**Scopo.** Calendario del mese con ferie/permessi, elenco richieste da approvare, nuova richiesta.

**Dati letti/scritti** [codice]: `ferie_cloud` `{id, dipendente_id, tipo (Ferie|Permesso|Malattia|ROL), data_inizio, data_fine, giorni, stato (in_attesa|approvata|rifiutata), nota, origine, richiesta_id}`.

**Logica passo per passo.**
1. **Calendario**: righe = collaboratori in forza (`attivoOperativo`: non unito, non nascosto, `attivo` e `in_carico` non falsi, stato `attivo`, ultimo giorno non passato, assunzione non nel futuro, ordinati con l'ordine salvato), colonne = giorni del mese. Cella vuota → clic → **Ferie** (F, verde) → clic → **Permesso** (PE, marrone) → clic → vuoto. Solo questi due tipi nel ciclo.
2. `POST /ferie-giorno {dipendente_id, data, tipo|null}`: cerca un record con `data_inizio = data_fine = giorno`; se c'è e `tipo` presente lo aggiorna; se manca lo **crea già `approvata`**; con `tipo = null` lo **cancella** (`delete_one`). Quindi il calendario scrive direttamente senza passare dall'approvazione.
3. **Nuova richiesta** (modale): collaboratore, tipo (Ferie, Permesso, ROL, Malattia), data inizio, data fine, giorni (numero, **inserito a mano**, mai calcolato). Crea `stato = in_attesa`.
4. **Approva / Rifiuta**: cambia solo `stato`. Nessun messaggio al dipendente, nessuna scrittura sulle presenze: le **presenze derivano le celle dalle ferie** a lettura (§5.4) e lo stesso fa la generazione dei turni e l'invio al commercialista. Una ferie in attesa conta già nel calendario.
5. **Richieste dal portale** (`richieste.py`): il dipendente invia `ferie_programmate` con `dal`/`al`; l'admin le approva in «Gestione delle richieste» del portale. All'approvazione: scrive **`turni_indisponibilita`** (origine `ferie`) e crea il record `ferie_cloud` con `origine = portale`, `giorni = (al − dal) + 1`, `stato = approvata`, idempotente per `richiesta_id`.
6. **Saldi.** Nell'app che l'utente apre **non c'è nessun saldo ferie/ROL/permessi**. Esistono due calcoli, nessuno collegato a una schermata di `frontend_hr`:
   - `GET /hr/api/giustificativi/dipendente/{id}/saldo-ferie` [codice]: **ferie 26 giorni × 8 = 208 ore/anno, ROL 72 ore/anno, ex festività 32 ore/anno (4 × 8)**. Maturato = annuale ÷ 12 × mese corrente (12 per un anno passato). Residuo = maturato + riportato dall'anno prima (`riporti_ferie`) − goduto. Goduto = somma delle ore (8 se mancano) dei codici FER/ROL/EXF/PER in `presenze_mensili` + richieste di assenza approvate. Commento nel codice: «TODO verificare data assunzione per il primo anno». Limiti per giustificativo (`GIUSTIFICATIVI_DEFAULT`): AI 173 h/anno e 16 h/mese; PER 32 h/anno e 8 h/mese; ROL 72; EXF 32; CPAT 80; CLUT 24; CMAT matrimonio 120; MALF 40. `valida-giustificativo` blocca se si supera il limite e avvisa oltre il 90%.
   - `GET /hr/api/salari-v2/ferie-rol` [codice]: legge i residui **dall'ultimo cedolino** (`ferie_residue`, `rol_residuo`, `permessi_ex_fest_residui`, maturate, godute, TFR). È la fonte vera nel gestionale, e la sola che corrisponde alla busta.
   Entrambi usano collection (`presenze_mensili`, `richieste_assenza`, `attendance_assenze`) che nel database letto **non esistono**.
7. Router `/api/attendance` (richieste di assenza `pending/approved/rejected/cancelled`, conteggio giorni **lun-ven**, `ore_totali = giorni × 8`, controllo sovrapposizioni, rifiuto con motivo obbligatorio, saldo `26 giorni` ferie e `72` ore ROL) [codice]: **nessuna schermata lo chiama**.

**Azioni dell'utente.** Clic cella (cicla), «Nuova Richiesta», «Approva», «Rifiuta». Non c'è «Elimina» in UI (l'API esiste: `DELETE /ferie/{id}`).

**Stati e valori.** `in_attesa` (giallo), `approvata` (verde), `rifiutata` (rosso).

**Automatismi.** Alla cessazione le richieste future in attesa si rifiutano da sole (§4.6). Nessuna notifica automatica all'approvazione di una ferie da qui.

**Casi limite.** Nessun controllo di sovrapposizione fra richieste; nessun limite annuo; giorni a mano; l'approvazione non tocca le presenze già scritte (se la presenza c'è, vince la presenza). **Errore nascosto**: il calendario delle ferie, la derivazione della cella nelle Presenze e l'invio al commercialista (`codice_giorno`) **non filtrano lo stato**: una richiesta **rifiutata** continua a colorare la cella come ferie. Solo la «Compila dal contratto» ignora le rifiutate. Nel nuovo non va ripetuto.

**Numeri reali.** [dati] `app_ferie_cloud` = **0**; `app_richieste` = 0; `app_richieste_assenza` = 0; `app_attendance_assenze` = 0. Nessuna richiesta mai fatta nel database letto.

**Nel nuovo.** **Parziale/diverso** (`0369`, `hrferie`; portale `ferie`).
- Presente: calendario del mese, richieste con stato `in attesa/approvata/rifiutata/annullata`, tipi ferie, permesso, permesso non retribuito, ROL, malattia, ore opzionali (permesso a ore), motivo, nota di decisione, origine `titolare`/`portale`; **l'approvazione scrive i giorni nel Foglio presenze** (salta riposo, chiuso, festività); creazione già approvata; annullamento delle sole richieste in attesa; vista «Anno»; limite 62 giorni per richiesta; dal portale la data di inizio non può essere più di 7 giorni indietro (tranne malattia).
- **Mancano**: saldi ferie, ROL, permessi ed ex festività (né dal cedolino né dal calcolo 208/72/32); limiti per giustificativo; riporto anno precedente; indisponibilità per i turni da ferie approvate; rifiuto automatico alla cessazione; notifica al dipendente con la risposta.

---

## 7. Turni

**Scopo.** Comporre i turni settimanali di bar e sala, con regole di rotazione, riposi, Lunga, onomastici, chiusura pomeridiana e sostituzioni.

**Dati letti/scritti** [codice]: `turni_cloud` (tipi: `{id, nome, orario_inizio, orario_fine, colore}`), `assegnazioni_turni_cloud` (`{dipendente_id, giorno, turno_id, settimana (lunedì ISO), motivo}`), `turni_config` (per persona), `onomastici`, `impostazioni.chiusura_pomeridiana`, `turni_preferenze_riposo`, `turni_disponibilita_bar`, `ferie_cloud`, `dipendenti`, `presenze_cloud` (per malattia).

**Logica passo per passo.**
1. **Settimana**: lunedì-domenica con nomi `Lunedì…Domenica`. Pagina apre sulla settimana corrente; frecce, «Oggi».
2. **Vista semplice** (default): una riga per collaboratore con 7 caselle. **Un clic = turno successivo fra le «sponde» della persona**, poi Riposo, Ferie, vuoto (si salva da solo a ogni clic con aggiornamento ottimistico). Sponde (`spondeDi`): sala → Lunga, Mattina 8-16 (o 7-15), Pomeriggio; barista in rotazione → Bar 6:30-15 e Bar 15-21; turno fisso → il suo turno (+ Lunga se ha giorni di Lunga); non configurato → tutti i turni tranne Riposo e Ferie. In coda sempre Riposo e Ferie.
3. **Riequilibrio** della squadra produzione: se si assegna **Lunga** o **Riposo** a una persona della squadra (6 nomi di battesimo cablati nel codice) e un'altra persona della squadra aveva quel turno quel giorno, le due **si scambiano** il turno («un solo turno di questo tipo per giorno»).
4. **Copertura del giorno**: persone al mattino e al pomeriggio. Turno con «lunga» conta per **entrambi**; nomi con «pomerig / 15-21 / sera» solo pomeriggio; il resto (esclusi riposo e ferie) mattino. Rosso = fascia scoperta.
5. **Persone nascoste dai turni**: tre cognomi cablati nel codice (non fanno turni). Altre quattro esclusioni per gli onomastici sono nel backend (`NON_TURNI`).
6. **Configura turni** (modale, per persona): modalità **Sala** / **Bar mattina↔pomeriggio (rotazione)** / **Turno fisso**; giorno di riposo fisso; giorni di Lunga (venerdì, sabato, domenica; al massimo 2, 1 di default); flag «può coprire il bar» (`sostituto_bar`); onomastico (mese, giorno, attivo); periodo di **chiusura pomeridiana** del bar (attiva, dal, al). Salvataggio: `POST /turni-config`, `POST /onomastici`, `POST /turni-chiusura-pomeridiana` **in sequenza**; se uno fallisce resta una bozza locale (sessione di configurazione condivisa fra pannelli, `TurniConfigSession`) con il messaggio «Alcune modifiche potrebbero essere già registrate».
7. **Genera settimana** (generatore **nel browser**, `generaProduzione`):
   - Prima ricarica le ferie fresche. Una ferie `approvata` (o senza stato) su un giorno → turno **Ferie** per **tutti** (se manca il tipo Ferie, usa Riposo).
   - **Onomastico** nella settimana (escluse domenica, stranieri e non attivi) → **Riposo**.
   - **Sala** (cameriere): rotazione bilanciata **2 Lunga, 2 Mattina, 2 Pomeriggio, 1 Riposo** su 7 giorni. Sequenza base `[Lunga, Mattina, Pomeriggio, Lunga, Mattina, Pomeriggio]` ruotata di `k mod 6` dove `k` è la posizione della persona fra i camerieri (fasce sfalsate). Giorno di riposo: preferenza del portale per quella settimana, altrimenti il fisso se **feriale (lun-ven)**, altrimenti distribuito fra **lun-gio** (`FERIALI_RIPOSO = [0,1,2,3]`, indice `k mod 4`): così venerdì, sabato e domenica restano pieni.
   - **Bar in rotazione**: alterna mattina (Bar 6:30-15) e pomeriggio (Bar 15-21) a settimane alterne. La fase si ancora alla settimana in cui è stata impostata (`rotazione_ancora`): «ora mattina» = mattina in quella settimana, poi si inverte ogni lunedì; per configurazioni vecchie senza ancora vale la parità globale con base **15/06/2026**.
   - Domenica: il gruppo del **pomeriggio riposa** (il bar è chiuso di pomeriggio la domenica). Nel periodo di **chiusura pomeridiana** la rotazione resta regolare ma la domenica riposano **tutti**. La settimana **precedente** all'inizio della chiusura salta il riposo infrasettimanale (il riposo arriva con la domenica di chiusura).
   - **Turno fisso/altri**: turno abituale, Riposo nel giorno di riposo fisso (o preferenza del portale, che vince), Lunga nei giorni di Lunga. Chi non è configurato non riceve opinioni (si pulisce solo una «Ferie» rimasta).
   - **Sostituzione bar** (disponibilità dal portale): chi si è offerto va al bar nella fascia scelta nei giorni coperti; se era in sala il suo posto è coperto da una **Lunga** al cameriere con **meno Lunghe** in settimana (preferendo chi lavora; se l'unico libero è a riposo, chiede conferma di annullargli il riposo; se nessuno, avviso «sala scoperta»). Il barista assente esce dal calendario nei giorni coperti.
   - **Regola finale**: chi fa la **sera/pomeriggio** non fa la **mattina dopo** (la mattina diventa pomeriggio, motivo «regola sera→mattina»).
   - Se non ha toccato nulla: «Niente da generare: apri Configura turni…».
8. **Sostituzione d'emergenza**: assente, giorno, motivo (malattia, ferie, permesso, assenza), sostituto e suo turno. **Malattia**: scrive nelle presenze (`POST /presenze/batch`, codice M, nota «Malattia · Protocollo INPS: …») per tutto il periodo e mette il turno **Malattia** (lo crea se manca, colore `#f59e0b`) nei giorni della settimana del periodo. Ferie/permesso/assenza: una presenza del giorno e turno Ferie o Riposo. Il sostituto riceve il turno scelto (`motivo = sostituzione`).
9. **Onomastici** (`GET /onomastici`): per ogni persona in forza il nome proprio → mese/giorno da una tabella di ~50 nomi (Gennaro 19/09, Luigi 21/06, ecc.); nome non in tabella = «straniero» (escluso); altrimenti `attivo = non straniero e non NON_TURNI`. Il valore salvato vince. `GET /onomastici/settimana` ritorna gli onomastici che cadono lun-sab (la domenica è esclusa). **Mai assegnati da soli**: «Assegna riposo» è un comando esplicito, o li applica «Genera».
10. **Preferenze di riposo** (dal portale): la preferenza della persona per la settimana (💤 sulla casella) **vince** sul riposo fisso in «Genera».
11. **Vista griglia**: menu a tendina per ogni casella con tutti i turni, pennello (scegli un turno, clicca le celle), riordino a trascinamento (`ordine-dipendenti`).
12. **Assegnazione** (`POST /assegnazioni-turni`): turno vuoto = cancella la riga; assegnare a un cessato o non in forza → 409; il campo `motivo` (es. `onomastico`) si conserva e si mostra 🎂.
13. **Cancellare un tipo turno** (`DELETE /turni/{id}`) cancella **anche tutte le assegnazioni** di quel tipo.
14. **Generatore lato server (alternativo, `turni.py`/`turni_generator.py`)**: bozza → pubblicato con notifica ai dipendenti. Vincoli: **indisponibilità** (ferie approvate + indisponibilità inviate), **11 ore di riposo** fra due turni consecutivi (D.Lgs. 66/2003), **mai due «lunghe» di fila**, almeno **1 riposo a settimana**, **equità** (ordina per ore, poi per numero di lunghe). Turni base: apertura 07:00-15:00 (8 h), mattina 08:00-16:00 (8 h), **lunga 09:30-19:30 (9 h)**, pomeriggio 15:00-21:00 (6 h). Fabbisogno: lun-ven 1 apertura + 1 mattina + 1 lunga + 2 pomeriggio; sabato 2 lunghe; domenica 1 apertura + 1 pomeriggio. Quando non rispetta un vincolo **emette un avviso** (turno scoperto, nessun riposo, due lunghe, meno di 11 h) e non forza. **Nessuna schermata di `frontend_hr` lo usa**: la vista pubblicata del portale legge invece le assegnazioni vere.

**Azioni dell'utente.** Cambia settimana, vista, clic per ciclare, Configura turni, Genera settimana, Sostituzione, Assegna riposo onomastico, Pennello, trascina per riordinare. Un responsabile turni può fare tutte queste cose (e solo queste).

**Stati e valori.** Tipi turno nei dati d'uso: Lunga, Riposo, Ferie, Malattia, Mattina 8-16 (o 7-15), Pomeriggio, Bar 6:30-15, Bar 15-21.

**Automatismi.** Nessun job: tutto parte dal clic. La disponibilità bar inviata dal portale avvisa il responsabile con una notifica.

**Casi limite.** Nomi cablati nel codice (6 per la squadra, 3 nascosti) = regola nascosta da portare con cura; configurazioni orfane (`turni_config` con id vecchio) si risolvono in lettura solo se c'è **un solo** candidato in forza con quel nome e senza configurazione propria, altrimenti conflitto che blocca «Genera».

**Numeri reali.** [dati] `app_turni_cloud` = **0** tipi, `app_assegnazioni_turni_cloud` = **0**. `app_turni_config` = **12** righe (7 con giorno di riposo, 4 abilitate a coprire il bar, 1 con giorni di Lunga, 0 con modalità Sala, 0 con rotazione, 0 con turno fisso). `app_onomastici` = 12. `app_turni_preferenze_riposo` = 1. Chiusura pomeridiana **attiva dal 01/09/2026 al 28/11/2026**. Nessun turno è mai stato salvato nel database letto. [non verificato] se in produzione i tipi e le assegnazioni siano in un altro database.

**Nel nuovo.** **Parziale** (`0367`, `hrturni`; portale «Turni»).
- Presente: tipi turno configurabili con orario (`turni_tipi`), un turno per persona e giorno con **sostituzione** (`sostituisce_id`), «Genera settimana» = **copia** i turni di un'altra settimana (con anteprima e conteggio), vista dei turni nei prossimi 15 giorni nel portale.
- **Mancano**: configurazione per persona (sala / bar in rotazione / fisso, riposo fisso, Lunga, sostituto bar); le regole del generatore (rotazione 2-2-2-1, alternanza settimanale del bar con ancora, domenica, chiusura pomeridiana, regola sera→mattina, onomastici, ferie sui turni, preferenze di riposo, sostituzione bar con Lunga compensativa, 11 ore di riposo, equità); preferenze di riposo e disponibilità a coprire il bar dal portale; copertura mattina/pomeriggio; scambio automatico fra Lunga e Riposo; sostituzione d'emergenza che scrive la malattia nelle presenze; ordine personalizzato; pubblicazione con notifica.

---

## 8. Timbrature

**Scopo.** Il dipendente timbra entrata e uscita dal telefono (solo in sede); l'admin imposta la sede e confronta atteso (turno) con effettivo.

**Dati letti/scritti** [codice `timbrature.py`]: `timbrature` `{id, dipendente_id, dipendente_nome, tipo, data, ora, ts, ts_roma, lat, lng, accuracy, distanza_m, fuori_sede}`, `impostazioni` (`chiave = sede_lavoro`: nome, indirizzo, lat, lng, `raggio_m`, `blocca_fuori_sede`), `presenze_cloud` (la timbratura la scrive).

**Logica passo per passo** (`POST /api/timbrature`, per il dipendente):
1. Tipo `entrata` o `uscita`. Giorno e ora **di Roma** (`Europe/Rome`), ordinamento sull'istante UTC (al cambio d'ora l'ordine resta giusto).
2. Anti-doppione: se l'ultima timbratura **di oggi** ha lo stesso tipo → 409 «Hai già timbrato l'entrata. Timbra l'azione opposta.» L'uscita senza entrata → 409 «Devi prima timbrare l'entrata.»
3. **Geofencing**: se esiste una sede con coordinate: senza posizione → se `blocca_fuori_sede` → 403 «Posizione non disponibile: attiva il GPS…», altrimenti fuori sede = vero. Con posizione: distanza (formula dell'emisenoverso, raggio terrestre 6.371.000 m) arrotondata ai metri; **margine di tolleranza = min(accuracy dichiarata, 75 m)**; `fuori_sede = max(0, distanza − margine) > raggio`. Raggio predefinito **200 m**. Coordinate non valide → fuori sede se si blocca. Fuori sede con blocco attivo → 403 «Sei fuori sede (~N m dalla sede)…».
4. Registra la timbratura e **aggiorna le presenze reali** (`scrivi_giorno`, fonte `timbratura`): entrata → stato `presente`, giustificativo P, `validata = false`; uscita → ore = istante uscita − istante entrata, `minuti` arrotondati, **ripartizione** in ordinario/straordinario con l'orario contrattuale del giorno: **ordinario = min(minuti, ore previste; 0 se giorno di riposo)**, il resto straordinario; **senza orario valido** (o con due orari sovrapposti) tutto ordinario e `ripartizione_da_verificare = true` (nessuna ripartizione inventata).
5. **Presenza validata** solo se: entrata in sede **e** uscita in sede **e** permanenza **≥ 60 minuti** (`MIN_PERMANENZA_MIN`).
6. Le voci parziali già scritte (PN, PE…) restano. Se il giorno ha già un'**assenza di giornata intera** (F, M, AS…) e la riga non è automatica, la timbratura **non la cancella**: resta la timbratura, il giorno prende `conflitto_timbratura` e un elenco di conflitti da chiarire nelle Presenze; risposta «Nel foglio presenze oggi risulta F: la timbratura è salvata, la presenza va chiarita.» Un riposo o una festività scritti dalla compilazione sono «il piano» e vengono sostituiti dal lavoro reale. Una seconda entrata lo stesso giorno conserva le ore già timbrate.
7. **Riepilogo mensile** (`GET /riepilogo`): per persona, per giorno prima entrata e ultima uscita; ore = somma (uscita − entrata) dei soli giorni con entrata e uscita; giorni lavorati.
8. **Schermata admin**: pannello «Sede di lavoro (geofencing)» (nome, indirizzo, lat, lng, raggio, «Consenti la timbratura solo in sede», «Usa la mia posizione attuale», «Salva sede»), avviso rosso se la sede non è salvata («controllo fuori sede DISATTIVO»), poi «Timbrature del giorno»: per persona turno pianificato, entrata, uscita, ore (arrotondate al decimo), sede (in sede/fuori), **Validata** (entrata e uscita in sede e ore ≥ 1) ed **Esito**: «Assente» (pianificato a lavorare e nessuna entrata), «Extra (turno)» (ha timbrato ma non era in turno di lavoro), «OK» (entrata e uscita), «In corso» (solo entrata). I turni «Riposo» e «Ferie» non contano come lavoro.

**Azioni dell'utente.** Dipendente: «Timbra ENTRATA»/«Timbra USCITA» dal portale (chiede la geolocalizzazione: se negata, timbra senza posizione e lo dice). Admin: salva sede, cambia giorno.

**Casi limite.** Il portale mostra «La presenza sarà valida con l'uscita in sede dopo almeno 1 ora» e dopo l'uscita «✓ Presenza validata» oppure «⚠ Presenza NON validata».

**Numeri reali.** [dati] `app_timbrature` = **0**. Sede configurata nelle impostazioni (1 riga, con coordinate): **raggio 200 m, blocco fuori sede attivo**. `app_attendance_timbrature` = 0.

**Nel nuovo.** **Parziale** (`0369`, `0374`, `hrtimb`).
- Presente: tabella `sedi` (più sedi, raggio 10-5000 m), `timbrature` con distanza e `fuori_raggio`, correzione del titolare (`timbratura_registra`), annullamento con nota (`timbratura_annulla`, mai cancellata), portale che timbra con la posizione (sede **più vicina**), doppio tocco entro 60 s ignorato, «ore del mese».
- **Mancano**: blocco della timbratura fuori sede; margine di accuratezza GPS (min 75 m); controllo ordine entrata→uscita; validazione ≥ 60 minuti; scrittura automatica nelle presenze con ripartizione ordinario/straordinario; gestione del conflitto con un'assenza già scritta; confronto atteso (turno) / effettivo con Assente/Extra/In corso; avviso «sede non impostata». Oggi nel nuovo la tabella `sedi` è **vuota**, quindi nessuna timbratura ha la distanza [HANDOFF].

---

## 9. Missioni

**Scopo.** Trasferte dei collaboratori con rimborso richiesto, da approvare.

**Dati.** [codice] `missioni_cloud` `{id, dipendente_id, destinazione, data_inizio, data_fine, scopo, rimborso, stato (in_attesa|approvata), approvata_il, created_at, updated_at}`.

**Logica passo per passo.**
1. Validazione (`_dati_missione`): date valide, **fine ≥ inizio**, rimborso finito e ≥ 0, destinazione e scopo non vuoti dopo `strip`, dipendente esistente (404). Lo stato è **sempre** `in_attesa` in creazione e modifica.
2. Modifica ammessa **solo in attesa** (altrimenti 409 «Una missione già approvata non può essere modificata»; controllo anche con `stato=in_attesa` nella query).
3. **Approva**: imposta `approvata`, `approvata_il`; se il rimborso è > 0 crea una **partita aperta** (`TipoPartita.ALTRO`, categoria `rimborso_missione`, controparte il dipendente, importo = rimborso) e manda una **notifica** al dipendente («La missione a X è stata approvata · rimborso € N»). Elenca le automazioni eseguite.
4. **Elimina**: ammesso in UI solo per le missioni in attesa (conferma «Eliminare questa missione ancora in attesa?»); l'API non lo impedisce.
5. Filtro per stato; un dipendente non trovato mostra «Collaboratore da verificare».

**Numeri reali.** [dati] `app_missioni_cloud` = **0**.

**Nel nuovo.** **Parziale** (`0369`, `hrmiss`). Presente: tabella `missioni` (dipendente, dal, al, destinazione, motivo, spese, nota; stati programmata/conclusa/annullata), `missione_salva`. **Mancano**: flusso di approvazione del rimborso, creazione della partita aperta (debito verso il dipendente), notifica al dipendente, blocco della modifica dopo l'approvazione.

---

## 10. Documenti

**Scopo.** Fascicolo di ogni collaboratore (UNILAV, CU, contratti, dimissioni, certificati, attestati, buste, bonifici) con carico automatico e riconoscimento dal contenuto.

**Dati.** [codice] `documenti_cloud` `{id, dipendente_id, dipendente_nome, titolo, filename, tipo, categoria, hash (sha256), file_size, file_data (base64), drive_file_id, origine, assegnato, data_caricamento, scadenza, stato_verifica, minihr_source_event}`.

**Logica passo per passo.**
1. **Elenco**: senza il contenuto dei file; `ha_file` = ha hash o dimensione o un originale reperibile; tolte le copie verificate duplicate (`senza_copie_verificate`); arricchito da `personnel_document_view` (mese, data, pagamenti collegati per i cedolini e bonifici).
2. **Cartelle per tipo** (categoria) con etichette: UNILAV, CU, contratti, dimissioni/cessazione, lettere di licenziamento, riduzione orario, bonifici, codice fiscale, carta d'identità, buste paga, certificati, attestati HACCP, formazione, consegna DPI, altro. Filtro per collaboratore (`?collaboratore=`) e per controlli di pagamento (riferimento, date, importi, abbinamento).
3. **Nuovo documento** (manuale): collaboratore, titolo, tipo (Contratto, UNILAV, Dimissioni/cessazione, Lettera di licenziamento, CUD, Certificato, Attestato HACCP, Formazione, Consegna DPI, Altro), scadenza, file facoltativo. Regole: una busta paga non si carica da qui (409 «Importa i cedolini da Libro Unico: il motore verifica il codice fiscale»); stesso `hash` già in archivio → 409 «Questo file è già in archivio». Se la categoria è **DIMISSIONI** e il PDF è il Modulo Recesso, parte `registra_dimissioni` (§19): alert HR + scadenza UNILAV nel gestionale; il toast dice «UNILAV entro il…».
4. **Carica documenti (auto)** (`upload-massivo`): PDF, immagini, zip, docx; per ogni file riconosce il tipo (`classifica_documento`) e il dipendente.
   - **Tipo dal testo**, in ordine: dimissioni («modulo recesso rapporto di lavoro», «dimissioni telematiche», «risoluzione consensuale»), licenziamento, UNILAV («unilav», «comunicazione obbligatoria», «centro per l'impiego»), CU, contratto («patto di prova», «lettera di assunzione»), bonifico («ordinante», «beneficiario», «sepa credit»), busta paga («cedolino», «libro unico»…), carta d'identità, riduzione orario. **Poi, come ripiego, il NOME DEL FILE** («dimission», «unilav», «cud», «bonific», «busta»…), poi la tessera sanitaria. **Questo ripiego dal titolo è vietato dalla regola del titolare del 19/11/2026** (§21).
   - **Dipendente**: dal **codice fiscale** letto nel PDF (regex a 16 caratteri, solo CF noti); per UNILAV e dimissioni **solo dal codice fiscale** (mai il nome nel testo, nel file o nell'oggetto: errore storico del 06/11/2026). Per gli altri tipi anche il nome completo nel testo, poi nel nome del file o nell'oggetto della posta, poi il cognome (se unico). Con **più CF noti** nel PDF, o con una busta paga, il documento è **collettivo**: resta «da verificare», non si assegna al primo CF (`ambiguous_identity`). Chiavi omonime (stesso nome o CF su due persone) valgono `None` = ambigua.
   - Duplicato per hash → «duplicato»; non assegnato → «non_assegnato» (comunque archiviato).
   - Per le buste paga chiama il motore dei cedolini (`_processa_cedolini_canonici`): se riconosce le pagine individuali non crea il documento a un solo dipendente.
5. **Importa attestati HACCP**: un PDF con più persone, diviso **pagina per pagina**; ogni pagina riconosciuta dal contenuto (nome e cognome scritti, data del corso, ore), mai dal nome del file; con zero o più candidati la pagina resta «da assegnare» e la sceglie il titolare da un elenco numerato (0 = lascia da assegnare). Anteprima poi conferma; massimo 60 pagine; stesso hash o stessa persona con stessa data corso = «già presente». Numero attestato e scadenza **non si leggono** (il numero è scritto a mano): restano vuoti.
6. **Importa da Gmail**: cerca negli allegati della posta (IMAP) e archivia nelle cartelle dei collaboratori.
7. **Apri**: anteprima nell'app (`HRDocumentViewer`); download con `Content-Disposition: inline`.
8. **Elimina**: cancella il record (con conferma).

**Stati e valori.** `stato_verifica` = `DA_VERIFICARE` (fascicolo collettivo); `origine` ∈ {manuale, upload_massivo, email, contratto_finalizzato, comunicazioni_rapporto, minihr_v60r1, archivio_personale_cf_verificato…}.

**Numeri reali.** [dati] `app_documenti_cloud` = **1.803** righe, di cui **379 senza dipendente**, 71 con evento del rapporto, 38 persone distinte; date di caricamento 20/10/2026-18/11/2026. Categorie: BONIFICO 1.160, BUSTA_PAGA 417, UNILAV 120, PRESENZE 24, CU 22, DIMISSIONI 41, ATTESTATO_HACCP 13, CONTRATTO 3, altre 3.

**Nel nuovo.** **Presente, e più solido** (`0364`-`0366`, `docpers`; censimento dal contenuto `0380`). Documenti legati alle persone **leggendo il codice fiscale nel PDF** (`documenti_persone`, `fonte = codice fiscale nel testo`, `multipla`), vista `documenti_senza_persona`, gruppi (CU, comunicazioni obbligatorie, contratti, dimissioni, formazione, fogli presenze), niente classificazione dal titolo. **Mancano**: caricamento manuale di un documento con scadenza; import dalla pagina (nel nuovo arrivano da posta e Drive); apertura di una dimissione che avvia gli adempimenti; scadenza dei documenti (attestati, certificati) e avviso.

---

## 11. Assunzione & Contratti

**Scopo.** Generare contratti da modelli Word, con regolamento, privacy e informativa; farli firmare; archiviarli; assumere una persona nuova.

**Dati.** [codice `employee_contracts.py`] `employee_contracts` (record del contratto: `employee_id`, `contract_type`, `additional_data`, `stipendio_mensile`, `iter_stato`, PDF firmato, PDF definitivo), `contract_templates` (modelli .docx persistenti, base64), `contratti_dipendenti` (fascicolo), `documenti_cloud`.

**Tipi** (`CONTRACT_TYPES`): `determinato`, `indeterminato`, `part_time_det`, `part_time_ind`, `informativa_152` (D.Lgs. 152/1997), `informativa_privacy`, `regolamento`, `richiesta_ferie`, `riduzione_orario` (accordo di solidarietà). Accessori generati insieme al contratto: regolamento, informativa privacy, informativa 152 (se il modello c'è; altrimenti elenca `accessori_mancanti`).

**Logica passo per passo.**
1. **Modelli**: si caricano come .docx (`POST /template/{tipo}`); si salvano in `contract_templates` (persistente). Disco `/tmp` è effimero su Render. Senza modello: «Template non caricato». Segnaposto: **puntini di sospensione** compilati per posizione (legacy) e **`{{chiave}}`** nominali (es. `{{ore_settimanali}}`, `{{stipendio_mensile}}`, `{{periodo_prova}}`).
2. **Lordo mensile teorico** = **paga oraria × ore settimanali × 52 ÷ 12**, arrotondato al centesimo. Nella pagina: `mensile = orario × ore × 52 / 12`.
3. **Assistente CCNL** (`ccnl.py`, tabelle nel backend e non nel frontend): livello → paga e paga → livello.
   - **CCNL applicato**: *Pubblici Esercizi, Ristorazione e Turismo* (CNEL H05Y, rinnovo 05/06/2024, terza tranche dal 01/06/2026), **dedotto dai Libri Unici** (la contingenza 536,71 / 524,94 / 520,51 coincide con la tabella Turismo e con nessun livello del Terziario; verificato su 45 LUL, 85 occorrenze). Il Terziario (H011) è caricato ma non usato; la panificazione artigiana è dichiarata «non applicata» e i calcoli si fermano con errore esplicito.
   - Tabella Turismo `(contingenza, minimo, retribuzione)`: QA 542,70/1.920,26/**2.462,96**; QB 537,59/1.734,02/**2.271,61**; 1° 536,71/1.570,97/**2.107,68**; 2° 531,59/1.384,76/**1.916,35**; 3° 528,26/1.272,47/**1.800,73**; 4° 524,94/1.167,75/**1.692,69**; 5° 522,37/1.057,72/**1.580,09**; 6S 520,64/994,19/**1.514,83**; 6° 520,51/971,06/**1.491,57**; 7° 518,45/871,75/**1.390,20**. Mansioni per livello (es. 5° barista, cameriere, banconiere; 3° primo pasticciere, barman unico). Scatti di anzianità: non caricati per il Turismo.
   - **Divisore orario** = 172 per le 40 ore (ricavato dalle buste: contingenza mensile ÷ oraria stampata = 172 su 115 buste su 115); per il Terziario 168. **Giornaliera** = mensile ÷ **26**. **Mensilità 14**. **Ferie 26 giorni** (CCNL).
   - `retribuzione_per_livello`: part-time riproporzionato con `quota = min(1, ore ÷ 40)`; `mensile_lordo = (retribuzione + scatti + terzo elemento) × quota`; oraria = `mensile pieno ÷ divisore`; annuo = mensile × 14; periodo di prova per livello (solo Terziario).
   - `suggerisci_livello(importo)`: classifica i livelli per **scarto assoluto**, dà il più vicino, `copre_il_minimo`, `sotto_minimo` (importo sotto il livello più basso: «il caso che va fermato prima di firmare») e la classifica completa.
   - Profilo retributivo (`profilo_retributivo.py`): da ultime 12 buste ordinarie con netto leggibile, livello, lordo/netto medi, bonifici abbinati, `pagato_medio`; avvisi `sotto_tabellare` (lordo medio < minimo − 1 € con ore note e ≥ 6 buste e ultimo anno ≥ 2025), `verosimile_part_time` (≥ 90% = «troppo vicino al pieno per essere part-time: da verificare»), `pagato_diverso_dal_netto` (scarto > max(20 €, 5% del netto)), `livello_dedotto`.
4. **Genera** per una persona esistente: precompila i dati dall'anagrafica (indirizzo, luogo e data di nascita, CF, mansione, livello, paga); 26 giorni di ferie e orario 40 ore come predefiniti; 13ª e 14ª spuntate. Il lordo mensile è mostrato prima di generare.
5. **Assumi collaboratore**: crea la scheda (`POST /dipendenti`) e subito il contratto (+ accessori). Nessun invio automatico.
6. **Genera per i collaboratori in forza** (massivo): per ogni in forza **senza contratto già presente** deduce dall'**ultima busta** livello, ore settimanali (= ore lavorate del mese ÷ **4,333**, arrotondate) e paga oraria (= lordo ÷ ore lavorate), poi il **tipo**: part-time se ore < 36; determinato se la dicitura del contratto contiene «determinat» senza «indeterminat» oppure c'è `data_fine_contratto`. Salta chi non ha il modello del tipo dedotto. Sono **bozze**: non invia nulla.
7. **Iter del contratto**: `bozza` → `inviata` («Inviata al collaboratore», email con contratto + accessori) → `firmato_dipendente` (carica il PDF firmato: solo PDF, max 20 MB) → `definitivo` («Definitivo · in fascicolo»: controfirma, invio della copia definitiva al dipendente e, se indicata, via PEC; archivia in `contratti_dipendenti` e in `documenti_cloud` con dedup per hash).
8. **Finalizzazione → anagrafica**: il contratto definitivo aggiorna la scheda: livello, mansione, ruolo, qualifica, stipendio orario, ore settimanali, data assunzione, fine contratto, contratto (Determinato/Indeterminato).
9. **Firma digitale/PEC** (`/sign`, `/pec`): integrazione con un servizio esterno di firma (`openapi_signature`); stato `/sign/{id}/status`. [non verificato] configurato in produzione.

**Automatismi.** Alla cessazione i contratti attivi si chiudono con data fine = data cessazione (`terminato_automaticamente`). Il job giornaliero cerca il periodo di prova in scadenza nei contratti (`additional_data.periodo_prova` in giorni).

**Numeri reali.** [dati] `app_employee_contracts` = **0**, `app_contract_templates` = **0**: nessun contratto generato e nessun modello caricato nel database letto.

**Nel nuovo.** **Parziale** (`0373`, `hrcontr`). Presente: scheda «Rapporti» (contratto, mansione, livello, CCNL, paga oraria, originali); **modelli** ricavati dal testo dei contratti archiviati (`contratti_modelli`); **«Crea la bozza»** con segnaposto compilati e dicitura «BOZZA da far controllare al consulente del lavoro», stampa/PDF e copia testo; maschile/femminile. **Mancano**: tabella CCNL con livelli e calcolo livello↔paga (il nuovo ha solo la tabella 2018 nel modello indeterminato e dice di non riusarla); lordo mensile teorico; accessori automatici (regolamento, privacy, informativa 152); iter bozza→inviata→firmato→definitivo con email e PEC; generazione massiva dalle buste; aggiornamento dell'anagrafica alla firma; profilo retributivo e avvisi sotto-tabellare/part-time.

---

## 12. TFR

**Scopo.** Situazione TFR, simulatore a periodi, acconti, liquidazione finale (TFR + 13ª + 14ª + ferie), rate, calcolatore netto↔lordo.

**Dati.** [codice `tfr.py`] `dipendenti.tfr_accantonato` (manuale) e `progressivi.tfr_accantonato` (dai cedolini), `tfr_accantonamenti`, `tfr_liquidazioni`, `tfr_simulazione_periodi`, `tfr_liquidazione_override`, `acconti_dipendenti`, `impostazioni.tfr_simulazione_parametri`. Nel gestionale: `tfr_accantonamenti` per cedolino (`quote_tfr_da_buste`), giornale (`movimenti_contabili`).

**Costanti** [codice]: divisore TFR **13,5** (art. 2120 c.c.); rivalutazione fissa 1,5% (non usata nel simulatore); aliquota di tassazione separata **23%** (approssimazione); anticipo massimo **70%** del TFR maturato.

**Logica passo per passo.**
1. **Situazione** (`GET /situazione/{id}`): `tfr_manuale` (scheda) e `tfr_da_cedolini`. Scelta (`tfr_con_fonte`): se c'è il valore manuale **vince**, altrimenti la **somma delle quote dalle buste**, altrimenti «**Dato non disponibile**» (mai zero) con la `tfr_fonte` che lo dice (`manuale`, `buste`, `nessuna`). `tfr_disponibile = accantonato − totale liquidato`.
2. **Accantonamento calcolato**: **rifiutato** (409 `TFR_CALCOLO_NON_CONSENTITO`): «Il TFR si legge dal cedolino o dal prospetto paga: acquisisci il documento». Regola del titolare: il TFR viene dal documento, non da una formula.
3. **Liquidazione** (`POST /liquidazione`): motivi dimissioni, licenziamento, pensionamento, anticipo. Anticipo: importo obbligatorio > 0 e **≤ 70% del TFR**. Lordo = importo richiesto (al massimo il TFR) o tutto il TFR. Ritenute = lordo × 23%; netto = lordo − ritenute. Scrive `tfr_liquidazioni`, aggiorna `tfr_accantonato`, e **due scritture in partita doppia** nel giornale: **dare fondo TFR / avere debito verso dipendente per liquidazione** (lordo), poi **dare debito / avere erario per imposta sostitutiva TFR** (ritenute). Idempotenti sull'id della liquidazione. Nota nel codice: la liquidazione attinge **solo** dal TFR manuale, non dal totale da buste.
4. **Simulatore a periodi** (`/simulazione`): per ogni periodo `importo_settimanale`, `data_inizio`, `data_fine` (vuota = periodo aperto fino a oggi o alla cessazione). Formula (`_calcola_periodo_tfr`):
   - **settimane = round((giorni + 1) ÷ 7)** (un anno pieno = 52 esatte);
   - retribuzione utile = importo settimanale × settimane;
   - **lordo = retribuzione utile ÷ divisore**; **netto = lordo** (nessuna trattenuta: l'accantonamento non è tassato anno per anno);
   - `mensile = importo settimanale × 52 ÷ 12`.
   Esempio nel codice: 220 €/settimana, anno intero, divisore 12 → 11.440 → 953,33.
   Il **divisore** (12 o 13,5) è un parametro salvato (`PUT /simulazione-parametri`; predefinito **12**). Il periodo si **ricalcola sempre a lettura** (sul DB restano date e importo): una correzione di formula si riflette su tutto lo storico. Un nuovo periodo parte dal giorno dopo la fine dell'ultimo chiuso, oppure oggi se il precedente è aperto (un aumento chiude il precedente), o dall'assunzione.
5. **Liquidazione finale** (`/simulazione/{id}/liquidazione`): 
   - **13ª**: competenza **anno solare** (1 gen-31 dic, pagata a dicembre); **14ª**: ciclo dal **1° luglio**, pagata con la busta di luglio. Per tutto luglio vale ancora il ciclo partito il 1° luglio dell'**anno prima** e matura fino alla data di calcolo; solo da agosto riparte il ciclo nuovo (`inizio_14 = 1 luglio anno corrente se mese ≥ 8, altrimenti 1 luglio anno precedente`).
   - **Rateo** = Σ per periodo (importo settimanale × settimane nel ciclo ÷ 12): una mensilità piena per un ciclo intero. Chi è assunto dopo l'inizio del ciclo matura dall'assunzione.
   - **Ferie**: giorni residui dal dato già tracciato dal cedolino (`dipendenti.ferie_residue`); **paga giornaliera = paga settimanale ÷ 6** («settimana lavorativa di 6 giorni»); controvalore = giorni × giornaliera. Possono essere negativi.
   - Se il dipendente è cessato (o l'ultimo periodo è chiuso) tutto si ferma alla data di cessazione.
   - **Override a mano** (`PUT …/liquidazione-override`): 13ª, 14ª e giorni di ferie a mano vincono sul calcolo automatico, marcati «manuale»; si tolgono lasciando il campo vuoto.
6. **Rate** (`POST /simulazione/{id}/rate`): `totale complessivo = netto TFR − acconti TFR già erogati + 13ª + 14ª + controvalore ferie` (anche negativo). Divide in N rate uguali, l'**ultima assorbe l'arrotondamento**; date mensili dal giorno della prima rata (**giorno limitato a 28**). Solo calcolo: non registra nulla.
7. **Acconti TFR** (`/acconti`, registro unico `acconti_dipendenti`): tipi, nature (`su_futuro`, `su_pregresso`), tipi bonifico (`standard`, `istantaneo`), stati; candidati banca (`candidati-banca`), **riconcilia** o annulla riconciliazione con la banca, **scalatura acconti su un cedolino** (anteprima, scala, annulla): l'acconto è il valore «Recupero acconto» (`acconto_recuperato_busta`) letto nel cedolino, cercando in 5 posti (dati chiave, `acconti`, lettore AI, importi finali, campo piatto) e **ignorando** valori ≤ 0; un acconto non si somma mai a un netto (è un pagamento). L'acconto TFR vive in `services/tfr_acconti.py` (giornale 29.01.01 / 39.07.05, **storno mai cancellazione**).
8. **Netto da lordo** (`POST /calcolo-netto-da-lordo`): da un lordo settimanale: lordo periodo = settimanale × settimane; **media mensile** = lordo periodo ÷ mesi; **RAL equivalente** = media × 12; **INPS lavoratore = 9,19%** della RAL; imponibile = RAL − INPS; **IRPEF a scaglioni 2026**: 23% fino a 28.000, 33% da 28.000 a 50.000, 43% oltre (marginale); **detrazione lavoro dipendente 2026**: 1.955 fino a 15.000; da 15.000 a 28.000 = 1.910 + 1.190 × (28.000 − R) ÷ 13.000; da 28.000 a 50.000 = 1.910 × (50.000 − R) ÷ 22.000; oltre 50.000 = 0; IRPEF netta = max(0, lorda − detrazione); **aliquota media effettiva** = (INPS + IRPEF netta) ÷ RAL; **netto mensile = media mensile × (1 − aliquota media)**. Nessuna addizionale né bonus. Il superminimo si inserisce in €/mese e si converte in settimanale (× 12 ÷ 52). Scelta di un livello CCNL precompila il lordo settimanale (retribuzione ×12÷52).
9. **Lordo da netto** (`POST /calcolo-lordo-da-netto`): ricerca per **bisezione** (80 iterazioni) dell'importo settimanale lordo che produce il netto mensile desiderato (con raddoppio dell'estremo fino a 1.000.000).
10. **Riepilogo aziendale** e **calcola-batch per anno**, «parse-payslips» e «storico-tfr/{id}»: vedono i valori letti dai cedolini.

**Azioni dell'utente.** Scelta persona; blocco «Simulazione» (aggiungi/modifica/elimina periodo, periodo già chiuso, divisore, rate, liquidazione finale con override); blocco «Acconti TFR» (nuovo, modifica, elimina, riconcilia banca, scala su cedolino); calcolatori netto↔lordo.

**Stati e valori.** `tfr_fonte` ∈ {manuale, buste, nessuna}; acconto stato: registrato, riconciliato_banca, scalato, annullato.

**Numeri reali.** [dati] `app_tfr_accantonamenti` = 0, `app_tfr_liquidazioni` = 0, `app_tfr_simulazione_periodi` = 0, `app_acconti_dipendenti` = 0. Cedolini di tipo `tfr`: 19 per 15 persone (2020-07…2026-08).

**Nel nuovo.** **Parziale** (`0371`, `hrtfr`). Presente: **situazione** letta dai cedolini (fondo al 31/12, rivalutazione, imposta sulla rivalutazione, quota anno, anticipi), maturato stimato = `fondo + rivalutazione − imposta rivalutazione + quota anno − anticipi`; vista «Acconti già dati» (anticipi dal cedolino); «Simulazione» al 31/12 con quota mensile = retribuzione utile TFR ÷ 13,5 per i mesi che restano. **Mancano**: simulatore a periodi con paga settimanale (12 o 13,5) e aumenti; liquidazione finale con 13ª, 14ª e ferie (e override); rate; registro acconti TFR con riconciliazione banca e scalatura sul cedolino; liquidazione con ritenuta 23% e scritture in partita doppia; limite 70% sugli anticipi; calcolatori netto↔lordo (IRPEF 2026) e livello CCNL.

---

## 13. 13ª e 14ª

**Scopo.** Per persona e anno: ratei maturati, quota già in busta, busta autonoma, pagato, saldo; spostare i pagamenti fra mesi 13 e 14.

**Dati.** [codice `mensilita_aggiuntive.py`, `posizione_dipendente.py`] `paghe_mensili`, `pagamenti_esiti` (mese **1-14**, 13 = tredicesima, 14 = quattordicesima), `cedolini` (dati chiave `rateo_13ma_importo`, `rateo_14ma_importo`), `acconti_dipendenti`.

**Logica.**
1. **Ratei** = somma dei ratei letti dalle buste mensili ordinarie: **13ª = gennaio-dicembre** dell'anno; **14ª = luglio dell'anno prima - giugno dell'anno** (CCNL: 13ª a dicembre, 14ª a luglio). Una busta senza rateo letto **non vale zero**: si conta a parte (`buste_con_rateo` su `buste_mensili`) perché il buco si veda.
2. Per ogni persona e per 13 e 14: **busta** (dare) = suo importo del cedolino con competenza (anno, 13|14); **pagato** (avere) = bonifici/acconti con quella competenza; **saldo = busta − pagato**.
3. «Le quote già in busta sono comprese nel netto del mese: non aumentano di nuovo il saldo.»
4. **Gestisci** apre gli originali e l'attribuzione: elenca i **candidati** (`/mensilita-aggiuntive/{id}/candidati`) e **sposta** un pagamento fra mesi (`/sposta`) o lo **riporta** dov'era (`/riporta`). Lo spostamento **modifica lo stesso record** (stessa chiave, stesso id) e annota il prima; per i bonifici veri usa `PUT /paghe/pagamento-esito/{key}` (mese 1-14); per gli acconti ha un motore proprio. **Un pagamento non si duplica mai.**

**Numeri reali.** [dati] cedolini tipo `tredicesima`: 29 righe per 15 persone (2014-13 … 2022-13); `quattordicesima`: 31 righe per 10 persone (2018-06 … 2025-14). Gli importi sono stati tolti dal database (vedi §0), quindi il blocco ratei/busta/pagato non si può ricalcolare dai dati letti.

**Nel nuovo.** **Parziale** (`hrmens`). Presente: tabella per anno e persona con 13ª e 14ª dai ratei del cedolino (`rateo_13`, `rateo_14`) e netto del cedolino di tredicesima. **Mancano**: busta autonoma/pagato/saldo, sposta/riporta pagamenti, il conteggio «buste con rateo su buste mensili».

---

## 14. Paghe: Archivio paghe (Cedolini & Bonifici), Bonifici da associare, Posizione collaboratore, Fascicolo mensile, Bonifici effettuati

**Per l'admin tutte e cinque le pagine mostrano `PayrollAuditPage`** (§0). Qui sono descritte le regole del motore, comuni.

**Motore dei conti** [codice `posizione_dipendente.py`, `constants/stati_associazione_bonifico.py`, `sincronizza_paghe_mensili.py`, `_calcola_associazioni_bonifici`]:
1. **Dare (dovuto)** = netto di ogni busta, 13ª e 14ª comprese. Se la busta recupera un acconto già dato (voce Zucchetti `000306` «Recupero acconto»), **dovuto del mese = netto + acconto** (l'acconto era paga di quel mese, data prima). Più le parti non-bonus delle conciliazioni.
2. **Avere (pagato)** = bonifici (`pagamenti_esiti`), acconti in contanti del registro paghe, acconti del registro `acconti_dipendenti` pagati fuori busta (un acconto non si somma mai a un netto), pagamenti collegati alla parte ordinaria di una conciliazione.
3. **Saldo progressivo** con riporto: ogni anno apre col saldo di chiusura del precedente. I **bonus** delle conciliazioni stanno in un riquadro a parte (dovuto, pagato, saldo) e non entrano nel conto delle paghe.
4. Importi in `Decimal` al centesimo.
5. **Stato del mese** (`stato_paga_mese`, **al centesimo, nessuna tolleranza** dal 02/10/2026, prima 0,50 €): busta assente e erogato > 0 = `in_attesa_busta`; busta assente e erogato 0 = `vuoto`; busta ≤ 0 e erogato ≤ 0 = `vuoto`; erogato ≤ 0 = `in_attesa_pagamento` («da_pagare»); erogato ≥ busta = `pagato`; altrimenti `parziale`.
6. **Qualità del legame busta↔bonifico**: `esatto` (un solo bonifico = busta), `per_importo` (somma di bonifici = busta), `aggregato` (più bonifici nel mese), `da_verificare` (importo a mano o da prima nota, senza prova banca). Importo, nome e periodo sono **indizi**: da soli non confermano. Lo stato effettivo è «pagato/parziale» **solo con una prova confermata**; senza, `da_verificare`. Una disposizione PDF prova l'ordine, **non l'addebito**; solo la riga dell'estratto ufficiale è riscontro (`evidenza_bancaria_ufficiale` ≠ falso).
7. **Conferma manuale** (`confermato_manuale`): l'associazione fatta a mano dal titolare non la riassegna più nessun motore, ed è «consumata» per gli altri dipendenti (il bonifico visto da un'altra riga con stesso `MB…` non si associa due volte).
8. **Coda «Bonifici da associare»**: un bonifico non associato esce dalla coda scegliendo il dipendente e il **tipo**: `stipendio` (anno e mese esplicito, mese 1-14), `acconto` (può restare senza competenza), `conciliazione`, `bonus`. «Ignora» lo toglie dalla coda (non è un pagamento a un dipendente: es. un lotto di fornitori). «Ritira conferma» riporta in coda uno stipendio confermato. Massimo 10 candidati per riga (`MAX_CANDIDATI`); candidati ricalcolati dopo 300 s o se cambia la versione (`VERSIONE_CANDIDATI = 2`). Un movimento con parole come MUTUO, FINANZIAMENTO, AGENZIA DELLE ENTRATE, SDD, S.R.L., S.P.A. ecc. è riconosciuto «non stipendio».
9. **Ripartizione di un bonifico** su più mesi/buste (`/ripartizione`, `associazione_salari.anteprima/conferma/annulla` con `versione`).
10. **Inserimento manuale** (`/paghe/inserimento-manuale`): `dovuto` (corregge l'importo della busta: `importo_busta_manuale`, conserva l'originale e la nota) o `pagamento` (crea un esito manuale confermato, «senza falso riscontro bancario»); **motivazione obbligatoria**; pagamento > 0 e data valida. Si eliminano **solo** gli importi inseriti a mano (409 per quelli da banca o documenti: «una rettifica non deve poter distruggere la prova originale»).
11. **Sposta pagamento** (`PUT /paghe/pagamento-esito/{key}`): mese 1-14, anno ≥ 2000, importo > 0; conserva `modifiche_manuali` (ultime 20); ricalcola **entrambi** i mesi (vecchio e nuovo) col motore unico.
12. **Contanti**: il limite sui contanti dal 01/07/2018 è stato **tolto il 06/11/2026**; un acconto in contanti fa saldo come gli altri se ha una data valida (senza data valida non entra nel saldo).
13. **Perimetro**: fascicoli HR da **luglio 2018**; contabilità ERP da **dicembre 2022**; i cedolini di dicembre 2022 si possono escludere uno per uno dai conteggi (restano nel portale).
14. **Conciliazioni sindacali**: voci chiuse (straordinari, lavoro ordinario, bonus transattivo, TFR, ferie, tredicesima, quattordicesima, domeniche, festività, altro), tipi (conciliazione sindacale, saldo spettanze, altro), modalità (bonifico, assegno, contanti, misto), pagamento = parte ordinaria **o** bonus (mai tutte e due), **eccedenze** da attribuire (stipendio, acconto, bonus) sempre per scelta del titolare; una conciliazione **non si cancella**, si annulla con motivo; i pagamenti in contanti scrivono anche un'uscita di cassa.
15. **Sincronizzazione** (`/paghe/sincronizza`, job 6 ore): popola `paghe_mensili` dai cedolini e dai bonifici reali; **non tocca un mese modificato a mano**; `sincronizza-bonifici-storici` aggancia ai mesi i bonifici storici con `dipendente_id` e competenza.
16. **Importazioni**: Libro Unico a coda (`importa-libro-unico-coda`, stato job, «riprendi»), `importa-lul`, `importa-libro-unico-canonico`, `importa-email` (IMAP, cartella opzionale, solo non letti). Il motore unico dei cedolini è `services/cedolini_motore.py`; ogni PDF individuale si abbina **solo per codice fiscale** (§19).
17. **Esportazione** Excel dell'associazione (`associazioni-bonifici/export-excel`) e `verifica-importo-excel`.

**Schermata `PayrollAuditPage` (admin)** [codice]: viste `summary` «Saldi dipendenti», `ledger` «Partitario mensile», `slips` «Cedolini», `payments` «Pagamenti effettuati», `missing_proofs` «Documenti da cercare», `pending` «Bonifici da chiarire». Calcoli (`employeeBalance`): dovuto = somma dei cedolini **attivi** con importo; pagato = somma dei pagamenti **attivi** (esclusi i contanti prima dell'inizio rapporto, che vanno «fuori rapporto da riconciliare»); residuo registrato = `max(0, dovuto − pagato)`; il residuo «definitivo» è `null` se ci sono importi ignoti, restituzioni da completare, pagamenti da chiarire o revisioni canoniche (mai un numero a metà). Stato pagamento: «Da chiarire», «Escluso dai salari», «Confermato · prova da recuperare», «Confermato». Filtri di prova: Tutti, Confermato con prova, Confermato con prova da recuperare, Con prova bancaria. Esporta CSV (Saldi dipendenti; Documenti da cercare), con celle che iniziano per `= + - @` neutralizzate. Una coda «Bonifici senza collaboratore» con competenza proposta: busta del candidato scelto → competenza dichiarata o scritta in causale → mese della data contabile; poi «Associa come stipendio/acconto/conciliazione/bonus».

**Pagine dormienti** (per memoria): `ArchivioPaghePage` («Cedolini & Bonifici») con sincronizza, recupera bonifici storici, importa da email e Libro Unico, inserimento manuale, acconti, prima nota; `PosizioneDipendentePage` (dare/avere, conciliazioni, eccedenze); `BonificiDaAssociarePage`; `BonificiContabPage` («Bonifici effettuati» dalla contabilità); `MiniHRPage` («Fascicolo mensile»: schede Cedolini e documenti, Pagamenti, Partitario mensile, Storia lavorativa, Apertura 2023, Da verificare; stato e visibilità persona; F24 aziendali per codice fiscale).

**Numeri reali.** [dati] `app_cedolini` 977 (ordinario 828, compenso 56, quattordicesima 31, tredicesima 29, tfr 19, sospensione 14; da 2017-02 a 2026-10; 33 persone per gli ordinari); `app_paghe_mensili` 598 (2022-2026, **nessuna con importo busta**, 582 senza stato, 15 «vuoto», 1 «in_attesa_busta»); `app_pagamenti_esiti` 502 (500 da `minihr_v60r1`, 1 da bonifico PDF, 1 da estratto conto); `app_bonifici_da_associare` 138 (137 «Bonifico», 1 «Contanti», tutti origine `archivio_documentale`); `app_pagamenti_storico` 89; `app_audit_log` 437 (250 «archivio_storico_da_erp», 54 «associazione originale Drive verificato», 19 download); `app_payroll_recovery` 4.449 (istantanee prima delle bonifiche).

**Nel nuovo.** **Presente in gran parte e, per i conti, più avanzato** (`0162`-`0223`, `0484`, `0578`; `fascpaghe`, `cedolini`, `s22`): partitario stipendi, saldi dipendenti con controllo, bonifici da associare, conciliazioni (`0217`), recuperi acconto in cedolino, 13ª/14ª, riconciliazione stipendi, prove bancarie, rapporti finanziari. **Da verificare caso per caso** (non ripetuto qui): regola «stato al centesimo», conferma manuale non riassegnabile, eccedenze, spostamento 13ª/14ª, esclusione dicembre 2022 dai conteggi, esportazione Excel per persona.

---

## 15. Archivio completo salari (`hr-workspace`)

**Scopo.** Contenitore con 14 sezioni (Riepilogo, Dipendenti, Da controllare, Documenti azienda, Verifica estratti, Rapporti finanziari, Documenti individuali, Consulente, Riconciliazione pagamenti, Saldi aggiornati, Prove bancarie, Bonifici da chiarire, Acquisizioni bancarie, Riconciliazione estratti). [codice `hrWorkspaceCatalog.js`]

**Logica.**
1. Sei sezioni sono **native** (`PayrollAuditPage`): riepilogo e saldi, dipendenti (partitario), cedolini individuali, prove bancarie, bonifici da chiarire.
2. Le altre usano `PersonnelWorkspacePanel` (viste `checks`, `company_documents`, `statements`, `finance`, `consultant`, `reconciliation`, `imports`, `statement_reconciliation`); quattro sezioni bancarie sono unite in «Verifica e riconciliazione bancaria».
3. Il pannello legge `GET /hr/api/minihr/personnel-workspace` (aggiornamento **ogni 60 secondi**, al focus e al ritorno visibile) e **valida** lo schema (`schemaVersion = 1`, tipi, id univoci) prima di mostrare: se non è valido mostra «Non riesco ad aggiornare il fascicolo» e tiene gli ultimi dati.
4. «Controlli correnti» elenca: importi cedolino da verificare, revisioni documentali, pagamenti da chiarire, prove bancarie da recuperare, restituzioni da completare, collaboratori senza documenti.
5. «Rapporti finanziari» separa dai salari: finanziamento infruttifero, distribuzione utili, prestito, conciliazione sindacale; con avvisi di discordanza (titolo, attribuzione documentale, causale).
6. Accesso con **ticket** a cookie (`hr_workspace_session`, JWT 45 minuti, ambito `hr_workspace`) per gli asset statici dell'archivio (percorsi validati, niente `..`).
7. Documenti: viewer interno; link ammessi solo se nel perimetro sicuro (`documentLink`, `workspaceDocumentLink`).

**Nel nuovo.** **Presente** (`s22`: 13 schede su `hrcontrolli`, solo lettura, `HANDOFF` r. 342): Pannello, Diagnostica, Impostazioni, Riepilogo salari, Da controllare, Documenti azienda, Verifica estratti, Rapporti finanziari, Consulente, Riconciliazione pagamenti, Prove bancarie, Acquisizioni bancarie, Riconciliazione estratti. Manca la validazione di schema e l'aggiornamento a 60 s (nel nuovo si legge a ogni apertura).

---

## 16. Calcola F24

**Scopo.** Stima mensile dell'F24 del personale (ritenute IRPEF, addizionali, INPS) e confronto con gli F24 del consulente. Solo admin.

**Logica** [codice `payroll_f24_estimator.py`, `payroll_f24_parameters.py`, `payroll_f24_sources.py`, `payroll_f24_document_profiles.py`]:
1. Stima **parziale e pura** (nessuna scrittura, nessun pagamento, nessun «netto-da-lordo» dedotto). Importi in **centesimi interi** non negativi (≤ 9.007.199.254.740.991); uno **zero noto** è diverso da un **dato mancante**.
2. Ore osservate e ore pianificate sono **alternative**, mai sommate. Le proiezioni fiscali esplicite sono «stime»; le ritenute fornite a mano sono identificate a parte.
3. **Parametri pubblici** (versione `official-it-payroll-2026-10-25`, anni 2025 e 2026): IRPEF 2025: 23% fino a 28.000, 35% fino a 50.000, 43% oltre; **IRPEF 2026: 23% / 33% / 43%**; addizionale **Campania** 1,73% fino a 15.000, 2,96% fino a 28.000, 3,20% fino a 50.000, 3,33% oltre; **Gestione separata**: aliquote 35,03%, 33,72%, 24,00% (regimi GS_GS35, GS_OTHER, GS_COVERED), massimale annuo 120.607,00 € (2025) e 122.295,00 € (2026), quota lavoratore 1/3 e azienda 2/3. Le quote INPS dipendente/azienda vengono dal **profilo verificato**: «nessuna aliquota universale».
4. Codici tributo trattati: 1001 ritenute, 1012, 1075, 1076, 1627 (ritenute documentali con anno di riferimento 2022-anno), 3802 addizionale regionale, 3847 e 3848 addizionale comunale (acconto e saldo), codici CXX/C10 per la GS.
5. **Aliquota INPS provvisoria**: il totale include la quota del lavoratore; la quota aziendale stimata = totale − contributi del lavoratore (`USER_PROVISIONAL_TOTAL_MINUS_WORKER`). Salvataggio idempotente con `request_id`; blocco e «Riprova stessa aliquota» in caso di errore di rete.
6. **Profili documentali**: parametri recuperati dai cedolini (contributi lavoratore, ritenute extra, gestione separata) con la provenienza e i conflitti manuali vs documento.
7. **In attesa dei dati del mese**: se il cedolino del mese non c'è, la stima dice «Completa le Presenze o inserisci…».
8. Informazioni fiscali annue (IRPEF lorda annua, detrazione, addizionale Campania annua) **non** aggiunte all'F24.

**Nel nuovo.** **Parziale** (`hrf24`, `calcola_f24_stime`, `calcola_f24_modelli`): confronto stima/modelli per mese con codici 1001, 1075, 3802, 3848, 3847. Da verificare: profili documentali, aliquota INPS provvisoria, parametri 2025/2026 e gestione separata.

---

## 17. Diagnostica e Impostazioni

**Diagnostica** [codice `routers/diagnostica.py`, `DiagnosticaPage`]: pagina di autotest. Backend: aree **Database** (connessione), **Collezioni** (conteggio righe di ogni collezione), **Configurazione** (env obbligatorie e facoltative, casella Gmail/IMAP), **Flussi** (motore Turni→Presenze, Gmail→Documenti, associazione cedolino↔bonifico), **Dati** (dipendenti attivi, anagrafiche da verificare, attive incomplete, buste in attesa). Ogni check ha `stato` `ok`/`warn`/`err`/`info`. Poi un **ping dal vivo** di 12 endpoint (dashboard stats, anagrafica, presenze del mese, ferie, tipi turno, turni della settimana, cedolini e bonifici, documenti, missioni, avvisi, buste in attesa, fatture): **ok** solo se risponde con un oggetto e `success` non falso; mostra ms o `HTTP N`. Contatori OK / DA CONTROLLARE / ERRORI. Non importa file, non invia messaggi, non prova i salvataggi.

**Impostazioni**: pagina di 4 collegamenti: «Sede e timbrature», «Configura turni», «PIN e ruoli dei collaboratori», «Diagnostica». Nota: «L'accesso amministratore passa dal login del Gestionale: qui non c'è un PIN da impostare.»

**Nel nuovo.** **Presente** (`hrcontrolli`: Diagnostica e Impostazioni su `s22`; `hcDiagnostica`, `hcImpostazioni`): da verificare i controlli equivalenti.

---

## 18. Portale del dipendente (`/hr/portale`)

**Scopo.** Il collaboratore vede turni, timbra, scarica buste, fa richieste. Il responsabile turni e l'admin hanno una scheda in più.

**Schede** [codice `PortaleDipendente.jsx`]: **Timbrature** (si apre qui: azione più frequente), **Turni di lavoro**, **Buste paga**, **Documenti personali**, **Richieste del personale**, **Avvisi e notifiche** (con pallino dei non letti), **Gestione delle richieste** (solo responsabile e admin). Per l'**admin** le schede «Timbrature», «Buste paga», «Documenti», «Richieste», «Avvisi» mostrano le versioni di gestione (`TimbraAdmin`, `BusteAdmin`, `DocumentiAdmin`, `RichiesteAdmin`, `AvvisiAdmin`).

**Dati.** `/portale/buste`, `/portale/documenti`, `/richieste`, `/notifiche`, `/timbrature`, `/turni/*`, `/accessi`, `/dipendenti-cloud/alerts`.

### 18.1 Timbra
Vedi §8. Messaggi: «Timbrata entrata alle HH:MM — ⚠ fuori sede · N h». Elenco «Oggi» con «in sede», «fuori sede · N m» o «no GPS».

### 18.2 Turni
- **I miei turni** della settimana corrente (tutti i 7 giorni con chip colorato), vista di tutti i colleghi che hanno almeno un turno. È la **stessa settimana** della pagina Turni di gestione (`assegnazioni_turni_cloud`): un solo sistema.
- **Riposo preferito** per la **prossima settimana**: tocca il giorno; ritocca = toglie. `POST /turni/preferenza-riposo {settimana, giorno|null}` → upsert (o cancella) in `turni_preferenze_riposo` + **notifica** al responsabile turni («X preferisce riposare Giovedì nella settimana del…»). Non è un obbligo: nella generazione la preferenza vince sul riposo fisso, ma l'ultima parola resta a chi compone.
- **Copro il bar** (solo per chi ha il flag `sostituto_bar`): «al posto di» (barista assente), dal-al, fascia mattina/pomeriggio. `POST /turni/disponibilita-bar`: 403 se non abilitato; date valide, `al ≥ dal`, fascia valida; notifica al responsabile («rigenera la settimana per applicarla»). Si può annullare.

### 18.3 Buste paga
- Elenco proprio per `dipendente_id` **o** per codice fiscale; ogni accesso è **tracciato** in `audit_log` con IP e user agent (visualizzazione, download, presa visione, contestazione, download prova di pagamento).
- **Scarica PDF**: riesce solo con l'originale (Drive, blob o payload). Senza originale e se la busta non viene dalla migrazione, genera un **riepilogo** (netto, lordo, acconto già erogato, saldo da pagare) con la dicitura «il cedolino ufficiale è quello del consulente»; per le buste migrate «Nessun PDF sostitutivo generato». L'identità è verificata sul **codice fiscale**.
- **Prove di pagamento**: solo il movimento bancario **individuale** collegato alla busta e del proprietario, mai la distinta collettiva.
- **Presa visione/accettazione**: scrive `cedolini_accettazioni` (`esito = accettata`, data, IP, user agent) una volta sola e manda una **PEC** all'azienda («Accettazione busta paga mm/aaaa — nome») per dare **data certa**.
- **Contesta** (`contesta`): scrive `esito = contestata` con motivo; PEC «CONTESTAZIONE busta paga…»; scarica un **modulo di contestazione** precompilato con l'elenco delle cause (ore lavorate, giorni, festivo non retribuito, regime fiscale, straordinari, maggiorazioni notturno/festivo/domenicale…). Una richiesta `contestazione_busta` apre l'alert `CED_CONTESTATA`.
- L'admin vede tutte le buste, filtro anno e cerca nome; «presa visione» è «Vista»/«Da leggere».

### 18.4 Documenti
- Tipi del portale: contestazione busta, richiesta ferie/permessi, richiesta acconto TFR (moduli PDF vuoti scaricabili e caricabili), documento di riconoscimento (caricabile), CU, UNILAV, attestato HACCP, formazione, consegna DPI (solo scaricabili: li carica l'azienda). Massimo **12 MB** per file.
- **Regolamento interno**: il dipendente lo scarica e lo **accetta** (data certa, IP) in `regolamento_accettazioni`.

### 18.5 Richieste
Tipi e destinatari (`richieste.py`): **responsabile turni** = `indisponibilita`, `cambio_turno`; **admin** = `acconto_stipendio`, `acconto_tfr`, `anticipo_retribuzione`, `cambio_mansione`, `reclamo`, `contestazione_busta`, `ferie_programmate`. Stato `aperta` → `approvata`/`rifiutata`, con nota, `risolto_da`, `risolto_il`. All'invio: **notifica** in app, **email** all'azienda in background (`REQUEST_NOTIFY_EMAIL` o l'utente SMTP). All'approvazione: ferie → indisponibilità + record ferie (§6); **indisponibilità** → vincolo nei turni; **acconto stipendio/TFR/anticipo** con importo > 0 → **partita aperta** («acconto dipendente»); notifica al dipendente con l'esito. Un'altra risposta sulla stessa richiesta → 409 «già approvata/rifiutata». Il responsabile risolve solo le sue (403 altrimenti). `cambio_turno`, `cambio_mansione`, `reclamo`: solo cambio di stato, nessun effetto automatico.

### 18.6 Notifiche
Collection `notifiche` `{tipo, titolo, messaggio, extra, letta, creato_il, letta_il}`. L'admin **non** vede i tipi «broadcast» (`turni`, `turno_pubblicato`, `busta_paga`, `richiesta_risolta`: una copia per dipendente = rumore); vede richieste in entrata, contestazioni e alert. Tocco su una notifica → apre la scheda giusta (richieste, turni, buste).

### 18.7 Gestione (responsabile/admin)
Pulsante «Apri Turni azienda»; elenco **preferenze di riposo ricevute**; coda delle richieste aperte con «Approva/Rifiuta». **Solo admin**: «Anagrafica e accessi» con ricerca, filtro (visibili / in forza / tutti), **PIN** e **ruolo** di ciascuno (`/accessi`), «Nascondi» (`hr_hidden`) e «Non in forza» (`non_in_forza_manuale`) **senza alterare lo storico** (con conferma e cronologia `hr_display_history`), elenco dei **possibili doppioni** (confronto senza maiuscole).

### 18.8 Resilienza
Timeout 15 s, scritture 40 s, file 60 s; banner «Connessione assente — riprova»; un 401 riporta al login; la sessione si ricontrolla a ogni ritorno in primo piano.

**Numeri reali.** [dati] `app_notifiche` 0, `app_richieste` 0, `app_cedolini_accettazioni` 0, `app_turni_preferenze_riposo` 1. Il portale non risulta quasi usato.

**Nel nuovo.** **Parziale** (`portale.html`, `0374`, `0573`). Presente: PIN a 6 cifre, sessione 30 minuti, **Oggi** (turno e timbra), **Turni** (15 giorni, con «al posto di»), **Ferie** (richiesta con stato e nota), **Cedolini** (apre il PDF da Drive solo se della persona), **Il mio lavoro** (assunzione, proroga, trasformazione, cessazione, tirocinio dalle UNILAV), **Documenti** (CU, comunicazioni obbligatorie, contratti, dimissioni, formazione, fogli presenze; mai Libro unico, prospetti, bonifici). **Mancano**: richieste diverse dalle assenze (acconto stipendio/TFR, anticipo, cambio turno/mansione, reclamo, contestazione); presa visione e contestazione delle buste con PEC e modulo; accettazione del regolamento; notifiche e avvisi; preferenza di riposo e disponibilità a coprire il bar; scheda Gestione per responsabile/admin; prove di pagamento individuali; moduli vuoti scaricabili e caricamento di documenti dal dipendente; tracciamento degli accessi.

---

## 19. Automatismi di sistema

1. **Scadenzario giornaliero** (`scadenze_scheduler`, ogni 24 ore, primo giro 45 s dopo l'avvio; si spegne con `scheduler_job_enabled("scadenze")`): `verifica_scadenze`:
   - contratti a termine: `data_fine_contratto` non vuota e stato non cessato, **oggi ≤ fine ≤ oggi + 30 giorni** → alert `DIP_CONTRATTO_IN_SCADENZA` «Contratto a termine di X in scadenza il gg/mm/aaaa»;
   - periodo di prova: dall'ultimo contratto con `additional_data.periodo_prova` (giorni) e `data_inizio`: fine prova = inizio + giorni; **oggi ≤ fine ≤ oggi + 7** → `DIP_PERIODO_PROVA_IN_SCADENZA` (una sola per persona);
   - gli alert sono idempotenti (non si duplicano se già aperti). [dati] nei dati letti nessun dipendente ha `data_fine_contratto` e non ci sono contratti: il job non può mai generare nulla.
2. **Sincronizzazione paghe** (ogni 6 ore): `sincronizza_paghe_da_cedolini` + `sincronizza_bonifici_storici`; sospesa in modalità solo-PDF. Primo giro a 6 ore dall'avvio (non a 60 s: un riavvio ogni 5 minuti saturava Supabase con 1.222 cedolini riscritti ogni giro).
3. **Bus eventi** (`event_bus` → `app/services/event_bus`): `DIPENDENTE_CESSATO` (§4.6), `DIPENDENTE_CREATO`, `DIPENDENTE_AGGIORNATO`. Un solo bus per HR e ERP (fino al 19/09/2026 il bus HR aveva zero handler: le due strade di cessazione alternative non revocavano il PIN).
4. **Dimissioni telematiche → adempimenti** (`dimissioni_adempimenti.py`): all'arrivo del **Modulo Recesso Rapporto di Lavoro** (da posta, Drive o caricamento): scadenza **UNILAV di cessazione = decorrenza + 5 giorni** (art. 4-bis D.Lgs. 181/2000); possibile **revoca fino a trasmissione + 7 giorni** (art. 26 D.Lgs. 151/2015). Effetti: sulla scheda HR `dimissioni` (codice modulo, decorrenza, trasmissione, scadenza UNILAV) e `data_cessazione_prevista`; alert **`DIP_DIMISSIONI_RICEVUTE`** (critico) con **checklist in 6 punti** (inviare il modulo al consulente per l'UNILAV entro 5 giorni; verificare il preavviso CCNL, ultimo giorno = decorrenza o trattenuta di mancato preavviso; attendere l'eventuale revoca; ultima busta con ratei 13ª/14ª, ferie e permessi non goduti, TFR o Fon.Te.; chiudere in HR con «Cessa dipendente»; comunicazioni agli enti bilaterali e CU l'anno dopo); scadenza nella pagina Scadenze del gestionale (tipo `UNILAV_CESSAZIONE`). Idempotente per `codice_modulo`; una dimissione vecchia (limite UNILAV passato da più di **60 giorni**) di un già cessato viene solo archiviata, senza alert.
5. **Eventi del rapporto da UNILAV e recesso** (`eventi_rapporto.py`, regole del titolare 06/11/2026): si scrive solo l'evento; il **datore** nel documento deve essere la società (altrimenti «non applicato»); il collaboratore si trova **solo dal codice fiscale** scritto nel documento (mai nome file, oggetto mail), con **una sola scheda** per quel CF; evento = `{kind (assunzione|proroga|trasformazione|cessazione|revoca), start, effective, end, indefinite, verified, protocol, sentOn, fiscalCode, contractType, weeklyHours, qualification, lastDay}`. Semantica: `start` = inizio del rapporto (uguale per assunzione, proroga, trasformazione e cessazione dello stesso rapporto); `effective` = primo giorno in cui l'evento vale (proroga: data invio; cessazione: **giorno dopo l'ultimo giorno**); `end` = ultimo giorno del tempo determinato. Idempotente per **Codice comunicazione** (UNILAV) e **Codice Identificativo Modulo** (recesso). Una **revoca** segna la cessazione revocata come **SUPERATA** (stesso rapporto e stessa decorrenza, trasmessa non dopo la revoca; fra più candidate la più recente; un recesso trasmesso dopo la revoca è nuovo e resta valido), in qualunque ordine arrivino i due documenti. Nulla si cancella. I periodi del rapporto (con i buchi) alimentano presenze, cedolini dovuti, perimetro paghe e F24.
6. **Cessazione da cedolino** (`cessazione_da_cedolino.py`): una busta con diciture di cessazione (TFR, «licenz.», data cessazione) cessa il rapporto **solo se non esiste una busta successiva** della stessa persona (nel registro del gestionale o nel deposito HR). Errore storico del 15/09/2026: buste del 2018-2022 marcavano cessate persone con buste fino al 2026.
7. **Certificati di malattia dalla posta** (`certificati_malattia.py`): dal PDF del **certificato telematico** si leggono codice fiscale del lavoratore, **protocollo (PUC)**, inizio malattia e **prognosi**; i giorni entrano nelle presenze come **M** con il PUC come protocollo (fonte `certificato`). La **diagnosi non si legge né si salva**. Le date si leggono per **posizione** nel PDF. La comunicazione INPS «**periodi non coperti da idonea certificazione**» **non cambia i giorni**: registra una segnalazione in `malattie_inps_da_verificare` con scadenza indicativa del **ricorso = 90 giorni dalla ricezione** e la nota in cella; il recupero dell'indennità è decisione del titolare.
8. **Cedolini dal Libro Unico / posta**: un solo motore (`cedolini_motore`) legge `dati_chiave` (ratei 13ª e 14ª, indennità L.207/24, trattamento integrativo L.21, voci codificate C00001, F09081…, acconto recuperato `000306`) e i fogli presenze (nomi giorno LU/MA/ME/GI/VE/SA/DO prima del numero; «MA 6» = martedì 6, un «MA» dopo il numero è la malattia). Filtri anti-filigrana Zucchetti. Importazione da Gmail via IMAP cercando le parole `cedolino`, `busta paga`, `libro unico`, `paghe`, `buste paga` nell'oggetto e `cedolino`, `busta paga` nel corpo, ultimi 180 giorni; il mese/anno si ricava anche dal nome file (ripiego, vietato oggi).
9. **Stima cedolino** (`POST /api/cedolini/stima`, **non** usata da nessuna schermata): da ore o giorni lavorati: base = ore × paga oraria (o giorni × giornaliera; default **22 giorni = 176 ore**); assenze = ore × paga oraria sottratte; **straordinari × 1,25**; **festività × 1,50**; **ore domenicali × 0,15** (maggiorazione); **malattia a fasce**: primi 3 giorni 100%, dal 4° al 20° 75%, oltre il 20° 66% (8 h al giorno); lordo = somma; **INPS dipendente 9,19%**; imponibile = lordo − INPS; reddito annuo = imponibile × 12; IRPEF a scaglioni 2025 (**23% fino a 28.000, 35% fino a 50.000, 43% oltre**), detrazione lavoro dipendente (1.955 fino a 15.000; 1.910 + 1.190 × (28.000 − R) ÷ 13.000 fino a 28.000; **1.190** × (50.000 − R) ÷ 22.000 fino a 50.000 — **qui nel codice la seconda fascia usa 1.190, nel TFR 1.910: i due calcoli divergono**); netto = lordo − INPS − IRPEF netta mensile; costo azienda = lordo + **INPS azienda 30%** + **INAIL 2%** + **TFR mensile = lordo ÷ 13,5**. `POST /conferma` registra la riga paghe. Sono **stime**, non il cedolino.
10. **Email**: `email_smtp` unico punto: SMTP_* → PEC_* → password app Gmail (smtp.gmail.com:465); il relay Apps Script **non** supporta gli allegati (risponde «ok» ma li ignora: verificato). Credenziali solo nelle env di Render.
11. **Audit** (`audit_logger.log_evento`): modulo, azione, entità, utente, IP e user agent, nuovo stato.

---

## 20. Cose del vecchio che non sono collegate o non esistono

- `/api/attendance` e `/api/giustificativi`: ricche di regole (richieste di assenza, saldo 208/72/32, limiti, riepiloghi progressivi, upload Libro Unico, saldi finali) ma **nessuna schermata di `frontend_hr` le chiama**. Appoggiate a collection (`presenze_mensili`, `attendance_*`, `riporti_ferie`) **assenti** dal database letto.
- `/api/shifts` (tipi turno e assegnazioni «Lun…Dom»): legacy, mai usato dal frontend.
- `/api/turni` (generatore server con 11 ore di riposo): non usato dalle schermate; solo `azienda/settimana`, `disponibilita-bar` e `preferenza-riposo` sono usati dal portale.
- `/api/cedolini/stima`: calcolo del cedolino da ore, non collegato.
- Router `fascicolo_dipendente` (`progressivi` ferie/ROL/TFR dall'ultima busta), `employees/dipendenti.py` (2.435 righe), `buste_paga`: non usati dalle pagine attive.
- Il database letto ha 0 ferie, 0 turni, 0 assegnazioni, 0 timbrature, 0 missioni, 0 contratti, 0 richieste, 0 notifiche, 0 orari contrattuali, 0 TFR. [non verificato] se in produzione esista un altro database con i dati veri (la memoria del titolare dice che il vecchio sito era usato).

---

## 21. Riepilogo «Nel nuovo»: che cosa manca, in ordine di importanza

**Regola in conflitto da correggere nel vecchio, non da copiare.** Il classificatore dei documenti del vecchio (`classifica_documento`) usa il **nome del file** come ripiego; il nuovo non deve farlo (regola del titolare 19/11/2026). Anche l'import da posta cerca l'anno nel nome del file.

**A. Logiche vere, usate e già nel nuovo solo in parte**
1. **Foglio presenze con ore** (ordinarie/straordinarie in minuti, voci multiple con ore, tipo ore feriale/domenicale/festivo, blocco fuori rapporto «X», protocollo INPS, conflitti e differenze col foglio, fonte e storico di ogni scrittura). Il nuovo ha una sola voce per giorno.
2. **Orario contrattuale a 7 giorni** con validità e archivio, e da lì **«Compila dal contratto»** (turni + contratto + festività + ferie) e **consolidamento da turni**. Senza questo il foglio non si compila da solo.
3. **Riepilogo per il commercialista** (tabella per persona, periodi, PDF) con **invio email** e allegati + note dei verbali; CSV e stampa del foglio.
4. **Anagrafica completa**: campi della scheda, `lotti_operatore`, motivo e riferimento della cessazione, iter di cessazione (rifiuto richieste future, chiusura contratti), deduplica con unione.
5. **Turni**: configurazione per persona, regole del generatore (rotazione 2-2-2-1, bar a settimane alterne con ancora, domenica, chiusura pomeridiana, sera→mattina), onomastici, preferenze di riposo e disponibilità bar dal portale, sostituzione d'emergenza che scrive la malattia, copertura mattina/pomeriggio.
6. **Timbrature**: blocco fuori sede, margine GPS, ordine entrata→uscita, validazione ≥ 60 minuti, scrittura nelle presenze con ripartizione, conflitto con assenza, confronto atteso/effettivo.
7. **Saldi ferie/ROL/permessi/ex festività**: nel vecchio solo teorici (208/72/32) o letti dall'**ultimo cedolino**; nel nuovo **non ci sono**. Dal cedolino (`ferie_residue`, `rol_residuo`, `permessi_ex_fest`) è la strada coerente con la regola «un dato si legge dal documento».
8. **Avvisi di scadenza**: contratto a termine (30 giorni), fine prova (7 giorni), riduzione orario, **dimissioni → UNILAV entro 5 giorni** con checklist e scadenza nel gestionale, revoca entro 7 giorni.
9. **Portale**: richieste varie (acconti, anticipo, cambio turno, reclamo, contestazione), presa visione e contestazione buste con PEC e modulo, accettazione del regolamento, notifiche, preferenze, scheda Gestione, ruolo responsabile turni.
10. **Contratti**: tabella CCNL e calcolo livello↔paga, accessori automatici, iter firma e invio, aggiornamento anagrafica, generazione massiva.
11. **TFR**: simulatore a periodi con liquidazione finale (13ª, 14ª, ferie), rate, acconti con riconciliazione e scalatura, liquidazione con ritenuta e partita doppia, calcolatori netto↔lordo.
12. **Missioni**: approvazione con partita aperta del rimborso e notifica.
13. **Ferie**: indisponibilità per i turni, rifiuto automatico alla cessazione, notifica.
14. **Export per anno** (zip/xlsx/md/json).

**B. Già presenti e da non rifare**: documenti personali dal codice fiscale, UNILAV lette in automatico con storico nell'anagrafica e nel portale, partitario stipendi e saldi, bonifici da associare, conciliazioni, 13ª/14ª in lettura, TFR da cedolino, archivio salari e controlli, F24 stima/modelli, posta a parole chiave.

**C. Regole del vecchio da NON portare**: pagina di cancellazione scheda e di ferie-giorno che cancella; classificazione dal titolo; «dato mancante = default» (il vecchio usava 22 giorni, 8 ore, 10 €/h come predefiniti nella stima cedolino); nomi di persone cablati nel codice dei turni; limite sui contanti dal 2018 (tolto il 06/11/2026).

---

## 22. Numeri reali (vecchio database `lohczjdiawjryuopncwc`, schema `hr`, 21/11/2026) [dati]

| Tabella | Righe | Nota |
|---|---|---|
| `app_dipendenti` | 44 | 13 attivi, 24 cessati, 7 «da verificare» (mostrati come in forza); 24 con PIN; 21 con dimissioni; 20 non operatori Lotti |
| `app_users` | 1 | amministratore |
| `app_presenze_cloud` | 25 | ott-nov 2026, formato vecchio |
| `app_presenze`, `app_presenze_invii`, `app_ferie_cloud`, `app_missioni_cloud`, `app_timbrature`, `app_turni_cloud`, `app_assegnazioni_turni_cloud`, `app_employee_contracts`, `app_contract_templates`, `app_richieste`, `app_notifiche`, `app_tfr_*`, `app_acconti_dipendenti` | 0 | mai usati o svuotati |
| `app_turni_config` | 12 | 7 con riposo fisso, 4 sostituti bar, 1 con Lunga |
| `app_onomastici` | 12 | |
| `app_turni_preferenze_riposo` | 1 | |
| `app_impostazioni` | 7 | sede (raggio 200 m, blocco fuori sede), chiusura pomeridiana 01/09-28/11/2026, email commercialista, 4 «startup_fix» |
| `app_alerts` | 9 | tutti `DIP_DIMISSIONI_RICEVUTE`, risolti |
| `app_documenti_cloud` | 1.803 | 379 senza persona; 71 eventi del rapporto: 41 cessazioni, 18 assunzioni, 8 proroghe, 4 trasformazioni |
| `app_cedolini` | 977 | 828 ordinari, 56 compensi, 31 quattordicesime, 29 tredicesime, 19 TFR, 14 sospensioni; **25 con netto** |
| `app_paghe_mensili` | 598 | **0 con importo busta** |
| `app_pagamenti_esiti` | 502 | |
| `app_bonifici_da_associare` | 138 | |
| `app_pagamenti_storico` | 89 | |
| `app_audit_log` | 437 | |
| `app_payroll_recovery` | 4.449 | istantanee di recupero |
| `app_sistema_stato` | 2.335 | policy e revisioni documentali |

**Interruttori** [dati]: `hr_solo_archivio_pdf` = spento (27/10/2026); `hr_contabilita_documentale` = acceso (dal 2022-12).

**Domande per il titolare (da mettere in `promemoria_titolare` se si decide di costruire):**
1. Le ferie e i ROL residui devono venire **dall'ultimo cedolino** (come fa il vecchio `salari-v2/ferie-rol`) o si vuole anche un saldo calcolato (26 giorni, 72 ore ROL, 32 ore ex festività)? I due numeri possono non coincidere.
2. Il «ROL» del cedolino e il codice «RL» dello studio sono lo stesso permesso? (già aperto: promemoria sui codici dello studio).
3. Il responsabile turni (ruolo ristretto) serve nel nuovo? Nel vecchio c'è, ma nei dati non è assegnato a nessuno.
4. Quali regole di rotazione dei turni valgono oggi (sala 2-2-2-1, bar a settimane alterne, chiusura pomeridiana dal 01/09 al 28/11)? Se sì, vanno scritte come dati e non come nomi nel codice.
