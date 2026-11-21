# App LOTTI e MENU del vecchio gestionale: come funzionano davvero

Data lettura: 21/11/2026. Fonte: codice in `/home/user/gestionalecloud` (`app/lotti`, `app/menu`, `frontend_lotti`, `frontend_menu`, `docs/lotti`, `docs/ordini`) e database vecchio (`lohczjdiawjryuopncwc`, solo select).

**Legenda delle prove**
- **[C]** dal codice (ho letto la funzione).
- **[D]** visto nei dati del vecchio database.
- **[NV]** non verificato (non ho letto il codice o i dati; è solo dedotto dal nome o dal docstring).
- Il sito live non si apre (login): nessuna schermata è stata vista a video. Le schermate sono ricostruite dal componente React e dalle chiamate API.

**Nota sui nomi delle cartelle**: nel vecchio repo non esistono `backend/lotti`, `backend/ordini`, `backend/catalogo`. Il backend vero è `app/lotti/routers/*` (ordini = `ordini_fornitori.py`, catalogo = `prodotti_master.py`, `cataloghi_*`, `catalogo_forno.py`, `fonti_catalogo.py`) e `app/menu/routes/*`. [C]

**Stato del «Nel nuovo»** (presente / parziale / mancante) è dedotto da `public/index.html` (array `SEZIONI`, righe 9020-9060 circa), dalle migrazioni `supabase/migrations/` e da `docs/` del nuovo. Non ho aperto il nuovo sito.

---

## INDICE

**0. Come è fatto il vecchio (dati, ruoli, automatismi)**
- 0.1 Dove stanno i dati (collezioni e numeri veri)
- 0.2 Ruoli, PIN, accessi
- 0.3 Lavori pianificati e automatismi

**PARTE 1 — LOTTI**

**1. Regole trasversali (i «motori»)**
- 1.1 Scadenze (motore `shelf_life`)
- 1.2 Nome nostro e FIFO (chi viene scaricato per primo)
- 1.3 Conversione di confezioni e unità
- 1.4 Stati di un lotto e semaforo scadenza
- 1.5 Allergeni (14 UE) e conferma del titolare
- 1.6 Cosa succede quando entra una fattura
- 1.7 Data di partenza dei lotti, fornitori esclusi, righe non merce

**2. Ingresso**
- 2.1 Home tablet (kiosk) e PIN
- 2.2 Oggi (Dashboard) e Supervisore (alert)
- 2.3 Navigazione a sei aree / cassetto

**3. Produzione**
- 3.1 Reparti tablet (Pasticceria, Rosticceria, Bar): card prodotto
- 3.2 Scheda «Produci» (anteprima, impronta, decisioni) e registrazione
- 3.3 Produzione del giorno, produzione standard/colazione
- 3.4 Produzione consigliata
- 3.5 Storico produzioni, correzione scarico, annullamento
- 3.6 Calcolatore impasti e lievito
- 3.7 Gelati e semilavorati

**4. Lotti, tracciabilità, etichette**
- 4.1 Lotti e archivio (lista lotti)
- 4.2 Azioni su un lotto (consuma, banco, sposta, congela, recupera, smaltisci, correggi scadenza)
- 4.3 Lotti da usare oggi
- 4.4 Mappa tracciabilità, ricerca, richiamo (recall), registro ASL
- 4.5 Etichette e stampa (POS 80 mm, ESC/POS, Epson)
- 4.6 Banco: venduto e invenduto

**5. Magazzino**
- 5.1 Magazzino (hub: «Cerca, preleva o ordina» + «Storico movimenti»)
- 5.2 Magazzino bar e richieste dei reparti, Lavagna
- 5.3 Materie prime, Merce ferma, Controllo magazzino
- 5.4 Soglie e scorte minime

**6. Acquisti**
- 6.1 Ordini: Compra, Carrello, Da inviare, Storico, Analisi, Da completare
- 6.2 Riordino automatico e bozze
- 6.3 Riconciliazione fattura ↔ ordine
- 6.4 Fornitori (anagrafica, qualifica, schede, esclusioni)
- 6.5 Prodotti e prezzi (Confronto, Gestione, Listino, Cataloghi, Sconti merce, Fonti)
- 6.6 Ordini hotel, Colazione Acquaviva, Omaggi
- 6.7 Corrispettivi e festività
- 6.8 Ricezione merce

