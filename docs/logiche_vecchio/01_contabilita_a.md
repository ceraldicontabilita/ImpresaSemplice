# Logiche del vecchio gestionale: Contabilità (parte A)

Fonte: codice del vecchio (`/home/user/gestionalecloud`, frontend `frontend/src/pages/*.jsx`, backend `app/routers`, `app/services`) e dati del vecchio database (`lohczjdiawjryuopncwc`, solo `select`). Il sito vecchio non è apribile.

Etichette usate: **[codice]** = letto nel codice; **[dati]** = visto nei dati; **[n.v.]** = non verificato.

Come sono salvati i dati nel vecchio [codice+dati]: non ci sono tabelle per ogni cosa. Quasi tutto sta in una tabella unica `gestionale.documents (collection, id, data jsonb, created_at, updated_at, idempotency_key)`. Ogni «collezione» (Mongo-like) è un valore di `collection`. Il backend accede con un adattatore (`app/services/supabase_runtime_database.py`) che imita le query Mongo (`find`, `$ne`, `$nin`, `aggregate`). Le collezioni usate qui sono citate in ogni pagina.

Interruttore generale [codice]: il libro giornale (scritture in partita doppia) si scrive solo se la variabile `LIBRO_GIORNALE_ATTIVO=true` (`registrazione_contabile.giornale_attivo()`); spento, il motore risponde «disattivato» e non scrive. Il titolare lo ha riattivato l'11/10/2026 [codice, commento nel file].

## Indice

