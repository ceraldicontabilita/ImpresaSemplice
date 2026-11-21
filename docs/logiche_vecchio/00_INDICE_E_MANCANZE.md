# Vecchio gestionale: indice, mappa e cose che mancano nel nuovo

Data: 21/11/2026. Questo file riassume i file 01-10 (e 11). Non li sostituisce: per ogni riga indica il file e la sezione dove leggere la logica completa.

---

## 1. Come leggere e che cosa è stato verificato

**Come leggere**
- Parti dalla sezione 4 («Che cosa manca»): è la lista da costruire, in ordine di importanza.
- La sezione 3 è la mappa: ogni pagina del vecchio e che cosa c'è nel nuovo.
- «File e sezione» (per esempio `03 §1.6`) dice dove sta la logica dettagliata.

**Fonti dei file 01-10**
- Codice del vecchio gestionale (`/home/user/gestionalecloud`, «Ceraldi ERP»).
- Dati reali del vecchio database (`lohczjdiawjryuopncwc`), solo `select`, al 21/11/2026.
- Confronto «Nel nuovo»: dal codice del nuovo (`public/index.html`, migrazioni, `docs/`). **Non da prove d'uso.** Nel file 09 molte voci sono segnate «non verificato».
- All'epoca il sito vecchio non si apriva (serve il login). Le voci «non verificato» dei file 01-10 vanno lette con questo limite.

**Giro live (dopo i file 01-10)**
- Il titolare ha dato l'accesso. Sono state aperte con un browser le 72 pagine senza parametri, in sola lettura.
- Esito scritto in `11_giro_live.md`: tutte e 72 si aprono; per ognuna c'è l'elenco delle chiamate al server (solo GET). **Non** contiene i dati delle pagine.
- Le schermate (un file `.txt` e uno `.png` per pagina) sono nella cartella di lavoro `/tmp/claude-0/-home-user-ImpresaSemplice/e785fe96-4f6f-52e2-a354-b707b0deac77/scratchpad/vecchio_live/`. **Non le ho lette per scrivere questo file.** Non fanno parte del repository.

**Misura della dimensione** (usata in tutto il file)
- **Piccola**: una funzione o una scheda.
- **Media**: una pagina nuova, con dati già presenti nel nuovo.
- **Grande**: più pagine o dati nuovi da leggere.

---

## 2. Indice dei file

| File | Che cosa copre | Quante pagine |
|---|---|---|
| `01_contabilita_a.md` | Motore di registrazione e giornale; piano dei conti, bilancio, verifica, giornale, controllo mensile, calendario fiscale, cespiti, finanziaria, chiusura, budget, mutui, contabilità avanzata | 12 pagine + il motore (sez. 0) |
| `02_contabilita_b_fisco.md` | Utile obiettivo, previsioni acquisti, scadenze, IVA, ISA, situazione fiscale, piano tributi, tributi, scheda F24, revisione utile, tributi e cartelle, ritenute, busta paga, cartelle/dilazioni | 15 voci (2 non esistono più come file, restano nel backend) |
| `03_riconciliazione_a.md` | Riconciliazione unificata (Riepilogo, Banca, Classifica e collega, F24, Stipendi, Documenti), Archivio bonifici, Assegni, PayPal; errori dell'audit | 4 pagine + 6 schede |
| `04_riconciliazione_b.md` | Coerenza POS, Movimenti banca, PagoPA, Regole banca, Distinta bonifici, Pagamenti confermati; errori dell'audit | 6 pagine |
| `05_fatture_prima_nota_dashboard.md` | Dashboard, Inserimento rapido, Fatture ricevute (con parser e IVA), Corrispettivi, Fatture estere, Fatture emesse, Righe acquisti, Fornitori, Prima Nota, Pulizia Prima Nota; regole nascoste | 10 pagine |
| `06_noleggio_strumenti_protocollo.md` | Noleggio (flotta, verbali, costi, dettaglio, posizione, fascicoli, trasversale), Learning Machine, Verifica coerenza, Commercialista, Pianificazione, Agenti AI, Mappa, Protocollo | 13 pagine + trasversale |
| `07_documenti_integrazioni_admin.md` | Importa, Archivio, Atti, Posta, F24 email, Impostazioni AI, OpenAPI, Mittenti, Telegram, Admin, Elaborazioni, Utenti, Login, Gestione riservata, motori automatici (ciclo 07:00) | 13 pagine + motori |
| `08_app_hr_personale.md` | App del personale: accesso, pannello, anagrafica, presenze, ferie, turni, timbrature, missioni, documenti, contratti, TFR, 13ª/14ª, paghe, F24, portale dipendente, automatismi | 18 sezioni + portale |
| `09_app_lotti_menu.md` | Lotti (scadenze, FIFO, produzione, lotti, magazzino, acquisti, ricette, HACCP, impostazioni) e Menu digitale (carta, admin, allergeni, ordini, ponte Lotti-Menu) | 9 sezioni Lotti + 5 Menu |
| `10_app_colazioni_bb.md` | App Colazioni/B&B: albergatore, ospite, QR, asporto, recensioni, titolare, automatismi | 30 sezioni |
| `11_giro_live.md` (extra) | Giro live: 72 pagine aperte e chiamate al server | 72 pagine |

Nota: il file 09 al momento della lettura era stato completato (Menu e riepilogo sono ora scritti, sezioni 10-15).

---

## 3. Mappa vecchio → nuovo

Legenda «Nel nuovo»: **Presente**, **Parziale**, **Mancante**, **Non si porta** (decisione già presa dal titolare o pagina senza dati).

### 3.1 Contabilità (file 01)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Piano dei conti | Conti CEE con saldo calcolato dalle scritture | **Parziale**: `p-pianoconti` (655 conti letti dai PDF dello studio, niente saldi calcolati) | 01 §1 |
| Bilancio | Stato patrimoniale e conto economico calcolati vivi | **Parziale**: `p-bilancio` (bilanci dello studio da PDF, non ricalcolati) | 01 §2 |
| Verifica bilancio | Dare/avere per conto, quadratura, backlog | **Mancante** | 01 §3 |
| Libro giornale e mastro | Scritture in partita doppia, protocollo per anno | **Mancante** | 01 §4 |
| Controllo mensile | Contanti XML vs cassa vs POS, fasi, esiti | **Parziale**: `p-controllomese`, `p-coerenza` (solo lettura) | 01 §5 |
| Calendario fiscale | Scadenze fiscali ricorrenti dell'anno | **Parziale**: `p-calendario` (solo da documenti) | 01 §6 |
| Cespiti | Registro, ammortamenti (20 cespiti da fatture) | **Mancante** | 01 §7 |
| Finanziaria | Saldi cassa/banca/SumUp, IVA, da pagare | **Parziale**: `p-finanziaria` (somma Prima Nota) | 01 §8 |
| Chiusura esercizio | Checklist e scritture di fine anno | **Mancante** | 01 §9 |
| Budget | Voci di budget, confronto consuntivo | **Mancante** (segnaposto «Previsioni»); 0 dati nel vecchio | 01 §10 |
| Mutui | Piano, rate, quietanze, addebiti | **Parziale, buona base**: `p-mutui` | 01 §11 |
| Contabilità avanzata | IRES/IRAP, categorizzazione (44 categorie) | **Mancante**; nel vecchio mai scritta (0 su 2.748 fatture) | 01 §12 |

### 3.2 Fisco e tributi (file 02)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Utile obiettivo | Obiettivo, proiezione, cassa a 13 settimane | **Mancante**; 0 dati propri nel vecchio | 02 §1 |
| Previsioni acquisti | Statistiche e previsione per prodotto (5.075 righe) | **Mancante** (esistono Righe acquisti, Costi, Listini) | 02 §2 |
| Scadenze | Elenco unico scadenze con stato | **Parziale**: `p-calendario` | 02 §3 |
| Gestione IVA | Periodo per competenza, liquidazione, ravvedimento | **Parziale**: `p-iva` (LIPE per mese, catena del credito) | 02 §4 |
| Dati ISA | Indicatori acquisti, consumi luce, fascia energia | **Mancante**; 0 dati nel vecchio | 02 §5 |
| Situazione fiscale (hub) | Schede: dichiarazioni, F24, tributi, cartelle, INPS | **Parziale**: pagine separate `p-f24`, `p-770`, `p-tributi`, `p-cartelle`, `p-inps`, `p-ritenute` | 02 §6 |
| Piano tributi | Griglia dei versamenti attesi per anno | **Parziale**: `p-tributi` (senza griglia attesi) | 02 §7 |
| Tributi per codice e periodo | Dovuto, pagato, residuo, stato | **Presente in buona parte**: `p-tributi` | 02 §8 |
| Scheda F24 | Singolo F24, riscontro banca a livelli | **Parziale**: `p-f24` (elenco, niente scheda né riscontro a livelli) | 02 §9 |
| Tributo per codice (scheda) | Incrocio IRAP 3800 e IVA 6099 con dichiarazione | **Parziale** (dentro `p-tributi` e `p-iva`) | 02 §10 |
| Revisione dell'utile | Rettifiche, ratei, import XBRL | **Mancante**; 0 bilanci XBRL nel vecchio | 02 §11 |
| Tributi e cartelle | Tributi con cartelle e piani | **Parziale**: `p-tributi`, `p-cartelle`, `p-inps` | 02 §12 |
| Ritenute | Ritenute per mese e stato versamento | **Presente, più semplice**: `p-ritenute` | 02 §13 |
| Scheda busta paga | Versioni busta, stampa di controllo, netto | **Parziale**: `p-cedolini` (netti per mese) | 02 §14 |
| Fascicoli, dilazioni, rate | Cartelle, dilazioni INPS, rate AdeR, pagamenti dichiarati | **Parziale**: `p-cartelle`, `p-inps` (Dilazioni) | 02 §15 |

