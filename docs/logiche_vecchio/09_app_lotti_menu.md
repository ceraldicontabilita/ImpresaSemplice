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

---

# PARTE 1 — LOTTI

## 1. Regole trasversali (i «motori»)

Sono le regole che tutte le schermate usano. Se nel nuovo manca una di queste, mancano anche le schermate che ci poggiano sopra.

### 1.1 Scadenze (motore `shelf_life.py`, funzione `calcola_scadenza`) [C]

**Principio**: la scadenza **non viene dalla fattura** (molti fornitori non la scrivono). La calcola il sistema da: tipo di prodotto, ingrediente più deperibile, metodo di conservazione scelto.

**Metodi di conservazione**: `ambiente` (vetrina/banco), `frigo` (0-4 °C), `abbattitore_positivo` (3 °C), `abbattitore_negativo` (-18 °C, freezer). Un metodo sconosciuto vale `frigo`.

**Algoritmo passo per passo**
1. Il nome del prodotto in minuscolo viene cercato nella tabella `SHELF_LIFE_PRODOTTO` (prima parola chiave contenuta nel nome vince, nell'ordine di inserimento). Senza corrispondenza vale `_default`: ambiente 1, frigo 5, abb.+ 10, abb.- 90 giorni.
2. I giorni di partenza sono quelli di quel prodotto per il metodo scelto.
3. Per ogni ingrediente della ricetta si cercano le parole chiave di `INGREDIENTI_DEPERIBILI` contenute nel nome. Una parola generica è superata da una più specifica che la contiene («latte» da «latte fresco»). Se ne trova più d'una vale la più restrittiva («Ricotta di latte fresco» = ricotta = 3 giorni in frigo).
4. **Un ingrediente può solo accorciare** la scadenza, mai allungarla: `giorni = min(giorni prodotto, giorni ingrediente)`. L'ingrediente che ha vinto diventa «ingrediente critico».
5. Eccezioni: nei **prodotti cotti in forno** le uova nel ripieno valgono «uova cotte» (ambiente 1, frigo 3, abb.+ 5, abb.- 90) invece di uova crude. Nei **prodotti a lunga conservazione** (panettone, pandoro, colomba, roccocò, mostaccioli, susamielli, taralli, biscotti) uova, latte e burro cotti nell'impasto non accorciano nulla; contano solo le farciture dopo cottura (crema, panna, ricotta, mascarpone).
6. Data scadenza = data produzione + giorni. Non c'è un tetto generale.
7. Livello di rischio: 0 giorni = alto «da consumare il giorno stesso»; 1-2 = alto; 3-7 = medio; oltre 7 = basso.

**Tabella prodotto (giorni: ambiente / frigo / abb.+ / abb.-)** [C]
babà 15/20/30/180 · sfogliatella 2/3/10/90 · pasta sfoglia (fatta in casa) 0/3/3/3 · cornetto 1/3/7/90 · brioche 2/4/7/90 · torta e pan di spagna 0/4/7/60 · mousse 0/3/5/90 · semifreddo 0/0/0/90 · cannolo/cannoli 0/3/5/60 · cassata 0/4/7/60 · pastiera 5/10/15/90 · struffoli 7/14/21/90 · roccocò, biscotti 30/30/30/180 · frolla 7/14/21/180 · crostata 5/7/14/90 · cioccolato 20/30/40/180 · praline 15/30/40/180 · panettone, pandoro 90/90/90/180 · colomba 60/60/60/180 · arancini, crocchè 0/2/4/60 · pizza, focaccia, rustico 1/3/5/60 · calzone 0/2/4/60 · default 1/5/10/90.

**Tabella ingredienti deperibili (stesso ordine)** [C]
pesce, salmone, gamberi 0/1/2/30 · uova (crude) **15/15/5/90** · uova cotte 1/3/5/90 · panna fresca 0/2/4/30 · panna 0/3/5/60 · ricotta 0/3/5/60 · carne 0/2/4/90 · fior di latte 0/2/4/30 · mozzarella 0/3/5/30 · crema pasticcera/crema/mascarpone 0/3/5/60 · latte 1/4/7/90 · **latte fresco 0/10/10/10** · **latte parzialmente scremato, a lunga conservazione, UHT 30/30/30/30** · burro 3/14/21/180 · formaggio 2/7/14/90 · rum 15/20/30/180 · bagna 10/15/25/180.
Decisioni del titolare del 03/11/2026: uova 15 giorni anche fuori frigo, 90 in abbattitore negativo; latte fresco 10 giorni; latte UHT/parzialmente scremato 30; sfoglia fatta e riposta in frigo 3 giorni. Sono scritte nel codice con la dicitura «da confermare» per abbattitore del latte, sfoglia in abbattitore, burro, pesce crudo in congelatore, pasta all'uovo. [C: handoff 03/11]

**Rischio noto dichiarato nel codice**: se a un ingrediente manca il metodo, `giorni = match_shelf.get(metodo, match_shelf.get("frigo", 3))` cioè si usa il valore del frigo **senza avviso**. [C]

**Come si applica alla produzione** (`registra_produzione_e_crea_lotto`) [C]
- Si calcolano due scadenze: «frigo» (`metodo=frigo`) e «abbattuto» (`abbattitore_negativo`).
- **Override della ricetta** `scadenza_giorni_override` (int > 0): sostituisce la scadenza frigo con data produzione + g giorni (solo se destinazione non è abbattitore).
- **Scadenza scelta dall'operatore** (campo `data_scadenza` dal tablet): non può precedere la produzione (422). Se `memorizza_durata=true` e i giorni sono 1-730, la durata viene salvata sulla ricetta come `scadenza_giorni_override` (solo ruolo con permesso; non con destinazione abbattitore).
- **Destinazione abbattitore** senza scadenza manuale: la scadenza del lotto è quella «abbattuto»; se non determinabile, errore 422.
- `mesi_abbattuto = giorni_abbattitore // 30`. Nota di conservazione sul lotto: «Frigo (0-4°C): N giorni | Abbattuto (-18°C): M mesi».
- **Congelare un lotto già fatto** (`POST /lotti/{id}/congela`): sposta in un congelatore censito, salva la scadenza precedente in `data_scadenza_pre_congelamento`, imposta `data_scadenza = scadenza_abbattuto` (o la ricalcola), scrive `congelato_il` e un movimento «congelamento».
- **Correzione manuale** (`POST /lotti/{id}/correggi-scadenza`, solo admin, data AAAA-MM-GG e motivo di almeno 5 caratteri): il calcolo resta in `data_scadenza_calcolata`; storico in `correzioni_scadenza` (precedente, nuova, motivo, autore, ora); movimento `correzione_scadenza`. [C: `correzione_scadenza_service.py`]
- **Ricalcolo massivo** (`POST /lotti/ricalcola-scadenze`, admin): ricalcola le scadenze di tutti i lotti con il motore. [C]
- **Anteprima** (`GET /anteprima-scadenza/{ricetta_id}`): mostra la scadenza prima di registrare, così l'operatore può correggerla.

**Documento CSV scadenze** (`/lotti/scadenze/documento.csv` e `/riepilogo`): per i fornitori ammessi (MEPA, Saima, Rondinella, Fiorentino, Bigfood, AP Commerciale, Sommella, Lubrano, GB, per nome intero normalizzato) elenca i prodotti con la proposta del motore, escluse bevande e non alimentari; serve al titolare per confermare le durate (colonne `confermato_*`, importazione non scritta). [C: handoff 03/11]

**Numeri veri** [D]: 87 lotti prodotti. Esempio: «babà (base)» 27/10/2026 in frigo, scadenza 07/11/2026 (11 giorni), abbattuto 25/01/2027 (3 mesi), ingrediente critico «uova cotte». «arancini di riso (base)» 10/11/2026 in abbattitore, scadenza 09/01/2027 (60 giorni), «prodotto generico».

**Nel nuovo**: **parziale e diverso**. Il nuovo non ha la tabella per prodotto né l'elenco di parole chiave: ha `conservazione_durate(nome_nostro_id, modalita, giorni)` con le modalità `frigo/congelatore/abbattitore/ambiente` e la funzione `produzione_scadenza` = **minimo** tra le durate dei nomi nostri degli ingredienti, **massimo 90 giorni** (tetto del titolare), e «da definire» se anche un solo ingrediente non ha la durata (`0116`, `0279`; durate di ricerca «da confermare»). **Manca**: tabella dei prodotti finiti (sfoglia 3 gg, babà, sfogliatella, panettone ecc.: il vecchio parte dal tipo di prodotto, il nuovo solo dagli ingredienti), regola «uova cotte», regola «lunga conservazione», override della ricetta e memorizzazione della durata, scadenza scelta a mano dall'operatore, congelamento di un lotto già fatto, correzione manuale con storico, CSV delle scadenze. Il tetto di 90 giorni nel nuovo accorcia i 180 giorni del vecchio per babà/biscotti in abbattitore.

### 1.2 Nome nostro e FIFO (chi viene scaricato per primo) [C: `lotti_produzione._candidati_lotti_fifo`, `servizi/nome_nostro.py`, `articoli_fattura.py`]

**Idea del titolare (06/11/2026)**: la riga di fattura scelta in ricetta è solo l'esempio che insegna il prodotto. Lo scarico usa **tutti** i lotti di quel «nome nostro», di qualunque fornitore e con qualunque descrizione, dal più vecchio. Finita la bottiglia di un fornitore si passa all'altro.

**Come si trovano i lotti candidati per un ingrediente** (nell'ordine; la prima via che dà risultati blocca il ripiego):
1. **Associazione esatta**: la riga di ricetta ha `prodotto_fattura_nome` con `associazione_prodotto_stato = confermata`. Si usano solo lotti con **la stessa descrizione** e dello stesso fornitore (se il fornitore manca, la descrizione deve avere un solo fornitore).
2. **Associazioni confermate** da persona (`articoli_fattura`, `nome_mapping`): valgono fra fornitori diversi.
3. **Nome nostro**: gruppo effettivo = `nome_canonico` della riga. Entrano i lotti la cui descrizione appartiene al gruppo per **conferma**, **regola del titolare** o **normalizzazione del dizionario** (il nome scritto accanto alla riga nel Dizionario è certo, regola 10/11/2026).
4. **Ripiego per nome** solo se non c'è alcuna conferma: parola intera (mai pezzo di parola: «uova» non trova «nUOVA»), preferendo i prodotti che *iniziano* con l'ingrediente («BURRO G.8» sì, «CROISSANT … BURRO» no). **I lotti trovati per somiglianza non si scaricano**: restano «proposte da confermare». Regola AGENT_RULES §8: allo scarico contano solo conferme e regole del titolare.
5. Esclusi sempre: lotti non alimentari certi (`e_non_food_certo`: detersivi, shopper…), righe escluse nel Dizionario («non è un ingrediente»), lotti «fuori gestione».

**Ordine FIFO**: per `data_fattura` crescente, poi per `data_scadenza`. **Un lotto scaduto** (scadenza < ora; una scadenza assente non vale scaduto) non si consuma: esce dai candidati e finisce in `lotti_da_smaltire`.

**Solo acquisti recenti** (titolare 04/11/2026): non si scaricano lotti di fatture più vecchie di **1 mese per uova, latte e latticini**, **3 mesi per gli altri alimenti**. Una data assente non prova che il lotto sia vecchio. Si spegne con `LOTTI_FIFO_SOLO_RECENTI=false`.

**Scarico effettivo** (`muovi_lotto`, `servizi/giacenza_lotti.py`): un solo movimento per tutti: `$inc` della quantità condizionato alla giacenza letta (versione), mai sotto zero, `esaurito = (quantità dopo ≤ 0,001)` nella stessa scrittura; con un marcatore (es. `riscarico:<operazione>:<voce>`) lo stesso movimento non si fa due volte. Se un'altra produzione è passata prima si rilegge (8 tentativi) e si prende ciò che resta.

**Ingrediente senza giacenza**: la produzione **non si blocca** (regola «Ricette 4»). L'ingrediente va in `ingredienti_non_scaricati` con `mancante` e l'«ultimo acquisto» (ultima fattura, anche di lotto finito, non successiva alla data di produzione), marcato «da confermare». Nessuno scarico a metà.

**Numeri veri** [D]: su 6.924 righe `lotti_fornitori`, 5.662 sono «fuori gestione» (fatture prima del 01/09/2026). Il costo dell'ultimo lotto prodotto dice «ingredienti senza lotto: farina 00, uova, zucchero, burro, lievito» = il FIFO non trovava giacenza per quasi nulla.

**Nel nuovo**: **parziale**. Presenti: nome nostro (tabella `nomi_nostri`, `articoli_fornitore`), associazione manuale/automatica (`lotti_associa`, `lotti_proposte`, regole), FIFO per `nome_nostro` fra fornitori, finestra 1 mese/3 mesi (`magazzino_scarica`, `0111`), blocco del comando ripetuto (chiave), giacenza mai sotto zero con lock (`pg_advisory_xact_lock`). **Diverso**: nel nuovo lo scarico è «tutto o niente» (se non c'è giacenza risponde `giacenza_insufficiente`, nessun movimento parziale); la produzione però non si blocca (la riga resta «insufficiente»). **Manca**: ripiego per descrizione esatta, lotti scaduti non consumati e segnalati da smaltire, «ultimo acquisto» sulle mancanze, versione del lotto per le scorte cambiate.

### 1.3 Conversione di confezioni e unità [C: `servizi/confezione.py`, `lotti_produzione._fattore_lotto_vs_ing`]

`fattore_unita(unita_lotto, nome_lotto, unita_ricetta, peso_pezzo_g)` = quante unità-**ricetta** vale 1 unità-**lotto**; `None` = non si sa e non si inventa.

- **KG, LT, L**: 1.000 g (o ml) per unità; densità 1 fra kg e litri. **G, GR, ML**: 1.
- Ricetta in g/ml: fattore = grammi dell'unità. Ricetta in kg/l: grammi/1000. Ricetta a pezzi con peso del pezzo noto: grammi / peso pezzo.
- **PZ, NR, N, CF, CONF, CT, CRT, SC, BT** (conteggio): il contenuto si legge dal **nome della riga** («UOVA MEDIE X6», «DA 180 UOVA», «CT 2X5KG», «LIEVITO CUBETTI GR.25 X2», «CL33X24», «G.25X32»). Un numero con unità accanto (cl, ml, l, g, kg) è la misura del singolo pezzo; i numeri senza unità moltiplicati sono i pezzi nel collo; da 2 a 500 pezzi.
- Un PZ/NR **senza contenuto scritto** vale il pezzo stesso; un **contenitore** (CT, CF, SC, BT) senza contenuto scritto **non si legge**: il lotto viene saltato e finisce in `conversioni_non_disponibili`, il mancante diventa «non calcolabile».
- Per le uova la lettera della taglia (S, M, L, XL) non è un litro.
- `peso_pezzo_ingrediente`: peso documentato del pezzo (es. uovo 60 g).
- Le bevande si contano a **bottiglia/cartone, mai a kg** (regola 25/07/2026): food cost e prezzi non usano €/kg per bevande.
- Magazzino: «pezzi per collo» dal nome (`pezzi_per_collo`), la lista mostra pezzi e il DB tiene cartoni.

**Nel nuovo**: **presente in gran parte**: `0118_confezioni_conversione`, `0120_collo_a_pezzi`, `0121_unita_dedotta_metro`, `unita_famiglia/unita_fattore`, `lotto_fattore`; tabella `nomi_nostri_conversioni` (14 nomi con peso del pezzo/litro, «da confermare»). Differenza: le unità CT, CF, confezioni non si convertono se il nome non lo dice (come il vecchio). **Manca**: bevande a unità in tutti i punti, lettura AI delle descrizioni [NV].

### 1.4 Stati di un lotto e semaforo scadenza [C: `lotto_arricchimento_service.calcola_stato_scadenza`, `routers/utils.FILTRO_LOTTO_APERTO`]

**Lotto prodotto** (collezione `lotti`): campi `stato` (`attivo`, `scaduto`, `smaltito`, `esaurito`, `annullato`, `bloccato_richiamo`, `bloccato_audit`), `consumato`, `esaurito`, `quantita`, `quantita_prodotta`, `posizione` (tipo frigo/congelatore/abbattitore/banco/magazzino, numero, nome, reparto, operatore), `destinazione`, `data_produzione`, `data_scadenza` (dd/mm/yyyy), `numero_lotto`.
- **Lotto aperto** = `stato` non in (smaltito, esaurito, annullato) **e** non esaurito **e** non consumato. Definizione unica.
- **Semaforo**: giorni alla scadenza < 0 = **rosso** «Scaduto da Ngg»; 0 o 1 = **arancione** «Scade oggi/domani»; 2-3 = **giallo**; > 3 = **verde**; data assente o illeggibile = **grigio** «Scadenza sconosciuta».
- **Valore economico** = `costo_pezzo × quantità residua` (costo di produzione, non prezzo di vendita; se il costo è assente o ≤ 0 il valore è «non noto», non zero).
- **Numero lotto prodotto**: `ABBR-NNN-QTAunita-DDMMYYYY` (es. `BAB_BASE-001-300pz-27102026`). L'abbreviazione: parole senza articoli/preposizioni (di, al, con, e, a, il, la…), 1 parola = prime 10 lettere; 2 parole = 5+4 lettere con `_`; più parole = 4+4 lettere. Il progressivo `NNN` è un contatore per abbreviazione (`contatori_lotti`, `$inc`). [C, D: 11 contatori]
- **Lotto fornitore** (collezione `lotti_fornitori`): vedi §1.6.
- **Blocchi**: un lotto `bloccato_richiamo` (richiamo in corso) o `bloccato_audit` (creato senza movimento di audit) non si può prelevare né spostare (HTTP 423/409). `POST /lotti/{id}/sblocca-richiamo` lo sblocca.

**Nel nuovo**: **parziale**. Tabelle `lotti` e `lotti_usi`; Lotti e archivio con scadenze e richiamo (`#/s15/archivio`). Il codice lotto è `P + AAMMGG + numero del giorno` (diverso). **Manca** [NV]: semaforo a 4 livelli esatto, blocchi richiamo/audit, valore economico residuo, posizione strutturata del lotto.

### 1.5 Allergeni (14 UE) e conferma del titolare [C: `allergeni.py`, `servizi/produci.allergeni_ricetta`, `servizi/menu_bridge.py`]

- 14 allergeni: Glutine, Crostacei, Uova, Pesce, Arachidi, Soia, Latte, Frutta a guscio, Sedano, Senape, Sesamo, Anidride solforosa, Lupini, Molluschi.
- `rileva_allergeni(nomi_ingredienti)`: per ogni allergene cerca le sue parole in ogni nome **a parola intera** (`pan` non trova `panna`); l'asterisco finale è una radice (`biscott*`). Si legge dagli **ingredienti**, mai dal nome della ricetta (la «Coda d'aragosta» è un dolce). Esempi di parole: Latte = latte, panna, burro, formaggio, ricotta, mascarpone, parmigiano, crema, margarina…; Glutine = farina, semola, pane, sfoglia, brioche, pizza, cornett*, biscott*…; Uova = uova, tuorlo, albume, maionese, crema pasticcera…; Anidride solforosa = vino, aceto, uva passa…; Frutta a guscio = mandorle, nocciole, noci, pistacchio, gianduia, nutella…
- Alla creazione di una ricetta: `allergeni_auto` e `allergeni` calcolati; `allergeni_verificato = True` se ci sono ingredienti. **Restano «da confermare»** (`allergeni_da_confermare`) finché il titolare non li salva dal tab allergeni (decisione 04/07/2026). Le **tracce** («può contenere») le dichiara solo il titolare con scrittura autenticata (campi `allergeni_tracce*`).
- Il lotto prende gli allergeni **dalla ricetta** (lista vigente), mai ricalcolati dai nomi: testo «Contiene: …» se confermati, «Allergeni da confermare: …» altrimenti.
- Registro lotto: se non c'è lista né testo mostra «non disponibile», mai «Nessuno» inventato.
- Il Menu riceve gli allergeni mappati sui 14 id UE; la carta pubblica con un filtro attivo **nasconde** i prodotti con informazioni mancanti (§10).

**Numeri veri** [D]: 243 ricette su 243 con `allergeni_da_confermare = true`; 249 prodotti Menu nati da Lotti senza allergeni dichiarati.

**Nel nuovo**: **presente**: `allergeni` (tabella), `ricetta_allergeni_proposti`, Libro allergeni (`#/s15/allergeni`). Il vecchio dato «da confermare» si porta con la conferma. **Parziale**: tracce e filtro sulla carta (vedi §10).

### 1.6 Cosa succede quando entra una fattura [C: `gestionale_fatture.alimenta_lotti_da_fattura`, `fatture.importa_fattura_xml`]

Le fatture **non si caricano in Lotti a mano** (nessun import manuale): arrivano dal gestionale contabile (evento `fattura.created` e giro periodico). Per ogni fattura:

1. **Fornitore escluso?** (`carica_decisioni`: decisione canonica sull'anagrafica ERP per P.IVA; poi decisione locale di Lotti; altrimenti incluso): se escluso, la fattura resta contabile e **non** alimenta Lotti.
2. **Data di partenza** (`data_inizio_lotti`, predefinita **01/09/2026**, impostabile): fatture precedenti non entrano (merce già consumata); i lotti nati prima si mettono «fuori gestione» senza cancellare. Senza data leggibile non si esclude.
3. **Tipo documento**: TD02, TD04 (nota di credito), TD05, TD06, TD08 = nessuna merce (`TIPI_DOCUMENTO_SENZA_MERCE`).
4. **Idempotenza**: stesso XML riconosciuto per impronta SHA-256; fattura riconosciuta per numero + P.IVA (o numero + fornitore + data); retry riprende dal registro righe.
5. Salva/aggiorna la fattura (`db.fatture`), crea il fornitore se nuovo, aggiorna la scheda anagrafica (email, telefono, PEC: la PEC va in `email_fattura`, non sovrascrive l'email ordini scelta a mano).
6. **Per ogni riga** (`fattura_riga_key = sha256(fornitore|numero):indice`): 
   - salta righe di **servizio/costo** (`e_servizio`: spese, sconti, trasporto, arrotondamenti);
   - quantità vuota = 1 pezzo; quantità ≤ 0 = non merce (reso, storno);
   - prezzo illeggibile = vuoto (non 0 €);
   - crea un **lotto fornitore** in `lotti_fornitori`: `quantita_disponibile = quantita_acquistata`, `unita_misura` (default PZ), `prezzo_unitario`, `data_fattura`, `fattura_ref`, `origine = fattura_xml`, `solo_magazzino` se il fornitore è «solo magazzino», `esaurito = false`. **Lotto del fornitore** = codice dal tracciato XML (SAIMA: «Id: 617435 - Scadenza: 04/04/2026 - Qt: 2»; Naturissime), altrimenti dalla descrizione («… LOTTO 256»), altrimenti `numero_fattura-indice` (es. `1/10612-11`); la scadenza del fornitore se scritta.
   - se non è un prodotto bar e non è escluso dal registro esclusioni: aggiorna **dizionario prodotti** (giacenze, conteggio acquisti, ultimo prezzo), **listino prezzi** (prezzo di quel fornitore), **mappature ingrediente**, alias.
7. **Magazzino bar**: ogni riga alimentare che corrisponde a un prodotto bar (per nome) o a una categoria bar (ACQUA, BIBITE, SUCCHI, SCIROPPI, BIRRE → «Bibite»; VINO, PROSECCO → «Vini e Bevande»; LIQUORI, AMARI → «Liquori»; CAFFE; MONOUSO; IMBALLAGGI) incrementa lo stock bar con un movimento «carico» idempotente per riga. Le materie prime (farine, latticini, uova) **non** entrano nel bar: restano nei lotti.
8. **Riconciliazione ordine** (§6.3): confronta righe fattura e ordine inviato più recente dello stesso fornitore.
9. A fine ondata: pipeline post-import (prezzi, food cost, manuale HACCP) e `collega_ingredienti_canonico` (collega ingredienti di ricetta ai nomi canonici). Evento `FATTURA_IMPORTATA`.

Un guasto di Lotti non blocca mai l'import contabile.

**Numeri veri** [D]: 1.153 fatture in `fatture`, 6.924 righe lotto, 631 prodotti bar, 3.088 movimenti bar. Esempio riga: «SALSA WORCESTERSHIRE ML.150», lotto `1/10612-11`, da fattura 1/10612 del 27/10/2026, fornitore DI VINCENZO GROUP SRL, quantità 1 PZ.

**Nel nuovo**: **parziale**. Le righe fattura (`fatture_righe`) alimentano `lotti_fornitori` e `magazzino_lotti` con trigger `lotti_trigger_riga`; `lotti_registra_riga`; `lotti_codice_fornitore` (lotto dalla descrizione); esclusioni fornitore (`0267`, `0274`, `0279`) e righe non prodotto (`lotti_non_prodotto`); data di partenza 01/09/2026 identica; la coda «da associare» (`lotti_proposte`, `lotti_associa`). **Manca**: magazzino bar da fattura con categorie, aggiornamento listino prezzi per fornitore al volo [NV], riconciliazione automatica con l'ordine (`ORDINI_DA_COSTRUIRE`: «un ordine si chiude quando c'è la sua fattura» = da fare), pipeline post-import.

### 1.7 Righe non merce e fornitori

- `e_servizio`, `e_merce_alimentare`, `e_non_food_certo` (`classificatore_alimenti.py`): classificatore unico. Bevande e alcolici escono dalla lista ingredienti «da associare» ma la riga non si cancella (`e_bevanda`).
- Fornitore a tre stati di fornitura: «merce», «solo magazzino» (crea lotti con giacenza ma non entra in ricette), «non merce».
- Il vecchio ha 260 fornitori (`fornitori`), 58 schede anagrafiche, 263 decisioni; 88 su 180 fornitori erano esclusi dall'import. [C: docstring `magazzino_fornitore.py`; D: conteggi]

**Nel nuovo**: **presente**: 52 fornitori «merce», 439 «non merce» (17/11/2026), `0274`: due scelte separate «Escludi da Lotti» e «Escludi dal magazzino».

---

## 2. Ingresso

### 2.1 Home tablet (kiosk) e PIN — `#tablet/home` (`TabletHome.jsx`, `KioskLayout.jsx`) [C]

**Scopo**: schermata di partenza del tablet di reparto. Dà accesso con il PIN personale e mostra le card dei reparti.

**Dati letti**: `GET /haccp-auto/turno-oggi` (quante temperature da rilevare) e `GET /supervisor/lotti-in-scadenza?giorni=2` (lotti in scadenza e già scaduti), ogni 5 minuti, solo con una persona identificata. Un dato che non arriva si scrive «dato non disponibile», non 0.

**Card** (in ordine): Pasticceria, Rosticceria, Bar, «Banco: venduto e invenduto», Ricette, Magazzino, Registri HACCP (badge «Responsabile HACCP», con lucchetto). La Lavagna richieste (`#tablet/lavagna`) non ha card ma resta come link diretto per lo schermo del laboratorio. Un pulsante «Gestionale — solo titolare» porta al sito completo.

**Logica del PIN** (`POST /tablet-operatori/login` `{pin}`): 4 cifre = premi Conferma; 6 cifre = verifica automatica. Risposta con `operatore` e `token`. Se il server dorme (502/503/504 o timeout) il tablet **riprova da solo fino a 150 secondi** («Avvio del server in corso…»). 401/403 = «PIN non riconosciuto», il campo si svuota. Troppi errori = blocco (collezione `pin_tentativi`, 5 documenti [D]). Il tablet fa un ping a `/health` ogni 10 minuti per non far dormire Render.

**Tre avvisi sotto l'orologio**, ognuno è un link: «Temperature da rilevare: N» → `#temp_positive`; «Lotti in scadenza entro 2 giorni: N» → Lotti da usare oggi; «Lotti già scaduti: N» → Lotti filtrati sugli scaduti.

**Casi limite**: l'operatore conserva la sessione passando da un reparto all'altro; un link diretto a un reparto riservato (`#tablet/ordini`) senza essere titolare riporta alle card; la sessione titolare si ripristina da `/auth/session`.

**Numeri veri** [D]: 4 operatori in `tablet_operatori` (proiezione HR), 5 tentativi PIN registrati.

**Nel nuovo**: **parziale**. Esistono `magazzino.html` (tablet magazzino con PIN personale a scadenza 3 minuti, 15 minuti di blocco dopo errori, `0133`/`0316`) e `banco.html` (B&B). La **home reparti** del nuovo (`#/s17/home-reparti`, `0450`) è **solo lettura** con conteggi e pulsanti. **Manca**: home tablet con i tre avvisi, card per reparto con PIN, sessione operatore che segue la persona.

### 2.2 Oggi (Dashboard) e Supervisore — `#dashboard` (`DashboardView.jsx`) [C]

**Scopo**: cruscotto del titolare all'apertura.

**Dati letti** (in parallelo, ciascuno con il suo errore): lotti in scadenza entro 7 giorni (max 10), produzioni di oggi, banco di oggi, ordini in bozza e inviati (max 100), ordini hotel (pendenti, da incassare), cruscotto del supervisore (timeout 45 s), sommario alert HACCP, produzione consigliata per domani. Contatore **ordini pendenti** nella barra, riletto ogni 30 secondi.

**Supervisore operativo** (`supervisor_operativo.py`): a ogni apertura calcola una lista di alert con priorità (critica 0, alta 1, media 2, bassa 3), link alla sezione, elenco fino a 60 voci. Soglie: [C]
- **T1/T2** temperature frigo/congelatori non registrate oggi: **critica**, solo dopo le 07:30 locali; vale una rilevazione vera (numero, o «conforme» firmato, o giorno chiuso); la casella aperta vuota non conta.
- **S1** nessuna scheda sanificazione oggi.
- **P1** «nessun lotto registrato oggi» (media; spenta dal toggle «Giorno non produttivo», collezione `giorni_non_produttivi`).
- **A1** ricette senza allergeni (prima prova l'auto-rilevamento, al massimo una volta l'ora; alta se > 5); **A1b** allergeni auto-rilevati da confermare (bassa).
- **A2** fornitori in attesa di qualifica HACCP (alta).
- **A3** lotti scaduti non smaltiti (**media** per pochi, **alta** se > 5, **critica** se > 20; anche un lotto solo si segnala); **A3b** lotti in scadenza entro **2 giorni** (alta; critica se ≥ 3).
- **A4** prodotti comprati ma senza prezzo/kg (media). Un prodotto mai comprato senza prezzo non si segnala.
- **A5** fornitori senza fatture da più di **16 giorni**. **A6** anomalie aperte senza azione. **A7** libretti sanitari in scadenza entro 30 giorni.
- **M1** manuale HACCP non aggiornato; pipeline non eseguita / in errore.
- **olio_oggi** (alta, giorni feriali), **cottura_oggi** (alta se ci sono produzioni), **ricezione_48h** (media se > 3 forniture recenti non verificate), qualifiche fornitori in scadenza (30 gg), alert prezzi ingredienti, prodotti non acquistati, ordini ripetuti, email fornitori mancanti, ordini da convalidare.
- Costanti: fornitore inattivo 16 gg; lotti scaduti tollerati 5; scadenza lotto 2 gg; temperature di allerta del supervisore: frigo positivo -1…8 °C, congelatore -25…-15 °C. (Attenzione: il registro delle temperature usa soglie diverse, vedi §8.2.)
- Un alert si **silenzia** (`/supervisor/silenzia`).

**Casi limite / difetti visti nel codice** [C]: P1 conta i lotti con `data_produzione` uguale alla data ISO di oggi, ma i lotti salvano `dd/mm/yyyy` → il conteggio è quasi sempre 0 e l'alert risulta sempre acceso. `olio_oggi` e `cottura_oggi` confrontano la data ISO con campi `data` che in `produzioni` sono `dd/mm/yyyy`. Sono probabili difetti, non verificati a video [NV].

**Nel nuovo**: **parziale**. `#/s1/stanze` (cinque stanze), `#/s14` e `#/s15` con pulsanti, vista `lotti_haccp_stato` (conteggi veri), anomalie HACCP (`haccp_anomalie`). **Manca** il supervisore con le ~20 regole e le soglie sopra elencate (lotti in scadenza a 2 giorni, scaduti da smaltire, fornitori inattivi, libretti sanitari, ricezione non verificata, ecc.), il silenziamento e le «produzioni di oggi».

### 2.3 Navigazione a sei aree [C: `config/navigation.js`]

Cinque voci sempre visibili: Oggi, Ricette, Lotti e archivio, Magazzino, Acquisti. Sei aree del titolare (barra): **Oggi**, **Acquisti** (Ordini, Fornitori, Prodotti e prezzi), **Magazzino** (Ingredienti da normalizzare, Lotti e archivio, Lotti da usare oggi, Merce ferma, Mappa tracciabilità), **Produzione** (Ricette, Gelati e semilavorati, Materie prime, Produzione consigliata, Storico produzioni, Calcolatore impasti), **HACCP** (14 pagine), **Impostazioni** (5 gruppi). Totale circa 43 voci in cinque gruppi più l'ingranaggio. Ingranaggio in alto a destra solo per il titolare. Pulsante «?» per il tour guidato (primo accesso automatico). Ricerca globale (`/ricerca-globale`).

**Nel nuovo**: **diverso** (21 sezioni della guida del titolare, `SEZIONI` in `public/index.html`); le pagine ci sono quasi tutte (vedi §15).

---

## 3. Produzione

### 3.1 Reparti tablet: Pasticceria, Rosticceria, Bar — `#tablet/<reparto>` (`TabletView.jsx`, `CardProdotto.jsx`) [C]

**Scopo**: l'operatore vede le card dei prodotti del suo reparto, vede cosa c'è già in frigo e produce.

**Dati letti**: `GET /tablet/{reparto}` (reparti validi: pasticceria, rosticceria, altro, bar, magazzino, vendita; `magazzino` risponde vuoto) e `GET /ricette`, `GET /attrezzature/destinazioni`, `GET /task-dipendenti/oggi?reparto=`.

**Logica del filtro prodotti** [C: `ricette.get_tablet`]: tutte le ricette tranne (a) quelle uguali a un **prodotto acquistato** (`_chiavi_prodotti_acquistati`: cornetti Acquaviva ecc. si vendono, non si producono), (b) quelle con `visibile_tablet = false`, (c) quelle il cui reparto effettivo (`_reparto_operativo_ricetta`, dolce/salato corretto) non è questo. Le fonti dei fornitori nel ricettario non diventano prodotti finché non vengono salvate con «Usa in ricetta».
- Per ogni prodotto: **giacenza prodotti pronti** (`giacenza_frigo`, `giacenza_lotti`, riepilogo per unità) dai lotti aperti con quantità > 0, così l'operatore **vede cosa ha già in frigo/abbattitore PRIMA di rifare** (richiesta Enzo 03/07/2026). Poi `tutte_stagioni` e `stagioni_colazione`.
- Gruppi di produzione per reparto (`gruppi_produzione`): pasticceria = colazione, pasticceria, ricorrenze, dolci_secchi, tartellette, crostatine, torte, biscotti, pasticcini; rosticceria = aperitivo_banco, cucina, contorni, colazione_inglese. Categorie rapide: colazioni, dolci_secchi, ricorrenze, natale, pasqua, rosticceria_giorno, pasticceria_classica (rosticceria_giorno non si abbina a colazioni o pasticceria classica).

**Azioni**: tocca una card = apre la scheda Produci (§3.2); «Manda al banco» sui lotti già pronti (§4.2); «Richiedi merce» (apre la richiesta al carrello, §6.1); percorso «Al banco / Riserve / Colazione» (solo pasticceria); «Aggiungi prodotto» (sceglie una ricetta esistente o ne crea una con nome e pezzi per ricetta, `approvata: false`); escludi dalle card (`visibilita-tablet`, solo titolare, con annulla); task del giorno (completa con spunta; i task «haccp» portano a `#tablet/haccp`); ricerca con «Cerca in tutti i prodotti» e «Azzera filtri».

**Nel nuovo**: **parziale**: pagina Produzione (`#/s14/produzione`) con ricetta e quantità, ma senza card per reparto, giacenza dei prodotti pronti visibile, gruppi e categorie rapide, task del giorno, escludi dalle card [NV].

### 3.2 Scheda «Produci» e registrazione (`ModalRegistraLotto.jsx`, `registraLotto/PianoProduzione.jsx`; backend `registra-produzione-lotto`, `servizi/produci.py`) [C]

**Scopo**: una sola schermata con quantità e destinazione; mostra il piano di scarico; registra produzione, lotto ed eventuale etichetta.

**Passo 1 — anteprima** (`GET /ricette/{id}/anteprima-scarico`, non scrive nulla): 
- **Moltiplicatore** della dose: pezzi → `pezzi ÷ porzioni` della ricetta (la resa scritta dal titolare). Kg → `kg × 1000 ÷ massa documentata della dose` (peso totale degli ingredienti, `_massa_impasto`). Se la resa manca → **422 `resa_mancante`**: niente più ripiego su 1 pezzo (prima scaricava una dose intera per ogni pezzo).
- Pezzi devono essere interi; unità solo `pz` o `kg`; quantità positiva e finita, 6 decimali.
- **Lievitazione**: se la ricetta ha `lievitazione_riferimento` e l'operatore dà ore e temperatura di oggi, il lievito di birra si ricalcola (§3.6) prima dello scarico.
- Per ogni ingrediente: richiesto, disponibile, mancante, lotti da cui verrebbe, stato (`ok`, `manca`, `da_abbinare`, `non_a_magazzino`, `senza_dose`), ultimo acquisto, proposte da confermare, proposta di carrello.
- **Massimo producibile** = minimo, sulle righe a magazzino con dose, di `disponibile ÷ dose per unità prodotta` (kg: arrotondato a 2 decimali per difetto; pezzi: intero per difetto). `None` se una riga non ha disponibile calcolabile o due righe condividono gli stessi lotti.
- **Sotto-ricette** (componenti `tipo=sotto_ricetta`): per ogni componente propone il lotto **più vecchio per data di produzione** fra i lotti di *quella ricetta* (per `ricetta_id`, mai per nome), non scaduti e non esauriti; stato `ok`/`insufficiente`/`quantita_da_verificare`/`da_abbinare`/`manca`. Conversione fra g/kg, ml/l, pezzi; famiglie diverse = non convertibile.
- **Allergeni** dalla ricetta (§1.5) e **scadenza prevista** (frigo, giorni, abbattuto, ingrediente critico).
- **Impronta del piano** (hash sha256 di ricetta, versione ingredienti, quantità, data, moltiplicatore, ogni lotto con quantità e giacenza letta + versione, mancanze, componenti).

**Passo 2 — decisioni**: per ogni ingrediente che manca (`serve_decisione`: stato `manca`/`da_abbinare` e mancante > 0,001 o non calcolabile) la scheda chiede una scelta; l'unica che permette di registrare è «**Uso l'ultimo acquisto**» (`ultimo_acquisto`): il lotto dichiara la mancanza e non scala nulla. Alternative: cambiare quantità («Produci N pz»), oppure «**Al carrello**» (richiesta «da valutare», quantità = ⌈mancante ÷ contenuto confezione⌉ letto dall'ultimo acquisto; nessun ordine parte da solo). I chiamanti senza scheda (Produzione del giorno, standard) producono comunque, con decisione implicita `senza_scheda_ultimo_acquisto`.

**Passo 3 — destinazione** (obbligatoria): `banco` (consegna immediata), `frigo` (sceglie un frigorifero censito e attivo), `abbattitore` (sceglie un congelatore censito). Frigoriferi e congelatori devono esistere in `attrezzature_config`: stringa libera = 422 «Destinazione non censita o fuori servizio». Opzioni: scadenza diversa (data), «ricorda durata per questo prodotto», «stampa etichetta».

**Passo 4 — Registra** (`POST /registra-produzione-lotto`): identità sempre dalla sessione (il nome dal client è ignorato); `operation_id` obbligatorio (UUID del tocco). Se `impronta` ≠ impronta ricalcolata → **409 `scorte_cambiate`** con la nuova anteprima, nessuno scarico. Se il giorno è cambiato (oltre mezzanotte) il tablet ricalcola e chiede di ricontrollare. Il testo del pulsante dice cosa succederà: «Registra 12 per il banco», «Registra 12 e stampa etichetta», «Registra 12 senza etichetta», «Scegli cosa fare per …», «Scegli dove va».

**Registrazione a fasi riprendibile** (`operazioni_idempotenti/prod_<operation_id>`; fasi `prenotata → scaricata → lotto_creato → produzione_registrata → fatta`, battito, presa con token; stessa operazione con dati diversi = 409):
1. numero lotto (progressivo, §1.4);
2. per ogni voce del piano `muovi_lotto` con marcatore (operazione + tentativo + lotto + indice): un retry non scarica due volte; se una voce non è più utilizzabile (scaduta, esaurita, non food, fuori finestra) o la giacenza è insufficiente → **compensazione**: si restituisce tutto ciò che questo tentativo ha preso, risposta 409 `scorte_cambiate`;
3. sotto-ricette: prelievo `uso` dal lotto scelto, movimento d'uso nel registro del lotto componente;
4. eventuale salvataggio della durata sulla ricetta;
5. **riordino post-produzione**: per ogni ingrediente scalato aggiorna la giacenza reale in kg nel dizionario prodotti; se esiste `scorta_minima` impostata dal titolare e il residuo è sotto, aggiunge una riga alla **bozza di riordino** (`quantita = max(scorta_minima × 2 − residuo, 1)` kg). Senza scorta minima nessuna bozza. Le mancanze della produzione **non creano più bozze**: vanno al carrello «da valutare» (titolare 10/11/2026);
6. crea il lotto (`origine = produzione`) con movimento «creazione» (se manca l'audit il lotto è `bloccato_audit` e si completa prima di avanzare); evento `PRODUZIONE_REGISTRATA`;
7. scrive la produzione (`produzioni`) con moltiplicatore, lotti scalati, non scaricati, componenti;
8. se destinazione `banco`: crea un record in `vendite_banco` (stato `aperto`) e **chiude il lotto** (quantità 0, `consumato`, genealogia conservata).

**Campi del lotto creato** [C, D]: prodotto, ingredienti, date, `etichetta` = «{nome} - prodotto il giorno {dd/mm/yyyy}», quantità, unità, **costo_totale/costo_pezzo** da `costo_da_consumo` (somma dei lotti consumati × prezzo di fattura; `costo = None` e `costo_da_verificare` col motivo se mancano prezzi o confezioni), destinazione, posizione, `lotti_fornitori` (`lotti_scalati`, `ingredienti_uniti`, `ingredienti_non_a_magazzino`, `ingredienti_senza_dose`…), `ingredienti_non_scaricati`, `scadenza_abbattuto`, `mesi_abbattuto`, `ingrediente_critico`, allergeni, componenti, operatore, `scheda_produzione`.

**Stati e valori**: errori nominati: `resa_mancante` 422, `decisione_mancante` 422, `decisione_non_valida` 422, `scorte_cambiate` 409, `in_corso` 409 (operazione già presa), 423 lotto bloccato, 401 senza identità.

**Numeri veri** [D]: 17 produzioni registrate (13/10–10/11/2026). Le ultime: babà (base) 110 pz e 100 pz in frigo, arancini 5 pz in abbattitore, cornetto sfoglia vuoto 300 pz in abbattitore (con «ricetta senza dose per: croissa» e «giacenza insufficiente: Uova»), Buondì 6 pz al banco con 7 lotti scalati. Quasi tutte con `costo_da_verificare` pieno di «ingredienti senza lotto»: **il costo reale della produzione in pratica non si calcola**.

**Nel nuovo**: **parziale**: `produzione_anteprima`, `produzione_registra` (chiave `request_id`), `produzione_annulla` con storno, lotto interno `P + AAMMGG + numero`, destinazioni `banco/riserve/standard`, modalità `frigo/congelatore/abbattitore/ambiente`, esiti per ingrediente (`scaricato`, `insufficiente`, `senza_nome`, `senza_quantita`, `non_convertibile`, `nessuna_unita`, `saltato`: acqua e ghiaccio saltati), scarico solo se unità convertibile. **Manca**: impronta del piano / 409 `scorte_cambiate`, decisioni per ingredienti mancanti e «ultimo acquisto», proposta di carrello, massimo producibile, sotto-ricette (distinta base), lievito adeguato, destinazione stessa registrata con frigo censito, registrazione a fasi con compensazione, riordino post-produzione, costo reale dal lotto, correzione scarico (`RICETTE_PREZZI_DA_COSTRUIRE`: «Scarico dei componenti e correzione» = da costruire).

### 3.3 Produzione del giorno e produzione standard (colazione) [C: `produzione_giorno.py`, `produzione_standard.py`]

**Produzione del giorno** (`GET/PUT /produzione-giorno`): lista semplice di prodotti e quantità da produrre oggi in un reparto (pasticceria, rosticceria), max 200 righe. Serve solo a preparare la giornata. La produzione vera si registra una riga alla volta con `/registra-produzione-lotto` (un lotto per riga). Una riga **già registrata** (con `lotto_id`) non si modifica né si toglie più. Una riga con ID operazione e senza lotto è «in registrazione» per **120 secondi**: un secondo tablet non può sostituirla. `rilascia` + `rilascia_operation_id` liberano una riga fallita solo se è ancora quella. Collezione `produzione_giorno` (3 documenti [D]).

**Produzione standard / Colazione** (`colazione_template`, `colazione_preferiti`, 4 e 29 documenti [D]): una lista di oggi registrata con gli stessi lotti della produzione singola (`registra_standard`), con identità del comando legata alla lista; le stagioni (`tutte_stagioni`, `stagioni_colazione`) decidono i prodotti della colazione. Percorso «Colazione» solo in pasticceria. Le preparazioni intermedie (basi, bagne) non sono prodotti colazione (`solo_produzione_colazione`).

**Nel nuovo**: **mancante** («Produzione del giorno: lista di prodotti e pezzi per reparto, registrata in un colpo» = da costruire). Esiste la destinazione `standard` nella produzione ma non il modello della lista.

### 3.4 Produzione consigliata — `#produzione_consigliata` [C: `produzione_consigliata.py`]

**Scopo**: suggerisce cosa produrre domani (o una data scelta) dallo storico.

**Formula** (per ogni prodotto con **almeno 2 osservazioni** nello stesso giorno della settimana negli ultimi **90 giorni**; senza dati sufficienti niente consiglio):
1. `quantita = media dei pezzi prodotti` (collezione `produzioni`, stesso giorno della settimana);
2. **invenduto**: se la percentuale media di invenduto (da `vendite_banco` chiuse) è ≥ **20%**, riduce del `min(30%, invenduto% ÷ 2)`;
3. **festivo/ponte** (festività calcolate in `corrispettivi.festivita_imminenti`): +**25%**;
4. **andamento incassi**: variazione % degli incassi delle ultime 2 settimane contro le 2 precedenti; fattore = `variazione ÷ 2` limitato a ±**15%**; si applica solo se ≥ 3% in valore assoluto;
5. stagionale: solo nota nella motivazione;
6. risultato arrotondato; ordinamento per quantità; ci sono anche «più richiesti» e «più sprecati» (top 10).

**Azioni**: ogni suggerimento si **accetta / modifica quantità / ignora**: `POST /produzione-consigliata/decisione`, un solo stato attivo per (data, prodotto), l'ultima vince. Non produce nulla (la produzione resta un atto umano) e non scarica.

**Numeri veri** [D]: con 17 produzioni e 10 vendite al banco in tutto, **quasi nessun prodotto raggiunge le 2 osservazioni**: la funzione oggi darebbe elenco quasi vuoto.

**Nel nuovo**: **mancante** [NV].

### 3.5 Storico produzioni, correzione scarico, annullamento — `#storico_produzioni` [C: `produzioni.py`, `correzione_scarico.py`, `annullamento_produzione_service.py`]

**Storico**: elenco per periodo con lotti scalati, costi, operatore; statistiche e trend (30 giorni), riepilogo (fino a 365 giorni), per giorno.

**Annulla produzione** (`POST /produzioni/{id}/annulla`, motivo obbligatorio): annulla il lotto, restituisce le giacenze scaricate con movimento inverso (mai cancella), conserva il motivo; lo stesso comando con un altro motivo = 409; se il lotto è già stato in parte usato/mandato al banco l'annullo è respinto [NV sul dettaglio].

**Correzione dello scarico** (titolare 06/11/2026, solo admin): per una produzione che ha scaricato con un abbinamento sbagliato. **Anteprima** (predefinita, non scrive): storno lotto per lotto + nuovo scarico per nome nostro come se lo storno fosse già fatto. **Conferma** con l'impronta dell'anteprima (se i dati cambiano l'impronta non torna e non si scrive nulla). Fasi: presa → storno → riscarico → produzione → lotto → applicata; marcatori per lotto (una sola volta); il riscarico applica il piano mostrato; battito: senza battito da `SCADENZA_S` l'operazione è «interrotta» e una nuova conferma la riprende. Lo scarico precedente resta come `lotti_scalati_precedenti`.

**Nel nuovo**: **parziale** (annullamento con storno sì; correzione dello scarico **no**; storico produzioni in `produzioni`).

### 3.6 Calcolatore impasti e lievito — `#calcolatore_impasti` [C: `servizi/lievitazione.py`, `food_cost.py`, `CalcolatoreImpastiView.jsx`]

**Scopo**: la dose di lievito scritta in ricetta vale per UNA lievitazione (ore e temperatura); se cambiano, il lievito va ricalcolato, il resto no.

**Formula «Japi 2»** (lievito di birra fresco): `LB = F · C · (1 + S/200) · (1 + O/300) / ((−80 + 4,2·I − 0,0305·I²) · T^2,5 · H^1,2)`, con F farina in g, I idratazione %, T temperatura °C, H ore, S sale g/litro, O grassi g/litro, **C = 2250**. Campo valido: T 15–35 °C, H 1–96 ore, idratazione 50–100 %, sale e grassi 0–60 g/l.
- **Frigo**: la formula non copre le basse temperature: le ore in frigo si convertono in ore equivalenti a temperatura ambiente con la regola di Hamelman (la velocità di fermentazione si triplica ogni 9 °C circa).
- **Conversioni**: fresco × 1; secco attivo × 0,4; istantaneo × 1/3. Lievito chimico, per dolci, madre, naturale, miglioratore: **non** dipendono da ore e temperatura (esclusi).
- **Nelle ricette** non si usa la formula assoluta: si scala il lievito scritto col **rapporto** fra le condizioni di riferimento della ricetta e quelle di oggi (`fattore_lievito`). Fattore fuori da **0,25–4** = avviso «da provare prima di produrre in quantità». Senza riferimento, il lievito resta com'è e lo stato è `manca_riferimento`.
- **Temperatura dell'acqua**: metodo delle temperature base (TFI × fattori − somma delle altre temperature − attrito). **Mix di farine**: media pesata lineare della forza W.
- Endpoint: `/food-cost/calcolatore-impasto`, `/calcolatore-impasto/mix-farine`, `/temperatura-acqua`, `/ricetta/{id}/lievito`, `/ricetta/{id}/dose-produzione`.

**Nel nuovo**: **mancante** (nessuna traccia in `index.html`; solo la parola in 12 migrazioni di ricette) [NV].

### 3.7 Gelati e semilavorati — `#gelati` (`GelatiView.jsx`, `routers/gelati.py`) [C]

Gelateria: ricette base Ceraldi/Galatea (fornitore reale GELINOVA GROUP SRL, P.IVA 03762010266, dalla fattura 001852/2 del 14/05/2026) con calcolo **lato frontend**; il backend salva invenduti e produzioni. Categorie: crema, frutta, cioccolato. **Invenduto** del gelato (grammi) con esito `rientrato` / `riutilizzato` (recuperato nel rinfuso di un gelato nuovo) / `dismesso`. Produzione di gelato: `totale = recupero + nuovo`, con `recupero = min(totale, richiesto, disponibile)`; ingredienti scalati in proporzione al peso base (`q = quantità / peso_base × peso_nuovo`; «q.b.» non si scala). Crea un lotto (`origine=gelato`) con `crea_lotto`. Collezioni `gelati_invenduti`, `gelati_produzioni` (non presenti tra le collezioni con dati [D]: mai usato).

**Nel nuovo**: **mancante** (1 occorrenza «gelat» in `index.html`) [NV].

---

## 4. Lotti, tracciabilità, etichette

### 4.1 Lotti e archivio — `#lotti` (`LottiList.jsx`, `ModalDettaglioLotto.jsx`, `GET /lotti`) [C]

**Scopo**: elenco dei lotti **prodotti** con ricerca, filtri, azioni e strumenti di tracciabilità.

**Dati letti**: `GET /lotti` con `search` (cerca in prodotto, numero lotto, fornitore, lotto fornitore, data produzione, scadenza, operatore, e dentro lo scarico: fornitore, lotto del fornitore, **numero fattura**, prodotto, ingrediente), `data_da`, `data_a`. Ogni lotto è «normalizzato» fra i due schemi storici (`prodotto`/`prodotto_nome`, `numero_lotto`/`lotto_id`, stato predefinito `attivo`, consumato `false`) e arricchito (semaforo, valore economico). `GET /lotti/{id}/scheda-completa` = gemello digitale con cronologia movimenti, anomalie collegate, ricetta, abbattimento. `GET /lotti/{id}/movimenti` = registro grezzo.

**Filtri e viste**: ricerca testo, intervallo date, «solo scaduti» (arriva dal link della home o dell'alert A3 tramite `sessionStorage`; evento `EVENTO_RICERCA_LOTTI` anche se si è già sulla pagina), deep-link da Verifica dati.

**Azioni dell'utente** (bottoni → cosa fanno):
- **Dettaglio**: scheda con ingredienti, lotti dei fornitori usati (fattura, lotto, quantità), allergeni, cronologia.
- **Stampa etichetta** (con o senza valori nutrizionali: `?mostra_nutrizionali=true`) → §4.5.
- **Smaltisci** (singolo o «tutti gli scaduti» in blocco `smalti-batch`): `stato = smaltito`, `esaurito = true`, motivo `smaltito_scaduto`, data; movimento «smaltimento» con azione correttiva; richiede permesso `smaltimento` (responsabile HACCP, caporeparto, titolare).
- **Annulla / Ripristina lotto** (rettifica reversibile, motivazione ≥ 5 caratteri, storico conservato).
- **Richiamo** per ingrediente (§4.4), **Registro lotti ASL** per intervallo di date, **Registro tracciabilità** (vendite), **Ricalcola tracciabilità** (solo admin, `solo_mancanti=true`: ricostruisce `lotti_fornitori.lotti_scalati` per i lotti storici dal FIFO).

**Stati**: `attivo`, `scaduto`, `smaltito`, `esaurito`, `annullato`, `bloccato_richiamo`, `bloccato_audit` (§1.4).

**Numeri veri** [D]: 87 lotti: 70 «scaduto» storici (feb–ott 2025, importati), 15 «attivo» (10 banco, 3 abbattitore, 2 frigo, tutti nov. 2026), 1 annullato.

**Nel nuovo**: **parziale**: `#/s15/archivio` «Lotti e archivio» (ricerca di un lotto prodotto o di un lotto del fornitore, scadenza e richiamo) e `#/s15/smaltimenti`. **Manca** [NV]: ricerca dentro lo scarico per numero fattura, annullo/ripristino con motivazione, ricalcolo tracciabilità, registro ASL, stampa con nutrizionali.

### 4.2 Azioni su un lotto (tablet e Lotti da usare oggi) [C: `lotti_produzione.py`, `prelievo_lotto_service.py`]

Tutte richiedono un `operation_id` (idempotenza: stesso ID con quantità diversa = 409), registrano un **movimento** nel registro del lotto e rifiutano lotti `bloccato_richiamo`/`bloccato_audit`.

| Azione | Endpoint | Regole |
|---|---|---|
| **Consuma / Usa** | `PATCH /lotti/{id}/consuma` | `quantita` opzionale (consumo parziale; tutto se omessa). `consumato=true` solo a 0. Lotto **scaduto o con scadenza illeggibile = 409** «non utilizzare». |
| **Manda al banco** | `POST /lotti/{id}/manda-al-banco` | pezzi **interi**; scala il lotto, crea un record `vendite_banco` (stato aperto) e un movimento «banco» con documento collegato; la risposta dice da quale frigo/congelatore è stato preso (richiesta Enzo 20/07/2026) per la distinta di movimentazione. |
| **Sposta posizione** | `POST /lotti/{id}/sposta-posizione` | solo verso frigo, congelatore, abbattitore **censiti e attivi** (per il banco usa «Manda al banco»); aggiorna `posizione` e `frigo_numero`; se il movimento di audit non si scrive, annulla lo spostamento (503). |
| **Congela** | `POST /lotti/{id}/congela` | vedi §1.1: nuova scadenza = abbattuto, sposta in congelatore. |
| **Recupera** | `POST /lotti/{id}/recupera` | scala come un consumo ma l'evento è «recupero» (pan di spagna avanzato in una torta nuova); poi l'operatore lo sceglie come componente della nuova produzione (`lotti_componenti`, collega i due lotti per la tracciabilità e il richiamo). |
| **Smaltisci** | `PATCH /lotti/{id}/smalti` | §4.1. |
| **Sblocca richiamo** | `POST /lotti/{id}/sblocca-richiamo` | solo admin, con motivazione; storico dei blocchi `GET /lotti/{id}/blocchi`. |
| **Usa oggi** | `POST /task-dipendenti/lotti/{id}/usa-oggi` | crea **un task al giorno** per il lotto (`scadenza:AAAA-MM-GG:<lotto>`, priorità urgente, «🕐 Usa prima: …»); lotti scaduti o non disponibili = 409. |

**Nel nuovo**: **parziale** [NV]: Magazzino ha Preleva / Ordina / Butta (`magazzino_preleva`); per i lotti prodotti esistono produzione/annullamento e banco (`banco_invia`, `banco_invio_annulla`). **Manca**: spostamento tra frigoriferi, congelamento, recupero con `lotti_componenti`, task «Usa oggi», sblocco richiamo.

### 4.3 Lotti da usare oggi — `#cosa_usare_oggi` (`CosaUsareOggiView.jsx`, `GET /lotti/cosa-usare-oggi`) [C]

Scopo: dire all'operatore cosa va usato prima. Il server legge i lotti **aperti** con quantità > 0 e li divide:
- **utilizzabili** (scadenza valida e non passata): ordinati per **giorni alla scadenza crescenti**, poi per valore economico decrescente;
- **scaduti** (giorni < 0): ordinati dal più scaduto;
- **da verificare** (scadenza assente o illeggibile).
Card con semaforo (verde/giallo/arancione/rosso/grigio), quantità, valore, posizione. «Usa oggi» solo sugli utilizzabili; «Smaltisci» sugli scaduti; menu `…` con Sposta frigo, Congela, Manda al banco, Recupera, Smaltisci. Dalla home si può arrivare con il filtro «entro 2 giorni» (`cosa_usare_entro_giorni`).

**Nel nuovo**: **mancante** come pagina; l'archivio mostra le scadenze [NV].

### 4.4 Mappa tracciabilità, ricerca e richiamo (recall) [C: `tracciabilita.py`, `servizi/tracciabilita.py`, `lotti_produzione.py`]

**Tracciabilità** (`/tracciabilita/ingrediente|fornitore|fattura|lotto/{numero}|senza-origine`): «con quella farina quanti prodotti ho fatto» e «da dove veniva la farina di questo dolce». Legge le origini da due fonti: (1) `lotti_fornitori.lotti_scalati[]`, il collegamento **esatto** scritto dallo scarico (id, fornitore, fattura, quantità); (2) il testo `ingredienti_dettaglio[]` nella forma `«PRODOTTO … - FORNITORE n° fatt NUMERO - DATA»`, marcato `origine: testo` (ricostruzione, non prova). Una riga senza « n° fatt » esce in `senza_origine`: davanti a un'ispezione è il buco da conoscere. Si leggono fino a 5.000 lotti e si filtra in memoria. La pagina «Mappa tracciabilità» mostra il grafo da ingrediente a prodotti.

**Richiamo** (`/lotti/recall/cerca?ingrediente=…&mesi=2&fornitore&frigo&data_da&data_a`): cerca in `ingredienti_dettaglio` (regex sul nome, prima 60 caratteri; se nulla, le prime 3 parole lunghe), di default negli **ultimi 2 mesi**. `/lotti/recall/per-lotto-fornitore` cerca per lotto del fornitore. `/lotti/recall/scheda` = scheda stampabile del richiamo.
**Esegui richiamo** (`POST /lotti/recall/esegui`, solo admin, motivo): salva in `richiami_eseguiti` (stato `aperto`) e **blocca nel backend** tutti i lotti coinvolti (`stato = bloccato_richiamo`, `richiamo_ref`, `blocchi_lotti`, movimento «recall»): niente più produzione, banco o trasferimenti finché un admin sblocca con motivazione (decisione Enzo 24/07/2026). `PATCH …/concludi` chiude il richiamo con azione correttiva.

**Registro lotti ASL** (`/registro-lotti-asl?data_inizio&data_fine`, `/registro-lotti/{anno}/{mese}` HTML e CSV, annuale): tabella dei lotti con tutti gli ingredienti, lotto fornitore e fattura; ordinata per data vera (dd/mm/yyyy o ISO), la più recente per prima; limite 50.000 lotti. Un lotto senza prodotto o con prodotto «-» (es. colazione Acquaviva in vendite_banco) è saltato.

**Nel nuovo**: **parziale**: archivio con ricerca per codice P…, ricetta, ingrediente, lotto fornitore e fattura + blocco richiamo (`#ar-richiamo`, 5 occorrenze «richiamo»). **Manca** [NV]: richiami eseguiti con blocco e chiusura, scheda stampabile, registro lotti ASL mensile/annuale/CSV, `senza_origine`.

### 4.5 Etichette e stampa [C: `stampa.py`, `etichette.py`, `stampanti.py`, `utils/stampaEpson.js`]

**Etichetta lotto POS 80 mm** (`GET /stampa/lotto/{id o numero}` HTML, `/dati` JSON, `/escpos` ESC/POS grezzo). Contenuto, dall'alto: **LOTTO** + numero (grande), **QTA**, PRODOTTO, PRODUZIONE, **SCADENZA** (in grassetto), SCAD -18 °C (se c'è la scadenza abbattuto), FRIGO, poi «INGREDIENTI + TRACCIABILITÀ» con una riga per ingrediente `FORNITORE | INGREDIENTE (xN) | FATTURA | DATA FATTURA`, note catalogo, «{PRODOTTO} - {data}», «Stampato: gg/mm/aaaa hh:mm», «Reg. CE 178/2002», e in fondo **«!!! ALLERGENI !!!»** con l'elenco e «Reg. UE 1169/2011», oppure «NON CONTIENE ALLERGENI DICHIARATI».
- **Ingredienti ordinati** con quelli che portano allergeni in evidenza (`ordina_ingredienti`); ingredienti ripetuti contati («x2»).
- **Se il lotto non ha scarico congelato** (`lotti_scalati` vuoto), l'etichetta lo risolve **al volo dal FIFO attivo** (`peek_lotto_fifo_attivo`) e lo marca `ricostruita_da_fifo`: non tocca i lotti con scarico reale. L'ultimo acquisto registrato allo scarico vince sul FIFO di oggi. La fattura mancante si legge da `lotti_fornitori`.
- Gli allergeni dell'etichetta si ricalcolano dal testo ingredienti + allergeni_testo con un elenco di parole proprio (`ALLERGENI_KW`) **diverso e più corto** di quello delle ricette (§1.5). [C: rischio di discordanza]
- **Etichetta allergeni da banco** (`/etichette/allergeni/{ricetta_id}`, 100×70 mm, con icone per ognuno dei 14; `/allergeni-batch?reparto=` tutte le etichette del reparto), **etichetta lotto con tracciabilità** (`/etichette/lotto/{id}`, pagina con tabella ingrediente/fornitore/fattura/lotto fornitore).
- **Modalità di stampa per dispositivo** (salvata nel browser): `finestra` (stampa del browser), `agente` (PC con agente locale), `epson` (stampa diretta **dal tablet** alla Epson TM-T20III di rete in https porta 443, XML ePOS-Print, raster 1 bit larghezza 576 punti = 80 mm a 203 dpi; l'IP viene sempre dalla configurazione, mai scritto nel codice), `rawbt` (app Android RawBT). Stampanti in Impostazioni › Stampanti (`stampanti_config`, 4 documenti [D]), con **coda di stampa** (`coda_stampa`, 14 [D]): `POST /stampanti/coda`, `GET /coda/pendenti`, `POST /coda/{id}/esito`; la stampante si può associare a una categoria.
- Con la scheda Produci la stampa è una spunta; per la destinazione `banco` non c'è etichetta.

**Nel nuovo**: **presente in gran parte**: tabella `etichette_stampe` (stampa vs ristampa, copie 1–100, operatore), RPC `etichetta_registra`, destinazione «banco» senza etichetta, stampa su finestra o Epson diretta (12 occorrenze «epson»). **Manca** (da `RICETTE_PREZZI_DA_COSTRUIRE`): sull'etichetta «prodotto come scritto in fattura, numero e data fattura e quantità consumata per ogni ingrediente»; etichette allergeni da banco in batch [NV]; coda di stampa e agente PC [NV].

### 4.6 Banco: venduto e invenduto — `#tablet/vendita` (`VenditaBancoView.jsx`, `vendita_banco.py`) [C]

**Scopo**: la sera, per ogni prodotto portato al banco, si scrive quanto è rimasto (invenduto): il sistema calcola il venduto.

**Dati scritti** (`vendite_banco`): `prodotto_id`, nome, reparto, `pezzi_prodotti`, `unita_misura` (`pz` o `kg`), `data`, `lotto_id`, `numero_lotto`, operatore, `consumo_immediato`, stato `aperto` → `chiuso`.

**Logica**: `POST /vendita-banco/registra` crea il record (idempotente se c'è un operation id: stesso UUID v5). `PUT /{id}/invenduto` `{pezzi_invenduto}`: deve essere ≥ 0 e ≤ prodotti, **intero se l'unità è pz**; `pezzi_venduti = max(0, prodotti − invenduto)`; stato `chiuso`; firma di chi chiude; se ci sono invenduti e il record è legato a un lotto scrive il movimento **«rientro_invenduto»** nella vita del lotto (produzione → banco → invenduto). `PUT /{id}/riapri` riapre per correggere.
- `consumo_immediato = true`: nasce già chiuso con venduti = prodotti.
- **Statistiche**: totale prodotto, venduto, invenduto per prodotto; per giorno; **trend giornaliero** (30 giorni); **report sprechi** per giorno/mese/anno: `costo_sprecato = invenduto × (costo_totale ÷ pezzi_produzione)` della ricetta (stesso nome), `pct_sprecato = invenduto ÷ prodotto × 100`, escluse le righe in kg.
- **Registro tracciabilità ASL** per periodo, e `tracciabilita-lotto/{id}`.

**Casi limite**: il costo sprecato è calcolato sul `costo_totale` salvato nella ricetta, che nel vecchio è **0 per tutte le 243 ricette** [D] → il report dà sempre costo 0. Il lotto prodotto «al banco» viene chiuso (quantità 0) e il pezzo vive solo in `vendite_banco`.

**Numeri veri** [D]: 10 record (13/10–02/11/2026).

**Nel nuovo**: **presente** (migrazione `0151`): `banco_invii`, `banco_vendite` («vendite al banco = mandati al banco − avanzi», scarto = mandati − venduti), RPC `banco_invia`, `banco_invio_annulla`, `banco_chiusura_registra` (oltre i mandati o data futura = errore; si può chiudere il giorno dopo; riregistrare corregge). **Manca** [NV]: movimento «rientro_invenduto» sul lotto, report sprechi con costo, trend.

---

## 5. Magazzino

### 5.1 Magazzino (hub) — `#movimenti_magazzino` (`MagazzinoHubView.jsx`, `MagazzinoBarView.jsx`, `ControlloMagazzinoView.jsx`, `magazzino_unificato.py`) [C]

**Scopo**: un solo posto dove cercare un prodotto, vedere la giacenza e prelevare o ordinare. Due schede: **«Cerca, preleva o ordina»** e **«Storico movimenti»**.

**Dati letti**: `GET /magazzino/prodotti-unificati` unisce due fonti:
1. **Bar** (`magazzino_bar_prodotti`: bibite, caffè, monouso, rosticceria acquistata, 631 voci): `stock` in pezzi, soglia minima, categoria, pezzi per collo.
2. **Fornitori** (`lotti_fornitori`, le righe di fattura): **una riga per prodotto** (non per lotto). Righe scritte diversamente che arrivano allo stesso nome e alla stessa unità si fondono; lo stock è la somma; la scadenza mostrata è la **più vicina**; la riga espone il lotto FIFO (data fattura più vecchia) per lo scarico e l'«ultimo acquisto» (fattura, data, quantità, lotto e scadenza del fornitore).
- Filtri: categoria (CATEGORIE_FORNITORI: Semilavorati, Farine/Cereali, Latticini, Creme/Paste, Cioccolato, Zuccheri, Lieviti, Oli/Grassi, Uova, Frutta/Noci, … categoria dal nome), fonte, ricerca (senza accenti su nome, nome originale, fornitore, categoria), «solo disponibili», anno di fatturazione, «anche esauriti» (per ordinare un prodotto finito), vista gestione (tutto, anche non-food).
- **Ordinamento**: prima i prodotti **sotto soglia**, poi quelli che scadono **entro 14 giorni**, poi per categoria e nome.
- **Override per prodotto** (`magazzino_overrides`, 3 [D]): nome, categoria, visibilità decisi a mano; `nome_ingrediente_auto` dai nomi confermati.

**Azioni**:
- **Preleva** (`POST /magazzino/scarico`): 
  - bar → `applica_movimento_stock` (`$inc` atomico, movimento «scarico» con stock dopo);
  - fornitori → **FIFO a cascata**: la lista mostra lo stock totale, lo scarico può consumare oltre il lotto più vecchio, in ordine di `data_fattura` poi scadenza, a prescindere dal fornitore; **solo acquisti recenti** (1 mese uova/latte/latticini, 3 mesi gli altri; se restano solo acquisti vecchi errore 400 «restano in magazzino»); **ogni lotto con il proprio fattore collo** (X24 e X12 non si mescolano; lotti sfusi in kg esclusi se la lista mostra pezzi); se la quantità supera il disponibile totale errore 400 con la quantità disponibile; scrive un movimento per lotto in `magazzino_movimenti_fornitori` (tipo scarico, metodo `fifo`, operatore, nota).
- **Ordina**: mette in carrello (la giacenza non cambia).
- **Butta**: smaltimento con motivo.
- **Storico movimenti**: `GET /magazzino/movimenti` (bar e fornitori), con operatore, filtri per periodo.
- **Soglie** (`GET /magazzino/soglie`, `PUT /soglia`, solo admin): scorta minima e **scorta critica** per materia prima (campi `scorta_minima`, `scorta_critica` del dizionario). `stato_scorta`: senza soglia nessun avviso («20 kg di farina sono tanti per una casa e niente per un laboratorio»); stock ≤ 0 = **esaurito — ordinare immediatamente**; stock ≤ critica = **ordinare subito** («rimangono N kg»); stock ≤ soglia = **sotto scorta** («scorta minima X»).

**Numeri veri** [D]: delle 6.924 righe `lotti_fornitori`, solo **479** sono vive (non esaurite, non fuori gestione, con `quantita_disponibile`), e **solo 14 hanno una scadenza**. 730 righe hanno la forma «ricezione» (campi `lotto`, `fornitore_nome`, senza `quantita_disponibile`): sono nate dalla Ricezione merce (§6.8) e **il FIFO non le vede**.

**Nel nuovo**: **presente in gran parte** (`0110`, `0111`, `0152`, `0133`): vista `magazzino_lotti`, vista `magazzino_articoli` (678 articoli in giacenza, lotti raggruppati per articolo del fornitore anche senza nome nostro), RPC `magazzino_scarica` (FIFO per nome nostro con finestra 1/3 mesi, lock, chiave) e `magazzino_preleva(righe[], quantità, nota, chiave)`; schede **In magazzino / Carrello / Movimenti**; tre azioni distinte **Preleva / Ordina / Butta**. **Manca** [NV]: magazzino bar (631 prodotti con stock e movimenti propri, richieste dei reparti, collo/pezzi, rettifica inventario), scorta critica a tre livelli, override nome/categoria, filtro per anno, merce con scadenza entro 14 giorni in alto.

### 5.2 Magazzino bar, richieste dei reparti, Lavagna [C: `magazzino_bar.py`, `TabletView` «Richiedi merce»]

- **Carico** (`POST /magazzino-bar/carico`): quantità in colli (casse) o pezzi (`pezzi_per_collo`), nota «Fattura n. …»; nasce anche dall'import fattura (§1.6).
- **Scarico** (`POST /scarico`) e **rettifica inventario** (`/prodotti/{id}/rettifica`: imposta lo stock a un valore; il movimento registra la differenza).
- **Richieste dei reparti** (`POST /richieste`): il bar chiede un rifornimento (es. 1 cartone di Prosecco); compare sulla **lavagna** del tablet Magazzino (stato `aperta`). L'operatore tocca **OK** = presa: `PUT /richieste/{id}/ok` fa un **claim atomico** (`aperta → in_evasione`: un doppio tocco non scarica due volte il cartone), scarica lo stock con un movimento, la richiesta diventa `evasa` (`prelevato_da`, `stock_dopo`); in caso di errore torna `aperta`. Poi, se lo stock scende sotto soglia, il riordino automatico crea la bozza.
- `GET /piu-usati` (i 12 prodotti più scaricati), `/movimenti/oggi`, `/filtri`, `/report-giacenze` (HTML stampabile).
- **Soglie suggerite** (`GET /soglie-suggerite`): soglia = media della quantità di un acquisto tipico dalle fatture (arrotondata per eccesso, minimo 1); si applica con `/applica` (`solo_mancanti`: non sovrascrive quelle a mano); copia anche `quantita_riordino`.
- **Colli**: `PATCH /prodotti/{id}/collo` e `/colli-bulk` (pezzi per cassa, anche dal nome: «X24»).
- **Pulizia non merce** (`/pulizia-non-merce` GET/POST, admin): trova e rimuove prodotti bar che non sono merce.
- **Linea** (`/linea`): configurazione della linea bar. **Riordina sotto soglia** (`POST /riordina`).
- **Accorpa categoria** (`/accorpa-categoria`, annullabile).
- Lavagna **richieste** a carrello: `POST /ordini-fornitori/carrello-sospesi/richieste` (reparto, prodotto o testo libero, quantità, nota); `GET …/richieste-mie` (storico del reparto), scorciatoie personali.

**Numeri veri** [D]: 631 prodotti bar, 3.088 movimenti; 2 richieste, 3 movimenti fornitori.

**Nel nuovo**: **parziale**: Lavagna magazzino (`#/s14/lavagna`, `0133`: voce con nome nostro o testo libero, quantità, unità; presa con PIN personale con sessione 3 minuti, FIFO, registra chi), «Richieste da ordinare». **Manca** il magazzino bar come anagrafica con stock in pezzi/colli e rettifica inventario [NV].

### 5.3 Materie prime, Merce ferma, Controllo magazzino

- **Materie prime** (`#materie`, `MateriePrimeList.jsx`, `materie_prime.py`): elenco dei prodotti acquistati e che servono alle ricette (lettura da `lotti_fornitori`, «una sola fonte»). [NV sui dettagli]
- **Merce ferma** (`#merce_ferma`, `servizi/merce_ferma.py`): materie prime **comprate e mai scaricate** da nessuna produzione. Sui dati veri del 27/09/2026: 1.115 righe tutte «disponibili» ma consumate da mesi. Mostra ciò che è fermo da più di N giorni (N lo sceglie chi guarda); **chiude** solo su richiesta esplicita: la riga non si cancella, diventa `esaurito` con `chiuso_senza_scarico` (motivo `merce_ferma_senza_scarico`, chi, quando e quantità che aveva) → **annullabile** (`/riapri?chiuso_il=`). Scheda «Merce ferma e dosi» mostra anche le ricette senza dosi.
- **Controllo magazzino** (`ControlloMagazzinoView.jsx`): scheda «Storico movimenti» del magazzino.

**Nel nuovo**: **mancante** per Merce ferma (0 occorrenze) [NV].

---

## 6. Acquisti

### 6.1 Ordini — `#ordini` (`OrdiniView.jsx`, `routers/ordini_fornitori.py`) [C]

**Scopo**: preparare, inviare e controllare gli ordini ai fornitori. Titolare-only sul tablet.

**Struttura** (barra in basso Compra / Carrello / Da inviare):
- **Compra**: sezioni *Articoli da riordinare* (catalogo dal dizionario con prezzo/kg e giacenza), *Cataloghi fornitori*, *Scorte da reintegrare (N)*, *Da ricette* (fabbisogno), *Confronto*, *Giacenze*.
- **Ordini**: *Da inviare* (bozze e carrello), *Ordini inviati e archivio* (storico), *Analisi*, *Da completare* (decisioni).

**Dati letti**: `GET /ordini-fornitori/prodotti-suggeriti` (dizionario con `prezzo_kg > 0`, esclusi gli articoli del registro esclusioni; `sotto_scorta = disponibile < 1 kg` se la scorta minima è 0, altrimenti `disponibile < scorta_minima`; ordine: sotto scorta prima, poi `conteggio_acquisti`), `GET /ordini-fornitori?stato=…`, `/count-pendenti` (badge, ogni 30 s), `/carrello-sospesi`, `/bozza-di-oggi`, `/da-controllare`, `/centro-operativo`, `/storico/riepilogo`, `/analisi-xml`, `/modelli/elenco`.

**Fabbisogno da ricette** (`fabbisognoRicette.js`): per ogni ricetta `quantità × porzioni richieste ÷ porzioni base`; ingredienti uguali (stesso nome e unità normalizzati) si sommano fra ricette; kg→g, l→ml. Regole di sicurezza: una **dose mancante non è zero** (resta in `senzaDose`), una **resa non indicata** non vale una porzione (`senzaResa`), una **giacenza sconosciuta** lascia il «da ordinare» a `null`, un'unità di acquisto senza conversione documentata non produce quantità.

**Creazione ordine** (`POST /ordini-fornitori`): `source` = `tracciabilita`, `manuale`, `ordini_app`, `riordino_auto`, `ripeti_ordine`, `catalogo*`. Righe con quantità, unità, fornitore, prezzo ultimo, IVA (`arricchisci_iva_righe`: aliquota da dizionario, **null se sconosciuta**, mai 22% presunto), omaggi (verifica saldo omaggi Acquaviva). Totali: imponibile, IVA, totale, `righe_senza_prezzo`, `righe_senza_iva`. Le aggiunte da cataloghi si fondono nella **bozza del giorno dello stesso catalogo**. Chiave di idempotenza (`idempotency_key`), comandi con impronta, riserva delle richieste dei reparti.

**Calendario fornitore** [C: `servizi/pianificazione_ordini.py`]: giorni di consegna, `lead_time_giorni` (0–30), `ora_limite_ordine` (se superata, +1 giorno), chiusure, festività/ponti. Si cercano le **prime due consegne utili** nei prossimi 60 giorni; copertura = `max(7, min(giorni fino alla seconda consegna, 21))`; senza calendario compilato copertura standard 7 giorni; nessuna consegna utile = 21 giorni e «revisione manuale».

**Quantità** (`applica_fattori_quantita`): `qta_base × max(1, min(copertura/7, 3)) × fattore vendite (0,75…1,30)`; per pezzi/colli arrotondata per eccesso.

**Invio** (`servizi/invio_ordini.py`, `email_ordini.py`): email (con PDF), **WhatsApp** (testo), telefono; contatti dalla scheda fornitore (email ordini, agente, telefono). L'invio è un **piano congelato** con claim e impronta: stati `bozza → confermato → inviato_fornitori | inviato_manualmente`, annullato; un invio dall'esito incerto si risolve a mano con fonte (documento, verifica operativa, dichiarazione amministrativa) e attestazione. `conferma` e `conferma-righe`, `riporta-al-carrello`, `elimina`, `ripeti` (bozza da verificare, prezzi non copiati), `modello` (ordini ricorrenti, riferimenti senza prezzi), `contestazione` (consegne parziali e scostamenti, prove canoniche).

**Analisi** (`storico_ordini.py`): periodo, per fornitore e mesi con grafico a barre, CSV; **conta l'ordinato, non la spesa** (il costo previsto non è mai presentato come spesa pagata).

**Aggiorna prezzi aperti** (`POST /aggiorna-prezzi-aperti?fonte=`): ricalcola i prezzi delle righe degli ordini aperti dalla fattura XML (riga con codice/nome/dimensioni simili) o dal listino Acquaviva.

**Numeri veri** [D]: 24 ordini: **11 bozze `riordino_auto` (32 righe, quasi tutte «DA ASSEGNARE», `righe_senza_prezzo` 19 su 19)**, 12 annullati (10 `ordini_app` + 2 auto), **1 inviato** (7 righe). Esempio bozza: «Farina 00» 1 kg, «sotto scorta dopo produzione brioche Classica Mignon (residuo 0.00 kg)», fornitore DA ASSEGNARE, prezzo 0.

**Nel nuovo**: **parziale** (`0131`, tabelle `ordini`, `ordini_righe`, `ordini_carrello`, `ordini_richieste`, RPC `ordine_crea/invia/annulla`, `ordini_carrello_aggiungi/quantita`; `docs/ORDINI_DA_COSTRUIRE.md`). **Fatto**: catalogo per fornitore dalle fatture con ultimo prezzo e data (avviso oltre 6 mesi), carrello per fornitore, invio WhatsApp/email/telefono con contatti, nota, storico con annullo e motivo, lavagna richieste, confronto prezzi. **Da costruire** (elenco del nuovo): scorte minime con avviso e carrello, abbinamento fattura ↔ ordine (un ordine si chiude con la sua fattura), confronto ordine/fattura e contestazioni, modelli d'ordine, ripeti, PDF dell'ordine, «Da decidere», analisi per periodo/fornitore, CSV, aumenti di prezzo, importa listino.

### 6.2 Riordino automatico (bozze) [C: `esegui_riordino_automatico`]

**Motore unico** (sostituisce il vecchio job 08:00), tocca **due universi**:
- **Bar** (`magazzino_bar_prodotti`): scatta se `stock ≤ soglia_minima` (> 0) **oppure** se `stock < consumo medio giornaliero × 7` (consumo reale dagli scarichi degli ultimi **28** giorni: `GIORNI_STORICO_CONSUMI=28`, `GIORNI_COPERTURA=7`). Quantità = **il maggiore** fra `quantita_riordino` (o `ceil(soglia×2 − stock)`) e `consumo×7 − stock`; minimo 1.
- **Materie prime** (`dizionario_prodotti` con `scorta_minima > 0` e `conteggio_acquisti > 0`): se `disponibile_kg < scorta_minima` → `max(scorta×2 − disponibile, 1)` kg.
- Saltati i prodotti già in un ordine aperto (dedup incrociata per id e nome) e gli articoli esclusi dal registro esclusioni.
- **Miglior fornitore**: dal comparatore (`_comparatore_60gg`, prezzi storici da `prodotti_master`, ultimi 60 giorni); se manca «DA ASSEGNARE». (TODO nel codice: passare al motore unico `confronto_fornitori`.)
- Per fornitore applica il **calendario** (§6.1) e il fattore da corrispettivi; fornitori con `procedura_ordini_attiva = false` sono sospesi.
- **Mai invio automatico**: crea solo bozze, **una per fornitore al giorno** con id stabile `riordino-auto:AAAA-MM-GG:<hash>`; se la bozza esiste si aggiungono le righe nuove; se è già confermata va in «revisione manuale».
- Anteprima a vuoto (`dry_run`): mostra motivo, giacenza, soglia, prezzo per riga.
- **Dopo una produzione**: il residuo vero va nel dizionario; sotto la scorta minima impostata → bozza (vedi §3.2). Le mancanze di produzione vanno al carrello «da valutare» e non creano bozze.
- Festività: `corrispettivi.festivita_imminenti` avvisa di anticipare gli ordini quando la consegna cade su un festivo o un ponte (§6.7).

**Nel nuovo**: **mancante** il riordino automatico; c'è `scorte_minime` (`scorta_salva`, `scorta_controlla`, trigger `trg_scorta_dopo_scarico`, `0133`): quando un nome nostro scende sotto la soglia entra nel carrello l'articolo preimpostato con la quantità preimpostata (titolare conferma e invia, ordine diviso per fornitore). **Manca**: consumo reale a 28 giorni, calendario fornitore, fattore corrispettivi, dedup, copertura 7 giorni.

### 6.3 Riconciliazione fattura ↔ ordine [C: `riconcilia_fattura_con_ordine`]

Chiamata a ogni import fattura. Cerca gli ordini **inviati** (stati `inviato_fornitori`, `inviato_manualmente`, `inviato`) dello stesso fornitore con data ≤ data fattura; se più ordini contengono gli articoli → alert `ORDINE_FATTURA_TO_VERIFY` («Fattura con più ordini candidati»), non sceglie; se uno solo, **claim** sul documento e confronto riga per riga: `ricevuto`, `mancante`, scostamenti di **prezzo** e di **quantità**; stato ordine → `ricevuto` o `ricevuto_parziale`; i prodotti ordinati ma assenti in fattura generano alert. Idempotente per `riconciliazione.fattura_id`. La **Ricezione merce** (§6.8) fa una chiusura analoga per prodotto.

**Nel nuovo**: **mancante** (esplicito in `ORDINI_DA_COSTRUIRE`).

### 6.4 Fornitori — `#fornitori` (`FornitoriList.jsx`, `SchedaAnagraficaModal.jsx`, `fornitori*.py`) [C]

- **Elenco** da `fornitori` (260 [D]) con ultima fattura, numero fatture, stato (merce / solo magazzino / non merce / escluso), alert A5 se inattivo da più di 16 giorni.
- **Scheda anagrafica** (`fornitori_anagrafica`, 58 [D]): email ordini, email fattura (PEC), telefono/cellulare, agente, **giorni di consegna** (settimana strutturata), `lead_time_giorni`, `ora_limite_ordine`, `giorni_chiusura`, `chiusure_programmate` (periodi dal/al), `procedura_ordini_attiva`, modalità di pagamento.
- **Qualifica HACCP** (`fornitori_qualifica.py`): stato `in_attesa_verifica` / approvato, **validità 12 mesi**, approvazione singola, a blocchi o automatica, rinnovo annuale, alert di scadenza a 30 giorni (A2, qualifiche).
- **Fornitori documentati / rivendita** (`fornitori_rivendita`, 3 [D]): chi vende prodotti già pronti; omaggi Acquaviva; schede (`fornitori_schede`); duplicati (`fornitori_dedup`, `DuplicatiMergePanel`: unione dei doppi); reclami (`reclami_fornitori`: **reclamo automatico** da ricezione non conforme o respinta).
- **Fornitori e inclusione nel magazzino** (Impostazioni): per P.IVA con motivo (servizi/utenze, non alimentare, consumo diretto, occasionale; per inclusione: vende merce alimentare, serve la tracciabilità, escluso per errore) con storico; «escludere non cancella niente: le fatture restano contabili, i lotti già creati restano; cambia solo se le fatture nuove entrano in Lotti; includere riaccoda le fatture ancora da prendere».

**Nel nuovo**: **presente in gran parte**: anagrafica fornitori unica (`0124`), contatti (`fornitori-contatti`), metodi di pagamento, due scelte «Escludi da Lotti» e «Escludi dal magazzino», qualifica in `index.html` (7 occorrenze). **Manca** [NV]: calendario di consegna e blocco ora limite, qualifica a 12 mesi con rinnovo, reclami automatici, unione doppioni.

### 6.5 Prodotti e prezzi — `#prodotti` (`ProdottiHubView.jsx`) [C]

Sei schede: **Prezzi e associazioni** (Confronto), **Gestione prodotti**, **Listino**, **Cataloghi**, **Sconti merce**, **Fonti fornitori** (solo titolare); pulsante «Apri ordini».

**Confronto prezzi** (`servizi/confronto_fornitori.py`, motore unico, identità fornitore = P.IVA canonica): un **articolo** = marca + prodotto + formato + confezione. Il formato si legge dal testo: `CL.50` = `50CL` = `ML500` = 500 ml; `LT.1,5` = `CL.150`; `KG.3X6` = 3 kg per 6 pezzi; `CTX24`/`X24` = 24 pezzi; i numeri di lotto (`L.372`, `LOTTO 111`) **non sono litri**. Prezzo per kg / litro / pezzo. **Stesso formato e stesse parole = stesso articolo certo**; parole di un fornitore tutte contenute nell'altro = probabile. Se in un gruppo i prezzi per pezzo distano **più di tre volte** le unità non sono confrontabili: **nessun migliore** (dichiarato). Entrano anche i **listini** (`origine = listino`, prezzo dichiarato con data, mai confuso con un prezzo pagato). **Lettura AI** (`lettura_articoli_ai`) legge ogni descrizione una volta sola per formato/marca (abbinamento `abbinato_ai`, una persona lo scioglie con `esito = diverso`). Importi in `Decimal` a 4 decimali. Decisioni salvate in `confronto_fornitori_decisioni` (213 [D]). Adattato da «Ceraldi Ordini» di Valerio: confronti **solo XML**, aliquota sconosciuta resta null, niente risparmi teorici presentati come spesa.

**Gestione prodotti** (`GestioneProdottiView`, `magazzino/gestione-prodotti`): nome, categoria, scorta, flag non-food; **Prodotti master** (`prodotti_master`, 8.022 [D]: nome canonico, alias, codici, prezzi storici per fornitore, miglior prezzo a 60 giorni).

**Listino** (`listino.py`): per prodotto `prezzi {fornitore: prezzo}` e `miglior_fornitore`; letto dalle fatture XML canoniche; 1.460 prodotti [D].

**Cataloghi** (`ProdottiVenditaView`, `prodotti_vendita`): prodotti in vendita (243 [D]) con prezzo vendita, costo di produzione, margine %, IVA, allergeni, fonte (`interno`/`acquaviva`), stagionale, visibile tablet/ricette. Formule §7.3.

**Sconti merce / Omaggi** (`sconti_merce`, 278 [D]): merce **gratuita** ricevuta dai fornitori: data, fornitore, prodotto, cartoni, pezzi per cartone, valore unitario, valore totale, fattura collegata; riepilogo mensile e annuale del valore. Nell'import fattura le righe a **prezzo ≤ 0** non diventano lotto (sono omaggio, `sconti_merce`).

**Fonti fornitori / Cataloghi esterni** (admin): scraping di MEPA Alimentari (WooCommerce), SAIMA, IRCA, forno (`catalogo_forno_prodotti`, 1.573), siti fornitori (`fonti_catalogo_esterne`, 16); in background con cache; foto in `foto_catalogo` (2.402). **I cataloghi «Prodotti generali», Mavolo, Barone, Bindi, Il Pasticcere, Tre Marie, Sammontana sono stati eliminati il 03/11/2026 e non vanno ricreati** (AGENT_RULES): restano nomi/EAN/foto in `catalogo_archivio` (6.088) in sola lettura.

**Nel nuovo**: **parziale**: Confronto prezzi (`#/s14/comparatore`, `prezzo_confronto`) per kg/litro/pezzo e «non confrontabile» se la misura non si legge; Cataloghi (`#/s14/cataloghi`), listini (16 listini caricati, prezzi indicativi), Costi acquistati, sconti/omaggi (3 migrazioni). **Manca**: lettura AI delle descrizioni, 60 giorni/miglior prezzo, aumenti di prezzo, risparmi, spese accessorie fuori confronto, import listino con anteprima, prodotti master come anagrafica unica [NV].

### 6.6 Ordini hotel, Colazione Acquaviva, Omaggi [C: `ordini_hotel.py`, `colazione.py`, `acquaviva.py`, `omaggi_acquaviva.py`]

- **Ordini hotel** (`#ordini_hotel`): dolci e salati richiesti dalle strutture convenzionate (B&B). Stati e incasso (`pendenti`, `da_incassare` nel riepilogo della Dashboard); `associa_lotto` collega l'ordine a un lotto; idempotenza (`ordini_hotel_idempotenza`).
- **Colazione Acquaviva** (`ColazioneAcquavivaView`): **template giornaliero** dei prodotti che escono al banco la mattina, preferiti per stagione; catalogo semilavorati Acquaviva/Vandemoortele (339 prodotti `acquaviva_prodotti` [D]); **omaggi Acquaviva** con saldo verificato all'invio ordine; consegna hotel (`consegna_hotel.py`). Lotti generati da prodotti Acquaviva (`lotto_acquaviva.py`).
- **Nel nuovo**: il B&B ha sezione propria (`s19`, `bb_*`: asporto, banco, strutture, camere); omaggi e colazioni sono trattati dal lavoro B&B (non verificato qui).

### 6.7 Corrispettivi e festività — `#corrispettivi` [C: `corrispettivi.py`]

Lotti **legge** una proiezione dei corrispettivi dell'ERP (fonte e writer = ERP; Lotti delega l'inserimento manuale agli stessi ingressi). Espone: schema (campo importo rilevato), **andamento** (giorno/settimana/mese con confronto anno precedente), **riepilogo** (oggi/settimana/mese/anno con delta rispetto all'anno prima), inserimento manuale idempotente per data. **Festività** imminenti (default 21 giorni, 7 per la produzione): per ognuna rileva il **ponte** (`tipo`, `giorno_ponte`), i giorni senza consegna e il suggerimento «anticipa un ordine maggiore». Usata da riordino (fattore vendite) e produzione consigliata (+25% nei festivi).

**Nel nuovo**: il dato corrispettivi esiste nel gestionale contabile (`#/s6`, tabelle `corrispettivi`); **manca** il collegamento a riordino e produzione [NV].

### 6.8 Ricezione merce — `#ricezione_merce` (`RicezioneMerceView.jsx`, `ricezione_merce.py`) [C]

**Scopo**: controllo all'accettazione della merce (HACCP).
**Dati scritti** (`ricezioni_merce`): fornitore, prodotto, **lotto del fornitore**, **temperatura di ricezione**, conformità **imballaggio**, conformità **etichettatura**, foto etichetta, data scadenza lotto, azione correttiva, accettato/respinto, operatore, note.
**Logica**:
- Temperatura conforme per tipo prodotto: `refrigerato` 0…4 °C, `congelato` -25…-15, `fresco` 0…8, `surgelato` -25…-18, `ambient` nessun limite. Temperatura non misurata = non verifica (conforme).
- `conforme = temperatura ok AND imballaggio ok AND etichetta ok`; `accettato` predefinito = conforme (il titolare può accettare comunque).
- Se **accettata** e c'è il lotto fornitore: **crea un lotto in `lotti_fornitori`** (con forma propria: `lotto`, `quantita`, `unita`, `data_ricezione`).
- Se esiste un **ordine inviato** dello stesso fornitore (nome, prime 15 lettere), segna il prodotto ricevuto e porta l'ordine a `ricevuto` / `ricevuto_parziale`.
- Se **non conforme o respinta**: **reclamo automatico** al fornitore (`reclami_fornitori`).
- Storico, statistiche (percentuale di conformità), «ultimi arrivi da fatture» (`/da-fatture/ultimi-arrivi`), schede di ricevimento (`SchedeRicevimentoPanel`).
- Alert `ricezione_48h` (§2.2).
**Numeri veri** [D]: **730 ricezioni, tutte del 11/11/2026 con nota «Da fattura …»**: riempimento automatico dalle fatture (non registrazioni degli operatori); es. «COCA COLA CL33X24 VETRO» conforme, tipo refrigerato.
**Nel nuovo**: **parziale**: registro HACCP «Ricezione merci» (`haccp_registri`, misura °C) con punti, soglie documentate e anomalia; **manca** il collegamento con ordini, lotto fornitore, reclamo automatico, ricezioni da fattura [NV].

---

## 7. Ricette, costi e prezzi

### 7.1 Ricette (Backoffice) — `#ricette` (`BackofficeView`, `FormRicetta.jsx`, `routers/ricette.py`) [C]

**Scopo**: creare e correggere le ricette operative (solo titolare; gli operatori le **consultano** soltanto: «il dipendente deve solo produrre e vedere le ricette»). Una sola pagina `#ricette` (alias `#in_menu` = `#ricette/prezzi`). Sottoviste del backoffice: `ricette`, `ricette/prezzi`, `ricette/fornitori`, `ricette/senza-dosi`, cestino.

**Campi della ricetta** (`Ricetta`, `RicettaCreate`) [C]: `nome`, `ingredienti`, `ingredienti_dettaglio` (nome, quantità, `unita_misura`, `nome_canonico`, `prodotto_fattura_nome`, `associazione_prodotto_stato`), `componenti` (distinta base: `{tipo: ingrediente|sotto_ricetta, ref_id, nome, quantita, unita_misura}`), **`porzioni` = pezzi per dose (resa)**, `pezzi_ricetta_base`, `peso_pezzo_g`, `peso_uovo_g`, `note` (procedimento interno, mai verso i clienti), `descrizione` (riga breve per il Menu; automatica dagli ingredienti o manuale), `reparto`, `foto_url`, `stagionale`, `approvata` (None vecchia, False nuova da approvare, True approvata: toglie il badge «NUOVA»), **`prezzo_vendita` = prezzo AL BANCO**, **`prezzo_tavolo`** (quello del Menu digitale), `scadenza_giorni_override`, `lievitazione_riferimento`, `categorie_rapide`, `gruppi_produzione`, `menu_pubblico`, `menu_bb`, `visibile_tablet`, `ricetta_base_id`/`ricetta_base_nome`/`ingrediente_variante` (varianti), `allergeni`, `allergeni_auto`, `allergeni_verificato`, `allergeni_da_confermare`, tracce, `procedimento_origine` (`manuale` / `web` / `video`), `procedimento_da_verificare`, `fonti_excel`, `semilavorato`.

**Regole di scrittura** [C]:
- **Resa** (`resa_da_salvare`): intero positivo; vuoto e 0 (i vecchi form mandavano 0 per «non so») diventano `None` = **da completare**, mai un pezzo inventato. Negativi, decimali e testo rifiutati. In aggiornamento, se il campo non arriva la resa salvata non cambia.
- **Peso** pezzo/uovo: grammi finiti ≥ 0, 0 = `None`.
- **Prezzi**: finiti e non negativi; **un form che non manda il prezzo non lo azzera** (per svuotarlo si usa la PATCH). I prezzi hanno un solo editor (Menu clienti, `PUT /menu-listino`).
- **Allergeni**: ricalcolati dagli ingredienti a ogni salvataggio; se il titolare li aveva confermati e **gli ingredienti non cambiano**, la conferma resta; se cambiano torna «da confermare».
- **Procedimento**: la provenienza la decide il server; quello da web o da video nasce «da verificare» finché il titolare non lo conferma (`/procedimento/conferma`). Le dosi non stanno mai nel procedimento.
- **Reparto**: `_categorizza_reparto(nome, ingredienti, ricetta_base_nome)` da parole chiave (pasticceria: torta, crema, mousse, cannolo, sfogliatella, babà, frolla, crostata, tiramisù, muffin, biscotti, meringhe…; il resto rosticceria/bar/altro); `auto-assegna-reparti` ricalcola; il caporeparto modifica solo il proprio reparto.
- Salvare una ricetta di un ricettario fornitore la trasforma in **ricetta operativa Ceraldi** (`visibile_tablet`, `ricetta_operativa`) senza perdere la provenienza.
- Ogni salvataggio **ripubblica la ricetta nel Menu** (§14) e restituisce `menu_sync`.

**Distinta base (BOM)** (`GET /ricette/{id}/bom?porzioni=N`): `moltiplicatore = N ÷ porzioni base`. Un ingrediente diretto si scala; una **sotto-ricetta** (`tipo=sotto_ricetta`, per `ref_id` o, in subordine, per nome) si esplode **ricorsivamente**: le porzioni di sotto-ricetta necessarie = `quantità del componente × (porzioni target ÷ porzioni ricetta)`; i figli si scalano sulla resa della sotto-ricetta; **anti-ciclo** (gli antenati appartengono al ramo, una sotto-ricetta può servire a due fratelli senza essere un ciclo). Gli ingredienti uguali (stesso nome e unità) si sommano. Struttura ad albero con `warning` (loop, ricetta non trovata).

**Varianti**: una variante («brioche Classica Mignon (variante di: brioche Classica)») riusa gli ingredienti della base e aggiunge `ingrediente_variante {nome, quantita, costo_unitario}`; costo variante extra = `quantità/1000 × prezzo €/kg` (prezzo dal dizionario o `costo_unitario`).

**Azioni**: nuova ricetta (anche da tablet con «Aggiungi prodotto»), clona, modifica, procedimento, foto (upload su Supabase Storage, `foto/{id}`), approva, **stampa scheda PDF** (`pdf-scheda`, scheda Ceraldi), export JSON/CSV/PDF, import CSV, **ricette senza dosi** (`ricette-senza-ingredienti`, `RicetteSenzaDosi`), **cestino** (`ricette_cestino`, 372 [D]: cancellare = spostare nel cestino con foto, ripristinabile), «Sposta nel ricettario professionale / ripristina», **deduplica basi** (`ricette/deduplica-basi`: tiene la più completa, recupera i campi), **collega ingredienti ai nomi canonici**, «popola quantità d'esempio» (admin).

**Numeri veri** [D]: 243 ricette (158 pasticceria, 81 rosticceria, 4 altro); 243 approvate tranne 1; **0** con `costo_totale` salvato; 49 con prezzo al banco; tutte con allergeni da confermare. Esempio: «arancini di riso (base)», 13 ingredienti, `porzioni` 13, banco 2,50 €, tavolo 3,50 €, `menu_pubblico` true, categoria rapida `rosticceria_giorno`, allergeni Glutine, Uova, Latte. Prima riga ingrediente: «riso Arborio» 1.000 g, `nome_canonico` «Riso».

**Nel nuovo**: **parziale**: 244 ricette, 1.846 ingredienti, varianti e sotto-ricette importati dal Ricettario (`0126`, `0127`, `ricette_basi`, `ricette_ingredienti`), pagina `#/s14/ricette` con «Costo e margine» e «Valori nutrizionali per 100 g», Archivio Dolce (217 ricette, `0429`), immagini (`0135`), regole nome nostro (75). **Manca** (elenco del nuovo): esplosione distinta base, varianti con extra, pezzi = peso impasto ÷ peso pezzo, schermata di creazione/modifica/clonazione/procedimento/foto, collegamento ricetta → prodotto del Menu con prezzo banco/tavolo [in parte `menu_da_ricetta`], stampa scheda, cestino, import CSV [NV].

### 7.2 Food cost: costo ricetta e costo per pezzo [C: `food_cost.calcola_food_cost_ricetta`, `lotti_produzione.costo_unitario_ingrediente`]

Regola madre (AGENT_RULES): **un dato mancante non è zero**. Il costo resta `None` con il motivo.

**Per ogni ingrediente con dose** (`/food-cost/calcola/{ricetta_id}`):
1. dose = `quantita` (virgola decimale ok); `q.b.`/`qb`/`quanto basta` = niente dose (non si calcola); dose vuota = manca, non è q.b.
2. **Prezzo dalla fattura** (`costo_unitario_ingrediente`, titolare 10/11/2026: «cannoli 30,91 € a cartone da 100 pezzi = 0,309 € a pezzo; ricotta 4,50 €/kg, 100 g = 0,45 €»): stesso motore dello scarico: nome nostro + FIFO scelgono **il lotto che verrebbe scaricato** (il più vecchio con giacenza e confezione leggibile; se il magazzino è vuoto, **l'ultimo acquisto datato**); `prezzo_unita = prezzo_unitario della riga ÷ fattore_unita(unità fattura → unità ricetta)`. Se il lotto FIFO non ha il prezzo, **non si usa il prezzo di un altro acquisto**: costo «da completare». Acquisti senza data leggibile = «ultimo acquisto non determinabile».
3. `costo ingrediente = dose × prezzo_unita`. Fonte: `fifo` o `ultimo_acquisto`.
4. **Ripiego sul dizionario** (`prezzo_kg`, `costo_per_pezzo`) **solo** per ingredienti senza nessuna fattura: bevande/alcolici a **bottiglia/cartone** (`costo_per_pezzo`, mai €/kg: «bevanda senza prezzo a confezione»); `pz` con `costo_per_pezzo`; `kg = converti_in_kg(quantità, unità, nome)`; senza prezzo/kg «senza prezzo».
5. Totali (`esito_costo`): `costo_totale` **solo se completo** (ci sono ingredienti e nessuno manca); `costo_parziale` = somma dei noti; `costo_porzione = costo_totale ÷ porzioni` (porzioni valide > 0); `completezza = «noti/totali»`; `motivo` = «N ingredienti senza prezzo · N senza dose · manca la resa in pezzi».
6. **Costo reale della produzione** (`costo_da_consumo`): somma dei lotti consumati × prezzo di fattura del lotto, non il più conveniente; `costo_pezzo = costo ÷ pezzi`.

**Nutrizionali** (`/food-cost/calcola-nutrizionale/{id}`, `/ricette/{id}/nutrizionali`): tabella per 100 g (stime ragionevoli, non da laboratorio: farina 364 kcal, burro 750, uova 143…) oppure USDA; solo informativo.

**Numeri veri** [D]: 0 ricette su 243 con `costo_totale` salvato; sui lotti prodotti il costo è `None` con `costo_da_verificare` («ingredienti senza lotto: farina 00, uova, zucchero, burro, lievito di birra fresco; unità non convertibili: aroma di vaniglia»). **Nel vecchio il food cost non funziona sui dati reali**: dipende da lotti con giacenza e confezione leggibile che quasi non esistono (479 vivi su 6.924).

**Nel nuovo**: **presente e più avanzato**: `0250` viste `ricette_ingredienti_costo`, `ricette_costi`, `ricette_margini`: costo = dose × **ultimo prezzo di acquisto del nome nostro** (`ordini_prezzi_ultimi`), unità compatibili (g/kg ↔ €/kg, ml/l ↔ €/l, pz ↔ €/pz), conversioni in `nomi_nostri_conversioni`; stato 18/11/2026: 1.493 ingredienti con costo, **65 ricette su 236 con costo completo**; acqua di rubinetto senza costo (decisione 18/11). Differenza di regola: il nuovo usa l'**ultimo prezzo**, il vecchio il **lotto FIFO** che verrebbe scaricato (poi l'ultimo acquisto). **Manca**: costo effettivo dai lotti consumati nella produzione, prezzi storici (ultimo, media ponderata, migliore), costo delle varianti.

### 7.3 Prezzi banco/tavolo, margine e prodotti in vendita [C: `ricette.get_ricette_prezzi`, `prodotti_vendita.py`]

- **Due prezzi** (decisione del titolare 19/09/2026): `prezzo_vendita` = **AL BANCO** (base di food cost e margine), `prezzo_tavolo` = **AL TAVOLO** (quello che il Menu mostra ai clienti). Se il tavolo non è deciso resta assente: «Prezzo da definire» nella carta; il prezzo al banco non lo sostituisce mai. `prezzo_tavolo_impostato = False` è il segnale che nessuno l'ha scelto.
- **Costo a pezzo** = `costo_totale ÷ porzioni`. **Margine %** = `(prezzo banco − costo pezzo) ÷ prezzo banco × 100` (arrotondato a 1 decimale); `None` se manca prezzo o costo. È margine sul ricavo, non utile netto.
- **Prodotti in vendita** (`prodotti_vendita`): `costo_produzione` (= `costo_porzione` del food cost; resta vuoto se il costo è da completare), `margine_euro = prezzo − costo`, `margine_percentuale = margine_euro ÷ prezzo × 100`, `prezzo_ivato = prezzo × (1 + IVA%)`. **IVA**: 4/10/22, 0 esente, **−1 = «IVA compresa»** (`iva_compresa_aliquota`, default 10): `prezzo_ivato = prezzo × (1 + aliquota)` e `prezzo_netto = prezzo ÷ (1 + aliquota)`.
- **Prezzo da margine** (`imposta-prezzi-da-margine`, anteprima prima): per i prodotti con costo > 0 e senza prezzo: **`prezzo = costo ÷ (1 − margine/100)`** (margine predefinito **30%**), arrotondato a 2 decimali; poi `prezzo_ivato`. Statistiche: margine medio/min/max sui prodotti con prezzo, prodotti senza prezzo.
- **Sync da ricette** (`sync-da-ricette`), **sync Acquaviva** (`sync-acquaviva`, `ricalcola-costi-acquaviva`: costo = prezzo cartone ÷ pezzi del cartone), auto-categorie, presenza (`/presenza`: dove compare il prodotto), cancellazione a cascata (`/cascade`).
- Un solo scrittore dei prezzi: «Prezzi banco e tavolo» nel Menu admin (`ListinoRapido`).

**Numeri veri** [D]: 243 `prodotti_vendita`; 204 prodotti Menu con `prezzo_banco`; 49 ricette con prezzo banco. Es. arancini 2,50 € banco / 3,50 € tavolo, variante funghi e provola 3,50 € / 3,50 €.

**Nel nuovo**: **presente**: `prodotto_prezzi_salva(id, banco, tavolo)` = un solo scrittore per tutte le pagine (`0109`), storico (`prodotti_prezzi_storico`), `ricette_margini`, Vetrina Menu (solo ciò che i clienti vedono; solo i prodotti a cui manca il prezzo). **Manca**: prezzo da margine con anteprima, IVA compresa/prezzo netto [NV], sincronizzazione prodotti Acquaviva con costo.

### 7.4 Ricettario professionale, Archivio, Ricetta da video

- **Ricettario professionale** (`RicettarioProfessionaleView`, `ricettario-professionale/sposta|ripristina`): sposta fuori dalle card le ricette di riferimento. **Ricettari SAIMA/IRCA/MEPA** (`saima_ricettari`, `irca_ricette` 1.256 [D], `irca_progetti_dolce` 3): archivi **di consultazione**, separati dalle ricette operative; si usano solo con «Usa in ricetta».
- **Ricetta da video** (`ImportaRicettaVideo`, `servizi/ricetta_da_video.py`): il titolare carica un pacchetto JSON (preparato fuori dal gestionale da un video): nome, ingredienti con dosi, passi con al massimo un fotogramma ciascuno (JPEG/PNG piccoli), fonte; **il video non entra mai**. Anteprima: propone il nome canonico di ogni ingrediente, segnala omonime, calcola il peso della dose; creazione dallo stesso writer di `POST /ricette`; procedimento «da verificare». Blocco nome contro doppioni concorrenti.
- **Nel nuovo**: Archivio Dolce (217 ricette); ricetta da video: skill `ricetta-da-video` esterna; non nel sito [NV].

### 7.5 Dizionario ingredienti e Nome nostro — `#dizionario` (`DizionarioIngredientiView`, `food_cost/dizionario`, `servizi/dizionario_ingredienti.py`, `normalizzazione.py`) [C]

**Scopo**: associare ogni riga di fattura a un **nome nostro** («Farina 00», «Aroma croissant») per ricette, FIFO, costi.
- Elenco `dizionario_ingredienti` (5.587 righe [D]) con categoria merceologica (CATEGORIE: Farine, Latticini, Creme, …), fornitore, prezzo/kg, `scorta_minima`, `scorta_critica`, conteggio acquisti, ultima fattura.
- **Associazione automatica** solo quando è **certa** (parole del nome di fattura, nome canonico, lettura AI marca/prodotto); le bibite fuori dalla lista «da associare» (la riga non si cancella); righe escluse («non è un ingrediente») col registro esclusioni; **doppioni** (`dizionario/duplicati`, `dedup`); **normalizza nuovi prodotti** (`normalizza_nuovi_prodotti`); revisione a blocchi per categoria (`ModalRevisioneDizionario`).
- **Il lotto non fa parte del nome**: «// …», «LOTTO …» e i codici si tolgono (`nome_senza_lotto`).
- **Conferma**: la regola del titolare 10/11/2026 «se io associo un nome alla riga fattura quello diventa il nome dell'ingrediente: il nome è atomico e certo».
- Proposte: `proposte_ingredienti`, `ammissione_ingredienti`; prezzi manuali (`dizionario/manuale`); farine 00 = «Farina 00», farine 0 (Manitoba compresa) = «Farina 0».

**Nel nuovo**: **presente**: `nomi_nostri`, `lotti_regole_associazione`, `dizionario_proposte` (`0141`–`0148`), `dizionario_scartate`, coda «Associa», pagina «Fornitori e dizionario» (`#/s14/associa`); 75 regole sul testo ingrediente → nome nostro; nomi nostri nuovi (31). **Manca**: lettura AI marca/prodotto, revisione a blocchi per categoria con archivio unico degli ingredienti tecnici (proposta ancora da confermare nel vecchio) [NV].

### 7.6 Schede tecniche, valori nutrizionali [C: `schede_tecniche.py`]

`schede_tecniche` (53 [D]): per ogni prodotto del dizionario (alimentari e non: detersivi, brillantanti) un **link** alla scheda tecnica o di sicurezza (il link, non il file); `tipo` tecnica/sicurezza; `verificato` (l'utente conferma il link); `fonte` (dominio). La ricerca del link è assistita da Claude (job `schede_tecniche_jobs`). Serve ai controlli ASL: ogni prodotto deve poter esibire la sua scheda. Gli allergeni dichiarati dalle schede entrano come proposte nel Menu.
**Nel nuovo**: **presente** (`0144`, `0145`; 10 occorrenze «scheda tecnica» in `index.html`).

---

## 8. HACCP

### 8.1 Hub HACCP e cadenze — `#haccp_hub`, `#haccp_configurazione` (`HaccpHubView`, `ConfigurazioneHaccpView`, `registri_haccp.py`, `servizi/registri_haccp.py`) [C]

**Scopo**: un posto per i controlli del giorno; cadenze e attività decise dal responsabile.
**Registri** (14 pagine nel menu HACCP): Controlli HACCP (hub), Disinfestazione, Sanificazione, Temperature negative, Temperature positive, Anomalie, Olio frittura, Temperature cottura, Ricezione merce, Manuale HACCP, Registro HACCP, Libro allergeni, Schede tecniche, Personale.
**API** (`/haccp`): `GET /registri`, `GET/PUT /configurazione`, `GET /oggi`, `GET/POST /registrazioni`, `PATCH /registrazioni/{id}` (rettifica), `POST …/archivia`. Principi: ogni registrazione ha **firma verificata** (PIN o sessione, mai il nome scritto dal client), un `request_id` UUID (stesso id + stessi dati = stessa risposta, senza seconda voce; stessi id con dati diversi = 409), le rettifiche conservano il valore precedente (`sostituisce`), nulla si cancella (l'archiviazione richiede motivo), `haccp_configurazione` (1 doc [D]) con cadenze e attività. La Home «Registro integrato» e i comandi `comandiHaccp.js`.
**Casi limite**: collezioni HACCP (`temperature_*`, `registri_haccp`, `anomalie`, `haccp_documenti`) non si eliminano: `_conserva_storia` risponde 409 «il registro HACCP si archivia con motivo: la storia non si elimina»; le scritture usano **CAS** (confronto e scrittura) sulla RPC.
**Nel nuovo**: **presente e molto vicino**: `0129_haccp_registri`: 14 registri con misura e unità (temperature, sanificazione, abbattimento, cottura, mantenimento caldo, scongelamento, olio, ricezione, pulizie, infestanti, manutenzioni, smaltimenti, checklist, reclami), `haccp_punti`/`haccp_punti_storia`, `haccp_registrazioni`/`_storia`, `haccp_anomalie`, RPC `haccp_registra`, `haccp_rettifica`, `haccp_archivia`, `haccp_valuta`, `haccp_punto_salva`, `haccp_anomalia_azione`; regole identiche («esito conforme solo con soglia documentata e misura; altrimenti non valutabile; una non conformità apre un'anomalia che si chiude solo con azione correttiva e verifica positiva»). **Manca**: calendario e report HACCP, manuale generato dai dati, il turno delle 07:00 che apre le caselle. (Elenco «Controlli da fare» per fascia oraria e orari per strumento con interruttore sono voci **da fare anche nel vecchio**, nate dal confronto con l'app Qubi: non esistono né di qua né di là.)

### 8.2 Temperature positive (frigoriferi) e negative (congelatori) — `#temp_positive`, `#temp_negative` (`TemperaturePositiveView`, `FoglioTemperatura.jsx`, `servizi/registro_temperature.py`) [C]

**Scopo**: registro mensile a griglia (apparecchio × giorno) delle temperature, stile «a un tocco» approvato dal titolare 04/11/2026.
**Struttura dati**: una scheda per apparecchio e anno: `{anno, frigorifero_numero | congelatore_numero, temp_min, temp_max, fonte_soglie, temperature: {mese: {giorno: casella}}, operatori}`. Casella = numero o record `{temp, stato, operatore, firma_verificata, firma_via, allarme, soglie, …}`.
**Soglie predefinite**: **frigo 0…4 °C**, **congelatore -22…-18 °C** (`PREDEFINITI`). `fonte_soglie`: `predefinito` (valori fissi del codice, mai dichiarati da nessuno), `titolare` (confermati/cambiati dall'amministratore con chi e quando), `non_indicata`. Nel frontend **senza soglie dichiarate non c'è giudizio**: nessuna soglia di riserva (`giudizioTemperatura.js`: valore fuori da min…max = rosso «fuori range»; senza soglie = ambra «soglia non impostata»; non numerico = «non valida»). Lo zero è un valore valido. (Il Supervisore usa soglie larghe -1…8 e -25…-15, §2.2.)
**Logica di registrazione**: il valore salvato è **sempre un numero finito** (mai «Conforme», mai vuoto). **Fuori range → nasce una non conformità** nell'archivio canonico `anomalie` (`assicura_anomalia_haccp`), **una per casella e giorno**. Stati speciali: **Chiuso**, **Manutenzione**, **Non usato**: si salvano con la firma e senza temperatura. **Riga «come ieri»** (`POST /riga/{anno}/{mese}/{giorno}/come-ieri`): per ogni apparecchio copia il valore di ieri **solo** dove ieri c'è una misura numerica firmata e nel range e oggi la casella è vuota; esiti spiegati: «ieri non c'è una misura», «ieri non firmato», «ieri era fuori range», «range da configurare», «più schede», «fuori servizio». Un giorno di un periodo importato da PDF (`_importazione_pdf.periodo_protetto_*`) **non si tocca**.
**Allarmi** (`GET /allarmi/{anno}`): giorni con valori fuori soglia; operatori (`/operatori`), riferimenti normativi.
**Apertura giornaliera** (07:00): vedi §0.3; la casella aperta ha stato `da_rilevare`, responsabile = quello dell'apparecchio o il titolare («un apparecchio senza responsabile assegnato è del titolare», 02/10/2026).
**Dichiarazione continuativa del titolare** (`/haccp-auto/dichiara-conformi-oggi`, PIN, permesso `haccp_conformita`): per i giorni senza misura il titolare firma «conformità» (metodo «controllo visivo», `dichiarato_dal_responsabile`), senza valore numerico: non è una temperatura. **Attestazione storica** (`/attesta-storico`, dal 01/01/2023): il responsabile attesta che i controlli del periodo sono risultati conformi (le misure già presenti restano identiche; le caselle vuote o N/D diventano «conformità popolata»); anomalie e fuori soglia restano. **Giorni non rilevati** (`marca-giorni-non-rilevati`, ultimi 45 giorni).
**Attendibilità** (`#attendibilita_haccp`): il titolare segna «n.a.» lo storico senza firma (`haccp_attendibilita`: `caselle_segnate`, non attendibili): quelle caselle non contano nei controlli.
**Numeri veri** [D]: 12 schede frigo + 12 congelatori 2026 con soglie -22/-18 per i congelatori e valori a gennaio firmati `attestazione_titolare` (es. -21,1 °C, -21,5 °C, `firma_significato: attestazione_veridicita_storica`). Aggiornate il 21/11/2026 07:45.
**Nel nuovo**: **parziale**: registro «Temperature di conservazione» (`haccp_registri`, punti con soglia_min/soglia_max/fonte, `haccp_valuta`), anomalia al fuori soglia. **Manca** [NV]: griglia mensile apparecchio×giorno, riga «come ieri», tre stati speciali, dichiarazione continuativa/attestazione storica, attendibilità, blocco del periodo importato da PDF, turno 07:00.

### 8.3 Temperature di cottura e Olio di frittura

**Temperature di cottura** — `#temp_cottura` (`temperature_cottura.py`) [C]: misura la temperatura al **cuore** di un prodotto cotto. Campi: prodotto, ricetta, `temperatura_cuore`, `tipo_cottura` (forno, pentola, friggitrice, vapore, griglia, microonde, altro), `abbattimento_immediato`, azione correttiva, note. **Limiti documentati dal punto di controllo** (`limiti.temperatura_cuore.min/max`, con fonte): `conforme = non (cuore < min o cuore > max)`; **se non ci sono limiti l'esito è «non valutabile»** (mai una soglia inventata). Non conforme → anomalia collegata. Firma verificata, `request_id`, rettifica e archivio con motivo (≤ 500 caratteri), storico per giorni (default 30), statistiche con `riepilogo_esiti`.
**Olio di frittura** — `#controllo_olio` (`controllo_olio.py`) [C]: friggitrice, **colore 1–5** (1 chiaro, 5 scuro), odore ok, **polarità %**, temperatura, azione correttiva, olio sostituito. Esito automatico: `NON_CONFORME` se **polarità ≥ 25%** o **temperatura ≥ 175 °C** (limite legale); in più `colore ≥ 4` o odore non ok → `NON_CONFORME`. Alert se manca il controllo oggi (giorni feriali). `PATCH` per aggiungere l'azione correttiva.
**Nel nuovo**: registri «Cottura» e «Olio di frittura» (`testo`) presenti con soglie documentate; **manca** il calcolo automatico olio (25% / 175 °C / colore) [NV: il registro olio nel nuovo è di tipo «testo»]. Nessuna soglia di sito commerciale vale come requisito (regola identica nel nuovo).

### 8.4 Sanificazione e Disinfestazione

**Sanificazione** — `#sanificazione` (`sanificazione.py`, `SanificazioneView`) [C]: due sezioni. (1) **Attrezzature, giornaliera** (8 aree fisse: forno/lavabo/banchi/cappa/friggitrice…, pavimentazione, tagliere e coltelli, bancone caffè, laboratorio, bar, montacarichi, deposito): scheda mensile `{anno, mese, registrazioni {area: {giorno: "X"}}}`, «giorno completo» in un colpo. (2) **Apparecchi refrigeranti** (frigoriferi e congelatori, **ogni 7–10 giorni**): calendario annuale per apparecchio con data, eseguita, note, `rigenera`. **Piano per area** (`/piano`): frequenza (`dopo_ogni_uso`/`giornaliera` 1, `due_giorni` 2, `settimanale` 7, `quindicinale` 15, `mensile` 30 giorni), prodotto, diluizione, tempo di contatto; **le frequenze sono proposte dal manuale e restano vuote finché il responsabile non conferma**. **«Scadute»** (`/scadute`): un'area è **in ritardo** se l'ultimo giorno fatto è oltre la frequenza (`oggi − ultimo > giorni`) o non c'è nessuna pulizia; le aree senza piano sono «da compilare», né in regola né in ritardo. Export PDF mensile. Operatore designato = incarico, mai firma automatica. Nel 2026 le scritture finte (random, «demo») sono state **tolte il 20/09/2026**. Solo con firma verificata (permesso `haccp_registri`).
**Disinfestazione** — `#disinfestazione` (`disinfestazione.py`) [C]: ditta ANTHIRAT CONTROL S.R.L. (P.IVA 07764320631, Via Camaldolilli 142, Napoli, REA 657008). **Un intervento al mese** (giorno casuale), **monitoraggio** di frigoriferi, congelatori e aree (cucina, laboratorio, magazzino, deposito, bar, sala, esterno), scheda annuale e mensile, PDF.
**Nel nuovo**: registri «Sanificazione», «Pulizie», «Infestanti» presenti come punti con frequenza (`haccp_punti.frequenza`); migrazioni su sanificazione/disinfestazione (3 e 7 file); **manca** [NV] il piano per area con prodotto/diluizione/tempo di contatto, l'elenco «scadute», il PDF.

### 8.5 Anomalie e non conformità — `#anomalie` (`anomalie.py`, `AnomalieView`) [C]

- **Stati** canonici: `Aperta`, `In corso` (aperti), `Risolta`, `Chiusa` (conclusi). Tipi: attrezzatura in disuso, malfunzionamento, guasto, manutenzione programmata, pulizia straordinaria, sostituzione, altro. Categorie attrezzatura (13): frigorifero, congelatore, tavolo, forno, piano cottura, lavastoviglie, affettatrice, impastatrice, friggitrice, abbattitore, vetrina refrigerata, scaffalatura, altro.
- **Registra**: per frigoriferi/congelatori/abbattitori l'attrezzatura **deve essere censita e attiva** del tipo giusto (422).
- **Hook tracciabilità**: se l'anomalia riguarda un frigo o un congelatore, il sistema trova i **lotti presenti** (posizione per numero e tipo o per `frigo_numero`, solo lotti aperti, max 50), li scrive nell'anomalia (`lotti_coinvolti`, `lotti_a_rischio`, nota «Rilevati N lotti nel … Verificare integrità prodotti») e permette di **spostarli in blocco** (`/sposta-lotti-massivo`) in un altro apparecchio.
- **Hook manuale**: ogni anomalia aggiorna in background il manuale HACCP dinamico.
- Un'anomalia nata da una temperatura fuori soglia (`assicura_anomalia_haccp`) **si chiude solo con azione correttiva e verifica positiva**; archiviare la registrazione **non** chiude l'anomalia.
- Report PDF per anno e per intervallo di anni; statistiche; eliminazione solo admin (che non cancella la storia HACCP).
**Numeri veri** [D]: la collezione `anomalie` non compare tra quelle con dati (0 documenti).
**Nel nuovo**: **presente**: `haccp_anomalie`, `haccp_anomalia_azione(id, azione, verifica)` (`0129`), pagina HACCP con anomalie aperte; **manca** lo spostamento in blocco dei lotti coinvolti e il report PDF [NV].

### 8.6 Registro HACCP, Libro allergeni, Manuale HACCP, Schede tecniche

- **Registro HACCP** (`RegistroHACCPView`, `registro_haccp.py`): vista riassuntiva integrata di tutte le registrazioni del periodo con PDF (`HACCPPdfButton`), archivio (`ArchivioHaccpView`), documenti originali classificati (`haccp/documenti`, solo admin: classificazione di originali già archiviati in ERP o HR, nessun nuovo upload).
- **Libro allergeni** (`RegistroAllergeniView`, `registro_allergeni.py`): libro unico **in sola lettura** di ricette canoniche e prodotti gestiti dal Menu; **non inferisce allergeni dal nome, non conferma dichiarazioni, non aggiorna il ponte**; le copie Menu di una ricetta sono riferimenti della stessa voce. Mostra ingredienti e allergeni di tutti i prodotti (anche dal Menu admin).
- **Manuale HACCP** (`ManualeHACCPView`, `manuale_haccp.py`, `manuale_haccp_testi.py` 1.533 righe, `manuale_impaginato.py`): **bozza di lavoro** e fascicolo delle fonti reali, generato dai dati; **generare o stampare non valida il piano, non firma i controlli e non scrive registrazioni**; HTML stampabile, link condivisibile, sezioni aggiornate quando cambia qualcosa (anomalie, lotti); alert M1 se non aggiornato.
- **Schede tecniche**: §7.6. **Ingredienti non mappati** (`/report/ingredienti-non-mappati`), **report mensile HACCP** (`/mensile`).
**Nel nuovo**: **presente**: Libro allergeni (`#/s15/allergeni`), HACCP, Impostazioni HACCP; **manca**: manuale generato dai dati (bozza distinta dal manuale ufficiale), PDF mensile [`RICETTE_PREZZI_DA_COSTRUIRE`].

### 8.7 Attrezzature (frigoriferi e congelatori) e Personale [C: `attrezzature.py`, `servizi/responsabile_haccp.py`, `ruoli.py`, `ImpostazioniPersonaleView`]

**Attrezzature** (`#attrezzature`): elenco dinamico dei frigoriferi e dei congelatori (`attrezzature_config` `{tipo, numero, nome, attivo}`; 12 frigo + 10 congelatori [D]); aggiunta, **rinomina** (il nome si legge ovunque), **eliminazione**, **fuori servizio / rientro in servizio**, **responsabile** per apparecchio (dipendente HR, titolare, nessuno; senza assegnazione risponde il titolare). Le destinazioni di produzione (`/attrezzature/destinazioni`) leggono questa lista: la produzione sceglie solo apparecchi censiti e attivi.
**Personale** (Impostazioni › Azienda e persone): operatori, PIN, ruoli (operatore, responsabile HACCP, caporeparto), reparti, firmatari; metadati HACCP del personale (libretti sanitari: alert a 30 giorni). I PIN non si conservano in chiaro; l'anagrafica persone è HR.
**Nel nuovo**: **parziale**: pagina `#/s16/impostazioni-haccp` (solo lettura su `lotti_haccp_stato`). Gestione apparecchi con rinomina, fuori servizio, responsabile: **da verificare** [NV]. Il ruolo «responsabile HACCP» non esiste (c'è un solo utente ammesso).

---

## 9. Impostazioni e amministrazione

### 9.1 Impostazioni (nove sezioni nel vecchio, cinque gruppi nel codice) [C: `impostazioniSections.js`]
1. **Azienda e persone**: dati azienda (`azienda.py`, `datiAzienda.js`), operatori, PIN, ruoli.
2. **Prodotti e fornitori**: Soglie di riordino (`TabProdotti`), Fornitori e inclusione nel magazzino (`TabFornitori`), Nomi e categorie, Ingredienti (dizionario), Fonti dei cataloghi, Omaggi ricevuti.
3. **HACCP e attrezzature**: Attività e cadenze, Frigoriferi e congelatori, Attendibilità dei registri.
4. **Verifiche ed errori**: **Verifica dati** (`controllo_dati.py`, `ControlloDatiView`: errori e incongruenze dei dati con apertura del lotto o della ricetta campione), Collaudi (`collaudi.py`, `collaudi_seed_applicati` 30 [D]: prove di funzionamento su dati d'esempio), Attività di accesso (log, `log_attivita` 11 [D]).
5. **Stampa e manutenzione**: Stampanti (§4.5), **Copie di sicurezza** (`BackupView`, `backup.py`: backup del database su Supabase con verifica e rotazione 7; esegui, scarica, ripristina con dry-run), **Configurazione guidata** (`ConfiguraWizard`).
- **Data di partenza dei lotti** (`DataInizioLottiCard`): 01/09/2026 predefinita; cambia quali fatture entrano e quali lotti vanno «fuori gestione».
- **Stato sistema** (`StatoSistemaWidget`): salute di database e lavori.
**Guida** (`ManualeView`): manuale d'uso; **Tour interattivo** (`TourInterattivo`: primo accesso e pulsante «?»); **Ricerca globale** (`RicercaGlobale`): lotti, ricette, fornitori.
**Nel nuovo**: **parziale**: Utenti e accessi (`0422`), Sistema, Collegamenti; backup in Drive; **manca** Verifica dati e Collaudi come pagine [NV].

---

# PARTE 2 — MENU DIGITALE

**Architettura** [C]: Menu è un servizio FastAPI (`app/menu`) montato a `/menu` nello stesso servizio Render, con un front-end React (`frontend_menu`, route `/menu/admin…`) e una **pagina statica pubblica** (`frontend_menu/public/carta/`: `index.html`, `carta.js` 368 righe, `carta.css`). Le tabelle stanno su Supabase (schema `menu`). Un token admin vale **8 ore** e nasce **solo dalla sessione del Gestionale** (`/api/qrcode/session`: cookie ERP → token del Menu; il vecchio login col PIN non vale più; se il Gestionale fa logout il token si revoca). Un solo PIN amministratore per Gestionale, HR, Lotti, Menu e B&B.

## 10. Carta pubblica (clienti) — `/menu/` → `/menu/carta/` (`CartaPubblica.jsx`, `carta.js`, `carta_menu.py`) [C]

**Scopo**: la carta che i clienti aprono dal QR. `CartaPubblica.jsx` fa subito `window.location.replace` verso `/menu/carta/index.html` (mantenendo la query `?p=` dei QR dei prodotti). Senza la rotta `/carta/*` la pagina restava bianca (correzione PR 1498).

**Dati letti**: `GET /api/menu/carta?destinazione=pubblico|bb&canale=sala|delivery` costruisce `menus / cats / items` dalle **righe di `menu_products`** (mai dal seme statico: il dataset `dati_carta/` aggiunge solo colori, foto locali, orari, schede approfondite).

**Regole di visibilità di un prodotto** [C]:
- `visible` non falso, **prezzo al tavolo valido** (positivo, finito, **al centesimo**: `3,50` ok, `3,505` no), sottocategoria coerente con la categoria. **Eccezione**: i prodotti nati da Lotti (`origine = lotti`) compaiono anche **senza prezzo** (la carta scrive «Prezzo da definire»); le API ordinabili li escludono finché manca il prezzo.
- `visible` dei prodotti Lotti = `menu_pubblico` della ricetta. Prodotto «solo B&B»: `menu_bb`.
- **Canali**: `sala` e `dlv` (delivery): un prodotto con `vendita_sala = false` o `vendita_delivery = false` non esce nel canale; si tolgono poi categorie e menu rimasti vuoti.
- **Disponibilità** (`disponibile = false` = esaurito, `disp = 0`), **orario di servizio** (`orario_servizio {dalle, alle}` formato HH:MM, fuso Europe/Rome; se `dalle > alle` la fascia attraversa la mezzanotte; due orari uguali non ammessi; `in_orario` calcolato; «Servito dalle … alle … (ora italiana) · Fuori orario»).
- **Aggiunte** (`aggiunte {nome, prezzo_centesimi}`) e **rimozioni** («senza …») per prodotto.
- **Raggruppamento**: la categoria «Produzione Ceraldi» viene riorganizzata: «Pasticceria» → dentro «Bar & Dolci › Dolci» (menu chiamato «Dolci»), «Rosticceria» → menu «Food», «Bar» → menu «Bar», reparto «Altro» → menu «Altri prodotti» (nessuna associazione inventata).
- **Foto**: derivati ridimensionati a 320/640 px WebP (`/api/menu/foto/{id}/{larghezza}`, cache 15 minuti, ETag); solo per foto ammesse (Supabase pubblico o locali).
- **Allergeni e tracce**: per ogni prodotto `a` (allergeni, codici UE: celery, clams, dioxide, egg, fish, gluten, lupins, milk, mustard, peanuts, sesame, shellfish, soia, wot…) e `at` (tracce, solo se `allergen_traces_known`); nessuna fonte o autore privato verso il pubblico.

**Cosa fa il cliente (carta.js)**: scelta del menu → categorie ad accordion → prodotti in griglia o lista; **ricerca** per parole (tutte le parole presenti in nome, descrizione, descrizione lunga, materiali, senza accenti); scheda di dettaglio con foto, descrizione lunga, liste a scelta, allergeni, tracce; **Filtri allergeni**: il cliente sceglie gli allergeni da **escludere**; con un filtro attivo **si nascondono anche le voci con informazioni insufficienti su allergeni o tracce** («N nascosti per informazioni su allergeni o tracce non disponibili. M esclusi per allergeni»); regole: dato mancante ≠ «nessuno» (una lista vuota non basta), famiglie (glutine = grano, orzo, segale, avena, farro, kamut; frutta a guscio = mandorle, anacardi, nocciole, noci…); la scelta si ricorda nel browser (`cc_ex`). Carrello B&B (`CC_BB`: stessa carta con prezzi specifici della struttura, catalogo da `/api/colazioni/menu-ospite/catalogo`). Pagine **Privacy** e **Cookie** (`InformativaPage`, titolare del trattamento da `/api/menu/titolare`).

**Casi limite**: ricette senza allergeni confermati finiscono nascoste se si usa il filtro (corretto: sicurezza). Le 249 ricette nate da Lotti hanno **tutte allergeni da confermare** [D], quindi con un filtro allergeni attivo sparirebbero quasi tutte.

**Numeri veri** [D]: 569 prodotti (511 visibili, 249 da Lotti, 204 con prezzo banco), 6 categorie (Produzione Ceraldi 249, Bar & Dolci 149, Cocktails, Birre & Alcolici 129, Tè & Tisane Damman 21, Food 17, Oriental latte 4) e 32 sottocategorie.

**Nel nuovo**: **presente in gran parte**: `public/carta.html` (carta pubblica), `menu_categorie`, prodotti, Carta e QR (`cartaqr`), Vetrina Menu, pagine Privacy e Cookie (`privacy.html`, `cookie.html`); `menu_importa_carta_precedente` (`0136`). **Manca/non verificato**: filtro allergeni con regola «informazioni insufficienti», orari di servizio, aggiunte e rimozioni, canali sala/delivery, esaurito, foto ridimensionate, raggruppamento Dolci/Food/Bar.

## 11. Accesso admin e Gestione Menu — `/menu/admin` (`AdminDashboard.jsx`) [C]

**Accesso**: `/menu/admin/login` (`AdminLoginPage`): da dentro il Gestionale si entra senza PIN (token dalla sessione); la dashboard verifica `GET /api/qrcode/verify` prima di disegnare le sezioni (prima partivano le letture senza token con «Invalid authorization header», audit 27/10/2026); «Esci» chiude il gruppo (`esciDalGruppo`); il rinnovo sessione è automatico (`rinnovoSessione`). Intestazione «Gestione Menu · Ceraldi Caffè · amministrazione» con «← Gestionale».

**Struttura**: link «Ordini» e «Magazzino»; riquadro **QR del menu clienti**; link «Da completare: prezzi, allergeni e fonti dei prodotti (N prodotti)»; quattro schede: **Prezzi banco e tavolo**, **Immagini**, **Menu e allergeni**, **Backup**.

**Scheda «Prezzi banco e tavolo»** (`ListinoRapido`, `GET /api/menu/admin/listino`): tabella rapida di tutti i prodotti con prezzo al banco e al tavolo, modificabili da qui (un solo punto di scrittura dei prezzi per i prodotti di Lotti: `PUT /menu-listino/{id}`). Per i prodotti di Lotti il Menu è in **sola lettura** su ricetta, allergeni, tracce, prezzi di composizione, foto e pubblicazione: messaggio «Gestito in Lotti…» (409). Nel Menu si modificano solo gli **orari di servizio** e il nome. Un prodotto di Lotti senza ricetta (`collegamento_mancante`) risulta nascosto con provenienza «Ricetta Lotti non più presente». Le preparazioni interne (basi, impasti, creme, bagne, `semilavorato`) non appaiono nel listino di vendita.

**Scheda «Immagini»** (`ImageUploadManager`): carica immagini su Supabase Storage (bucket pubblico `menu-images`, `upsert`), elenca e **associa automaticamente** ai prodotti per nome file; elimina (`/api/admin/images/{file}`); nome file sicuro (`_safe_filename`).

**Scheda «Menu e allergeni»** (`ProductManager`, 523 righe): elenco prodotti con ricerca per nome o prezzo (blocchi di caricamento), per ogni prodotto: **Modifica** (nome, prezzo, descrizione, immagine; con CAS: «Il prodotto è cambiato nel frattempo, rileggi la scheda» 409), **Rinomina**, **Nascondi/Ripristina** (`visibilita`), **Elimina** (per un prodotto di Lotti = «Rimosso dal Menu; ricetta e produzioni conservate»: imposta `menu_rimosso` sulla ricetta; per un prodotto del Menu cancella la riga), **Allergeni** (editor: 14 allergeni UE con **proposte** dagli ingredienti di Lotti e dalle schede tecniche, `GET /allergeni/proposte/{id}`; la proposta **non si salva da sola**; per vino/spumante preseleziona i **solfiti** («Verifica l'etichetta e conferma»); le **tracce** si confermano con autore e data), link «Apri il libro ingredienti e allergeni di tutti i prodotti» (Lotti).
**Regola**: se si cambia nome, descrizione o allergeni, la dichiarazione delle **tracce si azzera** (richiede nuova conferma); cambio prezzo/visibilità no.

**Scheda «Backup»** (`BackupManager`, `/api/backup/*`): crea un archivio `ceraldi_backup_AAAAMMGG_HHMMSS.tar.gz` con le tabelle del Menu (categorie, sottocategorie, prodotti, allergeni, QR, ordini, magazzino, esclusioni, sale), elenca, scarica, elimina, **ripristina** (con `dry_run`). Solo nomi di file nati dal backup.

**Nel nuovo**: **parziale**: `prodotti` (nome, prezzi, visibilità, `menu_salva_prodotto` con CAS `p_letto`), Vetrina Menu, Carta e QR, importazione dalle ricette (`menu_importa_ricette`, `menu_da_ricetta`). **Manca** [NV]: immagini con associazione automatica, editor allergeni con proposte e tracce, backup del Menu come pagina.

## 12. Da completare, Esclusioni allergeni, QR [C]

**Da completare** (`/menu/admin/da-completare`, `DaCompletare.jsx`, `da_completare.py`, `allergeni_routes.py`): **elenco unico** dei prodotti con problemi: prezzo al tavolo mancante («Prezzo da definire»), prezzo al banco mancante, allergeni da dichiarare, incoerenze del catalogo (`catalogo_coerenza.verifica_catalogo`: prodotti senza ricetta collegata, ecc.). Per ogni riga: categoria, sottocategoria, visibile sì/no, «gestito in Lotti», collegamento mancante, **proposta** allergeni (da ingredienti di Lotti, da schede tecniche, da una fonte web per i dolci tipici: `fonti_allergeni_dolci.json`; «Nessun allergene dichiarato e confermato nella ricetta di Lotti» solo se la lista è vuota **e** confermata). Contatore nella dashboard (`solo_conteggio`). Funzione pura: non salva mai le proposte. Bibite e liquori sono **filtrati** dalla lista su richiesta del titolare (bibite, liquori, distillati, amari, grappe, rum, whisky, brandy & cognac) ma i loro allergeni restano nel catalogo.
**Esclusioni** (`menu_allergeni_esclusioni`, 6 righe [D]): si può escludere dalla verifica un **prodotto**, una **categoria** o una **sottocategoria** (19/09/2026): vuol dire «non richiede la dichiarazione allergeni», **non** «nascondilo dal menu»; è un dato di conformità: si conserva, si vede, si può **revocare** (`DELETE /esclusioni/{tipo}/{id}`), con motivo, chi e quando. Sta in tabella a parte chiavata sull'id (un flag dentro la riga si perderebbe se il prodotto fosse ricreato).
**QR** (`MenuClientiQR`, `qrcode_routes.py`): l'**indirizzo pubblico del menu clienti** è una sola fonte (`menu_qrcode_config.menu_url`), deve essere `https://<dominio>/menu/` (altrimenti 400); il QR si disegna **nel browser** (`qrcode.react`), mai un'immagine server. **QR del prodotto**: ID prodotto unico `PRD-000123` (stesso in Menu, B&B e Lotti, assegnato dal database); URL `/menu/carta/?p=PRD-000123` con eventuale `canale=sala|delivery`. **QR Wi-Fi** (`/generate/wifi`).
**Nel nuovo**: **parziale**: Carta e QR (`cartaqr`) e l'ID prodotto unico (`0136`?) [NV]. **Manca** la pagina Da completare e le esclusioni allergeni [NV].

## 13. Ordini del locale, Sale, Magazzino del Menu [C]

**Ordini** (`/menu/admin/ordini`, `OrdersPage.jsx`, `order_routes.py`) — **bacheca a quattro colonne**: Nuovi → In corso → Pronti → Completati; ogni scheda: ora, tavolo, cliente, origine (Cassa/Cliente), righe con quantità e prezzo, totale; pulsante «avanza» e «annulla». **Stati**: `nuovo`, `in_corso`, `pronto`, `completato`, `annullato`. Ogni cambio di stato scrive un evento nello storico (`log_evento`, mai bloccante).
- **Creazione** (`POST /api/orders/`): per i clienti (QR) pubblica; **senza token dello staff l'ordine è sempre del cliente e non pagato** (nessuno può dichiararsi «cassa» o «già pagato» dall'esterno). Orario: un ordine cliente ricontrolla la fascia di servizio di ogni prodotto al momento dell'invio (409 «servizio dalle … alle …»). **Cassa/banco senza sala**: il prezzo è **solo quello al banco** del prodotto unico (`prezzi_banco_per_cassa`): senza prezzo al banco **la vendita al banco è bloccata** («manca il prezzo al banco di …»; mai prezzo di ripiego, mai quello al tavolo; il prezzo del client viene sostituito). **Sala** (`menu_sale`): `ordini_abilitati`, **coperto** (`coperto_attivo`, `coperto_importo × numero_coperti`; default 1 coperto), `disabilita_contanti_qr` (con QR niente contanti). `totale = Σ prezzo×quantità + coperto`, prezzi stringa «3,50»; non finiti = 422.
- **Comandi di cassa idempotenti** (`request_id` + `request_owner`, solo Cassa, con token e identità ERP; `Idempotency-Key` come header vietato): stessa chiave = stesso ordine; vincolo unico `23505` → legge il vincitore; durante il passaggio la cassa può essere sospesa («Aggiorna la Cassa prima di inviare; conserva la bozza»).
- **Pagamento** (`PATCH /{id}/payment`): `paid`, `payment_method` (contanti, pos, satispay…). **Cancellare** un ordine **non cancella**: lo porta a `annullato` con storico.
- Seguire il proprio ordine: `GET /api/orders/{id}` pubblico.
**Sale**: CRUD (`/api/sale`), richiede token per creare, modificare, eliminare.
**Magazzino del Menu** (`/menu/admin/magazzino`, `WarehousePage`, `warehouse_routes.py`): articoli con nome, unità, quantità, soglia minima, categoria, fornitore, nota; **in realtà è lo stesso magazzino bar di Lotti** (`magazzino_bar_prodotti`, scritto con `applica_movimento_stock`): movimenti `carico`, `scarico`, `rettifica` (rettifica = quantità − stock attuale), giacenza iniziale da Menu come «carico»; «sotto scorta» = `quantità ≤ soglia`; lo storico unisce i movimenti Menu precedenti (tabella `menu_warehouse_movements`) con i canonici di Lotti.
**Numeri veri** [D]: **0 ordini, 0 sale, 0 articoli di magazzino nel Menu**: queste tre aree non sono mai state usate.
**Nel nuovo**: **presente ma deliberatamente ridotto**: funzioni `ordine_crea`, `ordine_stato`, `ordine_pagamento` e tabelle `menu_sale`, `menu_ordini` restano nel database; la pagina «Cassa e sale» è stata **tolta** (sezione 18); resta «Ordini del locale» (`#/s18/ordini-locale`, 19/11/2026, funzioni del database già esistenti). **Il magazzino del Menu non va ricreato** (è il magazzino bar di Lotti).

## 14. Ponte Lotti → Menu (`servizi/menu_bridge.py`) [C]

**Richiesta del titolare 03/09/2026**: «quando aggiungo un prodotto in Lotti fai in modo che lo aggiungi anche in Menu con le stesse immagini, e scelgo io se farlo comparire nel menu pubblico». Il ponte non fa mai fallire un endpoint di Lotti (risponde sempre `{"esito": …}`; senza `MENU_SUPABASE_URL` = `non_configurato`).
- Ogni ricetta salvata viene **replicata** in `menu_products` con `origine = lotti` e chiave idempotente `lotti_ref = "ricetta:<id>"`. `visible` = flag `menu_pubblico`; `menu_bb` = flag B&B; `menu_rimosso` = la ricetta esce dal Menu (la ricetta e le produzioni restano).
- **Categoria unica**: «Produzione Ceraldi»; **sottocategoria dal reparto**: pasticceria → Pasticceria, rosticceria → Rosticceria, bar → Bar, altro → Altro; non c'è classificazione manuale concorrente (si può solo decidere destinazione dalla ricetta con validazione).
- **Prezzi**: `price` = **prezzo al tavolo** formattato `"3.50€"` (arrotondamento a metà in su a 2 decimali); **se manca resta vuoto** (carta: «Prezzo da definire»); il prezzo al banco va nel campo suo `prezzo_banco`, **non sostituisce** il tavolo.
- **Descrizione**: automatica dagli ingredienti o manuale; mai il procedimento interno.
- **Allergeni**: lista vigente della ricetta mappata sui 14 id UE; una lista **vuota è una risposta** («nessun allergene»), il ripiego su `allergeni_auto` vale solo per le ricette vecchie senza il campo. **Tracce** proiettate con impronta della composizione (se gli ingredienti cambiano, la conferma non vale più).
- **Immagini**: i nuovi upload di Lotti vanno direttamente nel bucket `menu-images/lotti/ricette`; il prodotto Menu usa lo stesso oggetto (nessuna copia); le immagini storiche da Drive finché la migrazione non è completa.
- **Scheda vendita** (`scheda_vendita.py`, `PUT /ricette/{id}/scheda-vendita`): canali sala/delivery, disponibilità (esaurito), orario di servizio, aggiunte e rimozioni.
- **Ripubblicazione massiva** (`POST /ricette-ripubblica-menu`, con stato).
- **Nel nuovo**: **presente**: `menu_da_ricetta`, `menu_importa_ricette` (`0134`), `nome_da_menu`; `bb_menu_offerte`. **Manca**: scheda vendita con canali/aggiunte/orari [NV], impronta della composizione per le tracce.

---

## 15. Riepilogo «Nel nuovo»: cosa manca (in ordine di peso per il titolare)

**Presente e allineato**: tracciabilità e archivio lotti con richiamo; magazzino FIFO per nome nostro con finestra 1/3 mesi e prelievi; produzione base con scarico e annullo con storno; etichette con stampa/ristampa registrata e Epson; HACCP con 14 registri, soglie documentate, firma, rettifiche, anomalie; vendite al banco = mandati − avanzi; ricette importate con costo e margine e valori nutrizionali; prezzo banco/tavolo con un solo scrittore; carta pubblica e QR; esclusioni fornitori e righe non prodotto; confronto prezzi; ordini con carrello e invio.

**Parziale**: scadenze (solo durate degli ingredienti, tetto 90 giorni, nessuna tabella per prodotto finito); coda «da associare» e dizionario; Ordini (manca riconciliazione fattura/ordine); allergeni (manca filtro cliente con «informazioni insufficienti»); home reparti (solo lettura); Menu admin (manca immagini e editor allergeni con proposte).

**Mancante** (da costruire, in ordine di effetto):
1. **Scheda Produci completa**: impronta del piano e 409 `scorte_cambiate`; decisioni per gli ingredienti che mancano («ultimo acquisto», al carrello); massimo producibile; sotto-ricette e distinta base; lievito adeguato a ore e temperatura; produzione a fasi con compensazione; costo reale dai lotti.
2. **Scadenze del prodotto finito**: tabella per prodotto (sfoglia 3 gg, babà, sfogliatelle, panettone…), regola «uova cotte», regola lunga conservazione, override della ricetta, scadenza a mano, congelamento, correzione con storico, CSV delle durate.
3. **Azioni su lotto**: spostamento, congelamento, recupero come componente, «Usa oggi» (task), Lotti da usare oggi, sblocco richiamo, registro lotti ASL e richiami eseguiti con blocco.
4. **Supervisore** con le ~20 regole (T1/T2, S1, P1, A1…A7, olio, cottura, ricezione, qualifiche, prezzi) e silenziamento; turno delle 07:00 che apre le caselle temperatura, dichiarazione continuativa e attestazione storica; griglia mensile apparecchio × giorno e «riga come ieri».
5. **Riordino automatico** (soglia + consumo reale a 28 giorni, copertura 7 giorni, calendario fornitore, fattore corrispettivi, bozze per fornitore, dedup) e **riconciliazione fattura ↔ ordine**; produzione consigliata (media per giorno, invenduto ≥ 20%, festivi +25%, trend ±15%).
6. **Magazzino bar** (631 prodotti con stock in pezzi/colli, richieste dei reparti, rettifica inventario, soglie suggerite, scorta critica a 3 livelli) e Merce ferma.
7. **Produzione del giorno**, produzione standard/colazione, Gelati, Calcolatore impasti (formula Japi 2).
8. **Sanificazione**: piano per area (frequenze, prodotto, diluizione, tempo di contatto, «scadute») e PDF; disinfestazione mensile con monitoraggio; olio con esito automatico (≥ 25% polarità, ≥ 175 °C, colore ≥ 4); ricezione merce con reclamo automatico e chiusura ordine; manuale HACCP generato dai dati; registro lotti ASL.
9. **Menu**: filtro allergeni del cliente con regola «informazioni insufficienti», orari di servizio, canali sala/delivery, aggiunte e rimozioni, esaurito, immagini con associazione automatica, editor allergeni con proposte e tracce, Da completare, esclusioni allergeni, backup.
10. **Ruoli** (responsabile HACCP, caporeparto), PIN per reparto con sessione operatore sul tablet.

**Difetti del vecchio da NON portare** (visti nel codice o nei dati) [C, D]:
- P1 «nessun lotto oggi» e alert olio/cottura confrontano date ISO con campi `dd/mm/yyyy`: scattano sempre o mai.
- `report-sprechi` usa `ricette.costo_totale`, che in tutte le 243 ricette è vuoto: costo sprecato sempre 0.
- La Ricezione merce crea lotti in una forma che il FIFO non legge (730 righe).
- L'etichetta ricalcola gli allergeni con un elenco di parole più corto di quello delle ricette.
- Il food cost reale non si calcola quasi mai (479 lotti vivi su 6.924; 14 con scadenza; ingredienti «senza lotto» in ogni produzione recente).
- Se a un ingrediente manca il metodo di conservazione la scadenza usa il valore del frigo senza avviso.
- Produzione consigliata: 17 produzioni e 10 vendite al banco in tutto non bastano a nessun suggerimento (servono ≥ 2 osservazioni per giorno della settimana).
- Menu: ordini, sale e magazzino del Menu mai usati (0 righe): non vale la pena ricostruirli.

**Cose non verificate**: schermate non viste a video (login assente); logica interna di `normalizzazione.py` (1.578 righe), `ingredienti.py` (1.230), `fornitori.py` (1.044), `acquaviva.py` (2.047), `irca.py`, `supervisor_operativo` oltre gli alert elencati, `haccp_proiezioni`, `haccp_attendibilita` (570), `report_haccp.py` (1.336) e il codice dei cataloghi esterni (MEPA, SAIMA, Siro, Mavolo): descritti solo dal docstring e dai nomi dei componenti.