1. [Piano dei Conti](#1-piano-dei-conti-contabilita)
2. [Bilancio](#2-bilancio-contabilitabilancio)
3. [Verifica Bilancio (bilancio di verifica)](#3-verifica-bilancio-contabilitaverifica)
4. [Libro Giornale (e Libro Mastro)](#4-libro-giornale-contabilitagiornale)
5. [Controllo mensile](#5-controllo-mensile-contabilitacontrollo)
6. [Calendario fiscale](#6-calendario-fiscale-contabilitacalendario)
7. [Cespiti](#7-cespiti-contabilitacespiti)
8. [Finanziaria](#8-finanziaria-contabilitafinanziaria)
9. [Chiusura esercizio](#9-chiusura-esercizio-contabilitachiusura)
10. [Budget](#10-budget-contabilitabudget)
11. [Mutui](#11-mutui-contabilitamutui)
12. [Contabilità avanzata](#12-contabilita-avanzata-contabilitaavanzata)
13. [Riepilogo «Nel nuovo»](#13-riepilogo-nel-nuovo)

---

## 0. Il motore di registrazione (serve a capire 1, 3, 4)

Quasi tutte le pagine 1-4 e 9 leggono la collezione `movimenti_contabili` (il «registro definitivo in partita doppia»), scritta da `app/services/registrazione_contabile.py` [codice].

**Regole del motore, nell'ordine [codice]:**

1. Interruttore `LIBRO_GIORNALE_ATTIVO`: se spento, non scrive nulla.
2. **Idempotenza**: una fattura o un corrispettivo non si registra due volte. Chiave `reg:<tipo>:<id documento>` (`idempotency_key`, unica per indice Postgres `documents_idempotency_key_uidx`). Se un altro processo ha già scritto, la scrittura esistente viene restituita come «gia_registrato».
3. **Numero di protocollo** (`numero_registrazione`): progressivo **per anno** solare, riparte da 1 ogni anno. Si prenota con una riga in `protocollo_registrazioni` (chiave unica `num:<anno>:<n>`); chi arriva secondo prova il numero dopo. Si prenota solo dopo la quadratura (una scrittura rifiutata non brucia un numero). Immutabile.
4. **Quadratura**: DARE = AVERE al centesimo esatto. Scarto fino a 0,01 € → il motore aggiunge una riga di arrotondamento: DARE in eccesso = arrotondamento **attivo** su conto `53.01.29`; AVERE in eccesso = arrotondamento **passivo** su `71.03.17` (decisione titolare 02/10/2026). Oltre 0,01 € → rifiuto (`ScritturaNonQuadrata`), la fattura resta «da_verificare». Fanno eccezione gli storni (specchio di una scrittura già salvata).
5. **Fattura di acquisto** (`registra_fattura`):
   - totale = `total_amount` o `importo_totale`; IVA = `total_tax`/`iva`/`totale_iva`; imponibile = `imponibile` o totale − IVA.
   - Se IVA > 0 e `iva_detraibile` è `None` → NON si registra: «da_verificare, IVA detraibile non classificata». (Il motore ritenta le fatture rimaste fuori a lotti di 40: `registra_fatture_rimaste_fuori`.)
   - IVA detraibile = min(IVA, `iva_detraibile`); IVA indetraibile = IVA − detraibile; **costo contabile = imponibile − sconto merce (SC) + IVA indetraibile**.
   - Se non c'è data (`invoice_date`/`data_fattura`/`data_documento`/`data`) → «da_verificare, anno ignoto». L'anno è quello della data di competenza (se c'è) o della data documento.
   - I totali sono ricalcolati dalle righe (`fattura_totali.verifica_totali`): sconto merce e arrotondamento dichiarato nell'XML entrano solo se `totali_coerenti`.
   - Righe: DARE conto costo (imponibile contabile + IVA indetraibile) · DARE «IVA a credito» (solo la detraibile) · AVERE «Debito v/fornitore» (totale documento). Se esiste un cespite collegato alla fattura (`cespiti.fattura_id`), la quota capitalizzata va in DARE sul conto attivo della categoria del cespite e si toglie dal costo (costo residuo = costo − quota cespiti, minimo 0). Se i cespiti superano il costo disponibile, la capitalizzazione è ridotta in proporzione (resto sulla categoria più grande) e si scrive una segnalazione in `agenti_segnalazioni` (`cespite_doppio_conteggio_potenziale`).
   - **Nota di credito ricevuta** (TD04, TD08): lati invertiti: AVERE costo, AVERE IVA a credito, DARE debito fornitore; mai cespiti.
   - Dopo la scrittura la fattura riceve `registrata_contabilita=true` e `movimento_contabile_id`.
6. **Conto di costo scelto** (`determina_conti_fattura`), in ordine: (a) regole del titolare: prima per fornitore (`regole_categorizzazione_fornitori`), poi per descrizione riga (`regole_categorizzazione_descrizioni`), pattern «contiene», vince il pattern più lungo; la categoria diventa conto tramite `regole_categorie` (poi default); (b) motore ricco `categorizza_fattura_completa` sulle righe: vince il conto con l'importo aggregato maggiore, ma solo se la confidenza della riga migliore è ≥ **0,5** (`SOGLIA_CONFIDENZA_AUTOMATICA`; costanti: descrizione 0,9, match debole 0,4, fallback 0,3); sotto soglia → segnalazione `conto_costo_bassa_confidenza` in `agenti_segnalazioni`; (c) ripiego: `05.01.01 Acquisto merci`. IVA a credito sempre `01.04.01`; debito fornitore sempre `02.01.01`.
7. **Corrispettivo** (`registra_corrispettivo`): totale > 0 (altrimenti «saltato»). Imponibile e IVA dall'XML (`totale_imponibile`/`imponibile`, `totale_iva`/`iva`); se mancano entrambi → scorporo al 10% (`IVA = totale × 0,10 / 1,10`, arrotondata). Se `imponibile + IVA` non torna col totale (±0,01) → «da_verificare». Ripartizione dell'incasso: contanti (`pagato_contanti`) → DARE Cassa `01.01.01`; elettronico (`pagato_elettronico`) → DARE Banca c/c `01.01.02`; **non riscosso** (`non_riscosso`) → DARE Crediti v/clienti `01.02.01`. Se la somma delle tre gambe non è uguale al totale → «da_verificare»; se tutte e tre sono zero → tutto in cassa (ripiego storico). Se `quadratura_pagamenti_status = DA_VERIFICARE` (titolare 05/11/2026) → non si registra finché il titolare non controlla lo scontrino. AVERE Ricavi `04.01.02 Ricavi vendite bar` (imponibile) e AVERE IVA a debito `02.03.01`. I corrispettivi «provvisorio»/«manca_xml» non si registrano.
8. **Storni**: una scrittura sbagliata si storna (stesse righe a lati invertiti, `storno_di`), non si cancella. La manutenzione `rettifica-fatture` storna e rifà le fatture non quadrate o senza anno; `scritture-cancellate` annota come doppioni quelle con `deleted: true`.
9. **Audit**: ogni registrazione scrive una riga di audit.
10. **Predicato «scrittura attiva»** (`FILTRO_SCRITTURA_ATTIVA`): esclude `deleted=true`, `status=deleted`, `entity_status=deleted`. Lo usano tutti i lettori.
11. **Conti del motore**: usa i codici «operativi» (es. `01.01.01`, `05.01.05`) che sono alias dei conti CEE ufficiali (tabella `OPERATIVO_A_UFFICIALE`, 110 voci circa). Il piano ufficiale è `piano_conti_ufficiale.py` (conti CEE del bilancio del commercialista).

**Numeri reali del registro [dati]**: 360 scritture in `movimenti_contabili`, 0 cancellate, 0 storni, 0 non «registrato», nessuna con riga di arrotondamento, numero di protocollo massimo 266. Per tipo/anno: corrispettivi 2025 = 91 (217.801,50 € di totale dare), corrispettivi 2026 = 199 (570.740,38 €, dal 02/01 al 05/10/2026); fatture acquisto 2022 = 2, 2024 = 1, 2026 = 67 (28.875,18 €). Cioè **solo 70 fatture su 2.748 sono nel giornale** (`registrata_contabilita=true` su 70 righe; 2.570 «imported» e 102 «archived» non registrate). Corrispettivi in collezione: 584 (356 del 2025, 228 del 2026), ma scritture di corrispettivo solo 290: il giornale è molto incompleto. Conti più usati nelle righe: 04.01.02 Ricavi bar (290 righe, avere 716.856,30 €), 01.01.02 Banca (290, dare 515.116,13 €), 02.03.01 IVA a debito (290, avere 71.685,58 €), 01.01.01 Cassa (288, dare 273.425,75 €), 02.01.01 Debiti fornitori (70, avere 31.064,87 €), 01.04.01 IVA a credito (70, dare 4.733,47 €); costi: 05.01.05 alimentari (41 righe, 4.329,99 €), 05.01.09 caffè (4 righe, 3.897,53 €), 05.02.10 manutenzioni (2 righe, 9.193,00 €), 05.02.05 energia (1 riga, 3.214,16 €) ecc. Le collezioni `piano_conti`, `dizionario_articoli`, `regole_categorie`, `regole_categorizzazione_*`, `budget`, `mutui`, `voci_bilancio_manuali`, `chiusure…` risultano **vuote o assenti** nel vecchio database (0 righe) [dati].

Esempio reale (anonimo nei dati personali) di fattura registrata: fattura n. 5418 del 07/10/2026, imponibile 30,06 €, IVA 3,01 € tutta detraibile, totale 33,07 €. Righe: DARE 05.01.05 «Acquisto prodotti alimentari» 30,06; DARE 01.04.01 IVA a credito 3,01; AVERE 02.01.01 Debiti v/fornitori 33,07. Protocollo 212, anno 2026.

---

## 1. Piano dei Conti (/contabilita)

**Scopo.** Elenco dei conti del piano CEE ufficiale, con saldo registrato, fonti che compongono il saldo e (per i costi) l'imponibile delle righe fattura associate. Da ogni conto si apre un pannello laterale con i movimenti. Tre schede: «conti» (le altre, es. «regole», rimandano a Learning Machine) [codice: `PianoDeiConti.jsx`].

**Dati letti/scritti.**
- Legge: `GET /api/piano-conti/?anno=` (piano + saldi + fatture associate), `GET /api/piano-conti/conto/{codice}/movimenti?limit=40&anno=&schema=cee&skip=&skip_fatture=`.
- Scrive: `PUT /api/dizionario-articoli/articolo/{descrizione}` (sposta una riga su un altro conto) e `POST /api/dizionario-articoli/riclassifica-completo?limite_ai=500` (ricategorizza con AI).
- Collezioni: `movimenti_contabili`, `invoices`, `dizionario_articoli`, `piano_conti` (dismessa, solo lettura), `prima_nota_cassa`, `prima_nota_banca`, `estratto_conto_movimenti`, `fatture_emesse`, `corrispettivi`.

**Logica passo per passo (backend `get_piano_conti`) [codice].**
1. Il piano non è più in una collezione: è il codice `CONTI_UFFICIALI` (piano CEE del bilancio Ceraldi 2025: macro-gruppi 03 immateriali, 05 materiali, 07 finanziarie, 15 crediti, 19 liquide, 23 capitale/riserve, 25 risultati, 27 fondi rischi, 29 TFR, 31 debiti finanziari, 33 fornitori, 35 erario, 37 enti previdenziali, 39 altri debiti, 41 fondi ammortamento, 47 vendite, 51 rimanenze, 53 altri ricavi, 55 acquisti beni, 57 servizi, 59 veicoli, 61 prestazioni non dipendenti, 63 spese amministrative, 65 godimento beni di terzi, 67 personale, 71 oneri diversi, 75 oneri finanziari, 84 imposte). Conti POS aggiunti in codice: 15.07.01/02/03 crediti verso Nexi/SumUp/PayPal, 19.01.02 BNL storico, 19.01.05 Mastercard SumUp, 75.01.07.01-04 commissioni per circuito. I conti non si creano, modificano o cancellano a mano: `POST/PUT/DELETE /api/piano-conti/` rispondono sempre 409.
2. **Categoria** di ogni conto = gruppo del macro-gruppo: attivo, passivo, patrimonio_netto, ricavi, costi. `natura` = «finanziario» se sezione SP (stato patrimoniale), «economico» se CE.
3. **Saldo registrato** (`_calcola_saldi_piano_conti`): somma le righe di `movimenti_contabili` attive. Per anno `A`: scrittura con anno > A scartata; **conti economici (ricavi, costi)** contano solo il flusso dell'anno A; **conti patrimoniali** sono cumulati fino al 31/12/A; senza anno = tutto il registro. Le scritture di tipo `chiusura_esercizio` dell'anno di flusso non si sommano (altrimenti ricavi e costi dell'anno chiuso varrebbero 0). Per ogni conto: saldo = DARE − AVERE se la categoria è attivo/costi, AVERE − DARE altrimenti (passivo, PN, ricavi). Codici operativi convertiti in CEE (`risolvi_codice_cee`: l'alias operativo vince in caso di collisione, 8 codici collidono, es. operativo `05.01.09` caffè contro CEE `05.01.09` costruzioni leggere; la pagina passa `schema=cee` per dare la precedenza al CEE).
4. **Risultato d'esercizio**: ricavi − costi del flusso, sommato su `03.03.01` (utile, alias di `25.01.05`) se positivo, su `03.03.02` (perdita) se negativo.
5. Per ogni conto restituisce: `saldo_registrato` (None se il conto non ha scritture → «Non registrato»), `stato_saldo` REGISTRATO / NESSUNA_SCRITTURA, `scritture_registrate`, `fatture_registrate` (fatture distinte tra le scritture), `fonti_registrate`, `fatture_collegate`, `imponibile_fatture`.
6. **Fatture collegate ai conti** (`_fatture_collegate_ai_conti`): proiezione documentale **separata** dal saldo. Prende tutte le fatture attive (`FILTRO_FATTURA_ATTIVA`) dell'anno; scarta quelle non «eleggibili» (`duplicate_review_required`, `status=da_verificare`, `totali_coerenti=false`, `invoice_key` condiviso da più fatture, senza id). Per ogni riga (`linee`): importo = `prezzo_totale`/`imponibile`/`importo`; riga a zero = descrittiva (saltata); `tipo_cessione_prestazione=SC` (omaggio) saltata. Il conto viene da: (a) `dizionario_articoli` (se la descrizione ha un solo conto; se un alias operativo collide con un CEE → «AMBIGUO/DA_VERIFICARE»); (b) altrimenti `categorizza_descrizione` con confidenza ≥ 0,5. Nota di credito → importo negativo. Righe senza conto o senza importo = «righe da verificare» (contatore `righe_da_verificare`). **Questi importi non si sommano al saldo registrato** (la pagina lo dice).
7. `conti_operativi_non_mappati`: conti nella vecchia collezione `piano_conti` che non hanno alias CEE (la collezione è oggi vuota [dati]).
8. **Movimenti di un conto** (`/conto/{codice}/movimenti`), in ordine di priorità: (a) se ci sono scritture del giornale su quel conto CEE → le elenca (data decrescente, paginate da 40) con data, descrizione, DARE/AVERE, link a fattura e a scrittura; per i conti di costo aggiunge anche la sezione «Fatture associate alle righe» con `presente_nel_giornale_del_conto`; (b) altrimenti, se è un conto di costi o ha righe fattura associate → righe fattura (fonte `invoices.linee`); (c) altrimenti per tipo di conto: Cassa `19.03.03` → `prima_nota_cassa` fino al 31/12 dell'anno; Banca `19.01.01`/`19.01.05` → `prima_nota_banca` (se vuota, `estratto_conto_movimenti`); Crediti `01.02*` → `fatture_emesse` attive escludendo quelle già nei corrispettivi (`stato_corrispettivi`); Fornitori `33.03.01`/`02.01*` → `invoices` non pagate (`FILTRO_NON_PAGATE`, non cancellate/archiviate) fino a fine anno; Ricavi `04.01.01` → `corrispettivi` dell'anno (solo quel conto ha un saldo; gli altri sotto-conti ricavi non hanno disaggregazione); Patrimonio netto utile/perdita → calcolato «Ricavi − Costi»; capitale e riserve → nessuna fonte («dati statutari»).

**Azioni dell'utente.**
- *Apri un conto* (clic sulla riga o sul codice): carica il pannello laterale con `limit=40`; l'URL diventa `/contabilita/piano-conti/conto/{codice}`. Scrive nulla.
- *Mostra anche i conti senza registrazioni* (checkbox, parametro `?conti=tutti`): per default si vedono solo i conti con `saldo_registrato != null` o `scritture_registrate > 0` o `fatture_collegate > 0` (funzione `contoConFonti`).
- *Mostra altre righe fattura / altri movimenti*: paginazione con `skip`/`skip_fatture` di 40.
- *Sposta riga su altro conto* (menu «Sposta» sui movimenti da righe fattura): `PUT dizionario-articoli/articolo/<descrizione>` con `{conto}`. La modifica è sull'**articolo**, vale per tutte le fatture future con la stessa descrizione, non sulla singola fattura. Poi ricarica piano e pannello. Il dropdown propone i soli conti di categoria «costi».
- *Ricategorizza con AI* (conferma): `POST riclassifica-completo?limite_ai=500`: (1) genera il dizionario degli articoli dalle righe XML, (2) classifica con AI fino a 500 articoli; mostra «Articoli elaborati / Riclassificati AI». Costa «qualche centesimo» di chiamate AI [codice, testo della conferma].
- Espandi/comprimi le categorie (attivo, passivo, costi aperti di default).

**Stati e valori.** Saldo: «Non registrato» se `NESSUNA_SCRITTURA`. Saldo negativo su un conto passivo: se il codice inizia per `35.` si scrive «credito verso Erario» (IVA a credito), altrimenti «saldo in dare»; negativo su altri: «saldo in avere». Le 6 carte in alto: Attivo registrato, Passivo registrato, Ricavi registrati, Costi registrati, Imponibile fatture associato, Utile/Perdita registrata (= ricavi − costi; se una categoria non ha alcun conto tracciato → «non disponibile»).

**Automatismi.** Nessuno nella pagina. Il saldo si ricalcola a ogni apertura (nessun saldo persistito: `aggiorna_saldo_conto` non scrive più nulla dal 03/09/2026).

**Casi limite e regole nascoste.**
- Il saldo è solo quello del giornale: ciò che non è registrato (pagamenti, stipendi, F24) **non compare**: «un saldo che manca è un dato da registrare, non da stimare».
- Doppioni del piano: `_deduplica_conti_per_codice` (copie dello stesso codice per inizializzazioni concorrenti non si sommano).
- Anno precedente a quello scelto = patrimoniali cumulati, economici esclusi.
- Cassa/Banca nel pannello sono elenchi di prima nota, non scritture.

**Numeri reali [dati].** Registro con 360 scritture (vedi sezione 0). Quindi il Piano mostra saldi solo per: cassa, banca, crediti, IVA, debiti fornitori, ricavi 04.01.02 (→ CEE 47.01.03), alcuni conti di costo. Collezione `piano_conti` vecchia: 0 righe; `dizionario_articoli`: 0 righe [dati] → l'associazione righe-fattura-conto usa solo le regole di descrizione.

**Nel nuovo.** **Parziale / diversa.** Esiste `p-pianoconti` (migrazione 0383: tabelle `bilanci_4sezioni`, `bilancio_conti`, vista `piano_dei_conti_elenco`, 655 conti): è il piano **dello studio letto dai PDF** (2017-2025, anni, ultimo saldo), non il piano CEE ufficiale in codice con alias operativi. **Mancano**: saldo calcolato da scritture, fonti per conto (scritture / fatture), imponibile righe fattura, pannello movimenti con link a fattura e scrittura, spostamento di una riga su altro conto, ricategorizzazione AI, regole di precedenza del conto di costo. Senza giornale (vedi pag. 4) il saldo registrato non ha una fonte.

---

## 2. Bilancio (/contabilita/bilancio)

**Scopo.** Stato Patrimoniale e Conto Economico dell'anno (o del mese) calcolati dai dati operativi (non dal giornale). Due schede: «patrimoniale» (`/contabilita/bilancio/patrimoniale`) ed «economico». Esporta PDF e confronto con l'anno prima [codice: `Bilancio.jsx`].

**Dati letti/scritti.**
- `GET /api/bilancio/stato-patrimoniale?anno=&mese=`, `GET /api/bilancio/conto-economico?anno=&mese=`, `GET /api/cespiti/calcolo-rateo/{anno}/{mese}` (solo con mese), `GET /api/voci-bilancio/{anno}`, `GET /api/voci-bilancio/codici-disponibili`, `POST /api/voci-bilancio/`, `DELETE /api/voci-bilancio/{id}`, export `/api/bilancio/export-pdf` e `/api/bilancio/export/pdf/confronto?anno_corrente=&anno_precedente=`.
- Collezioni: `prima_nota_cassa`, `prima_nota_banca`, `invoices`, `fatture_emesse`, `corrispettivi`, `cespiti`, `voci_bilancio_manuali`, `tfr_accantonamenti`, `cedolini`, `prospetti_contabili`, `bank_payment_allocations`, estratti conto.

**Logica passo per passo.**

*Stato patrimoniale* (`get_stato_patrimoniale`) [codice]:
1. Data di riferimento: `data_a` se passata; con `mese` ultimo giorno del mese; altrimenti 31/12 dell'anno. Inizio sempre 01/01.
2. **Cassa**: saldo prima nota cassa tra 01/01 e data, con la funzione unica `aggrega_saldo_prima_nota` (include il riporto iniziale impostato a mano). Esclude movimenti cancellati/archiviati e duplicati POS (`filtro_saldo_prima_nota`).
3. **Banca BPM**: fa fede l'**estratto conto ufficiale** (titolare 06/11 e 10/11/2026): `saldo_da_estratto(anno, al=data)` prende l'ultimo estratto che chiude entro la data; il saldo iniziale al 1° gennaio è il primo estratto dell'anno (`riporto_anno`). Se manca l'estratto → «Saldo non disponibile» (non zero). Elenca gli «estratti mancanti» (trimestri senza PDF) e dice se la catena è completa. Il riporto ricostruito dalla prima nota dal 2017 dava −1,77 milioni contro +8.978,70 € dell'estratto al 30/09/2026: per questo è stato abbandonato.
4. Mastercard SumUp (19.01.05) e altri conti di tesoreria: saldi di prima nota separati (`saldi_banca_per_conto`). Totale banca = BPM + SumUp + altri; se BPM è None, banca è None.
5. **Crediti vs clienti** = `saldi_fatture_alla_data(fatture_emesse, data)`. **Debiti vs fornitori** = stesso calcolo su `invoices`. Il calcolo `saldi_fatture_alla_data` ricostruisce, **alla data**, quanto restava da pagare: per ogni fattura attiva (non nota di credito) con data di competenza ≤ data: dovuto = totale (per i fornitori `totale_pagabile_al_fornitore`, per i clienti il «dovuto cliente» senza IVA in scissione; le fatture emesse già nei corrispettivi sono escluse, le «da verificare» vanno in `ignote`); pagato = somma delle quote in `bank_payment_allocations` + `payment_allocations` con stato confermata e data ≤ data (le stornate contano solo se la revoca è successiva alla data), più il vecchio pagamento singolo solo con data e prova (`movimento_bancario_id`/`payment_evidence`); saldo = dovuto − pagato; si somma `max(0, saldo)`; l'eccedenza (pagato in più) è contata a parte. **Se anche una sola fattura è «ignota»** (data assente, importo illeggibile, quota senza data/id, `verifica_pagamento_richiesta`, flag «pagata» senza quote), il totale diventa **None** («Saldi alla chiusura incompleti», con elenco dei documenti da verificare) e `parziale_documentato` resta come dato informativo.
6. **Immobilizzazioni** = cespiti con `stato=attivo` e `data_acquisto ≤ data` (somma `valore_residuo`, già al netto del fondo) + voci manuali con codice CEE che inizia per 03, 05 o 07.
7. **Capitale e riserve manuali** (codici 23, 25) sono solo **informativi**: non entrano nel totale.
8. **Fondo TFR** = somma `tfr_accantonamenti` fino alla data (`quota` + `quota_annuale`, anno < anno_fine, oppure stesso anno con mese ≤ mese_fine o senza mese).
9. **Totali**: liquidità = cassa + banca (None se uno è None); **attivo = liquidità + crediti + immobilizzazioni**; passivo = debiti + fondo TFR; **patrimonio netto = attivo − passivo** (per differenza, «plug»); `totale_passivo` = passivo + PN (quindi attivo = passivo per costruzione).

*Conto economico* (`get_conto_economico`) [codice]:
1. Periodo: mese o anno.
2. **Ricavi** = corrispettivi validi dell'intervallo (`ricavi_corrispettivi`): per ogni riga imponibile = `totale_imponibile` se > 0, altrimenti `imponibile`, altrimenti `totale − IVA dichiarata`; se manca tutto, la riga è «senza imponibile» e **non si sostituisce col lordo**. Validi = non `deleted/archived/archiviata`. + ricavi autonomi (`ricavi_autonomi`): fatture emesse **non** già nei corrispettivi, imponibile (negativo per note di credito); se anche una sola è «da confermare» → totale ricavi **None** («vendite da verificare»).
3. **Acquisti** = somma imponibile delle fatture ricevute attive (escluse TD04/TD08), per **data di competenza** (`data_competenza`, poi `invoice_date`, `data_fattura`, `data_emissione`: la data di ricezione non sposta il costo); imponibile = `imponibile` oppure `total_amount − iva`. **Note di credito** TD04/TD08 sottratte.
4. **Personale** = lordo delle buste paga (`cedolini.lordo`, mese specifico o 12 mesi) + contributi INPS aziendali **solo dei mesi documentati** nei `prospetti_contabili` (stato `canonica`, un solo sha256 per mese, componenti con `azienda − dipendente = totale`). Mai percentuali stimate. Il dato resta `incompleto: true` finché mancano INAIL e altre componenti; senza nessuna busta il personale è None e con lui costi e risultato.
5. **Costi = acquisti − note di credito + personale**; **utile/perdita = ricavi − costi**; margine % = utile / ricavi × 100 (1 decimale).
6. **IVA**: IVA vendite (corrispettivi + autonome); IVA acquisti = somma `iva_detraibile` (non l'IVA totale) meno IVA note di credito; se anche una sola fattura ha `iva_detraibile = None` → «Da classificare (N fatture senza IVA detraibile)» e IVA acquisti None.
7. Esiste anche `conto-economico-dettagliato` (schema civilistico art. 2425: B6 acquisti, B7 servizi, B8 godimento beni con limite noleggio auto 3.615,20 €, B9 personale, C17 interessi) con classificazione per fornitore (`classifica_fornitore`) e deducibilità IRES/IRPEF; la pagina Bilancio non lo chiama (lo usa la Contabilità avanzata, pag. 12).

**Azioni dell'utente.**
- *Selettore mese* («Anno intero», Gennaio…Dicembre) → rilegge SP e CE col periodo e, con un mese, carica il **rateo ammortamenti** (`calcolo-rateo`: quota annua di ogni cespite divisa per dodici, cumulata fino al mese) mostrato sotto lo stato patrimoniale; è solo informativo.
- *Esporta PDF* e *Confronto {anno-1}/{anno}*: aprono i PDF del backend (`export-pdf`, `export/pdf/confronto`; il confronto usa `confronto-annuale`: variazione assoluta e % per ogni voce, «non_determinabile» se uno dei due anni è None; variazione % = 0 se il precedente è 0).
- *Link «Verifica»* accanto a Cassa, Banca, Crediti, Debiti, Fondo TFR (e ricavi/acquisti nel CE): aprono il Bilancio di verifica sul conto operativo corrispondente (01.01.01, 01.01.02, 01.02.01, 02.01.01, 02.04.01, 04.01.02, 05.01.01) [codice: `CONTI_VERIFICA`].
- *Apri estratto conto* sul saldo banca (`ApriOriginale`).
- *Voci manuali* (scheda patrimoniale): scegli codice CEE (solo gruppi 03, 05, 07, 23, 25), importo, note → `POST /api/voci-bilancio/` (una sola voce per codice+anno: se esiste la aggiorna); *cestino* → `DELETE /api/voci-bilancio/{id}` (con conferma). Poi rilegge bilancio e voci.

**Stati e valori.** Un importo `null` si mostra «Dato non disponibile», mai 0,00. Banner «Saldi alla chiusura incompleti: mancano prove o date per N documenti». Risultato: utile / perdita / non_determinabile; barra nera se non noto. Voci_ufficiali (riclassificazione CEE) previste dalla vista ma il router `/api/bilancio` attuale non le restituisce (il blocco `<details>` resta nascosto) [codice].

**Automatismi.** Nessun cron. Tutto calcolato a ogni apertura.

**Casi limite e regole nascoste.**
- Il conto economico del Bilancio **non** legge il giornale: legge fatture, corrispettivi e cedolini; la pagina 3 invece legge solo il giornale. I due possono non coincidere.
- Fatture emesse già in corrispettivi non sono ricavi (evita il doppio conteggio); decide `stato_corrispettivi`: prima la scelta del titolare, poi lo scontrino con numero e data nell'XML, poi la dicitura «scontrino/corrispettivi» (proposta da confermare).
- La data di competenza spinge il costo nel mese giusto; ma il debito alla chiusura nasce dalla data documento.
- Costo del personale parziale è sempre dichiarato.

**Numeri reali [dati].** Corrispettivi: 356 righe 2025 (imponibile 854.011,06 €, lordo 939.412,25 €), 228 righe 2026 (imponibile 581.797,15 €, lordo 639.976,87 €), 0 provvisori. Fatture ricevute non cancellate/archiviate: 2025 = 1.335 (imponibile 524.843,73 €, totale 609.987,71 €, 4 senza `iva_detraibile`); 2026 = 1.156 (imponibile 431.418,61 €, totale 502.053,50 €, **184 senza `iva_detraibile`**, quindi «IVA da classificare» e IVA acquisti non determinabile per il 2026); 2022 = 125 (122 senza IVA detraibile). Fatture emesse: 25. Cedolini: 2.070 righe. Prospetti contabili: 103. Tfr_accantonamenti: 150. Voci manuali: 0. Cespiti: 20.

**Nel nuovo.** **Parziale e diverso.** `p-bilancio` (migrazioni 0383, 0385, 0386: `bilanci_4sezioni`=8 stampe, `bilancio_conti`=1.921 righe, `bilanci_depositati`=25) mostra i **bilanci dello studio letti dai PDF** («cifre dello studio, non ricalcolate»). **Mancano**: il calcolo vivo dello SP e del CE da gestionale (cassa, banca da estratto, crediti/debiti alla data con quote di pagamento, TFR, cespiti, ricavi da corrispettivi, costi da fatture per competenza, personale da cedolini + contributi documentati, IVA vendite/acquisti), il selettore mese, le voci manuali, il rateo ammortamenti, i collegamenti «Verifica», i PDF di export e confronto annuale, il conto economico dettagliato per natura. `p-finanziaria` e `p-controllomese` coprono altre cose (sezioni 5 e 8).

---

## 3. Verifica Bilancio (/contabilita/verifica)

**Scopo.** Bilancio di verifica: per ogni conto totale DARE, totale AVERE e saldo, per l'anno, letti **solo** dal registro in partita doppia. Dice se il registro quadra e quanti documenti non sono ancora registrati [codice: `BilancioVerifica.jsx`, `_bilancio_verifica_da_registro`].

**Dati letti/scritti.** `GET /api/contabilita-gestionale/bilancio-verifica?anno=&dettaglio=true|false`. Collezioni: `movimenti_contabili`, `invoices`, `corrispettivi`. Non scrive.

**Logica passo per passo [codice].**
1. Prende le scritture attive dell'anno: `anno = A` oppure `data_documento`/`data` che inizia per «A», con `FILTRO_SCRITTURA_ATTIVA`, ordinate per data (massimo 100.000). Quelle senza righe sono contate a parte (`scritture_senza_righe`).
2. Per ogni riga: codice = `conto_codice` o `conto`; senza codice → `righe_senza_conto`; importi non numerici o non finiti → `righe_non_numeriche`; altrimenti somma DARE e AVERE del conto. Il tipo del conto si deduce dal prefisso del codice **operativo**: 01 attivo, 02 passivo, 03 patrimonio netto, 04 ricavo, 05 costo, altri «altro».
3. Una scrittura con |DARE − AVERE| ≥ 0,01 è «sbilanciata» (elencate le prime 50).
4. Per conto: `saldo = dare − avere`; `saldo_dare` = saldo se > 0; `saldo_avere` = |saldo| se < 0; `codice_ufficiale` e `nome_ufficiale` dalla conversione CEE.
5. Totali: dare, avere, saldo_dare, saldo_avere, sbilancio = dare − avere.
6. **Completezza**: conta i documenti ancora da registrare: fatture dell'anno non `deleted/archived` con `registrata_contabilita != true`, e corrispettivi validi con `registrato_contabilita != true`. Se il registro è vuoto non si fida dei flag (tutto è da registrare).
7. **Stato**: `REGISTRO_VUOTO` (zero scritture: «0 = 0 non è una prova»); `REGISTRO_NON_VALIDO` (scritture sbilanciate, senza righe, righe non numeriche/senza conto); `SBILANCIO` (totali diversi di ≥ 0,01); `QUADRA_INCOMPLETO` (quadra ma restano documenti da registrare); `QUADRA`. `quadratura = totali uguali (< 0,01) e registro valido`.
8. Con `dettaglio=true` ogni conto porta fino a 50 movimenti (data, descrizione, dare, avere, numero registrazione, `scrittura_id`, tipo, fonte documento).

**Azioni dell'utente.**
- *Interruttore «Dettaglio»* → rilegge con `dettaglio=true`.
- *Ricerca* (codice o nome), *filtro tipo* (tutti, attivo, passivo, patrimonio_netto, ricavo, costo, altro).
- *Espandi tutto / Comprimi tutto* i gruppi (prefisso 2 cifre: 01 Attività, 02 Passività, 03 Patrimonio netto, 04 Ricavi, 05 Costi).
- *Mostra/nasconde saldi* dare/avere separati.
- *Esporta CSV* (`bilancio-verifica-{anno}.csv`, separatore `;`, BOM UTF-8, protezione da formule: le celle che iniziano per `= + - @` hanno un apostrofo davanti); *Stampa* (`window.print`).
- *Deep-link* `?conto=<codice operativo o CEE>`: cerca il conto, apre il gruppo, evidenzia e scorre alla riga. Da un movimento si apre il Libro giornale (`?scrittura=<id>`).
- Le carte riepilogo: Totale dare/avere, Saldo dare/avere, «Validazione registro» (OK / N anomalie / REGISTRO VUOTO) con conteggio conti per tipo.

**Stati e valori.** Stato: REGISTRO_VUOTO, REGISTRO_NON_VALIDO, SBILANCIO, QUADRA_INCOMPLETO, QUADRA. Tipo conto: attivo, passivo, patrimonio_netto, ricavo, costo, altro.

**Automatismi.** Nessuno (nessuna scrittura). I lavori di manutenzione del registro sono nella pagina 4.

**Casi limite.** Il bilancio di verifica non somma le fonti operative: i documenti non registrati compaiono solo come «backlog». Un conto con codice CEE puntato (es. 15.07.01) compare nel gruppo con le sue prime due cifre ma `tipo = altro`. Le scritture a cavallo d'anno (competenza 2025, registrate 2026) entrano nell'anno del campo `anno` (competenza) oppure della data documento.

**Numeri reali [dati].** Per l'anno 2026: 199 scritture di corrispettivo + 67 di fattura = 266 scritture (protocollo max 266). Per il 2025: 91 corrispettivi. Il backlog è enorme: nel 2026 sono 1.156 fatture e 228 corrispettivi contro 67 e 199 registrati; quindi lo stato atteso è `QUADRA_INCOMPLETO`.

**Nel nuovo.** **Mancante.** Nessuna pagina, vista o tabella di scritture in partita doppia (ricerca su migrazioni: nessun `movimenti_contabili`, nessun giornale). Va costruito il registro (tabella scritture + righe), il motore di registrazione e questa vista. Il nuovo ha solo le stampe del bilancio di verifica dello studio (pag. 2).

---

## 4. Libro Giornale (/contabilita/giornale)

**Scopo.** Il libro giornale (elenco cronologico delle scritture in partita doppia, art. 2216 c.c.) e il libro mastro (le stesse righe per conto), con export e reimport «pari pari» e controlli di conformità [codice: `LibroGiornale.jsx`]. Nota: nella navigazione il giornale «sta spento in colonna» finché non è riattivato, ma l'indirizzo resta valido (`navigation.config.js`, commento).

**Dati letti/scritti.**
- `GET /api/contabilita-gestionale/libro-giornale?data_da=&data_a=&limit=2000[&conto=]`, `.../libro-mastro?data_da=&data_a=`, `.../libro-giornale/controllo-60-giorni`, `.../libro-giornale/prove-fiscali?anno=`, `.../libro-giornale/export?anno=`.
- Admin: `POST .../libro-giornale/import`, `POST .../libro-giornale/manutenzione/{giro}?dry_run=` e `GET .../manutenzione/{giro}/stato`.
- Collezione `movimenti_contabili` (+ `protocollo_registrazioni`, `invoices`, `corrispettivi`, F24 e avvisi AdE per le prove fiscali).

**Logica passo per passo [codice].**
1. **Giornale**: scritture con righe e attive; intervallo su `data_documento` **oppure** `data`; ordine per `data_documento`, `data`, `numero_registrazione`; tetto `limit` (500 di default, la pagina chiede 2.000, massimo 10.000). Con `conto=`, il filtro è in memoria: tiene le scritture con almeno una riga su quel conto (operativo o convertito in CEE) e prende le prime `limit`. A ogni riga si **aggiunge** `conto_codice_ufficiale` e `conto_nome_ufficiale` (il codice operativo resta per la ricostruibilità). Risposta: scritture, `totale_disponibile`, `troncato`, totali dare/avere e `quadratura` (registro valido **e** nessun troncamento).
2. **Qualità del registro** (`_qualita_scritture_giornale`): scritture sbilanciate (|diff| ≥ 0,01), senza righe, righe non numeriche, righe senza conto, **senza protocollo**, **protocolli duplicati** (stesso anno e stesso numero). `registro_valido` è vero solo se tutti questi contatori sono zero.
3. **Mastro**: per ogni codice conto somma dare, avere, conta le righe; saldo = dare − avere; con conto ufficiale CEE. Fino a 100.000 scritture; `troncato` se il totale contato è maggiore.
4. **Controllo 60 giorni** (DPR 600/73 art. 22: registrazioni entro 60 giorni): conta fatture (`invoice_date` o `data_fattura` anteriore a oggi − 60 giorni, non vuota) con `registrata_contabilita != true` e corrispettivi (`data` < limite) con `registrato_contabilita != true`. `conforme` = totale 0. Messaggio: «Eseguire la registrazione contabile (Piano dei Conti → Registra fatture/corrispettivi)».
5. **Prove fiscali** (`prove_fiscali_periodo`): per l'anno, unisce per **periodo di riferimento e codice tributo espliciti** (mai per importo o somiglianza) F24 con tributi IVA, quietanze, movimento bancario pagante e lettere AdE. Stato del periodo IVA: `PAGATA_E_VERIFICATA` (qualche F24 pagato e verificato), `VERSATA_O_COMPENSATA_CON_QUIETANZA`, `DA_VERIFICARE` (F24 senza quietanza), `NESSUN_F24_IVA_TROVATO`. Per un avviso AdE: associazione «certa» solo se esiste un F24 compatibile col codice tributo (uno solo, se il codice c'è); se c'è una quietanza → «Pagamento richiesto da Agenzia delle Entrate pagato».
6. **Export** (`libro-giornale/export`): dump JSON `libro_giornale_gestionalecloud` versione 1 (tutte le scritture o dell'anno, ordinate per protocollo; rifiuta oltre 100.000 con 413) con la qualità del registro.
7. **Reimport** (`import`, solo admin): rifiuta file non riconosciuti (tipo/versione), oltre 100.000, o con scritture non valide (422). Reinserisce solo ciò che non esiste: prima dedup per `id`, poi per `numero_registrazione` + `anno`. Mantiene protocollo, date e righe originali. Non distruttivo, idempotente.
8. **Manutenzione** (admin, `dry_run=true` di default): `rettifica-fatture` (scritture di fattura non quadrate o senza anno: in applicazione le storna e le rifà col motore corretto) e `scritture-cancellate` (annota doppioni e documenti rimasti senza scrittura; nessuna cancellazione). Il giro vero parte in background; lo stato si legge a parte.

**Azioni dell'utente.**
- Scheda **Giornale / Mastro** (vista).
- *Espandi una scrittura*: righe DARE/AVERE con conto operativo + CEE, centro di costo, link al **documento d'origine** (`fonte_documento` → fattura o corrispettivo), «Prove fiscali» se la scrittura riguarda l'IVA (riga con «iva» nel nome conto o nella descrizione; periodo = mese della scrittura).
- *Nascondi stornate* (selezionato di default): nasconde le coppie «stornata + storno» (`stato=stornato` o `tipo` che inizia per `storno_`); regola: «una scrittura sbagliata si storna, non si cancella». Contatore delle stornate.
- *Limite scritture mostrate* (200, con «mostra altre»).
- *Esporta* (scarica JSON dell'anno), *Reimporta* (admin), *Rimuovi filtri* (conto, scrittura, date dal link).
- Deep link: `?conto=…&data_da=&data_a=` e `?scrittura=<id>` (apre ed evidenzia).
- Su telefono: card al posto delle tabelle.

**Stati e valori.** `stato` di una scrittura: `registrato`, `stornato`. `tipo`: `fattura_acquisto`, `corrispettivo`, `storno_*`, `chiusura_esercizio`, `apertura_esercizio`, TFR, ammortamento (scritture semplici, `registra_scrittura_semplice`).

**Automatismi.** Alla creazione/import di una fattura o di un corrispettivo il motore registra da solo (`registra_documento_import`, evento `fattura.created`); un lavoro riprova le fatture rimaste fuori («IVA detraibile non classificata») a lotti di 40 (`registra_fatture_rimaste_fuori`); recupero pregresso in background (`registra_pregresso`: pausa 0,25 s tra documenti, progresso ogni 20, stato in `registra_pregresso_stato`). Scritture semplici dai moduli TFR (quota TFR: DARE `67.01.07.01`, AVERE fondo `29.01.01`) e ammortamenti (DARE `05.04.01`, AVERE fondo `01.05.01`) [codice]. Orari esatti dei cron: [n.v.] (non letti qui).

**Casi limite e regole nascoste.** Il numero di protocollo è immutabile e per anno; i duplicati di protocollo sono un errore di qualità. Il giornale non si cancella mai: si storna. Date: una scrittura storica può avere la data solo in `data` o solo in `data_documento`, per questo tutti i filtri usano `$or`. Le operazioni **provvisorie** vivono in «Prima Nota Provvisoria» e non compaiono finché non sono definitive.

**Numeri reali [dati].** 360 scritture; protocollo massimo 266; 0 doppioni cancellati; nessuno storno; nessuna con arrotondamento; 70 fatture e 290 corrispettivi. Segnalazioni in `agenti_segnalazioni`: 3.

**Nel nuovo.** **Mancante.** Nessun libro giornale, nessun mastro, nessuna numerazione di protocollo, nessun export/reimport, nessun controllo dei 60 giorni, nessuna prova fiscale a periodo nel giornale. Esiste altrove (`p-iva`, `p-f24`, `p-tributi`) la lettura di F24 e IVA, ma non il collegamento alla scrittura.

---

## 5. Controllo mensile (/contabilita/controllo)

**Scopo.** Far raccontare lo stesso mese a quattro fonti: il registratore telematico (XML dei corrispettivi), la chiusura serale dei terminali POS (scritta a mano o letta dall'app), gli accrediti in banca e la Cassa di prima nota. La pagina **non risolve né conferma** nessuna differenza: le mostra [codice: `ControlloMensile.jsx`, commento «DOCUMENTAZIONE LOGICA»].

**Dati letti/scritti.** Solo lettura.
- `GET /api/prima-nota/controllo-mensile?anno=[&mese=]` (`prima_nota_module/controllo_mensile.py`)
- `GET /api/pos-corrispettivi/controllo-due-fasi?anno=` oppure `?data_da=&data_a=` (`pos_corrispettivi_check.py`, funzione `controllo_incassi_due_fasi`)
- `GET /api/contabilita-gestionale/bilancio-verifica?anno=` (usato solo per `completezza_registro`, vedi pagina 3)
- Collezioni: `corrispettivi`, `prima_nota_cassa`, `chiusure_pos_manuali`, `prima_nota_banca` (chiusure storiche), `estratto_conto_movimenti`, `sumup_payouts`, `sumup_transactions`.
- Le tre richieste partono insieme con `Promise.allSettled`: se una fonte cade, la pagina lo scrive («fonte non disponibile») e non fa passare l'errore per «mese senza dati».

**Logica passo per passo [codice].**

*A. Totali di Cassa e XML* (`riepilogo_controllo_mensile`, calcolati dal server sullo stesso insieme di righe):
1. Righe di cassa: `prima_nota_cassa` dell'intervallo, con il filtro unico `filtro_saldo_prima_nota` (esclude cancellati/archiviati e duplicati POS). Righe XML: `corrispettivi` con `entity_status != deleted` e `status` non in `deleted`/`archived`.
2. **Corrispettivi in Cassa** = somma delle entrate con categoria «Corrispettivi» oppure `source = excel_corrispettivi`.
3. **Versamenti** = valore assoluto delle **uscite** con categoria «Versamento» oppure parola «versamento» (minuscolo) in categoria o descrizione.
4. **Saldo cassa del periodo** = somma entrate − somma uscite.
5. Dall'XML: `corrispettivi_xml` = somma `totale`; `contanti_xml` = somma `pagato_contanti`; `elettronico_xml` = somma `pagato_elettronico`; documenti commerciali = somma `numero_documenti`; annulli = somma `annulli`; **non riscosso** = somma dei `pagato_non_riscosso` positivi (con conteggio); **ammontare annulli** = somma dei `totale_ammontare_annulli` positivi (con conteggio).
6. **Differenza contanti = contanti XML − corrispettivi in Cassa**. Se anche un solo XML del periodo **non dichiara i contanti** (campo assente o vuoto), la differenza è `None` e non si calcola. Cioè: in Cassa entra solo la quota contanti dell'XML, mai il totale (la quota POS va in banca).
7. Con `mese` la risposta ha un periodo per ogni giorno e il dettaglio dei versamenti; senza, un periodo per ogni mese `YYYY-MM` più il totale dell'anno.

*B. Controllo POS a due fasi* (`controllo_incassi_due_fasi`, tolleranza predefinita **0,50 €**):
1. **POS reale per giorno e circuito**: da `chiusure_pos_manuali` (campo `gestore`: `numia` o `sumup`; importo anche 0,00 = chiusura esplicita). Una riga con `source = inserimento_manuale_terminale` **prevale** sulle righe importate, ma solo dentro il proprio circuito. Fonte storica aggiuntiva: righe di `prima_nota_banca` con `source` `chiusura_pos_mobile` o `corrispettivo_pos` (circuito predefinito), mai sopra un dato più recente dello stesso circuito.
2. **Accrediti banca** (`_carica_accrediti_banca_pos`): movimenti positivi di `estratto_conto_movimenti` con NUMIA o NEXI nella descrizione, nei 7 giorni dopo la fine del periodo; il **giorno POS** si legge dal riferimento «DEL gg/mm/aa» nella descrizione (la data contabile non decide). Remunerazioni, commissioni, fatture e righe senza «DEL» sono escluse. Duplicati unificati (`_deduplica_evidenze_pos_banca`).
3. Se per un giorno manca la chiusura Numia ma c'è l'accredito, il «POS reale Numia» **diventa l'accredito** stesso (fonte `estratto_conto_numia`), solo come proxy del venduto per la fase 1. In questo caso la fase 2 non ha nulla da verificare: stato `senza_chiusura_terminale`.
4. **Fase 0 – stato del corrispettivo del giorno**: `provvisorio`, `definitivo_xml`, `manca_xml`, `sconosciuto`. Senza stato esplicito: ha XML → `definitivo_xml`; fonte manuale (`manuale_serale`, `manuale`, `manual_entry`) → `manca_xml` se la data è più vecchia di 7 giorni, altrimenti `provvisorio`. Un `provvisorio` più vecchio di 7 giorni diventa `manca_xml`.
5. **Fase 1 – il registratore copre i pagamenti elettronici veri?** Differenza = **elettronico XML − POS reale** (somma dei circuiti del giorno). Il confronto è **asimmetrico**: XML ≥ POS − tolleranza = `ok`; XML inferiore oltre tolleranza = `differenza_in_piu_da_registrare` con messaggio «Il {giorno} hai battuto al registratore €X in MENO di pagamento elettronico rispetto al POS reale. Devi registrare €X in PIÙ come elettronico per compensare». Casi speciali: giorno già coperto dalla chiusura RT del giorno dopo (una chiusura per due giorni con progressivi consecutivi) → `chiusa_col_giorno_dopo`, differenza 0 e il POS si confronta sulla chiusura che lo porta; POS presente ma XML assente o provvisorio → `in_attesa_xml` (fuori dal saldo); niente → `no_dati`. Un XML dello stesso giorno multiplo si somma.
6. **Fase 2 – l'accredito è arrivato?** Solo per il **circuito Numia** (SumUp paga sulla sua carta Mastercard, non su BPM). Data attesa dell'accredito (`app/utils/pos_accredito.py`): lun-gio = +1 giorno lavorativo; venerdì = lunedì; sabato/domenica = lunedì o martedì secondo contratto (`POS_ACCREDITO_WEEKEND`); slittamento sui festivi nazionali. Stati: `in_attesa` (data attesa futura), `mancante` (accredito 0), `ok` (|accredito − POS| ≤ 0,50), `differenza` (accredito minore), `extra` (accredito maggiore), `senza_chiusura_terminale`. Il badge «riconciliato con la banca» vale solo se l'origine è `estratto_conto_movimenti`, c'è almeno un movimento e lo stato è `ok`. Un Numia a zero confermato (giorno con chiusura SumUp e nessun accredito entro 7 giorni) è `numia_non_usato_estratto`.
7. **SumUp**: stato per giorno `no_pos_sumup`, `nessun_incasso` (zero esplicito), `in_attesa_payout`, `payout_da_verificare`, `riconciliato` (payout in `sumup_payouts` con stato `riconciliato` o `rettifica_confermata`).
8. **Crediti POS aperti dal solo XML** (nessuna chiusura del terminale): restano aperti finché la banca non li prova al centesimo; «differenza» se il terminale poi dice un altro totale.
9. Statistiche dell'intervallo: fase0 (provvisori/definitivi/manca_xml), fase1 (ok, differenze in più/meno, giornate unite), fase2 (ok, attesa, mancante, differenza, extra), importi da compensare, importo mancante in banca, POS Numia/SumUp/totale reali annui, movimenti banca (raw/unificati/duplicati).

*C. Lato pagina* (`processYearData`):
- Per ogni mese: POS Agenzia = somma `xml_elettronico`; POS Chiusura = somma `pos_manuale`; POS Banca = somma `accredito_banca`; Numia e SumUp separati (`pos_per_circuito`).
- **Diff. POS** = POS Agenzia − POS Chiusura; Banca vs reale = POS Banca − POS Chiusura; Diff. corrispettivi = `differenza_contanti` del server.
- **Esito** (`esitoRiga`, regola unica del colore: «chiuso», «da verificare», «da sistemare/intervento», «nessun dato»): per il registratore, *intervento* se qualche giorno è `differenza_in_piu_da_registrare`, *verificare* se `in_attesa_xml`; per la banca, *intervento* se un giorno è `mancante`, *verificare* se `differenza` o `extra`.
- `hasDiscrepancy` = problema fiscale **o** problema banca **o** |differenza contanti| > 1 €.
- Il registro contabile (pagina 3) dà una barra «completezza»: scritture registrate, fatture e corrispettivi da registrare.

**Azioni dell'utente.**
- *Vista anno / mese*: clic su una riga-mese → vista giornaliera con una riga per giorno (`Mese precedente/successivo`, «Torna all'anno»).
- *Dettaglio versamenti* (bottone nel mese): finestra con i versamenti in banca del mese (data, importo, descrizione).
- Carte dell'anno: Elettronico secondo il registratore, POS Numia chiusura serale, POS SumUp dall'app, Accreditato su BPM («solo Numia»), Documenti commerciali, Annulli, Pagato non riscosso, Ammontare annulli, Corrispettivi XML, Corrispettivi in Cassa, Versamenti, Saldo Cassa.
- Nessun bottone scrive.

**Stati e valori.** `stato_corrispettivo`: provvisorio / definitivo_xml / manca_xml / sconosciuto. `stato_serale`: ok, differenza_in_piu_da_registrare, in_attesa_xml, chiusa_col_giorno_dopo, no_dati. `stato_accredito`: ok, in_attesa, mancante, differenza, extra, senza_chiusura_terminale, no_pos_manuale. SumUp: vedi sopra.

**Automatismi.** Fase `pos` del ciclo giornaliero delle 07:00 (`alert_oggi`, tolleranza 0,5 €): crea alert se il POS non quadra (`_alert_pos_non_quadrato`); `pos_numia`: ricostruisce le chiusure Numia mancanti dagli accrediti dell'estratto; `riconciliazioni` sumup. Il ciclo ha riprove alle 08, 09, 10 (`controlli_giornalieri`) [codice].

**Casi limite e regole nascoste.**
- Un XML senza `pagato_contanti` rende «non calcolabile» la differenza contanti di tutto il periodo (non zero).
- Gli annulli e il non riscosso contano solo se positivi.
- Il POS «reale» **non** include mai l'XML: l'XML resta termine di confronto fiscale.
- Le date: l'accredito si abbina al giorno della causale («DEL gg/mm/aa»), non alla data contabile.

**Numeri reali [dati].** Corrispettivi: 584 righe (02/01/2025 – 05/10/2026), tutte `definitivo_xml`, tutte con `pagato_contanti`, `pagato_elettronico` e `non_riscosso`. `chiusure_pos_manuali` 2026: Numia 194 righe (340.625,85 €), SumUp 102 righe (191.077,37 €); nessuna del 2025 (quindi il 2025 ha solo l'XML). `pos_chiusure_audit` 557, `sumup_payouts` 102, `sumup_transactions` 17.942, `estratto_conto_movimenti` 14.001. Cassa (prima_nota_cassa): categoria Corrispettivi 2025 = 348 righe (365.962,56 €), 2026 = 220 (190.192,10 €); Fatture 2026 = 527 righe (52.091,46 €); trasferimenti interni 2026 = 31 (121.270,00 €).

**Nel nuovo.** **Parziale.** `p-controllomese` (migrazione 0163, funzione `controllo_mensile()`): per mese solo venduto corrispettivi, POS totale e differenza (`coerenza_pos_giornaliera`), entrate e uscite banca (`movimenti_banca`), da gennaio 2026, **sola lettura senza esiti**. `p-coerenza` (Coerenza POS) copre la differenza giornaliera. **Mancano**: contanti XML contro corrispettivi in Cassa e differenza contanti, versamenti, saldo cassa, annulli, non riscosso, documenti commerciali; fase 0 (stato provvisorio/definitivo/manca_xml); fase 1 asimmetrica con alert «registra in più»; fase 2 con data attesa di accredito (calendario lavorativo + festivi + weekend), stati mancante/differenza/extra, badge riconciliato solo da estratto; giornate unite dalla chiusura RT del giorno dopo; SumUp payout; esiti a colori; vista giornaliera del mese; barra di completezza del registro.

---

## 6. Calendario fiscale (/contabilita/calendario)

**Scopo.** Le scadenze fiscali dell'anno, una per riga, con stato (completata con quietanza F24 / confermata a mano / nessuna evidenza), scadenze imminenti e notifiche. Per dichiarazione della pagina: «Lettura sicura: aprire o aggiornare la pagina non crea e non modifica record» [codice: `CalendarioFiscale.jsx`].

**Dati letti/scritti.**
- `GET /api/fiscalita/calendario/{anno}`, `GET /api/fiscalita/notifiche-scadenze?anno=&giorni=30`.
- Scrive: `POST /api/fiscalita/calendario/completa/{id}?anno=&note=`, `POST .../calendario/riapri/{id}?anno=&motivo=`, `POST .../notifiche-scadenze/invia?scadenza_id=&tipo_notifica=dashboard|email&anno=`; admin: `POST .../calendario/conferma-massiva?dal=&al=&escludi=&dry_run=`.
- Collezioni: `calendario_fiscale` (solo gli **stati**; i template non si salvano), `notifiche_scadenze`, `notifications`, `piano_tributi` (voci e caselle), F24 e quietanze (`f24_unificato`, `quietanze_f24`, `fiscal_documents`), `sistema_stato`, audit.

**Logica passo per passo [codice].**
1. **Le scadenze nascono in codice** (`genera_scadenze_anno(anno)`), non da una tabella. Elenco generato per l'anno A:
   - **IVA**: liquidazioni mensili `iva_liq_A_MM` (versamento il **16 del mese dopo; se il mese dopo è agosto il 20**, slitta a lunedì se cade sabato/domenica); codice tributo 6001 per il mese 1 e `60MM` per gli altri (mese 10 = 6010, 11 = 6011, 12 = 6012); acconto IVA il 27/12 (6013); dichiarazione IVA annuale il 30/04 dell'anno dopo; **LIPE** 4 trimestri (31/05, 30/09, 30/11, 28/02 dell'anno dopo).
   - **Imposte dirette**: saldo IRES (2003) e saldo IRAP (3800) dell'anno prima + primo acconto, il 30/06; secondo acconto IRES (2002) e IRAP (3813) il 30/11; Redditi SC il 31/10.
   - **Ritenute** mensili `ritenute_A_MM` (16 del mese dopo, 20 per agosto; codice 1040); **770** il 31/10; **CU** invio e consegna il 16/03.
   - **IMU** acconto 16/06 e saldo 16/12 (codice 3918).
   - **INPS dipendenti** mensili `inps_A_MM` (16 del mese dopo).
   - **Bilancio**: approvazione 30/04 («entro 120 giorni dalla chiusura, prorogabile a 180») e deposito al Registro Imprese 30/05.
   - **Intrastat** mensile il giorno 25; **libro inventari** 31/12; **conservazione digitale** 31/12; **diritto annuale CCIAA** 30/06; **vidimazione libri sociali** 16/03 (tassa 309,87 o 516,46 €, codice 7085).
   - Tutte le date che cadono di sabato o domenica sono spostate al primo giorno lavorativo successivo (`_sposta_da_weekend`; i **festivi nazionali non sono considerati**).
   - `applicabilita` = «da_verificare» per IMU, INTRASTAT, CCIAA, LIBRI_SOCIALI, INVENTARI, CONSERVAZIONE, altrimenti «ordinaria»; `stato_data` = «regola_periodica» per IVA, RITENUTE, INPS, altrimenti «verificare_su_scadenzario» (fonte: scadenzario ufficiale Agenzia Entrate, link mostrato).
2. **Composizione** (`_leggi_calendario_anno`): ai template si sovrappongono gli **stati persistiti** in `calendario_fiscale` per anno (campi copiati: `completato`, `data_completamento`, `note_completamento`, `completato_da`, `quietanza_id`, `f24_id`, `created_at`, `updated_at`). Se per lo stesso id ci sono più righe, vince la più «forte»: completato, poi `completato_da = quietanza_f24`, poi con `quietanza_id`/`f24_id`, poi la più recente. Le righe persistite senza template restano come «record personalizzato» (applicabilità «da_verificare»); quelle senza id come «legacy».
3. **Provenienza** (`_arricchisci_stato_scadenza`): non completata = «nessuna_evidenza»; `completato_da = quietanza_f24` = prova «documentale» (la quietanza F24 è tracciata); `conferma_manuale` = «manuale»; altro = «manuale_legacy_non_tracciata» («Legacy da verificare»).
4. **Collegamento al Piano tributi** (solo per admin, `collega_al_piano`): le scadenze con codici attesi (ritenute → voce `ritenute_1001`; INPS → `inps_dm10`; IVA mensile → `iva_mensile`; saldi e secondi acconti IRES/IRAP) prendono dalla griglia del Piano i **codici attesi**, lo stato della casella e i versamenti trovati; per le annuali si aggancia la casella con data più vicina, ma **solo entro 5 giorni** (tolleranza); oltre, nessun aggancio. `conferma_senza_f24 = true` se la scadenza è confermata a mano **e** una voce obbligatoria è «manca F24» (conferma incoerente). Un guasto del Piano non rompe il calendario.
5. **Prossime**: non completate con data ≥ oggi; `imminenti_7_giorni` = entro 7 giorni.
6. **Notifiche** (`notifiche-scadenze`, finestra `giorni`=30 dalla pagina, massimo 50): non completate tra oggi e oggi + giorni; **urgenti** ≤ 3 giorni, **prossime** ≤ 7, **pianificabili** oltre. Riepilogo: critiche / alta priorità / normali.
7. **Completamento**: la pagina chiede conferma («solo se possiedi una prova verificabile»). Il backend (`conferma_scadenza`, writer unico) è idempotente: scadenza già completata → non tocca nulla; **scadenza con data futura → rifiutata (409)** («non è ancora arrivata»; il 06/10/2026 ventitré scadenze future erano state confermate per errore e sparivano dallo scadenzario); altrimenti `upsert` con `completato=true`, `data_completamento`, `note_completamento`, `completato_da='conferma_manuale'` e scrive l'audit. Una quietanza F24 che arriva dopo sostituisce la conferma con la prova.
8. **Riapertura**: solo se la conferma è manuale (una scadenza chiusa da **quietanza F24 non si riapre**: 409). Imposta `completato=false`, `riaperta_il`, `motivo_riapertura`, toglie data, note e `completato_da`, scrive l'audit.
9. **Conferma massiva** (admin, `dry_run` di default): per gli anni `dal`..`al` conferma tutte le scadenze con data ≤ oggi (fuso Roma), escludendo i tipi indicati (predefinito INTRASTAT), le già completate e le future. Eseguita **una sola volta** all'avvio per decisione del titolare 07/10/2026 («dal 2015 a oggi adempiute, tranne Intrastat»), con marcatore `calendario_conferma_massiva_2015_oggi_v1` in `sistema_stato`.
10. **Notifica singola** (`invia`): `dashboard` → inserisce in `notifications` {titolo «Scadenza: …», messaggio, data, `scadenza_id`, `letta=false`}; `email` → **prepara soltanto** oggetto e corpo («[SCADENZA FISCALE] …»), non invia.

**Azioni dell'utente.**
- *Aggiorna*, *filtro mese* (tutti + 12 mesi), *filtro stato* (tutti / completate / da fare), ordine per data, limite visibile 200 (con «mostra altre»).
- *Segna completata* (conferma obbligatoria, nota fissa «Conferma manuale dalla pagina Calendario Fiscale»), *Riapri* (motivo «Correzione manuale dalla pagina Calendario Fiscale»), *Notifica dashboard* e *Prepara email*. Pulsanti in scrittura nascosti a chi non ha il permesso (`SeScrittura`).
- Riquadro rosso «scadenze critiche» (≤ 3 giorni) e elenco imminenti a 7 giorni; link alla Gestione IVA per liquidazioni e attribuzione fatture.
- Indicatori: «scaduta» se la data è passata, «imminente» se mancano 0-7 giorni, colore per tipo (F24, IVA, …).

**Stati e valori.** `provenienza_stato`: nessuna_evidenza / quietanza_f24 / conferma_manuale / manuale_legacy_non_tracciata. `livello_evidenza`: nessuna / documentale / manuale / da_verificare. `applicabilita`: ordinaria / da_verificare. `stato_data`: regola_periodica / verificare_su_scadenzario / da_verificare. Livelli delle notifiche F24: SCADUTA (giorni < 0), CRITICA (0), ALTA (1-3), MEDIA (4-7), BASSA (8-15), OK (oltre).

**Automatismi.** (a) Ciclo giornaliero 07:00 fase `f24_scadenze` («F24 imminenti e in ritardo»); (b) job `check_scadenze_f24_task` (descritto «ogni giorno alle 8:00»): `invia_notifiche_scadenze` segnala prima gli F24 scaduti senza prova di pagamento (alert nel catalogo unico), poi cerca F24 non chiusi da quietanza con scadenza **entro 15 giorni o scaduta da non più di 30 giorni** e manda Telegram + email + alert per i livelli SCADUTA, CRITICA, ALTA, MEDIA; (c) fase `partite` per partite aperte; (d) dopo una quietanza F24 abbinata lo stato diventa `completato_da = quietanza_f24` [la scrittura di questo ramo è nei servizi F24: n.v. in dettaglio]. Gli orari esatti dei cron sono in `scheduler.py` [n.v. oltre a quelli letti].

**Casi limite e regole nascoste.** Date non verificate sul sito ufficiale: sono promemoria. Il calendario non conosce le proroghe e i festivi. Le conferme manuali non sono prova. `completato` mai dedotto dall'importo.

**Numeri reali [dati].** `calendario_fiscale`: 226 righe di stato. Dal 2007 al 2025 tutte completate da `quietanza_f24` (es. 2018 = 26, 2025 = 20). Nel 2026: 11 righe da quietanza + 24 confermate a mano (IVA 8, RITENUTE 3, INPS 3, LIPE 2, CU 2, BILANCIO 2, IRAP 1, IRES 1, IMU 1, CCIAA 1, LIBRI_SOCIALI 1). `notifiche_scadenze`: 14 righe. `piano_tributi`: 20 righe.

**Nel nuovo.** **Parziale.** `p-calendario` («Calendario e scadenze», migrazione 0517, vista `calendario_scadenze`): un solo elenco di ciò che chiede un'azione (tributi non pagati, rate dei mutui, rate delle dilazioni INPS, avvisi aperti), con «scaduta» = data passata e pagamento non risultante. È costruito **dai documenti**, non da un generatore di scadenze ricorrenti. **Mancano**: il generatore delle scadenze ordinarie dell'anno (IVA, LIPE, IRES/IRAP, ritenute, 770, CU, IMU, INPS, bilancio, CCIAA, ecc.) con spostamento da weekend e codici tributo; lo stato «completata da quietanza / confermata a mano / nessuna evidenza»; la conferma e riapertura tracciate con audit e il rifiuto delle scadenze future; il collegamento ai codici attesi del Piano tributi con «conferma senza F24»; notifiche a 3/7 giorni e la preparazione di email. Il «Piano tributi» esiste nel nuovo come `p-tributi` (docs/PIANO_TRIBUTI.md).

---

## 7. Cespiti (/contabilita/cespiti)

**Scopo.** Registro dei beni ammortizzabili con ammortamento fiscale automatico. La pagina ha **tre schede**: `cespiti` (registro e ammortamenti), `tfr` (fondo TFR) e `scadenzario` (fatture fornitore da pagare), che usano indirizzi `/contabilita/cespiti/{scheda}` [codice: `GestioneCespiti.jsx`].

**Dati letti/scritti.**
- Cespiti: `GET /api/cespiti/?attivi=true`, `GET /api/cespiti/riepilogo`, `GET /api/cespiti/verifica/{anno}`, `GET /api/cespiti/categorie`; scrive `POST /api/cespiti/`, `PUT /api/cespiti/{id}`, `DELETE /api/cespiti/{id}`, `GET /api/cespiti/calcolo/{anno}` (anteprima), `POST /api/cespiti/registra/{anno}?conferma=true`, `POST /api/cespiti/scan-fatture?soglia_valore=200&dry_run=true|false`. Nel backend esistono anche `POST /dismissione`, `GET /verifica-doppio-conteggio`, `GET /calcolo-rateo/{anno}/{mese}` (usato dal Bilancio) e `POST /archivia-fattura-stornata/{fattura_id}`; **la pagina non chiama `dismissione`**.
- TFR: `GET /api/tfr/riepilogo-aziendale?anno=`, `GET /api/tfr/situazione/{dipendente_id}`.
- Scadenzario: `GET /api/scadenzario-fornitori/?anno=`, `GET /api/scadenzario-fornitori/urgenti`.
- Collezioni: `cespiti`, `movimenti_contabili` (tipo `ammortamento`), `invoices`, `dipendenti`, `tfr_accantonamenti`, `tfr_liquidazioni`, `righe_acquisti_lotti` (esclusioni «non è un cespite»).

**Logica passo per passo [codice].**

*A. Categorie e coefficienti* (DM 31/12/1988, Gruppo XIX, settore ristorazione; costante `CATEGORIE_CESPITI`): fabbricati 3 % (33 anni), impianti generici 8 % (13), impianti cucina 12 % (8), attrezzature 25 % (4), mobili e arredi 10 % (10), automezzi 20 % (5), autovetture 25 % (4), macchine ufficio 20 % (5), software 33,33 % (3, **bene immateriale**, art. 103 TUIR), frigoriferi 12 % (8), forni 12 % (8). Ogni categoria ha il suo **conto attivo** (`CATEGORIA_CESPITE_CONTO_ATTIVO`: es. fabbricati `01.06.06`, impianti `01.06.01`, attrezzature `01.06.02`, automezzi/autovetture `01.06.03`, mobili `01.06.04`, macchine ufficio `01.06.05`, frigoriferi `01.06.07`, forni `01.06.08`, software `01.06.09`; ripiego `01.06.01`). Soglia fiscale unica: **516,46 €** (art. 102 comma 5 TUIR): sotto è costo dell'esercizio, sopra è cespite (`SOGLIA_CESPITE_TUIR`). Nota: la pagina chiama lo scan con 200 € («soglia_valore=200») e non con 516,46 [codice].

*B. Quota di ammortamento dell'anno* (`quota_ammortamento_anno`, regola unica):
1. Senza `fattura_id` e senza `documento_id` → «da_verificare, documento di acquisto mancante» (quota None, mai zero).
2. Senza `data_entrata_funzione` (o non valida) → «da_verificare». L'ammortamento decorre dall'entrata in funzione (art. 102 TUIR), non dalla data fattura.
3. Anno di entrata in funzione > anno richiesto → «non_in_funzione», quota 0.
4. **Coefficiente = il minore fra quello memorizzato sul cespite e il massimo fiscale della categoria.**
5. **Quota = valore acquisto × coefficiente / 100**; **nel primo anno è dimezzata** (÷ 2), tranne i beni immateriali (software).
6. Residuo = valore − fondo precedente; **quota = max(0, min(quota, residuo))** (non si ammortizza oltre il valore).
7. «completato» se il residuo dopo la quota è ≤ 0,01 €.

*C. Anteprima* (`/calcolo/{anno}`): per tutti i cespiti `stato=attivo` e `ammortamento_completato=false`: esito «da_verificare» → in elenco a parte; «non_in_funzione» → saltato; già presente nel `piano_ammortamento` per quell'anno → saltato; quota > 0 → riga con fondo precedente, quota, nuovo fondo, nuovo residuo, primo anno, coefficienti. Totali: `totale_ammortamenti`, `num_cespiti`, `num_da_verificare`. Fonte normativa dichiarata: DPR 917/1986 artt. 102-103; DM 31/12/1988.

*D. Rateo mensile* (`/calcolo-rateo/{anno}/{mese}`, per bilanci infra-annuali): quota annua come sopra (primo anno dimezzato salvo immateriali); quota mensile = quota annua / 12; **rateo = min(quota mensile × mese, residuo)**; esclusi i cespiti già ammortizzati definitivamente per l'anno. Solo anteprima.

*E. Registrazione definitiva* (`POST /registra/{anno}?conferma=true`):
1. Rifiuta senza `conferma` (400).
2. **Rifiuta prima del 31/12 dell'anno** (409: «la registrazione definitiva è disponibile dal 31/12/{anno}»).
3. Ricalcola l'anteprima; se ci sono cespiti «da verificare» → 409 (prima si completano le prove).
4. Se esiste già una scrittura `ammortamento` per l'anno: se copre tutti i cespiti pendenti la riusa (retry sicuro), altrimenti 409 («serve rettifica controllata, non un secondo movimento»).
5. Se non esiste: crea **una sola scrittura riepilogativa** nel libro giornale `registra_scrittura_semplice`, `tipo=ammortamento`, data 31/12, **DARE `05.04.01` Ammortamento immobilizzazioni · AVERE `01.05.01` Fondo ammortamento**, importo = totale quote, con dettaglio per cespite; chiave naturale `{tipo: ammortamento, anno}`. Con il libro giornale spento → 409.
6. Aggiorna ogni cespite: `fondo_ammortamento`, `valore_residuo`, `ammortamento_completato` e **aggiunge una riga a `piano_ammortamento`** (anno, quota, fondo dopo, residuo dopo, primo anno, data registrazione) solo se per quell'anno non c'è già (condizione atomica).
7. Audit `ammortamenti_registrati`. **Nessuna riga in prima nota cassa** (l'ammortamento è un costo non monetario: il vecchio errore faceva scendere la cassa; bug #9 di un audit).

*F. Scan fatture* (`POST /scan-fatture`): per le fatture di `invoices` non cancellate con totale > soglia: salta fatture senza id o senza data valida (la data non si inventa), note di credito, fatture stornate da note di credito; per ogni riga con importo > soglia e non esclusa (`chiavi_non_cespite`) classifica la descrizione con `classify_asset`: **esclude** se contiene una parola di `EXCLUDE_KEYWORDS` (caffè, kimbo, capsule, omaggio, storno, acconto, anticipo, consulenza, compensi, noleggio, leasing, canone, abbonamento, rifatturazione, penalità, sinistro, manutenzione, riparazione, intervento lavori, wi-fi, sim, telefon, cover, custodia, affitto, locazione, sconto, abbuono); poi cerca la prima categoria nella lista di parole (la parola deve **iniziare** una parola della descrizione: «incondizionato» non è «condizionat»): fabbricati (capannone, immobile strumentale…), automezzi (furgone, automezzo, autocarro…), autovetture, software (licenza perpetua…), forni, frigoriferi (frigo, congelator, abbattitore), macchine ufficio (computer, stampante, monitor, pc, notebook, tablet), impianti cucina (sfogliatrice, planetaria, impastatrice…), attrezzature (lavastoviglie…), mobili e arredi (mobile, arredo, sedia, tavolo, banco, armadio, vetrina), impianti generici (impianto, climatizzatore, condizionatore); sopra 2.000 € anche «supporto, cappa, scaffal, contenitor» → attrezzature. Dedup per `source_key` (fattura, descrizione, prezzo, occorrenza) e per vecchia chiave (fattura, descrizione, prezzo). **I cespiti nascono con `data_entrata_funzione = None`, provenienza «da_confermare»**, nota «Auto-estratto da fattura XML», `stato=attivo`, nessun ammortamento. Con `dry_run=true` risponde con le proposte (prime 100); con `false` inserisce in upsert e scrive l'audit `backfill_fatture`.

*G. Collegamento con il giornale* (vedi sezione 0): quando una fattura ha cespiti collegati, il motore di registrazione sposta la quota capitalizzata dal costo al conto attivo di categoria (evita il doppio conteggio costo + immobilizzazione). `GET /verifica-doppio-conteggio` segnala le fatture i cui cespiti non risultano capitalizzati nella scrittura.

*H. Verifica coerenza* (`/verifica/{anno}`, sola lettura): conta cespiti senza entrata in funzione, senza documento acquisto, con coefficiente oltre il massimo (anche con quote già registrate), confronta il totale delle quote nel registro con il totale delle scritture `ammortamento` dell'anno. **Critiche**: `scritture_ammortamento_duplicate` (più di una), `totale_scrittura_diverso_dalle_quote` (|diff| > 0,01), `quote_registrate_con_coefficiente_oltre_massimo`. **Avvisi**: coefficienti da correggere, entrata in funzione da confermare, documento d'acquisto da collegare. Stato: critico / da_verificare / coerente.

*I. Riepilogo* (`/riepilogo`): per categoria numero, valore acquisto, fondo, residuo; totali, percentuale ammortizzata (= fondo / valore × 100, 1 decimale), `entrata_funzione_da_verificare`, `documento_acquisto_da_verificare`.

*J. Dismissione* (backend; **senza bottone nella pagina**): vendita/eliminazione/permuta. Plus/minusvalenza = prezzo vendita − residuo (vendita) oppure −residuo (eliminazione/permuta). Cespite → `stato=dismesso` con record di dismissione e chiave idempotente (hash di cespite, data, tipo, prezzo). Scrive un movimento `dismissione_cespite_plusvalenza|minusvalenza|pareggio` in `movimenti_contabili` **senza righe DARE/AVERE** (solo importo e segno: plusvalenza in avere, minusvalenza in dare) e **nessuna riga di cassa/banca**: l'incasso deve arrivare dall'estratto conto. Cespite già dismesso con dati diversi → 409.

*K. Modifica e archiviazione*: `PUT` non cambia categoria né coefficiente; **valore e data di acquisto non si modificano dopo quote registrate** (409); un nuovo valore non può essere sotto il fondo; l'entrata in funzione non può precedere l'acquisto né essere successiva a una quota già registrata; scrivendo l'entrata in funzione la provenienza diventa «conferma_manuale». `DELETE` = archiviazione morbida (`stato=archiviato`, `entity_status=deleted`, motivo): vietata se ci sono quote registrate (si usa la dismissione).

*L. Scheda TFR* [codice: `app/routers/tfr.py`; il motore vero è in `app/hr`]: fondo per dipendente attivo = `tfr_accantonato` (import manuale Libro Unico) se > 0, altrimenti `tfr_maturato` (canale cedolini). Accantonamenti dell'anno: somma `quota` mensile + `quota_annuale`; rivalutazione; liquidazioni dell'anno (lordo, ritenute, netto, numero). Situazione del dipendente: registro mese per mese (quota + quota annuale, periodo «MM/AAAA» o «Anno X (import manuale)»), liquidazioni, **disponibile = accantonato − totale liquidato**. Costanti `ALIQUOTA_TFR`, `RIVALUTAZIONE_FISSA`, `TFR_DIVISORE` importate dal motore HR [valori: n.v.].

*M. Scheda Scadenzario fornitori* [codice: `scadenzario_fornitori.py`]: fatture attive **non pagate** (criterio unico `FILTRO_NON_PAGATE`) dell'anno (per `invoice_date`), opzionalmente per fornitore; l'importo ha il segno (nota di credito negativa); totale da pagare e top 20 fornitori. **Per decisione del titolare 19/09/2026 le fatture fornitore non hanno scadenza**: nessuna «scaduta» o «in scadenza», `stato=scadute` e `/urgenti` restituiscono sempre vuoto, il campo `giorni_scadenza` è ignorato. Esistono anche `/aging` (anzianità), `/cash-flow-previsionale`, `/aggiorna-scadenza`, `/scadenze-integrate` [non letti in dettaglio, n.v.].

**Azioni dell'utente.**
- *Nuovo cespite* (modulo): obbligatori descrizione, categoria, data acquisto, **data entrata in funzione**, valore (> 0); fornitore facoltativo. `POST`: coefficiente e vita utile dalla categoria, `valore_residuo = valore`, fondo 0, provenienza entrata in funzione «conferma_manuale». Risposta con quota annua ordinaria e quota del primo anno. Audit «creato».
- *Calcola ammortamenti* (`handleCalcolaAmm`): chiede l'anteprima; se ci sono cespiti da verificare mostra errore; se zero quote, «Nessuna quota da registrare»; **se oggi è prima del 31/12 dell'anno, mostra solo l'anteprima** («Registrazione definitiva dal 31/12/anno»); altrimenti chiede conferma (variante «danger») e registra.
- *Importa proposte da fatture XML* (`handleScanFatture`): prima anteprima, poi conferma («saranno inserite come da verificare, senza ammortamento automatico»).
- *Modifica riga* (descrizione, fornitore, note, entrata in funzione; valore e data acquisto solo se non ci sono quote), *Archivia* (conferma), filtro categorie, limite 200 righe.
- Pannelli di verifica coerenza e riepilogo (totali, per categoria).
- Scheda TFR: espande il registro di un dipendente. Scheda scadenzario: elenco e urgenti.

**Stati e valori.** `stato`: attivo / dismesso / archiviato. `provenienza_entrata_funzione`: da_confermare / conferma_manuale. `provenienza`: fattura_xml. `ammortamento_completato`: bool. Esiti quota: calcolata / da_verificare / non_in_funzione. Stato verifica: critico / da_verificare / coerente.

**Automatismi.** (a) Alla creazione di una fattura, un handler sull'evento `fattura.created` (`handlers/cespiti.py`, `handler_auto_cespite_da_fattura`) crea i cespiti, **registrato prima** del motore di registrazione contabile (ordine in `event_bus.py`), così il motore trova i cespiti già scritti [codice, come descritto nei commenti; il nome del file dell'handler è n.v.]. (b) Quando una nota di credito storna una fattura, i suoi cespiti si archiviano (`archivia_cespiti_fattura_stornata`). (c) Nessun cron per gli ammortamenti: la registrazione è manuale dopo il 31/12.

**Casi limite e regole nascoste.** Doppio conteggio costo/cespite risolto con la lettura dei cespiti nel motore. Un cespite senza documento o senza entrata in funzione non ha mai quota stimata. Il coefficiente non può superare il massimo fiscale (si prende il minore). Una sola scrittura di ammortamento per anno.

**Numeri reali [dati].** `cespiti`: 20 righe, tutte con provenienza `fattura_xml`, entrata in funzione «da_confermare» e **nessuna data di entrata in funzione** (0 su 20), nessun ammortamento registrato (0 con piano). Attivi 14: impianti cucina 5 (39.130,00 €), mobili e arredi 4 (5.670,00 €), frigoriferi 2 (7.350,00 €), attrezzature 2 (6.160,00 €), forni 1 (8.095,00 €). Archiviati 6 (impianti cucina 3, frigoriferi 2, forni 1: sono le copie doppie). Quindi **oggi l'ammortamento calcolabile è zero** e l'anteprima segnala 14 cespiti «da verificare». Nel Bilancio gli attivi contano per il loro `valore_residuo` (= valore, fondo 0). Scritture `ammortamento` nel giornale: 0 [dati: nessuna nei tipi elencati]. `tfr_accantonamenti`: 150 righe; `tfr_liquidazioni`: non presente tra le collezioni elencate.

**Nel nuovo.** **Mancante.** Il nuovo dichiara «Non ci sono i cespiti: nessun documento letto li elenca» (`p-mutui`, descrizione) e non ha pagina, tabelle o funzioni per cespiti/ammortamenti (ricerca nelle migrazioni: nessun `cespit`). `p-hrtfr` (TFR) copre il lato personale. Scadenzario fornitori: il nuovo ha `p-dapagare` («Da pagare») [contenuto non confrontato, n.v.]. **Manca tutto**: registro cespiti, tabella coefficienti DM 1988, calcolo quota con primo anno dimezzato e tetto al residuo, rateo mensile, registrazione ammortamenti a fine anno, scan delle fatture con le parole chiave e le esclusioni, entrata in funzione da confermare, dismissione con plus/minusvalenza, verifica di coerenza. Prima di costruirlo servono la data di entrata in funzione di ognuno dei 14 beni (dato che nel vecchio non c'è) e la conferma del titolare sulle categorie.

---

## 8. Finanziaria (/contabilita/finanziaria)

**Scopo.** «Situazione finanziaria»: liquidità, debiti e crediti in un colpo d'occhio [codice: `Finanziaria.jsx`, `app/routers/finanziaria.py`].

**Dati letti/scritti.** `GET /api/finanziaria/summary?anno=`. Componenti `SaldoBancaEstratto` e `SaldiEstrattiBpm` (saldi letti dagli estratti). Collezioni: `prima_nota_cassa`, `prima_nota_banca`, `invoices`, `fatture_emesse`, estratti conto. Solo lettura.
