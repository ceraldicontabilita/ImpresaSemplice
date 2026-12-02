# Albero delle relazioni dei dati

Aggiornato il **22/11/2026** (migrazione `0611_albero_relazioni.sql`). Per l’assetto attuale fa fede l’albero applicato nel database. I diagrammi e gli elenchi qui sotto sono la fotografia della revisione indicata. Regola del titolare: «si crea albero relazione completo e fai in modo che deve essere costruito così e che non si inventano cose nuove o associazioni in posti sbagliati».

L'albero **sta nel database**, non solo qui. Questo file è la sua copia leggibile e si rigenera da `select * from albero_elenco order by ramo, tabella;`.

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

## 2. Stato al 22/11/2026

- 310 tabelle, tutte con un ramo; 315 legami scritti; 258 chiavi esterne (44 nuove: 0 righe orfane, tranne 1 in `categorie_proposte`, dove la chiave è «not valid» e protegge solo le righe nuove).
- `albero_controllo()`: **0 errori**, 9 «dati da sistemare»:

| Tabella | Colonna | Righe che non trovano la riga |
|---|---|---|
| `partitario_stipendi` | dipendente | 42 senza dipendente |
| `cedolini_storici_drive` | dipendente | 40 |
| `prima_nota_excel_mensile` | dipendente | 37 |
| `pagamenti_riferimenti` | dipendente | 2 |
| `prima_nota_excel_pagamenti` | dipendente | 2 |
| `preventivi_pagamenti` | fornitore | 91 senza soggetto |
| `fatture_estere` | fornitore | 32 (fornitori esteri, spesso non in `soggetti`) |
| `fatture_emesse` | cessionario_piva | 16 (clienti) |
| `categorie_proposte` | documento_id | 1 documento che non esiste |

Cosa resta da fare (non fatto, da decidere): portare i legami «per testo» a `dipendente_id` / `soggetto_id`; la vecchia `anagrafica_fornitori` (non letta da nessuna pagina) e il metodo di pagamento in `fornitori_metodi_pagamento` sono seguiti in un altro lavoro.

## 3. L'albero, ramo per ramo

Colonne: **tabella** · **ruolo** · **punta a** (colonna → tabella) · **è puntata da**.

### Documenti e Drive (radice: `documenti`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `altri_errori` | dati |  |  |
| `attese_documentali` | dati | famiglia → catalogo_tributi |  |
| `cartelle_da_togliere` | dati |  |  |
| `cartelle_drive` | dati | drive_id → — (id esterno) |  |
| `cartelle_righe` | dati | documento_id → documenti |  |
| `categoria_prima_20261116` | copia di prova o storico |  |  |
| `categorie_correzioni` | dati | documento_id → documenti |  |
| `categorie_proposte` | dati | documento_id → documenti |  |
| `censimento_contenuto` | dati | documento_id → documenti |  |
| `documenti` | dati |  | avvisi, bilanci_4sezioni, bilanci_depositati, bilancio_conti, bilancio_depositato_voci, carte_bnl_estratti, carte_bnl_movimenti, carte_estratti, carte_movimenti, cartelle_righe, cassetto_versamenti_blocchi, cassetto_versamenti_righe, categorie_correzioni, categorie_proposte, cedolini, censimento_contenuto, contratti_modelli, corrispettivi, cu_percipienti, d770_quadri, documenti_persone, documenti_posizioni, documenti_riferimenti, documenti_testo, estratti, estratti_mensili_generati, f24, f24_barcode_righe, f24_codice_atto, f24_modelli, f24_ricevute_link, fatture, fatture_estere, fatture_estere_scartate, fatture_pdf_copie, fornitori_contatti_letti, inps_dilazioni, inps_f24_riepilogo_annuo, inps_f24_righe, lul_vecchi_netti, mutui_piano, noleggi_fatture_targa, noleggi_offerte, noleggi_veicoli_documenti, pagamenti_riferimenti, pagopa_documenti, paypal_estratti, paypal_estratti_generati, paypal_movimenti, pos_estratti, pos_nexi_estratti, pos_nexi_giorni, presenze_consulente, prima_nota_prove, relazione_stipendi, revisione_classificazioni, ricevute_bonifico_mb, satispay_mesi, sumup_payment_report_righe, sumup_rendiconti, sumup_versamenti_resoconti, sumup_versamenti_righe, unilav_letti, verbali_controllo, verbali_pagamenti |
| `documenti_posizioni` | legame | documento_id → documenti; drive_id → — (id esterno) |  |
| `documenti_riferimenti` | legame | documento_id → documenti |  |
| `documenti_testo` | dati | documento_id → documenti |  |
| `documenti_tipo_letto` | dati | regola_id → — (id esterno, vuota) |  |
| `drive_altri` | dati |  |  |
| `drive_copie_da_cestinare` | dati | documento_id → documenti; drive_id, tenuta_drive_id (id esterni) |  |
| `drive_csv_movimenti` | dati |  |  |
| `drive_file` | dati | parent_id → — (id esterno) |  |
| `drive_immagini` | dati | parent_id → — (id esterno) |  |
| `drive_inventario` | dati | parent_id → — (id esterno) |  |
| `drive_inventario_cartelle` | dati |  |  |
| `drive_pdf` | dati | parent_id → — (id esterno) |  |
| `drive_posizione_prima_20261115` | copia di prova o storico | documento_id, drive_id (copia) |  |
| `mappa_documenti` | dati |  |  |
| `mittenti_attendibili` | dati |  |  |
| `p7m_estratti` | dati |  |  |
| `regole_riconoscimento` | regole |  |  |
| `revisione_classificazioni` | dati | documento_id → documenti |  |