**7. Ricette, costi e prezzi**
- 7.1 Ricette (Backoffice): campi, resa, varianti, sotto-ricette (BOM)
- 7.2 Food cost (costo ricetta, costo per pezzo)
- 7.3 Prezzi banco/tavolo e margine; prodotti in vendita
- 7.4 Ricettario professionale, Archivio, Cestino, Ricetta da video
- 7.5 Dizionario ingredienti e Nome nostro
- 7.6 Schede tecniche, valori nutrizionali

**8. HACCP**
- 8.1 Hub HACCP e cadenze
- 8.2 Temperature positive e negative
- 8.3 Temperature di cottura, Olio di frittura
- 8.4 Sanificazione, Disinfestazione
- 8.5 Anomalie e non conformità
- 8.6 Registro HACCP, Attendibilità, Libro allergeni, Manuale HACCP
- 8.7 Attrezzature (frigoriferi e congelatori), Personale

**9. Impostazioni e amministrazione**
- 9.1 Impostazioni (nove sezioni), Backup, Stampanti, Verifica dati, Collaudi, Guida, Tour

**PARTE 2 — MENU DIGITALE**
- 10. Carta pubblica (clienti)
- 11. Accesso admin e Gestione Menu (Prezzi, Immagini, Menu e allergeni, Backup)
- 12. Da completare, Allergeni (esclusioni), QR
- 13. Ordini del locale (cassa/cliente), Sale, Magazzino del Menu
- 14. Ponte Lotti → Menu

**15. Riepilogo «Nel nuovo»: cosa manca (in ordine di peso)**

---

## 0. Come è fatto il vecchio

### 0.1 Dove stanno i dati

**Lotti non ha tabelle**: usa un archivio a documenti JSON nel database vecchio, schema `lotti`, tabella `lotti.lotti_documents` (colonne `collection`, `doc_id`, `data jsonb`). Si accede con funzioni (`lotti_list_docs`, `lotti_upsert_docs`…) e un segreto applicativo. Il codice filtra e aggiorna in memoria con un motore a documenti. [C: `app/lotti/db.py`, `supabase_document_store.py`]

**Menu usa tabelle vere** nello schema `menu` (e una copia in `public`): `menu_products`, `menu_categories`, `menu_subcategories`, `menu_orders`, `menu_sale`, `menu_warehouse_items`, `menu_warehouse_movements`, `menu_allergens`, `menu_allergeni_esclusioni`, `menu_qrcode_config`. [C, D]

**Numeri veri** (select del 21/11/2026) [D]:

| Collezione Lotti | Documenti | Cosa è |
|---|---:|---|
| `prodotti_master` | 8.022 | catalogo prodotti unico con prezzi storici |
| `lotti_fornitori` | 6.924 | righe di fattura = giacenza (5.715 esaurite, 5.662 «fuori gestione», 6.117 senza scadenza) |
| `catalogo_archivio` | 6.088 | cataloghi esterni archiviati (Mavolo, Barone…) |
| `dizionario_ingredienti` | 5.587 | righe fattura da associare a un nome |
| `magazzino_bar_movimenti` / `_prodotti` | 3.088 / 631 | magazzino bar (bibite, monouso, rosticceria acquistata) |
| `foto_catalogo` | 2.402 | foto dei cataloghi |
| `listino_prodotti` | 1.460 | listino con prezzi per fornitore |
| `irca_ricette` / `irca_cataloghi` | 1.256 / 51 | ricettario e catalogo IRCA (consultazione) |
| `fatture` / `gestionale_fatture_ricevute` | 1.153 / 1.154 | fatture importate dal gestionale |
| `ricezioni_merce` | 730 | tutte del 11/11/2026 con nota «Da fattura» (riempimento automatico, non operatori) |
| `ricette` | 243 | 158 pasticceria, 81 rosticceria, 4 altro; tutte «allergeni da confermare»; 49 con prezzo banco; 0 con `costo_totale` salvato |
| `prodotti_vendita` | 243 | prodotti in vendita con prezzi e margini |
| `lotti` (prodotti finiti) | 87 | 70 scaduti storici (feb-ott 2025), 15 attivi (10 banco, 3 abbattitore, 2 frigo), 1 annullato |
| `produzioni` | 17 | dal 13/10 al 10/11/2026 |
| `ordini_fornitori` | 24 | 11 bozze automatiche, 12 annullati, 1 inviato |
| `vendite_banco` | 10 | 13/10 – 02/11/2026 |
| `temperature_positive/negative` | 12 / 12 | una scheda per apparecchio per anno (2026) |
| `attrezzature_config` | 22 | 12 frigoriferi + 10 congelatori |
| `sanificazione_schede` | 8 | anno 2026 |
| `schede_tecniche` | 53 | link a schede tecniche/sicurezza |
| `menu_products` | 569 | 511 visibili, 249 nati da Lotti, 204 con prezzo banco; 249 senza allergeni dichiarati |
| `menu_orders`, `menu_sale`, `menu_warehouse_items` | 0 | **mai usati** |