### 3.3 Banca e riconciliazione (file 03 e 04)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Riconciliazione › Riepilogo | Quattro numeri: banca, stipendi, documenti, F24 | **Parziale**: `p-riconc`, `p-collegare` (niente riepilogo unico) | 03 §1.1 |
| Riconciliazione › Banca | Movimenti da abbinare, Conferma, Escludi, Analizza anomalie | **Parziale**: abbinamento solo per importo al centesimo e un solo candidato | 03 §1.2-1.3 |
| Riconciliazione › Classifica e collega | Indice delle operazioni, 10 nature con documento | **Parziale**: `banca_movimenti_spiegati` (meno nature) | 03 §1.4 |
| Riconciliazione › F24 | Analisi F24, riscontro quietanze-addebiti | **Parziale** | 03 §1.5 |
| Riconciliazione › Stipendi | Abbinamento bonifico-busta | **Parziale**: `p-riconcstip` | 03 §1.6 |
| Riconciliazione › Documenti | Classificatore da nome file | **Non si porta** (vietato dal titolo); nel nuovo `p-riconcdoc` è migliore | 03 §1.7 |
| Archivio bonifici | Bonifici da PDF associati a salario, fattura, verbale | **Parziale**: `p-bonifici` | 03 §2 |
| Assegni | Carnet, emissione, abbinamento con banca e fattura | **Parziale, buona** | 03 §3 |
| PayPal | Transazioni, abbinamento fattura e banca | **Parziale** | 03 §4 |
| Coerenza POS | Confronto XML-POS, accrediti, SumUp | **Parziale**: solo fase 1, con un errore | 04 §1 |
| Movimenti banca (Eccezioni) | Coda dei movimenti da chiarire | **Parziale** | 04 §2 |
| Riconciliazione PagoPA | Ricevute, movimenti, verbali, cartelle | **Parziale** (sola lettura) | 04 §3 |
| Regole banca | Regole fisse e imparate | **Parziale**, ma migliore in anteprima e annullo (`#/s3/regole-banca`) | 04 §4 |
| Distinta bonifici | File per la banca | **Non si porta** (decisione titolare 21/11/2026) | 04 §5 |
| Pagamenti confermati | Pagamenti dichiarati dal titolare | **Mancante**; nel vecchio mai usato (0 voci) | 04 §6 |

### 3.4 Fatture, Prima Nota, Dashboard (file 05)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Dashboard | Fatturato, costi, margine, cassa, banca, IVA, scadenze | **Parziale, molto ridotto**: `dashboard_riepilogo` | 05 §1 |
| Inserimento rapido | Sette pulsanti: incasso, POS serale, versamento, apporto, acconto, presenza | **Parziale**: modulo «Inserisci» | 05 §2 |
| Archivio fatture ricevute | Elenco, stato pagata, pagamento, parser XML | **Parziale**: `fatture_elenco` | 05 §3 |
| Corrispettivi | File COR10, quadratura pagamenti | **Parziale** (sola lettura) | 05 §4 |
| Verifica fatture estere | Conferma/correzione lettura AI | **Parziale**: `fatture_estere_elenco` (altra funzione) | 05 §5 |
| Fatture emesse | Già nei corrispettivi? incassi | **Parziale, molto ridotto** | 05 §6 |
| Righe acquisti | Righe con classificazione | **Parziale**: `fatture_righe` | 05 §7 |
| Fornitori | Anagrafica, metodo di pagamento | **Parziale**: `fornitori_scheda` | 05 §8 |
| Prima Nota | Cassa, banca, SumUp, provvisori | **Parziale, buon avanzamento** | 05 §9 |
| Pulizia Prima Nota | Doppioni, risincronizzazione, metodi discordanti | **Mancante** (esiste «Verifica prima nota») | 05 §10 |