### Fornitori (radice: `soggetti`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `soggetti` | anagrafica |  | anagrafica_fornitori, articoli_fornitore, assegni, avvisi, fatture, fatture_emesse*, fatture_estere*, fornitori_anagrafica, fornitori_contatti_letti, fornitori_metodi_pagamento*, listini_fornitori*, lotti, lotti_fornitori, ordini, ordini_carrello, preventivi_pagamenti*, schede_tecniche*, scorte_minime, smaltimenti* |
| `fornitori_anagrafica` | anagrafica | soggetto_id → soggetti |  |
| `anagrafica_fornitori` | dati | soggetto_id → soggetti |  |
| `fornitori_metodi_pagamento` | dati | partita_iva → soggetti (per testo) |  |
| `fornitori_contatti_letti` | dati | documento_id → documenti; soggetto_id → soggetti |  |
| `fornitori_esclusioni_storico` | copia di prova o storico | soggetto_id (copia) |  |
| `articoli_fornitore` | dati | nome_nostro_id → nomi_nostri; soggetto_id → soggetti | articoli_fornitore_unione, dizionario_scartate |
| `articoli_fornitore_unione` | dati | canonico_id → articoli_fornitore |  |
| `dizionario_scartate` | dati | articolo_id → articoli_fornitore |  |
| `listini_fornitori` | dati | partita_iva → soggetti (per testo) | listini_righe |
| `listini_righe` | dati | listino_id → listini_fornitori; nome_nostro_id → nomi_nostri |  |

\* = legame per testo, da sistemare.

### Fatture (radice: `fatture` → `documenti`, `soggetti`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `fatture` | dati | documento_id → documenti; soggetto_id → soggetti | assegni_fatture, banca_collegamenti, fatture_compensate, fatture_contanti_app, fatture_emesse_decisioni, fatture_iva, fatture_pdf_copie, fatture_righe, fatture_scadenze, lotti, noleggi_fatture_targa, pagamenti_carte_personali, preventivi_pagamenti, prima_nota, provvisori_decisioni |
| `fatture_compensate` | dati | fattura_id → fatture; nota_credito_id → fatture |  |
| `fatture_contanti_app` | dati | fattura_id → fatture |  |
| `fatture_emesse` | dati | cessionario_piva → soggetti (per testo) |  |
| `fatture_emesse_decisioni` | dati | corrispettivo_id → corrispettivi; fattura_id → fatture |  |
| `fatture_estere` | dati | documento_id → documenti; fornitore → soggetti (per testo); id_iva (id esterno); movimento_id → movimenti_banca; paypal_id → paypal_movimenti |  |
| `fatture_estere_scartate` | dati | documento_id → documenti |  |
| `fatture_iva` | dati | fattura_id → fatture |  |
| `fatture_pdf_copie` | legame | fattura_id → fatture; pdf_id → documenti |  |
| `fatture_righe` | dati | fattura_id → fatture | magazzino_conteggi, magazzino_movimenti, smaltimenti |
| `fatture_scadenze` | dati | fattura_id → fatture (la colonna `modalita` non si usa mai) |  |
| `provvisori_decisioni` | dati | fattura_id → fatture |  |
| `report_fatture_2026` | dati |  | prima_nota_scarti |

