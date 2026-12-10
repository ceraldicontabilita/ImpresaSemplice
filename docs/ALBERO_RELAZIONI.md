# Albero delle relazioni dei dati

Il database contiene l'albero operativo. Le relazioni registrate guidano le migrazioni e le pagine del gestionale.

Consulta `select * from public.albero_elenco order by ramo, tabella;` per l'elenco completo.

## 1. Come funziona

| Pezzo | Cosa fa |
|---|---|
| `albero_tabelle` | Ogni tabella dello schema `public` con il suo **ramo** (Fatture, Banca e pagamenti, Personale…) e il suo **ruolo** (anagrafica, dati, legame, regole, copia di prova o storico, sistema). |
| `albero_relazioni` | Ogni colonna che punta a un'altra tabella, con la protezione: **chiave esterna** (protetta dal database), **per testo: da sistemare** (nome, codice fiscale o partita IVA: da portare a id), **in collegamenti**, **id esterno: non è un legame** (Drive, PayPal, SumUp, Gmail…), **copia di prova o storico**. |
| `collegamenti_tipi`, `collegamenti_ammessi` | In `collegamenti` entrano solo le 14 coppie previste (per esempio fattura → documento, prima nota → fattura) e solo id che **esistono davvero** (trigger `collegamenti_albero`). |
| `albero_blocca_ddl` (trigger sugli eventi) | Rifiuta una **tabella nuova** non scritta in `albero_tabelle`, una **colonna `*_id` nuova** non scritta in `albero_relazioni` e una **chiave esterna nuova** non scritta come tale. |
| `albero_controllo()` | Elenca tutto ciò che è fuori dall'albero. Righe «errore» = struttura sbagliata (deve essere **0**); righe «dato da sistemare» = dati da correggere. |
| `albero_elenco` | La vista da cui si scrive questo file. |

### Come si aggiunge una tabella o un legame (l'unico modo)
1. Prima si scrive la tabella in `albero_tabelle` (ramo e ruolo): `insert into albero_tabelle (tabella, ramo, ruolo) values ('nuova_tabella', 'Fatture', 'dati');`
2. Ogni colonna `*_id` si scrive in `albero_relazioni`, con la tabella a cui punta: `insert into albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione) values ('nuova_tabella', 'fattura_id', 'fatture', 'id', 'chiave esterna');`
3. Poi si crea la tabella **con la chiave esterna** (`references fatture(id)`).
4. Un legame nuovo in `collegamenti` (una coppia di tipi che non c'è) si scrive prima in `collegamenti_ammessi`, e solo se il titolare lo ha deciso.
5. A fine lavoro: `select * from albero_controllo() where gravita = 'errore';` deve dare 0 righe.

Vietato: legare per nome, codice fiscale o partita IVA in una tabella nuova (si usa l'id); salvare un id come testo fuori da `collegamenti`; aprire un ramo nuovo senza dirlo al titolare.

Attenzione: `carica_estratto` e `carica_fattura_xml` cancellano e rileggono un documento letto con errore. Se una riga nuova punta a un documento in errore, la rilettura si ferma sulla chiave esterna: si collega solo a documenti letti bene.

## 2. Riscontro del 3 dicembre 2026

Il controllo del database restituisce **zero errori strutturali**. Le chiavi esterne per persona sono già compilate in `partitario_stipendi`, `cedolini_storici_drive`, `prima_nota_excel_mensile` e `pagamenti_riferimenti`. Tutte le fatture emesse hanno `soggetto_id`. Nei preventivi 14 pratiche risalgono a un soggetto tramite la fattura collegata. Le 10 fatture estere risalgono a tre soggetti tramite paese e partita IVA letti dalle fatture.

| Tabella | Chiave | Righe ancora da verificare |
| --- | --- | --- |
| `preventivi_pagamenti` | `soggetto_id` | 96 prive di prova fiscale sufficiente |

Il 10/12/2026, con l'OK del titolare, sono state eliminate le 2 righe vuote del foglio paghe senza persona (anno 0, importo 0) e la proposta di categoria del documento che non esiste più; il vincolo `categorie_proposte_documento_id_albero_fk` è ora convalidato.

Il risultato corrente si legge con `select * from public.albero_controllo();`. La fotografia precedente resta nella [revisione Git](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/5409fd518d28fb82ce751afc8b11b4a8113872e2/docs/ALBERO_RELAZIONI.md).

## 3. Consultare le relazioni

- `public.albero_elenco` espone i rami e le tabelle correnti.
- `public.albero_relazioni` registra le colonne, le origini, le destinazioni e le protezioni.
- `public.collegamenti_ammessi` contiene le coppie ammesse per i collegamenti documentali.

### Coppie ammesse in `collegamenti`
| Da | A | Significato |
|---|---|---|
| fattura | documento | file XML o PDF della fattura |
| movimento | documento | ricevuta, commissione, stipendio, preventivo del pagamento |
| movimento | fattura | bonifico del professionista / preventivo pagato |
| prima_nota | fattura | pagamento della fattura |
| prima_nota | movimento | movimento bancario della prima nota |
| prima_nota | documento | prova del pagamento |
| f24 | documento | file dell'F24 e fonti del credito |
| f24 | f24 | copia della stessa delega |
| documento | f24 | quietanza e ricevute Entratel |
| documento | documento | pagamento del verbale |
| documento | fattura | copia di cortesia |
| fascicolo_credito | f24 | utilizzo del credito in F24 |
| fascicolo_credito | documento | documento fonte del credito |
| avviso | ravvedimento | ravvedimento proposto |

### Preventivi e fornitori (0680)

La fattura ricevuta collegata fornisce il soggetto documentato che viene scritto in `preventivi_pagamenti.soggetto_id`. Il nome originale rimane nella pratica. Senza prova la chiave resta vuota e la pratica compare nel controllo.

### Decisioni importate per Ricette e Lotti (0684)

Nel ramo Fornitori, la regola in `lotti_decisioni_import` associa `soggetto_id` a `soggetti.id` e `nome_nostro_id` a `nomi_nostri.id` con chiavi esterne. Il nome nullo indica esclusione. Le fatture usano la decisione per soggetto e chiave XML; la prima fattura effettiva conserva data e quantità proprie.

La tabella `lotti_dichiarazioni_allergeni` (0688, Magazzino, ricette e laboratorio) conserva il nome dell’elenco originale e la chiave esterna facoltativa `nome_nostro_id` verso `nomi_nostri.id`. Le voci ancora da abbinare conservano i conteggi originali.

### Consegne Menu e consumazioni B&B

| Tabella | Ruolo | Punta a |
|---|---|---|
| `banco_consumi` | dati | una sola origine tra `menu_ordini_righe`, `bb_asporto_righe` e `bb_voucher`. Il prodotto punta a `prodotti` quando identificato |
| `banco_consumo_lotti` | legame | `consumo_id` → `banco_consumi`; `produzione_id` → `produzioni`; `invio_id` → `banco_invii` quando il lotto arriva dalle riserve |

Per i prodotti diretti la chiave del consumo identifica i movimenti nel FIFO del magazzino. La vista `banco_vendite_registrate` raggruppa le consegne attive dei lotti finiti per data, ricetta e unità.