Le temperature nel vecchio sono quasi tutte «attestazione storica del titolare» (`firma_via: attestazione_titolare`), non misure fatte con un termometro. [D]

### 0.2 Ruoli, PIN, accessi [C: `servizi/ruoli.py`, `auth.py`]

- **Titolare (amministratore)**: entra con la sessione centrale del Gestionale. Può tutto.
- **Operatore**: PIN personale (4 o 6 cifre) preso dall'anagrafica HR. Vede solo le card del tablet. Può produrre, vedere le ricette, registrare.
- **Responsabile HACCP** (`haccp`): registri, anomalie, conformità, frigoriferi; può smaltire.
- **Caporeparto**: produce solo nel proprio reparto, smaltisce lotti.
- Il ruolo sta sulla scheda HR (`lotti_ruolo`, `lotti_reparti`). A ogni azione riservata il server rilegge la scheda: un ruolo tolto vale subito.
- Regola del titolare 25/07/2026: «il dipendente deve solo produrre e vedere le ricette». Le card `Ordini`, backoffice e impostazioni sono solo titolare. Chi non è titolare è sempre rimandato a `#tablet/home`.
- Il PIN amministratore centrale non vale sul tablet. Troppi errori = blocco. [C]

### 0.3 Lavori pianificati e automatismi [C: `routers/scheduler.py`, `scheduler_policy.py`, `servizi/automatismi_mattutini.py`]

Dal 24/10/2026 le cadenze autonome di Lotti sono **ritirate** (`LOTTI_RETIRED_JOBS`: riferimenti fatture 01:00, pulizia lotti scaduti 01:30, digest 07:30, backup 02:30, pipeline 04:00, normalizzazione 03:00, sync operatori, sync fatture, lettura articoli AI). Restano guidati dal **ciclo delle 07:00 (Roma)** del gestionale, con riprova alle 08, 09, 10.

Il turno delle 07:00 (`run_morning_automation`, chiave `haccp_morning:AAAA-MM-GG`, un solo giro al giorno, lease 30 minuti):
1. apre la casella di oggi su ogni frigorifero e congelatore attivo, senza scrivere temperature (stato «da rilevare»), assegnata al responsabile dell'apparecchio (o al titolare se non c'è);
2. applica la «dichiarazione continuativa» firmata dal titolare, se esiste;
3. marca i giorni non rilevati degli ultimi 45 giorni;
4. genera i task del giorno per i dipendenti (sanificazioni, lotti in scadenza, produzioni pianificate);
5. pre-compila le schede sanificazione.

Altri automatismi: sincronizzazione fatture dal gestionale (a ogni fattura nuova, `alimenta_lotti_da_fattura`), riordino automatico (§6.2), riconciliazione fattura/ordine, pipeline post-import (aggiorna prezzi, food cost, manuale HACCP), anomalia → aggiorna manuale HACCP.

**Nel nuovo (0)**: i dati stanno in tabelle vere (`lotti`, `lotti_fornitori`, `magazzino_movimenti`, `produzioni`, `haccp_*`, `ordini*`, `ricette*`, `menu_*`). I ruoli non esistono: c'è una persona sola ammessa (`utenti_ammessi`) più il PIN personale a scadenza breve per magazzino e banco (`0133`, `0316`). **Parziale**: manca la distinzione operatore/caporeparto/responsabile HACCP. Il ciclo delle 07:00 nel nuovo è un altro (`controllo_mattina_giorni`); non ho trovato l'apertura automatica delle caselle temperatura [NV].