### Banca e pagamenti (radice: `conti` → `estratti` → `movimenti_banca`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `conti` | anagrafica |  | assegni, assegni_carnet, estratti, movimenti_banca |
| `estratti` | dati | conto_id → conti; documento_id → documenti | movimenti_banca |
| `movimenti_banca` | dati | conto_id → conti; estratto_id → estratti | assegni, assegni_riconciliazioni, assicurazioni_pagamenti, banca_collegamenti, bonifici_excel_abbinamenti, conciliazioni_pagamenti, f24_deleghe_pagamenti, fatture_estere, finanziamenti_soci, movimenti_banca_mb, movimenti_soci, mutui_pagamenti, noleggi_pagamenti, pagamenti_riferimenti, partitario_stipendi, paypal_movimenti, preventivi_pagamenti, prima_nota, relazione_stipendi, verbali_pagamenti |
| `movimenti_banca_mb` | dati | movimento_id → movimenti_banca |  |
| `movimenti_soci` | dati | movimento_id → movimenti_banca |  |
| `movimenti_sumup` | dati |  |  |
| `banca_collegamenti` | legame | fattura_id → fatture; movimento_id → movimenti_banca | banca_collegamenti_conferme |
| `banca_collegamenti_conferme` | dati | collegamento_id → banca_collegamenti |  |
| `banca_documenti_letti` | dati |  |  |
| `banca_regole` | regole |  |  |
| `assegni` | dati | carnet_id → assegni_carnet; conto_id → conti; movimento_id → movimenti_banca; soggetto_id → soggetti; sostituisce_id → assegni; sostituito_da_id → assegni | assegni_fatture, assegni_riconciliazioni, assegni_storico |
| `assegni_carnet` | dati | conto_id → conti | assegni |
| `assegni_fatture` | legame | assegno_id → assegni; fattura_id → fatture |  |
| `assegni_riconciliazioni` | dati | assegno_id → assegni; movimento_id → movimenti_banca |  |
| `assegni_storico` | copia di prova o storico | assegno_id → assegni |  |
| `assicurazioni_pagamenti` | dati | movimento_id → movimenti_banca |  |
| `bonifici_excel_abbinamenti` | legame | dipendente → dipendenti (per testo); movimento_id → movimenti_banca; partitario_id → partitario_stipendi |  |
| `elenco_bonifici_titolare` | dati |  |  |
| `ricevute_bonifico_mb` | dati | documento_id → documenti |  |
| `preventivi_pagamenti` | dati | fattura_id → fatture; fornitore → soggetti (per testo); movimento_id → movimenti_banca |  |
| `finanziamenti_soci` | dati | movimento_id → movimenti_banca |  |
| `mutui_finanziamenti` | dati |  |  |
| `mutui_pagamenti` | dati | movimento_id → movimenti_banca |  |
| `mutui_piano` | dati | documento_id → documenti |  |
| `mutui_rendiconti` | dati |  |  |
| `pagamenti_carte_personali` | dati | fattura_id → fatture | rimborsi_carte_personali |
| `rimborsi_carte_personali` | dati | pagamento_id → pagamenti_carte_personali; prima_nota_id → prima_nota |  |
| `pagamenti_riferimenti` | legame | avviso_gmail_id (id esterno); dipendente → dipendenti (per testo); documento_id → documenti; movimento_id → movimenti_banca; partitario_id → partitario_stipendi |  |
| `carte_estratti`, `carte_movimenti`, `carte_bnl_estratti`, `carte_bnl_movimenti` | dati | documento_id → documenti |  |
| `paypal_movimenti` | dati | documento_id → documenti; finanziamento_id (id esterno); movimento_banca_id → movimenti_banca | fatture_estere |
| `paypal_estratti` | dati | documento_id → documenti |  |
| `paypal_estratti_generati` | dati | documento_id → documenti; drive_id (id esterno) |  |
| `paypal_conto` | dati | id_paypal (id esterno) |  |
| `estratti_mensili_generati` | dati | documento_id → documenti; drive_id (id esterno) |  |
| `pos_estratti`, `pos_nexi_estratti`, `pos_nexi_giorni` | dati | documento_id → documenti |  |
| `pos_varie_lette`, `incassi_pos_giornalieri`, `incassi_pos_storici`, `coerenza_pos_controlli` | dati |  |  |
| `satispay_mesi` | dati | documento_id → documenti |  |
| `satispay_chiusure_giornaliere` | dati |  |  |
| `sumup_rendiconti`, `sumup_versamenti_resoconti`, `sumup_versamenti_righe`, `sumup_payment_report_righe` | dati | documento_id → documenti |  |
| `sumup_bonifici_inviati`, `sumup_resoconti_versamenti`, `sumup_transazioni`, `sumup_versamenti` | dati |  |  |
| `reg_pagamenti` | dati | item_id (id esterno) |  |
| `reg_config` | regole |  |  |
| `reg_tentativi` | dati |  |  |

