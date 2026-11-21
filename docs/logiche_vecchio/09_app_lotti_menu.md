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