### 3.5 Noleggio e strumenti (file 06)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Flotta noleggio | Veicoli, canoni, fatture, avvisi | **Parziale** | 06 §1 |
| Verbali noleggio | Verbali, stati, pagamenti | **Parziale** (lettura dal contenuto, esiti per scaglione) | 06 §2 |
| Costi noleggio | Totali per sei categorie e per veicolo | **Parziale** | 06 §3 |
| Dettaglio verbale | Scheda, correzioni, trattenuta | **Parziale** | 06 §4 |
| Posizione auto e driver | Partita doppia per auto e driver | **Parziale** | 06 §5 |
| Fascicoli noleggio | Documenti per veicolo con prova | **Presente in parte** | 06 §6 |
| Legami, trattenute, scadenze (trasversale) | Verbale-veicolo-fattura, trattenuta in busta, promemoria | **Parziale** | 06 §7 |
| Learning Machine | Centri di costo, keyword, AI | **Mancante** (il nuovo ha un motore a regole dal contenuto) | 06 §8 |
| Verifica coerenza | Controlli IVA, F24, LIPE, banca | **Parziale**: `controlli_coerenza` (15 verifiche) | 06 §9 |
| Commercialista | Pacchetto mensile, invio, checklist | **Mancante**; nel vecchio 0 invii | 06 §10 |
| Pianificazione | Agenda eventi | **Mancante**; nessun dato | 06 §11 |
| Agenti AI | Decisioni L0-L4, specialisti, proposte | **Mancante** (scelta opposta: decide il titolare) | 06 §12 |
| Mappa gestionale | Mappa delle aree (solo testo) | **Mancante** come pagina (c'è `docs/INDICE.md`) | 06 §13 |
| Scheda protocollo | Protocollo personale AAAA/NNNNNN | **Parziale/diverso**: `p-protocollo`; nel vecchio 0 righe | 06 §14 |

### 3.6 Documenti, integrazioni, amministrazione (file 07)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Documenti › Importa | Carica XML/PDF con coda e stati | **Parziale**: `p-importa` (solo XML/ZIP; PDF da Drive) | 07 §1 |
| Documenti › Archivio | Elenco per stato | **Presente in altra forma**: `p-archiviodoc` | 07 §2 |
| Atti amministrativi | Atti con aree e anno | **Parziale**: `p-atti` | 07 §3 |
| Posta in arrivo | Registro messaggi | **Parziale, più ampia**: `p-posta`, `p-postaleggere` | 07 §4 |
| Impostazioni F24 email | Credenziali Gmail, scansione | **Parziale** (funzione sì, pagina no) | 07 §5 |
| Impostazioni AI | Chiavi e modello | **Mancante** (da decidere) | 07 §6 |
| Integrazione OpenAPI | Bilancio dal servizio esterno | **Parziale**: `bilanci-importa` | 07 §7 |
| Mittenti email attendibili | Elenco mittenti | **Parziale**: `p-mittenti` (sola lettura) | 07 §8 |
| Notifiche Telegram | Avvisi sul telefono | **Mancante** | 07 §9 |
| Admin sistema | 19 invarianti, riparazioni, rollback | **Parziale**: `p-controlli`, `p-sistema` (rollback da non portare) | 07 §10 |
| Elaborazioni | Lancio lavori con prova | **Parziale** | 07 §11 |
| Utenti | Ruoli e PIN | **Parziale/diverso**: `p-utentiacc` | 07 §12 |
| Login | Blocco tentativi, MFA, sessione | **Diverso** (accesso Supabase) | 07 §13 |
| Gestione riservata | Contabilità fuori gestionale | **Non si porta**; 0 dati | 07 §13 |
| Motori automatici (ciclo 07:00) | 49 fasi, riprove 08-09-10, fiscale ogni 2 ore | **Parziale**: cron separati | 07 §14 |

### 3.7 App del personale HR (file 08)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Landing | Ingresso | **Non serve** (c'è il menu) | 08 §1 |
| Accesso, PIN, ruoli | Portale con PIN, ruolo responsabile turni | **Parziale** | 08 §2 |
| Pannello e Avvisi | Allarmi di scadenza e da guardare | **Parziale**: `hrcontrolli` | 08 §3 |
| Anagrafica | Scheda, cessazione, orario, export | **Parziale** | 08 §4 |
| Presenze | Foglio mensile con ore | **Parziale**: `hrpresenze` (una voce per giorno) | 08 §5 |
| Ferie e Permessi | Richieste, saldi | **Parziale**: `hrferie` (senza saldi) | 08 §6 |
| Turni | Configurazione, generatore | **Parziale**: `hrturni` (solo copia settimana) | 08 §7 |
| Timbrature | Sede, GPS, validazione | **Parziale**: `hrtimb` (sede vuota) | 08 §8 |
| Missioni | Rimborsi | **Parziale**: `hrmiss` | 08 §9 |
| Documenti | Fascicolo personale | **Presente, più solido** (da codice fiscale nel PDF) | 08 §10 |
| Assunzione e Contratti | CCNL, bozze, firma | **Parziale**: `hrcontr` | 08 §11 |
| TFR | Situazione, simulatore, liquidazione | **Parziale**: `hrtfr` | 08 §12 |
| 13ª e 14ª | Ratei e pagamenti | **Parziale**: `hrmens` | 08 §13 |
| Paghe (cedolini, bonifici, posizione, fascicolo) | Partitario stipendi | **Presente in gran parte**, per i conti più avanzato | 08 §14 |
| Archivio completo salari | Controlli sui salari | **Presente**: `s22` | 08 §15 |
| Calcola F24 | Stima F24 dai cedolini | **Parziale**: `hrf24` | 08 §16 |
| Diagnostica e Impostazioni | Controlli HR | **Presente** | 08 §17 |
| Portale dipendente | Timbra, turni, buste, richieste | **Parziale**: `portale.html` | 08 §18 |
| Automatismi (scadenze, dimissioni, UNILAV, malattia, posta) | Avvisi e adempimenti | **Parziale** (UNILAV presente) | 08 §19 |

### 3.8 App Lotti (file 09, parte 1)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Home tablet e PIN | Ingresso reparti | **Parziale**: home reparti solo lettura | 09 §2.1 |
| Oggi e Supervisore | Allarmi del giorno (~20 regole) | **Parziale** | 09 §2.2 |
| Navigazione a sei aree | Menu dell'app | **Diverso** (21 sezioni) | 09 §2.3 |
| Reparti tablet | Card prodotto | **Parziale** | 09 §3.1 |
| Produci e registrazione | Anteprima, scarico, lotto | **Parziale** | 09 §3.2 |
| Produzione del giorno e standard | Lista per reparto | **Mancante** | 09 §3.3 |
| Produzione consigliata | Suggerimento dai consumi | **Mancante** (non verificato) | 09 §3.4 |
| Storico produzioni, correzione scarico | Annullo con storno | **Parziale** (manca correzione scarico) | 09 §3.5 |
| Calcolatore impasti e lievito | Impasti | **Mancante** (non verificato) | 09 §3.6 |
| Gelati e semilavorati | Gelateria | **Mancante** (non verificato) | 09 §3.7 |
| Lotti e archivio | Ricerca lotti, scadenze, richiamo | **Parziale** | 09 §4.1 |
| Azioni su un lotto | Sposta, congela, recupera, smaltisci | **Parziale** | 09 §4.2 |
| Lotti da usare oggi | Elenco da consumare | **Mancante** come pagina | 09 §4.3 |
| Tracciabilità, richiamo, registro ASL | Ricerca e blocco | **Parziale** | 09 §4.4 |
| Etichette e stampa | Etichetta con stampa registrata | **Presente in gran parte** | 09 §4.5 |
| Banco: venduto e invenduto | Mandato - avanzo | **Presente** | 09 §4.6 |
| Magazzino (hub) | FIFO, prelievi | **Presente in gran parte** | 09 §5.1 |
| Magazzino bar, richieste, Lavagna | 631 prodotti bar | **Parziale**: Lavagna sì, anagrafica bar no | 09 §5.2 |
| Materie prime, Merce ferma, Controllo | Controlli magazzino | **Mancante** (Merce ferma) | 09 §5.3 |
| Ordini | Carrello, invio, storico | **Parziale** | 09 §6.1 |
| Riordino automatico | Bozze per consumo reale | **Mancante** (c'è `scorte_minime`) | 09 §6.2 |
| Riconciliazione fattura-ordine | Chiude l'ordine con la fattura | **Mancante** | 09 §6.3 |
| Fornitori (Lotti) | Anagrafica, esclusioni | **Presente in gran parte** | 09 §6.4 |
| Prodotti e prezzi | Confronto, listini, cataloghi | **Parziale** | 09 §6.5 |
| Ordini hotel, Acquaviva, Omaggi | Colazioni hotel | **Parziale** (nel B&B) | 09 §6.6 |
| Corrispettivi e festività | Dato per riordino | **Mancante** il collegamento | 09 §6.7 |
| Ricezione merce | Controllo alla consegna | **Parziale** | 09 §6.8 |
| Ricette (Backoffice) | Editor, distinta base, varianti | **Parziale** (244 ricette importate) | 09 §7.1 |
| Food cost | Costo ricetta e pezzo | **Presente, più avanzato** (65 ricette su 236 con costo completo) | 09 §7.2 |
| Prezzi banco/tavolo e margine | Un solo scrittore | **Presente** | 09 §7.3 |
| Ricettario, Archivio, ricetta da video | Archivio ricette | **Presente** (Archivio Dolce); video fuori sito | 09 §7.4 |
| Dizionario ingredienti e nome nostro | Associazione righe fattura | **Presente** | 09 §7.5 |
| Schede tecniche | Link e valori | **Presente** | 09 §7.6 |
| HACCP hub e cadenze | 14 registri con soglie | **Presente, molto vicino** (mancano cadenze) | 09 §8.1 |
| Temperature positive e negative | Griglia apparecchi | **Parziale** | 09 §8.2 |
| Cottura e Olio di frittura | Registri | **Parziale** (olio senza calcolo) | 09 §8.3 |
| Sanificazione e Disinfestazione | Piani | **Parziale** | 09 §8.4 |
| Anomalie e non conformità | Azione correttiva e verifica | **Presente** | 09 §8.5 |
| Registro, Libro allergeni, Manuale HACCP | Documenti | **Presente** (manuale generato manca) | 09 §8.6 |
| Attrezzature e Personale | Frigoriferi, responsabile | **Parziale** | 09 §8.7 |
| Impostazioni, Backup, Verifica dati, Collaudi | Amministrazione | **Parziale** | 09 §9 |

### 3.9 Menu digitale (file 09, parte 2)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Carta pubblica | Carta dal QR, filtro allergeni | **Presente in gran parte**: `carta.html` | 09 §10 |
| Admin: prezzi, immagini, allergeni, backup | Gestione prodotti | **Parziale** | 09 §11 |
| Da completare, esclusioni allergeni, QR | Coda problemi, QR prodotto | **Parziale** | 09 §12 |
| Ordini del locale, Sale, Magazzino Menu | Bacheca ordini; mai usati (0 righe) | **Presente ridotto**; magazzino Menu = magazzino bar | 09 §13 |
| Ponte Lotti → Menu | Ricetta diventa prodotto | **Presente** (`menu_da_ricetta`) | 09 §14 |

### 3.10 App Colazioni / B&B (file 10)

| Pagina vecchia | Che cosa fa | Nel nuovo | File e sezione |
|---|---|---|---|
| Home pubblica | Ingresso | **Non si porta** | 10 §1 |
| Albergatore: accesso link e PIN | Sessione, blocco | **Presente** (PIN solo 6 cifre) | 10 §2 |
| Recupero PIN | Codice di recupero, aiuto | **Parziale** (nuovo invito dal titolare) | 10 §3 |
| Invito e registrazione | Invito monouso 7 giorni | **Presente** | 10 §4 |
| Colazioni: credito, ricarica, movimenti | Borsellino, SumUp, bonifico | **Presente, più ricco** (manca elenco movimenti completo) | 10 §5 |
| Colazione per i nuovi QR (menu 4-12 €) | Offerte e scelta prodotti | **Parziale**: scheda Offerte | 10 §6 |
| Camere e creazione QR OSPITE | Serie ospiti × giorni | **Presente** | 10 §7 |
| QR emessi: condividi, stampa, annulla, consumato | Gestione QR | **Parziale** | 10 §8 |
| Ordini prodotti (asporto) | Ordini ritiro | **Parziale** | 10 §9 |
| Camere (editor) | Elenco camere | **Parziale** (le gestisce il titolare) | 10 §10 |
| Profilo | Benvenuto, immagine, dati fattura, PIN | **Mancante** per l'albergatore | 10 §11 |
| Pacchetti da 4 € e soggiorni vecchi | Spenti dal 07/11/2026 | **Non si porta** | 10 §12 |
| Avvisi | Notifiche all'albergatore | **Presente** | 10 §13 |
| Ospite: pagina QR | Scelta colazione | **Presente** (manca «Ho consumato») | 10 §14 |
| Ospite: soggiorno vecchio, pacchetto | Pagine dei buoni vecchi | **Non si porta** | 10 §15-16 |
| QR asporto e lettura al banco | Consegna | **Parziale** | 10 §17 |
| Recensioni | Link e inviti | **Parziale** (solo link) | 10 §18 |
| Titolare: accesso | Sessione gestionale | **Presente** | 10 §19 |
| Titolare: Riepilogo | Cruscotto | **Parziale** | 10 §20 |
| Titolare: Pacchetti 4 € e Prenotazioni per soggiorno | Soggiorni vecchi | **Non si porta** | 10 §21, §24 |
| Titolare: Produzione colazioni | Quanto preparare | **Parziale**: «Ordini del giorno» | 10 §22 |
| Titolare: Verifica e consegna buoni QR | Scanner al banco | **Presente e migliorato** | 10 §23 |
| Titolare: Ordini prodotti hotel | Lato bar | **Parziale** | 10 §25 |
| Titolare: Strutture | Alberghi, inviti, telefoni | **Presente**, con mancanze | 10 §26 |
| Titolare: Prodotti ordinabili | Catalogo per hotel | **Parziale** | 10 §27 |
| Titolare: Fatture delle ricariche | Ricariche da fatturare | **Mancante** (promemoria 54) | 10 §28 |
| Titolare: Offerte e varianti | Menu 4-12 €, senza glutine | **Parziale** (standard e senza glutine non si portano) | 10 §29 |
| Titolare: Impostazioni | Limiti, orari, link | **Parziale** | 10 §30 |
| Automatismi e buchi del vecchio | Avvisi, SumUp, sessioni | vedi sezioni 5 e 6 | 10 §31-32 |

---

## 4. Che cosa MANCA o è PARZIALE nel nuovo, in ordine di importanza

Gruppi in ordine di importanza per un bar/ristorante con B&B. Dentro ogni gruppo le voci sono in ordine di effetto. Non ci sono qui le cose morte nel vecchio: stanno nella sezione 4.10.

Vincoli già decisi dal titolare, validi per tutte le voci:
- il tipo di documento si decide dal contenuto, mai dal titolo (19/11/2026);
- la «natura» di un pagamento (stipendio, acconto, finanziamento, rimborso) si scrive solo se letta in un documento (20/11/2026);
- il dato che manca resta «dato non disponibile», mai zero;
- niente cancellazioni: si storna o si annulla con motivo.

### 4.1 Banca e riconciliazione (15 voci)

1. **Abbinamento a punteggio fattura-movimento.** Punti (+10, +5, +2; fornitore, numero, scadenza), tre prove (forte, SDD 0-62 giorni, pagamento diretto fino a 400 giorni), soggetto pagante (collettori come Amazon Payments). Serve perché oggi si abbina solo importo al centesimo con un candidato solo (nel nuovo 357-360 movimenti 2026 da chiarire). **Grande.** 03 §1.3 B-C e «Nel nuovo» 1.2-1.3.
2. **Coda «Scegli fattura» con motivi, acconti e pagamenti cumulativi.** Soggetto diverso, pagamento prima della fattura, più fatture in causale, 2-4 bonifici che sommano una fattura (90 giorni), distinte con elenco. Evita abbinamenti sbagliati. **Media.** 03 §1.3 C-D.
3. **Stipendi: abbinamento automatico bonifico-busta.** Scala IBAN, poi codice fiscale, nome, cognome univoco; periodo dalla causale; acconti e saldi; esclusioni (TFR, fatture, soci, «beneficiari vari»); avviso del 10 del mese. Nel vecchio 90 stipendi pendenti. **Media.** 03 §1.6.
4. **Coerenza POS fase 2 e correzione della fase 1.** Il nuovo sbaglia nel giorno chiuso col giorno dopo (non somma il POS): va corretto per primo. Poi accrediti Numia per giorno di vendita, calendario accrediti con festivi, SumUp, stati, riepilogo settimana e mese, avviso «XML mancante» a 7 giorni, inserimento chiusura serale. Serve a trovare incassi che mancano. **Media/Grande.** 04 §1.
5. **PagoPA: ricevuta-movimento-verbale-cartella.** Codice + importo + uscita, candidato unico; verbale con importo ordinario/ridotto; duplicati; natura. Nel vecchio 38 CBILL (25.993,40 €) senza movimento. **Media.** 04 §3.
6. **Le 10 nature con documento collegabile e candidati.** Versamento contanti, giroconto, rata mutuo, assegni, rate AdE, tassa auto, utenze, incasso fattura emessa, addebito carta, prelievo. Solo se la causale è letta nel documento. **Media.** 04 §2 e §4.
7. **Coda delle eccezioni con controlli.** Versione ottimistica (409), storico, «Escludi dalla coda» con motivo, «Analizza anomalie», regola «movimento già attribuito ad altro debito». **Media.** 03 §1.3 F-H; 04 §2.
8. **Assegni: vincolo di citazione.** Nei livelli 2-4 l'assegno deve citare la fattura; intento di pagamento con punteggio; rata MP02; proposte per importo ambiguo e somma esatta. Nel vecchio 375 assegni, 304 senza fattura. **Media.** 03 §3 e §5.4.
9. **PayPal: stato per transazione e biunivocità.** Soglia 70, gambe in valuta, collegamento manuale a un addebito che non cita PayPal, «Riprocessa anno». **Media.** 03 §4.
10. **Archivio bonifici.** Associazione a stipendio/fattura/verbale con punteggio e netto-ritenuta, ripartizione su più cedolini, distinte da non associare. **Media.** 03 §2.
11. **Incassi e giroconti.** Fatture emesse con acconto/saldo, giroconti con gamba sull'altro conto entro 3 giorni, nota di credito-rimborso (0-62 giorni), accredito POS Numia a candidato unico. **Media.** 03 §1.3 C.
12. **Regole banca imparate, più sicure.** Rifiuto dei pattern generici, estrazione automatica del pattern, regola per fornitore, applicazione solo ai movimenti senza categoria, «Cosa potrebbe essere?». Il pattern nel nuovo è una regex: rischio con testi come `A.` o `(`. **Piccola.** 04 §4.
13. **Commissione documentata nella quadratura.** Solo quando c'è il documento. Non copiare la regola larga del vecchio (importi 0,75-3,00 € chiusi senza documento: 1.340 movimenti). **Piccola.** 03 §1.3 C1 e G.
14. **Riepilogo unico della riconciliazione.** Quattro numeri (banca, stipendi, documenti, F24). **Piccola.** 03 §1.1.
15. **Saldo banca dall'estratto ufficiale con quadratura dei saldi.** Esclusione dei trasferimenti interni, riporto cassa, saldo SumUp e altri conti. **Media.** 01 §8.

### 4.2 Fatture, corrispettivi, Prima Nota, cassa (17 voci)

1. **Pagamento fattura a mano con prova.** Pulsanti cassa con data / banca con candidati / assegno, cambio metodo, spostamento cassa-banca con motivo, badge di prova a livelli. **Media.** 05 §3.2-3.5, §10.
2. **Metodo di pagamento del fornitore con validità e storico.** «Applica dal», lista «senza metodo» ordinata per fatture bloccate. Il metodo si legge solo dall'anagrafica. **Piccola.** 05 §8.2.
3. **Quadratura dei corrispettivi.** Contanti = lordo − POS con annulli, differenza «da verificare» sopra 50 €, quattro stati, dettaglio per aliquota, giorni senza RT, Prima Nota generata (cassa contanti + credito POS per circuito). **Media.** 05 §4.
4. **Chiusura POS serale e versamento in banca.** Credito verso il gestore (Nexi/Numia/SumUp); versamento come coppia cassa+banca collegata. **Media.** 05 §2; 01 §5.
5. **Controllo mensile completo.** Contanti XML vs cassa, versamenti, fasi POS, esiti, vista giornaliera. **Media.** 01 §5.
6. **Prima Nota: Provvisori.** «Da decidere», «In attesa della banca», conferma cassa/banca, modifica con motivo e storico, blocco delle parole bancarie in cassa. **Grande.** 05 §9.4, §9.6.
7. **Prima Nota: righe fuori saldo e schede.** Righe escluse dal saldo ma visibili (crediti POS, attese), SumUp con quadratura sull'estratto, Soci, Riepilogo e Fiscale, riporto cassa a catena. **Media.** 05 §9.1-9.2, §9.7.
8. **Verifica e pulizia Prima Nota.** Corrispettivi-vs-cassa, doppioni per prova originaria (con ripristino), risincronizza, metodi discordanti con spostamento a motivo. Una fattura pagata con più assegni o rate non è un doppione. **Media.** 05 §10.
9. **Fatture emesse: «già nei corrispettivi?».** Proposta e conferma, aggancio al corrispettivo del giorno, vendita autonoma, incassi, impatto su ricavi e IVA a debito. **Media.** 05 §6.
10. **Cruscotto con selettore mese e anno.** Fatturato, costi, margine, cassa e banca da estratto, SumUp, IVA del mese, scadenze, grafico 12 mesi. È la vista che il titolare guarda dal telefono. **Media.** 05 §1.
11. **Righe acquisti: classificazione e regole.** Filtri, natura IVA, proposta/conferma/correzione, propagazione alla stessa descrizione dello stesso fornitore, link a Lotti. **Media.** 05 §7.
12. **Centri di costo con deducibilità e detraibilità.** 44 centri, keyword per fornitore, decisione «sicura» con margine, AI solo oltre soglia 0,6. Nel vecchio 222 fatture su 2.748 senza classificazione. **Media/Grande.** 06 §8; 01 §12.
13. **Controlli sulla fattura XML.** Totali coerenti, sconto merce, arrotondamento, omaggi, filtri e statistiche, export PDF/Excel. **Piccola/Media.** 05 §3.5, §3.A.3.
14. **Fatture estere: conferma e correzione dei campi letti.** Rating di affidabilità per fornitore, scelta del pagamento PayPal tra i candidati. **Piccola.** 05 §5.
15. **Fornitori: statistiche e duplicati.** Fatturato per anno, pagate/non pagate, profili fiscali, duplicati e unione, regole SDD, ricerca P.IVA/IBAN. **Media.** 05 §8.
16. **Inserimento rapido.** Apporto soci (cassa o banca), acconto con nome dall'anagrafica, ultimi 5 inserimenti, fatture senza metodo con pulsante. **Piccola.** 05 §2.
17. **Previsioni acquisti per prodotto.** Statistiche, trend, frequenza, quantità e costo per N settimane (nel vecchio 5.075 righe, 882 prodotti). I dati sono già nelle righe acquisti del nuovo. **Media.** 02 §2.

### 4.3 Fisco, F24, tributi, IVA, scadenze (13 voci)

1. **Generatore delle scadenze ordinarie dell'anno.** IVA, LIPE, IRES/IRAP, ritenute, 770, CU, IMU, INPS, bilancio, CCIAA; spostamento da weekend e festivi; stato quietanza / confermata a mano; conferma tracciata. Oggi il calendario nasce solo dai documenti. **Grande.** 01 §6; 02 §3.
2. **Calendario: filtri e promemoria a mano.** Anno e mese, «da verificare», «chiuse», dovuto/pagato/residuo, nuova scadenza, urgenza ≤ 3 giorni, rate AdeR, notifiche. **Media.** 02 §3.
3. **Scheda F24 e riscontro con la banca a livelli.** CERTO/PROBABILE/PARZIALE, finestra 2 giorni lavorativi, soglia 5 €, conferma del titolare con motivo, alert (quietanza senza addebito, addebito senza quietanza, tributo versato due volte). **Grande.** 02 §9; 03 §1.5.
4. **Tabella di analisi F24.** Scadenza naturale (16 del mese dopo), giorni di ritardo, ravvedimenti, importi discordanti, doppi pagamenti DM10-RC01. **Media.** 03 §1.5.
5. **IVA calcolata dalle fatture per competenza.** Regole A-D, stato di detrazione per fattura, confronto con LIPE a tre colonne, scadenza legale, ravvedimento IVA (8904, 1991), blocco doppia detrazione. La parte «conferma liquidazione» nel vecchio non ha mai avuto dati: serve come controllo sulla LIPE, che il nuovo ha già. **Grande.** 02 §4.
6. **Piano tributi: griglia degli attesi.** Voci attese per anno, stato per mese (manca_f24, futuro, nessun_f24), esiti PUNTUALE/RAVVEDUTO, fasce di sanzione, giorni di ritardo, catena DM10 → RC01. **Grande.** 02 §7-8.
7. **Ritenute: stato per ritenuta.** Puntuale, ravveduta, in ritardo; candidati quietanza da confermare; ricalcolo con anteprima. **Media.** 02 §13.
8. **Cartelle: attesa «da pagare» e fascicolo a catena.** Chiusa solo dalla ricevuta con stesso IUV e importo; 60 giorni dalla notifica (data da PEC, mai inventata); catena dovuto-quietanza-avviso-cartella-piano; «cartella senza piano». **Media.** 02 §15.
9. **Piani AdeR e pagamenti rateali dichiarati.** Quadratura con `requires_review`, rata pagata solo con prova, pagamenti dichiarati con conferma esplicita. Nel vecchio 8 piani, 210 rate. **Media.** 02 §15.
10. **Carico manuale di dichiarazioni e F24.** Dalla pagina, risoluzione delle versioni (integrativa più recente), catalogo codici ricercabile, dossier PDF/ZIP. **Media.** 02 §6.
11. **Verifica di coerenza fiscale.** IVA mensile, F24 60xx, LIPE, F24 pagati contro banca, con tolleranze e semaforo. **Media.** 06 §9.
12. **Mutui: stati a più prove.** Tolleranza 5 €, dichiarazione del titolare, avvisi 2 giorni e 1 giorno prima. La base nel nuovo è buona. **Piccola.** 01 §11.
13. **Incrocio IRAP 3800 e IVA annuale 6099.** Dichiarazione contro versato, soglia 1 €. **Piccola.** 02 §10.

### 4.4 Lotti, HACCP, Menu (18 voci)

I confronti col nuovo per Lotti sono in gran parte «non verificato» (file 09): prima di costruire va controllato cosa esiste.

1. **Caselle HACCP aperte ogni mattina.** Frigo e congelatori «da rilevare» alle 07:00, giorni non rilevati degli ultimi 45, dichiarazione continuativa, cadenze e interruttore per strumento. L'HACCP è un obbligo per un locale. **Media.** 09 §0.3, §8.1-8.2.
2. **Griglia temperature mensile.** Apparecchio × giorno, riga «come ieri», stati speciali, attendibilità. Nel vecchio le temperature sono quasi tutte «attestazione storica del titolare». **Media.** 09 §8.2.
3. **Supervisore con circa 20 allarmi.** Temperature non registrate dopo le 07:30, lotti scaduti da smaltire, lotti in scadenza a 2 giorni, fornitori fermi da 16 giorni, libretti sanitari entro 30 giorni, silenziamento. **Media.** 09 §2.2.
4. **Scadenze del prodotto finito.** Tabella per prodotto (sfoglia 3 giorni, babà, panettone), uova cotte, lunga conservazione, scadenza a mano, congelamento, correzione con storico. Il tetto di 90 giorni del nuovo accorcia i 180 del vecchio. **Media.** 09 §1.1.
5. **Scheda Produci completa.** Impronta del piano (409 `scorte_cambiate`), ingredienti mancanti con «ultimo acquisto», massimo producibile, sotto-ricette, produzione a fasi, correzione scarico, costo reale dal lotto. **Grande.** 09 §3.2, §3.5.
6. **Ricette: editor completo.** Creazione, clonazione, distinta base, varianti, prezzo da margine con anteprima, stampa, cestino. **Grande.** 09 §7.1-7.3.
7. **Azioni su lotto e «Lotti da usare oggi».** Sposta, congela, recupera, sblocca richiamo; pagina con compiti del giorno. **Media.** 09 §4.2-4.3.
8. **Richiami e registro ASL.** Richiami eseguiti con blocco e chiusura, scheda stampabile, registro lotti mensile/annuale/CSV. **Media.** 09 §4.4.
9. **Riordino automatico.** Soglia più consumo reale a 28 giorni, copertura 7 giorni, calendario fornitore, bozze per fornitore. Nel vecchio solo 24 ordini (11 bozze automatiche). **Media.** 09 §6.2.
10. **Riconciliazione fattura-ordine e ricezione merce.** L'ordine si chiude con la fattura, contestazioni, ricezione collegata a ordine e lotto, reclamo automatico. **Media.** 09 §6.3, §6.8.
11. **Magazzino bar.** 631 prodotti con stock in pezzi/colli, richieste dei reparti, rettifica inventario, scorta critica a 3 livelli, «Merce ferma». **Grande.** 09 §5.2-5.3.
12. **Produzione del giorno, consigliata, impasti, gelati.** Lista per reparto in un colpo, suggerimento dai consumi, calcolatore lievito, semilavorati. Dati nel vecchio scarsi (17 produzioni). **Media/Grande.** 09 §3.3-3.7.
13. **HACCP: sanificazione, olio, manuale.** Piano per area (prodotto, diluizione, tempo di contatto), olio con esito automatico (≥ 25% polarità, ≥ 175 °C), manuale generato dai dati, PDF mensile, anomalia che sposta in blocco i lotti coinvolti. **Media.** 09 §8.3-8.6.
14. **Etichette, banco, sprechi.** Sull'etichetta fattura/data/quantità per ingrediente, allergeni da banco in batch, rientro invenduto sul lotto, report sprechi con costo. **Piccola.** 09 §4.5-4.6.
15. **Menu cliente.** Filtro allergeni con la regola «informazioni insufficienti», orari di servizio, canali sala/delivery, aggiunte e rimozioni, esaurito. **Media.** 09 §10, §14.
16. **Menu admin.** Immagini con associazione automatica, editor allergeni con proposte e tracce, «Da completare», esclusioni allergeni, backup. **Media.** 09 §11-12.
17. **Ruoli e PIN per reparto.** Operatore, caporeparto, responsabile HACCP; home tablet con tre avvisi. Oggi c'è una persona sola ammessa. **Media.** 09 §0.2, §2.1, §8.7.
18. **Verifica dati, Collaudi, copie di sicurezza.** Pagine di controllo e prove su dati d'esempio. **Piccola.** 09 §9.

### 4.5 Personale (17 voci)

Nota: nel database vecchio letto molte tabelle HR hanno 0 righe (ferie, turni, timbrature, contratti, TFR). Il file 08 non sa se la produzione usi un altro database. Il giro live può chiarirlo. Le voci sono tenute perché il file 08 le segna come logiche vere.

1. **Foglio presenze con ore.** Ordinarie e straordinarie in minuti, voci multiple con ore, tipo feriale/domenicale/festivo, blocco «X» fuori rapporto, protocollo INPS, fonte e storico di ogni scrittura. **Grande.** 08 §5, §21.
2. **Orario contrattuale a 7 giorni e «Compila dal contratto».** Senza questo il foglio non si compila da solo; consolidamento dai turni. **Media/Grande.** 08 §4-5, §21.
3. **Riepilogo per il commercialista e invio.** Tabella per persona, PDF, email con allegati e note dei verbali, CSV, stampa. **Media.** 08 §5, §21.
4. **Saldi ferie, ROL, permessi, ex festività.** Letti dall'ultimo cedolino (`ferie_residue`, `rol_residuo`, `permessi_ex_fest`): coerente con la regola «un dato si legge dal documento». Domanda aperta al titolare (08 §22, punto 1). **Piccola/Media.** 08 §6, §21.
5. **Avvisi di scadenza.** Contratto a termine entro 30 giorni, fine prova entro 7, riduzione orario; dimissioni → UNILAV entro 5 giorni con checklist di 6 punti; revoca entro 7 giorni. **Media.** 08 §3, §19.
6. **Turni: configurazione e generatore.** Rotazione, bar a settimane alterne, chiusura pomeridiana, sera→mattina, onomastici, 11 ore di riposo, preferenze dal portale, sostituzione d'emergenza che scrive la malattia. Le regole vanno scritte come dati, non come nomi nel codice (domanda 4 del file 08). **Grande.** 08 §7.
7. **Timbrature.** Blocco fuori sede, margine GPS, ordine entrata-uscita, validazione ≥ 60 minuti, scrittura nelle presenze, confronto atteso/effettivo. La tabella `sedi` nel nuovo è vuota. **Media.** 08 §8.
8. **Certificati di malattia dalla posta.** Protocollo (PUC) e prognosi; giorni «M» nelle presenze; diagnosi mai letta; comunicazione INPS «periodi non coperti» con ricorso a 90 giorni. Il file 08 non dice se il nuovo lo ha: da verificare. **Media.** 08 §19.7.
9. **Anagrafica completa e cessazione.** Motivo e riferimento, iter (rifiuto richieste future, chiusura contratti), campi della scheda, deduplica con unione, export per anno. **Media.** 08 §4.
10. **Contratti.** Tabella CCNL con livelli e paga, accessori automatici, iter bozza → firmato, aggiornamento anagrafica. **Grande.** 08 §11.
11. **TFR.** Simulatore a periodi, liquidazione finale con 13ª/14ª/ferie, acconti con riconciliazione, ritenuta 23%, limite 70% sugli anticipi. **Grande.** 08 §12.
12. **Portale: richieste e contestazioni.** Acconto, anticipo, cambio turno, reclamo; presa visione e contestazione buste (PEC), regolamento, notifiche, tracciamento accessi. **Media.** 08 §18.
13. **Scheda busta paga.** Confronto fra versioni (`vincitore`/`da_decidere`), stampa di controllo come busta provvisoria con anteprima e motivo, netto a quattro stati. **Media.** 02 §14.
14. **Missioni: rimborso approvato.** Partita aperta verso il dipendente, notifica. **Piccola.** 08 §9.
15. **13ª e 14ª.** Busta autonoma, pagato, saldo, sposta/riporta. **Piccola.** 08 §13.
16. **Ferie: effetti collaterali.** Indisponibilità per i turni, rifiuto automatico alla cessazione, notifica della risposta. **Piccola.** 08 §6.
17. **Accessi.** Ruolo ristretto «responsabile turni», blocco per IP (oggi 10 errori bloccano tutti), registro accessi. **Piccola.** 08 §2.

### 4.6 Documenti, posta, notifiche, sistema (10 voci)

1. **Notifiche sul telefono (Telegram o email).** Tre modi per 11 gruppi, mutui 2 giorni e 1 giorno prima, un solo avviso per un ciclo fallito, riepilogo del mattino. Oggi gli avvisi stanno solo a schermo e il titolare legge dal telefono. **Media.** 07 §9.
2. **Registro della posta per messaggio.** Esito (entrata/scartata/da decidere) con motivo, esito per allegato, link alla pagina di destinazione, avvisi di posta non raggiungibile, privacy della cartella PRIVATA, PEC di cartella (data di notifica = inizio dei 60 giorni). **Media.** 07 §4.
3. **Importa: stati per file.** Importato/Doppione/Escluso/Errore con motivo, «Riprova», import interrotti, ARRETRATO per anno precedente (letto dal contenuto), barriera «documento personale» in tutti i canali. **Media.** 07 §1.
4. **Elaborazioni con prova.** Lancia e ripeti con `dry_run`, stallo a 30 minuti, un lavoro per volta; le 19 verifiche di invarianti con storico; le 6 riparazioni con prova. Rollback e reset **no**. **Media.** 07 §10-11.
5. **Ciclo del mattino con riprove.** Riprove alle 08, 09, 10 con un solo avviso, ripresa dopo riavvio, esiti per fase in una vista. Nel nuovo sono cron separati. **Media.** 07 §14.
6. **Atti amministrativi.** Aree, anno, famiglia esclusa dalla contabilità, «da verificare», prove attese. **Piccola/Media.** 07 §3.
7. **Mittenti attendibili dalla pagina.** Aggiungi/spegni, confronto per dominio, predefiniti non cancellabili. **Piccola.** 07 §8.
8. **Scheda F24 email.** Credenziali Gmail con prova di connessione, «Scansiona ora», stato. **Piccola.** 07 §5.
9. **Utenti e login.** Ruolo operatore e sola lettura; blocco 5 tentativi, MFA, sessione scorrevole (da verificare cosa offre Supabase Auth). **Media.** 07 §12-13.
10. **Protocollo: ponte per impronta SHA-256 e rimozione tracciata.** Collega lo stesso file in 7 archivi; rimozione con motivo. **Piccola.** 06 §14.

### 4.7 Noleggio e verbali (8 voci)

1. **Anagrafica veicolo modificabile.** Marca, modello, stato contratto, canone previsto, fringe benefit, auto «pool», lookup OpenAPI. **Media.** 06 §1.
2. **Categorie di spesa su tutte le fatture dei noleggiatori.** Canoni, bollo, pedaggio, riparazioni, extra, verbali; costi per veicolo; PDF. Nel vecchio un noleggiatore fuori elenco (PSA Renting/Free2Move) non era mai letto. **Media.** 06 §1, §3.
3. **Controllo canoni a 35 giorni.** Avvisi `NOL_*` per tutti i veicoli (nel nuovo c'è un controllo su una sola targa). Contratto cessato = mai avviso. **Piccola.** 06 §1.
4. **Collegamento verbale-fattura del noleggiatore.** Scan delle righe, anteprima e conferma, quarantena duplicati, collega-conducente massivo. **Media.** 06 §2.
5. **Trattenuta in busta.** Proposta → confermata → comunicata al consulente → recuperata in busta; nota al consulente; stati di lavoro del verbale. Nel vecchio 23 trattenute, tutte ancora «proposta». **Media.** 06 §7.4.
6. **Promemoria e termini.** 5/3/4 giorni, ricorso 30/60 giorni, importo che passa all'ordinario dopo 5 giorni con alert. Nel vecchio 176 notifiche mai spedite. **Media.** 06 §7.5.
7. **Posizione auto e driver in partita doppia.** Spartizione dei pagamenti cumulativi, pagamenti dichiarati non verificati. **Media.** 06 §5.
8. **Correzioni con audit e fascicoli.** Correzione importo/trasgressore, PDF su un verbale, fascicolo con prova di identità, SHA-256, dichiarazioni dei creditori, revoca. **Piccola/Media.** 06 §4, §6.

### 4.8 B&B (9 voci)

Da decidere prima (non sono funzioni): addebito del QR OSPITE (somma dei prezzi banco nel vecchio, importo del menu nel nuovo); termine asporto «14:00 del giorno prima». 10 §32.

1. **Albergatore: movimenti, QR per camera, stampa, «consumato».** Elenco completo, annullo di gruppo, stampa delle schede. **Media.** 10 §5, §8.
2. **Albergatore: profilo e recupero PIN.** Benvenuto, immagine, dati fattura, cambio PIN, codice di recupero e «chiedi aiuto». **Media.** 10 §3, §11.
3. **Fatture delle ricariche.** In attesa della commercialista (promemoria 54: buono multiuso o monouso). **Media.** 10 §28.
4. **Avvisi degli ordini al bar.** Telegram o email (promemoria 52); dipende dalla voce 4.6.1. **Piccola.** 10 §25, §31.
5. **Stati degli ordini asporto.** Lavorazione, «segna incassato», rimborso, legame con Lotti e con Acquaviva. **Media.** 10 §25, §27.
6. **Consegna in più e ripetizione sicura.** Consegnato/consumato, richiesta ripetuta con esito. **Piccola.** 10 §17, §23.
7. **Titolare: disattiva struttura e inviti.** Disattivazione, inviti recensione, stampa QR di accesso, messaggio di invito. **Piccola.** 10 §26, §18.
8. **Camere: servizio abituale banco/tavolo.** Creazione in serie. **Piccola.** 10 §10.
9. **Impostazioni e proposte.** Dati del bar, messaggi, posizione, diagnostica; proposta automatica «ultima scelta». **Piccola.** 10 §6, §30.

### 4.9 Contabilità, bilancio, previsioni (6 voci)

Perché sono in fondo: nel vecchio il giornale era fermo a 70 fatture su 2.748 (e 290 corrispettivi su 584): il registro non è mai stato completo. Il commercialista tiene i conti e il nuovo legge i suoi bilanci dai PDF. Prima di costruire serve una decisione del titolare e della commercialista.

1. **Libro giornale e verifica bilancio (partita doppia).** Motore con quadratura al centesimo, arrotondamento ±0,01, protocollo per anno, storni, idempotenza. **Grande.** 01 §0, §3-4.
2. **Bilancio vivo.** Stato patrimoniale e conto economico dai dati del gestionale (cassa, banca da estratto, crediti e debiti alla data, TFR, cespiti, ricavi e costi per competenza, personale), selettore mese, voci manuali, confronto annuale. Dipende dalle voci 1 e 3. **Grande.** 01 §2.
3. **Cespiti e ammortamenti.** 20 cespiti da fatture, nessuna data di entrata in funzione, nessun ammortamento; coefficienti, primo anno dimezzato, dismissione. **Media.** 01 §7.
4. **Checklist di chiusura esercizio.** Portabile senza il giornale: mesi senza corrispettivi, TFR, cespiti senza ammortamento, movimenti banca non riconciliati. **Piccola/Media.** 01 §9.
5. **Piano dei conti CEE con saldi calcolati.** Alias dei conti operativi, fonti per conto, spostamento righe. Dipende dalla voce 1. **Media.** 01 §1.
6. **Cassa a 13 settimane.** Da «Da pagare», scadenze e corrispettivi (nel vecchio funzionava solo sui consuntivi). **Media.** 02 §1.

### 4.10 Nel vecchio ma mai usato o ritirato (non da costruire senza decisione)

- **Budget, utile obiettivo, scenari previsionali**: 0 righe (01 §10; 02 §1).
- **Dati ISA e consumi luce**: 0 righe. Funzionava solo il «consiglio di fascia» (F1/F2/F3), piccolo da riportare se serve (02 §5).
- **Revisione utile / bilanci XBRL**: 0 (02 §11).
- **Liquidazioni IVA confermate**: 0 (02 §4).
- **Chiusura e apertura esercizio**: mai eseguite (01 §9).
- **Contabilità avanzata (IRES/IRAP)**: la categorizzazione non è mai stata scritta (0 su 2.748 fatture); i numeri di esempio non sono affidabili (01 §12).
- **Pagamenti confermati dal titolare**: 0 voci (04 §6).
- **Distinta bonifici**: decisione del titolare 21/11/2026, non serve (04 §5).
- **Gestione riservata**: 0 dati; nel nuovo la regola è l'opposto (07 §13).
- **Pianificazione (agenda)**: 0 eventi (06 §11). **Mappa gestionale**: solo testo (06 §13). **Protocollo personale**: 0 righe (06 §14).
- **Commercialista (pacchetto mensile)**: 0 invii (06 §10). Utile da riconsiderare con `docs/ELENCO_PER_COMMERCIALISTA.md`, ma mai usato.
- **Agenti AI e Learning**: i pattern assegni e il «learning universale» leggono collezioni inesistenti (06 §8). Nel nuovo decide il titolare (06 §12).
- **Notifiche dei verbali**: 176, tutte «pending», mai spedite; lavori ritirati l'11/10/2026 (06, premessa).
- **Open Banking**: spento anche nel vecchio (07 §7). **Impostazioni AI**: da decidere (07 §6).
- **Rollback e reset dati**: non si portano, in conflitto con la regola «mai delete» (07 §10).
- **HR**: stima cedolino non collegata a nessuna schermata (08 §20); pagine HR legacy `/api/attendance`, `/api/shifts`, `/api/turni` mai usate dalle schermate (08 §20).
- **Menu**: ordini, sale, magazzino del Menu: 0 righe (09 §13).
- **B&B**: nessun dato vero (0 QR, 0 movimenti, 2 strutture di prova); soggiorni vecchi e pacchetti da 4 € spenti dal 07/11/2026; navi e scioperi, guida di Napoli, colazioni standard e senza glutine, notifiche operative, inviti WhatsApp: non si portano (10 §0, §31).

---

## 5. Dove il nuovo è già migliore o il vecchio sbaglia

**Regole del vecchio vietate dal titolare**
- Classificare dal titolo del file o dall'oggetto: «Classifica la posta» con 19 espressioni sul nome file (07 §1); scheda Documenti della Riconciliazione (03 §1.7, §5.7); classificatore HR con ripiego sul nome file e mese dei cedolini dal nome file (08 §21, §19.8). Il nuovo legge il contenuto.
- Natura di un pagamento da regole a parole: il vecchio ha 15 regole fisse a parola intera (04 §4). Nel nuovo la natura si scrive solo se letta in un documento (20/11/2026).
- Scadenze delle fatture fornitore: il titolare le ha vietate (19/09/2026); il metodo di pagamento non si legge mai dall'XML (05 §11).
- Rollback e reset dei dati, cancellazioni: vietati (07 §10).
- Dati mancanti sostituiti da valori predefiniti (22 giorni, 8 ore, 10 €/h nella stima cedolino) (08 §21 C).

**Dove il nuovo è già migliore**
- Regole banca: anteprima obbligatoria, annullo senza cancellare, effetto su tutti i movimenti (la vista è calcolata) (04 §4).
- Documenti del personale legati dal codice fiscale scritto nel PDF; UNILAV lette in automatico (08 §10, §19).
- Posta: parole chiave da qualunque mittente, allegati sempre scaricati e giudicati dal contenuto (07 §4).
- Partitario stipendi, saldi, conciliazioni (08 §14).
- Costo ricetta dall'ultimo prezzo del «nome nostro» (09 §7.2); registri HACCP con soglie documentate (09 §8.1); banco e magazzino FIFO (09 §4.6, §5.1).
- B&B: ricariche con bonifico, contanti, link fissi SumUp e rimborsi; PIN del banco con sessione e blocco; consumo una sola volta (10 §5, §23, §32).
- Mutui: base buona, rata confrontata con l'addebito (01 §11).
- Abbinamento riconciliazione documenti `p-riconcdoc` (03 §1.7).

**Difetti trovati nel vecchio (da non ripetere)**
- Giornale incompleto: 70 fatture su 2.748 registrate, nessun esercizio chiuso (01 §0, §9).
- Pagamenti confermati: funzione mai applicata (04 §7.2).
- Regola larga «commissione ignorata» (0,75-3,00 €): chiude 1.340 movimenti senza documento (03 §1.3).
- Dedup della Prima Nota per `fattura_id`: nascondeva righe vere (una fattura pagata con più assegni o rate) (05 §10).
- Corrispettivo rapido contato due volte col corrispettivo XML (nessun controllo) (05 §2).
- Ferie: una richiesta rifiutata continua a colorare la cella (08 §6).
- Detrazione IRPEF: due calcoli divergono (1.190 e 1.910) (08 §19.9).
- Supervisore Lotti: P1, olio e cottura confrontano date ISO con campi `gg/mm/aaaa` (09 §2.2).
- Scadenza lotto: se manca il metodo si usa il frigo senza avviso (09 §1.1).
- Report sprechi: costo sempre 0 (`costo_totale` vuoto in 243 ricette); ricezione merce crea lotti che il FIFO non legge (730 righe) (09 §15).
- «Health score» assegni fuorviante (45,9%) (06 §8).
- B&B: migrazioni non applicate, funzione chiamata con argomenti che non esistono; `bb_ospite_qr` mostra valore e importo del menu a chiunque abbia il codice (10 §0, §31).
- Cessazione da cedolino: errore storico del 15/09/2026 su buste vecchie (08 §19.6).
- Confronto POS con BPM per SumUp: dava differenze false (04 §1).

**Dove il NUOVO sbaglia o è più debole (da correggere)**
- Coerenza POS: il giorno chiuso col giorno dopo non somma il POS del giorno prima, quindi risulta «coerente» sempre (04 §1, §7.1).
- Regole banca: il pattern è una regex, rischio con testi come `A.` o `(` (04 §4).
- Assegni livelli 2-4: più permissivi del vecchio (finestra 150 giorni per tutti, senza vincolo di citazione) (03 §5.4).
- PayPal: `aggancia_paypal_banca` molto più semplice del vecchio (03 §5.5).
- Scadenze lotto: tetto di 90 giorni accorcia i 180 del vecchio (09 §1.1).
- «Gli avvisi vivono solo a schermo» (07 §9).

**Dove l'audit precedente del nuovo (`AUDIT_FUNZIONI_VECCHIO_NUOVO.md`) è incompleto o sbagliato**
- Coerenza POS: il nuovo copre solo la fase 1, non tutto (04 §7.1).
- Stipendi: il vecchio ha un motore a parte con regole precise (03 §5.1).
- Scheda F24 e Assegni: descritte in modo parziale (03 §5.3-5.4).
- PayPal: manca la catena PayPal + fattura + banca (03 §5.5).
- PagoPA e movimenti banca: mancano versione ottimistica, cartelle, verbale, deduplica (04 §7.4-7.5).
- «Escludi dalla coda» non è un effetto collaterale: è voluto (03 §5.2).

---

## 6. Regole nascoste importanti da non perdere

**Dati e principi generali**
- Mai zero al posto di un dato che manca: «dato non disponibile» (05 §11.1; 02 §1).
- Si corregge con storno o annullo, mai sul posto; soft-delete ovunque, con più campi di stato che convivono (05 §11.8-9).
- Un pagamento si dimostra con una prova (estratto, assegno, PDF); senza prova la riga è provvisoria e fuori dal saldo. Eccezione: cassa (05 §11.4).
- Un'attesa si chiude solo con prova; l'assenza non è omissione (02 §16).

**Cassa, POS, corrispettivi**
- I crediti POS non sono liquidità, ma non si tolgono dai conti: togliere l'esposizione ricreò il bug del 16/07/2026 (circa 204.000 € spariti) (05 §9.1).
- 497 righe «metodo fornitore assente provvisorio» (197.632,93 €) erano uscite in contanti mai avvenute che portavano la cassa a −84.183,91 €: restano per audit, non contano (05 §9.1).
- Corrispettivi: imponibile per i ricavi, lordo per il grafico, contanti per la cassa; il POS non è contante (05 §11.6).
- Il giorno di vendita POS viene dalla causale, non dalla data contabile; un circuito che non ha risposto non vale zero ma «in attesa»; una chiusura copre al massimo 2 giorni; «XML mancante» a 7 giorni (04 §1).
- Le fatture emesse già nello scontrino non si sommano ai ricavi (05 §11.7).

**Fatture e IVA**
- Metodo di pagamento solo dall'anagrafica fornitore (06/11/2026); le fatture fornitore non hanno scadenza (19/09/2026) (05 §11.2-3).
- Una fattura pagata da più assegni, bonifici o rate non è un doppione (05 §10).
- IVA esposta non si presume detraibile; una nota di credito riduce l'IVA; il periodo si attribuisce per competenza (regole A-D); un mese con IVA acquisti sconosciuta non mostra «da versare» gonfiato (02 §4).
- Giornale: IVA detraibile non classificata = non si registra; quadratura al centesimo (01 §0).
- Fatture estere: se la lettura AI fallisce, meglio nessuna fattura che dati inventati (05 §5).

**Fisco**
- Scadenze: 16 del mese dopo; dal 1 al 20 agosto vale il 20 agosto; weekend e festivi → primo giorno lavorativo (02 §16).
- Cartella: attesa chiusa solo da ricevuta con stesso IUV e importo; 60 giorni dalla notifica; la data di notifica non sta nel PDF e non si inventa (02 §15).
- Dilazione INPS: niente si abbina per solo importo; rate uguali in ordine di scadenza (02 §15).
- Un tributo con importo ignoto resta «da verificare» e fuori dal totale (02 §3).

**Banca**
- Mai abbinare per solo importo; soggetto pagante diverso, pagamento prima della fattura o più candidate vanno in coda, non in automatico (03 §1.3).
- Due categorie in conflitto = «ambiguo», nessuna categoria (03 §5.8).
- La parola «stipendio» non basta mai: IBAN, poi codice fiscale, nome, cognome univoco (03 §1.6, §5.1).
- Numia si confronta con la banca; SumUp no (paga sulla sua carta) (04 §1).

**Personale**
- UNILAV: il datore nel documento deve essere la società; il collaboratore si trova solo dal codice fiscale scritto nel documento (08 §19.5).
- Dimissioni: UNILAV entro 5 giorni; revoca fino a 7 giorni (08 §19.4).
- Cessazione da cedolino solo se non esiste una busta successiva (08 §19.6).
- Certificati di malattia: la diagnosi non si legge né si salva (08 §19.7).
- Dato mancante ≠ valore predefinito (08 §21 C).

**Lotti, HACCP, Menu**
- La scadenza non viene dalla fattura; un ingrediente può solo accorciarla, mai allungarla (09 §1.1).
- Esito HACCP «conforme» solo con soglia documentata e misura; una non conformità si chiude con azione correttiva e verifica positiva (09 §8.1).
- Allergeni: dato mancante ≠ «nessuno»; con un filtro attivo si nascondono le voci con informazioni insufficienti; le 249 ricette nate da Lotti hanno tutte allergeni da confermare (09 §10).
- Se si cambia nome, descrizione o allergeni di un prodotto, la dichiarazione delle tracce si azzera (09 §11).

**Noleggio**
- Contratto cessato = mai avviso di fattura mancante; lo stato del contratto non lo cambia mai il sistema (06 §1).
- Il conducente di una riga di costo è quello alla data della riga, non l'attuale; «pool» = nessuna persona (06 §1).

**B&B**
- Credito libero = saldo − impegnato asporto − QR ospite − pacchetti; il QR OSPITE si scala alla lettura al banco, mai all'emissione; nessuna scadenza dei QR (10 §0).
- Rimborsi decisi a mano dal titolare (10 §0).

---

## 7. Ordine di costruzione proposto (prime 15)

L'ordine tiene conto di: rischio di numeri sbagliati oggi, lavoro quotidiano del titolare, obblighi di legge, peso piccolo/medio prima del grande. Giornale e bilancio vivo restano fuori finché non c'è una decisione (voce 4.9).

1. **Notifiche sul telefono** (4.6.1). Il titolare legge dal telefono; gli avvisi oggi stanno solo a schermo. Sblocca gli avvisi di tutte le voci successive.
2. **Correzione Coerenza POS e fase 2** (4.1.4). Il nuovo oggi dice «coerente» sul giorno doppio: errore che nasconde incassi.
3. **Quadratura corrispettivi, POS serale, versamento** (4.2.3-4.2.4). Controlla l'incasso del bar ogni giorno.
4. **Abbinamento a punteggio e coda «Scegli fattura»** (4.1.1-4.1.2). Riduce i 357-360 movimenti da chiarire senza abbinamenti sbagliati.
5. **Pagamento fattura a mano con prova e metodo fornitore** (4.2.1-4.2.2). Chiude le fatture che la banca non spiega (cassa, assegno).
6. **Generatore delle scadenze e calendario** (4.3.1-4.3.2). Nessuna scadenza fiscale deve dipendere da un documento arrivato in tempo.
7. **F24: riscontro con la banca a livelli** (4.3.3-4.3.4). Trova i versamenti non addebitati o doppi.
8. **Stipendi: abbinamento automatico** (4.1.3). Il vecchio aveva 90 stipendi pendenti: lavoro manuale ogni mese.
9. **HACCP: caselle del mattino e griglia temperature** (4.4.1-4.4.2). Obbligo di legge per un locale.
10. **Supervisore e scadenze del prodotto finito** (4.4.3-4.4.4). Evita merce scaduta e prodotti senza durata.
11. **Saldi ferie/ROL dal cedolino e avvisi di scadenza** (4.5.4-4.5.5). Piccoli e utili; l'avviso dimissioni → UNILAV evita sanzioni.
12. **Prima Nota: Provvisori e righe fuori saldo** (4.2.6-4.2.7). Rende affidabile il saldo di cassa.
13. **PagoPA: ricevuta-verbale-cartella** (4.1.5, 4.3.8). Evita multe e cartelle non pagate nei termini.
14. **Registro della posta per messaggio e PEC di cartella** (4.6.2). Dice cosa è arrivato, cosa è stato scartato e perché; fa partire i 60 giorni.
15. **Cruscotto con selettore mese** (4.2.10). Mette insieme i numeri delle voci precedenti in una vista da telefono.

Dopo le prime 15: presenze con ore e riepilogo al commercialista (4.5.1-4.5.3), riordino e riconciliazione ordine-fattura (4.4.9-4.4.10), menu cliente con filtro allergeni (4.4.15), fatture delle ricariche B&B (4.8.3, in attesa della commercialista).

**Domande da portare al titolare** (vanno in `promemoria_titolare` e `docs/PROMEMORIA_APERTI.md` se si decide di costruire):
- Serve il libro giornale in partita doppia o basta il bilancio dello studio? (4.9)
- Ferie e ROL solo dal cedolino o anche calcolati (26 giorni, 72 ore, 32 ore)? (08 §22)
- Il responsabile turni serve? Quali regole di rotazione valgono oggi? (08 §22)
- Addebito QR OSPITE: somma dei prezzi banco o importo del menu? Termine asporto 14:00? (10 §32)
- Il pacchetto mensile per il commercialista interessa, visto che nel vecchio non è mai stato inviato? (06 §10)