### Prima nota e cassa
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `prima_nota` | dati | fattura_id → fatture; movimento_id → movimenti_banca | prima_nota_prove, prima_nota_storico, rimborsi_carte_personali |
| `prima_nota_prove` | dati | documento_id → documenti; prima_nota_id → prima_nota |  |
| `prima_nota_storico` | copia di prova o storico | prima_nota_id → prima_nota |  |
| `prima_nota_scarti` | dati | report_id → report_fatture_2026 |  |
| `prima_nota_excel_mensile`, `prima_nota_excel_pagamenti`, `prima_nota_incollata_buste`, `prima_nota_incollata_pagamenti` | dati | dipendente → dipendenti (per testo) |  |
| `cassa_riporti`, `controllo_mattina_giorni` | dati |  |  |

### Corrispettivi
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `corrispettivi` | dati | documento_id → documenti | corrispettivi_iva, fatture_emesse_decisioni |
| `corrispettivi_iva` | dati | corrispettivo_id → corrispettivi |  |

### Fisco e tributi (radice: `f24` → `documenti`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `f24` | dati | documento_id → documenti | crediti_f24_fonti, f24_codice_atto, f24_copie, f24_deleghe_pagamenti, f24_ricevute_link, f24_righe, inps_dilazioni_rate, iva_liquidazioni_versamenti |
| `f24_righe` | dati | f24_id → f24 |  |
| `f24_copie` | dati | f24_id → f24; principale_id → f24 |  |
| `f24_ricevute_link` | legame | f24_id → f24; f24_principale_id → f24; quietanza_documento_id → documenti; ricevuta_documento_id → documenti |  |
| `f24_codice_atto` | dati | documento_id → documenti; f24_id → f24 |  |
| `f24_modelli` | dati | documento_id → documenti | f24_modelli_righe |
| `f24_modelli_righe` | dati | modello_id → f24_modelli |  |
| `f24_deleghe` | dati |  | f24_deleghe_confronti, f24_deleghe_pagamenti, f24_deleghe_righe |
| `f24_deleghe_confronti`, `f24_deleghe_righe` | dati | delega_id → f24_deleghe |  |
| `f24_deleghe_pagamenti` | dati | delega_id → f24_deleghe; f24_unico_id → f24; movimento_id → movimenti_banca | f24_deleghe_ravvedimenti |
| `f24_deleghe_ravvedimenti` | dati | pagamento_id → f24_deleghe_pagamenti |  |
| `f24_cassetto_versamenti` | dati |  | f24_cassetto_righe |
| `f24_cassetto_righe` | dati | versamento_id → f24_cassetto_versamenti |  |
| `f24_barcode_righe` | dati | documento_id → documenti |  |
| `f24_barcode_letti`, `f24_varie_lette`, `f24_intestatari_personali` | dati |  |  |
| `f24_prova_cassetto` | copia di prova o storico | documento_id, f24_id (copia) |  |
| `f24_regole_codici`, `f24_regole_ravvedimento`, `f24_ravvedimento_fasce`, `f24_tassi_interessi` | regole |  |  |
| `crediti_f24_fonti` | dati | f24_id → f24 |  |
| `crediti_fascicoli`, `tributi_fascicoli`, `iva_credito_catena`, `lipe_periodi` | dati |  |  |
| `iva_liquidazioni_versamenti` | dati | f24_id → f24 |  |
| `catalogo_tributi` | anagrafica |  | attese_documentali |
| `codici_tributo` | anagrafica |  |  |
| `avvisi` | dati | documento_id → documenti; soggetto_id → soggetti | ravvedimenti_proposti |
| `ravvedimenti_proposti` | dati | avviso_id → avvisi |  |
| `regole_compensazione` | regole |  | compensazioni_controllo |
| `compensazioni_controllo` | dati | regola → regole_compensazione |  |
| `atti_riscossione`, `letture_riscossione`, `letture_tributi_locali`, `letture_varie` | dati |  |  |
| `cassetto_versamenti_blocchi`, `cassetto_versamenti_righe` | dati | documento_id → documenti |  |
| `inps_dilazioni` | dati | doc_accoglimento_id, doc_domanda_id, doc_revoca_id → documenti | inps_dilazioni_rate |
| `inps_dilazioni_rate` | dati | f24_id → f24; protocollo → inps_dilazioni |  |
| `riscossione_rateizzi` | dati | documento_id → documenti | riscossione_rate |
| `riscossione_rate` | dati | protocollo → riscossione_rateizzi; movimento_id → movimenti_banca; f24_id → f24; ricevuta_documento_id → documenti |  |
| `inps_f24_righe`, `inps_f24_riepilogo_annuo` | dati | documento_id → documenti |  |
| `inps_f24_documenti`, `inps_comunicazioni_lette` | dati |  |  |
| `dichiarazioni_770` | dati |  | d770_quadri |
| `d770_quadri` | dati | dichiarazione_id → dichiarazioni_770; documento_id → documenti | d770_righi |
| `d770_righi` | dati | quadro_id → d770_quadri |  |
| `dichiarazioni_lette`, `ritenute_770_quietanze` | dati |  |  |
| `cu_percipienti` | dati | documento_id → documenti |  |
| `pagopa_documenti` | dati | documento_id → documenti |  |
| `verbali_controllo` | dati | documento_id → documenti |  |
| `verbali_pagamenti` | dati | documento_id → documenti; movimento_id → movimenti_banca |  |
| `verbali_letti`, `verbali_personali` | dati |  |  |
| `bilanci_4sezioni`, `bilanci_depositati`, `bilancio_conti`, `bilancio_depositato_voci` | dati | documento_id → documenti |  |

### Personale (radice: `dipendenti`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `dipendenti` | anagrafica |  | documenti_persone, lavagna_magazzino, magazzino_sessioni, missioni, permessi_mensili, permessi_regole, portale_sessioni, presenze, presenze_consulente, richieste_assenza, timbrature, turni, unilav_letti; per testo: bonifici_excel_abbinamenti, cedolini, cedolini_certificati, cedolini_non_certificati, cedolini_storici_drive, conciliazioni_sindacali, lul_vecchi_netti, pagamenti_riferimenti, partitario_stipendi, prima_nota_excel_*, prima_nota_incollata_*, recuperi_acconto_cedolino, riassegnazioni_pagamenti, voci_mese_certificate |
| `cedolini` | dati | dipendente_id → dipendenti (id, `0644`; la pagina legge questo); codice_fiscale (per testo, resta solo come dato letto); documento_id → documenti | cedolini_non_certificati, cedolini_ratei, cedolini_voci, partitario_stipendi |
| `cedolini_voci`, `cedolini_ratei` | dati | cedolino_id → cedolini |  |
| `cedolini_non_certificati` | dati | cedolino_id → cedolini; codice_fiscale (per testo) |  |
| `cedolini_certificati`, `voci_mese_certificate` | dati | codice_fiscale → dipendenti (per testo) |  |
| `cedolini_storici_drive` | dati | dipendente (per testo); file_drive_id (id esterno) | partitario_stipendi |
| `partitario_stipendi` | dati | cedolino_id → cedolini; dipendente (per testo); movimento_id → movimenti_banca; storici_drive_id → cedolini_storici_drive | bonifici_excel_abbinamenti, cedolini_abbinamenti, conciliazioni_pagamenti, pagamenti_riferimenti, riassegnazioni_pagamenti |
| `cedolini_abbinamenti` | legame | cedolino_id → partitario_stipendi; pagamento_id → partitario_stipendi |  |
| `relazione_stipendi` | dati | documento_id → documenti; movimento_id → movimenti_banca |  |
| `riassegnazioni_pagamenti` | dati | da_dipendente, a_dipendente (per testo); partitario_id → partitario_stipendi |  |
| `recuperi_acconto_cedolino` | dati | dipendente (per testo) |  |
| `lul_vecchi_netti` | dati | dipendente (per testo); documento_id → documenti |  |
| `conciliazioni_sindacali` | dati | codice_fiscale (per testo) | conciliazioni_pagamenti |
| `conciliazioni_pagamenti` | dati | conciliazione_id → conciliazioni_sindacali; movimento_id → movimenti_banca; partitario_id → partitario_stipendi |  |
| `unilav_letti` | dati | dipendente_id → dipendenti; documento_id → documenti; email_id (id esterno) | unilav_documenti |
| `unilav_documenti` | dati | unilav_id → unilav_letti |  |
| `documenti_persone` | dati | dipendente_id → dipendenti; documento_id → documenti |  |
| `contratti_modelli` | dati | fonte_documento_id → documenti |  |
| `presenze`, `missioni`, `permessi_mensili`, `richieste_assenza`, `portale_sessioni` | dati | dipendente_id → dipendenti |  |
| `permessi_regole` | regole | dipendente_id → dipendenti |  |
| `presenze_consulente` | dati | dipendente_id → dipendenti; documento_id → documenti |  |
| `timbrature` | dati | dipendente_id → dipendenti; sede_id → sedi |  |
| `turni` | dati | dipendente_id, sostituisce_id → dipendenti; tipo_id → turni_tipi |  |
| `sedi`, `turni_tipi`, `presenze_codici` | anagrafica |  | timbrature / turni |
| `rapporti_lavoro`, `rapporti_periodi`, `periodi_lavoro`, `presenze_invii`, `portale_pin_errori` | dati |  |  |

### Magazzino, ricette e laboratorio (radici: `nomi_nostri`, `ricette`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `nomi_nostri` | anagrafica |  | articoli_fornitore, conservazione_durate, lavagna_magazzino, listini_righe, nomi_nostri_conversioni, nomi_nostri_prezzo_corretto, nomi_nostri_senza_costo, prodotti_nome_nostro, produzioni_ingredienti, ricette_ingredienti, schede_tecniche, scorte_minime, smaltimenti |
| `nomi_nostri_conversioni`, `nomi_nostri_prezzo_corretto`, `nomi_nostri_senza_costo`, `conservazione_durate` | dati | nome_nostro_id → nomi_nostri |  |
| `ricette` | dati | base_id → ricette | banco_invii, banco_vendite, prodotti, produzioni, ricette_archivio_collegamenti, ricette_basi, ricette_immagini, ricette_ingredienti |
| `ricette_ingredienti` | dati | nome_nostro_id → nomi_nostri; ricetta_id → ricette |  |
| `ricette_basi` | dati | base_id, ricetta_id → ricette |  |
| `ricette_immagini` | dati | ricetta_id → ricette |  |
| `ricette_archivio_collegamenti` | legame | archivio_id (id esterno); ricetta_id → ricette |  |
| `ricette_regole_nome_nostro` | regole |  |  |
| `ricettario_backup` | copia di prova o storico | ricetta_id (copia) |  |
| `produzioni` | dati | request_id (id esterno); ricetta_id → ricette | etichette_stampe, magazzino_movimenti, produzioni_ingredienti |
| `produzioni_ingredienti` | dati | nome_nostro_id → nomi_nostri; produzione_id → produzioni |  |
| `etichette_stampe` | dati | produzione_id → produzioni |  |
| `banco_invii`, `banco_vendite` | dati | ricetta_id → ricette |  |
| `lotti` | dati | fattura_id → fatture; soggetto_id → soggetti | lotti_usi |
| `lotti_usi` | dati | lotto_id → lotti |  |
| `lotti_fornitori` | dati | soggetto_id → soggetti |  |
| `lotti_regole_associazione` | regole |  |  |
| `magazzino_conteggi` | dati | riga_id → fatture_righe |  |
| `magazzino_movimenti` | dati | produzione_id → produzioni; riga_id → fatture_righe |  |
| `magazzino_sessioni` | dati | dipendente_id → dipendenti |  |
| `magazzino_pin_errori` | dati |  |  |
| `lavagna_magazzino` | dati | nome_nostro_id → nomi_nostri; preso_da_id → dipendenti |  |
| `scorte_minime` | dati | nome_nostro_id → nomi_nostri; soggetto_id → soggetti |  |
| `schede_tecniche` | dati | fornitore (per testo); nome_nostro_id → nomi_nostri |  |
| `smaltimenti` | dati | fornitore (per testo); nome_nostro_id → nomi_nostri; riga_id → fatture_righe |  |
| `ordini` | dati | soggetto_id → soggetti | ordini_carrello, ordini_righe |
| `ordini_carrello` | dati | ordine_id → ordini; soggetto_id → soggetti |  |
| `ordini_righe` | dati | ordine_id → ordini |  |
| `ordini_richieste`, `allergeni`, `valori_nutrizionali` | dati |  |  |
| `haccp_registri` | anagrafica |  | haccp_punti, haccp_registrazioni |
| `haccp_punti` | dati | registro → haccp_registri | haccp_punti_storia, haccp_registrazioni |
| `haccp_registrazioni` | dati | punto_id → haccp_punti; registro → haccp_registri; request_id (id esterno) | haccp_anomalie, haccp_registrazioni_storia |
| `haccp_anomalie` | dati | registrazione_id → haccp_registrazioni |  |
| `haccp_punti_storia`, `haccp_registrazioni_storia` | copia di prova o storico | punto_id / registrazione_id |  |

### Menu e vendita
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `prodotti` | dati | categoria_id → menu_categorie; ricetta_id → ricette | bb_asporto_righe, bb_offerte_prodotti, bb_voucher, menu_foto_origine, menu_ordini_righe, prodotti_nome_nostro, prodotti_prezzi_storico |
| `prodotti_nome_nostro` | legame | nome_nostro_id → nomi_nostri; prodotto_id → prodotti |  |
| `prodotti_prezzi_storico` | copia di prova o storico | prodotto_id → prodotti |  |
| `menu_categorie`, `menu_sale` | anagrafica |  | prodotti / menu_ordini |
| `menu_ordini` | dati | request_id (id esterno); sala_id → menu_sale | menu_ordini_righe, menu_ordini_storico |
| `menu_ordini_righe` | dati | ordine_id → menu_ordini; prodotto_id → prodotti |  |
| `menu_ordini_storico` | copia di prova o storico | ordine_id → menu_ordini |  |
| `menu_foto_origine` | dati | prodotto_id → prodotti |  |

### B&B (radice: `bb_strutture`)
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `bb_strutture` | anagrafica |  | bb_asporto, bb_camere, bb_inviti, bb_movimenti_wallet, bb_notifiche, bb_ricariche, bb_rimborsi, bb_sessioni, bb_strutture_nomi, bb_voucher |
| `bb_camere`, `bb_inviti`, `bb_notifiche`, `bb_sessioni`, `bb_strutture_nomi` | dati | struttura_id → bb_strutture |  |
| `bb_asporto` | dati | struttura_id → bb_strutture | bb_asporto_righe, bb_movimenti_wallet |
| `bb_asporto_righe` | dati | asporto_id → bb_asporto; prodotto_id → prodotti |  |
| `bb_ricariche` | dati | struttura_id → bb_strutture; movimento_id, paypal_*, sumup_checkout_id (id esterni) | bb_movimenti_wallet, bb_rimborsi |
| `bb_rimborsi` | dati | ricarica_id → bb_ricariche; struttura_id → bb_strutture | bb_movimenti_wallet |
| `bb_voucher` | dati | bevanda_id, principale_id → prodotti; struttura_id → bb_strutture | bb_movimenti_wallet |
| `bb_movimenti_wallet` | dati | asporto_id, ricarica_id, rimborso_id, struttura_id, voucher_id |  |
| `bb_offerte_prodotti` | dati | prodotto_id → prodotti |  |
| `bb_banco_accesso`, `bb_banco_sessioni` | dati |  |  |

### Veicoli e noleggi
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `noleggi_fatture_targa` | legame | documento_id → documenti; fattura_id → fatture |  |
| `noleggi_offerte`, `noleggi_veicoli_documenti` | dati | documento_id → documenti |  |
| `noleggi_pagamenti` | dati | movimento_id → movimenti_banca |  |
| `noleggi_contratti`, `import_noleggi_costi`, `import_noleggi_driver`, `import_noleggi_veicoli`, `import_noleggi_verbali`, `veicoli_conducenti`, `veicoli_personali` | dati |  |  |

### Posta
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `posta_messaggi` | dati |  | posta_allegati |
| `posta_allegati` | dati | drive_id (id esterno); message_id → posta_messaggi |  |
| `posta_letti`, `posta_mittenti_scartati` | dati |  |  |
| `posta_regole` | regole |  |  |

### Sistema
| Tabella | Ruolo | Punta a | È puntata da |
|---|---|---|---|
| `collegamenti` | legame | da_id, a_id (in collegamenti: tipi e coppie in `collegamenti_tipi` / `collegamenti_ammessi`) |  |
| `collegamenti_tipi` | regole |  | collegamenti_ammessi |
| `collegamenti_ammessi` | regole | da_tipo, a_tipo → collegamenti_tipi |  |
| `albero_tabelle`, `albero_relazioni` | sistema |  |  |
| `fonti_dati`, `liste_modifiche`, `promemoria_titolare`, `utenti_ammessi` | sistema |  |  |
| `impostazioni` | regole |  |  |
| `_prova_tdv_prima` | copia di prova o storico |  |  |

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

Quando è presente la fattura, il percorso è `preventivi_pagamenti.fattura_id → fatture.id → fatture.soggetto_id → soggetti.id`. Il controllo accetta questa prova documentale anche se il nome abbreviato del preventivo differisce. Senza la fattura, continua a segnalare i nomi privi di riscontro.

### Decisioni importate per Ricette e Lotti (0684)

Nel ramo Fornitori, la regola in `lotti_decisioni_import` associa `soggetto_id` a `soggetti.id` e `nome_nostro_id` a `nomi_nostri.id` con chiavi esterne. Il nome nullo indica esclusione. Le fatture usano la decisione per soggetto e chiave XML; la prima fattura effettiva conserva data e quantità proprie.

La tabella `lotti_dichiarazioni_allergeni` (0688, Magazzino, ricette e laboratorio) conserva il nome dell’elenco originale e la chiave esterna facoltativa `nome_nostro_id` verso `nomi_nostri.id`. Le voci ancora da abbinare conservano i conteggi originali.

### Consegne Menu e consumazioni B&B

| Tabella | Ruolo | Punta a |
|---|---|---|
| `banco_consumi` | dati | una sola origine tra `menu_ordini_righe`, `bb_asporto_righe` e `bb_voucher`. Il prodotto punta a `prodotti` quando identificato |
| `banco_consumo_lotti` | legame | `consumo_id` → `banco_consumi`; `produzione_id` → `produzioni`; `invio_id` → `banco_invii` quando il lotto arriva dalle riserve |

Per i prodotti diretti la chiave del consumo identifica i movimenti nel FIFO del magazzino. La vista `banco_vendite_registrate` raggruppa le consegne attive dei lotti finiti per data, ricetta e unità.
