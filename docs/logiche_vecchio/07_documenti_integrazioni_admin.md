# Logiche del vecchio gestionale: documenti, integrazioni, amministrazione

Scritto il 21/11/2026. Solo analisi: nessun dato modificato, nessun commit.
Fonti: codice in `/home/user/gestionalecloud` (frontend `frontend/src/pages/`, backend `app/`) e dati veri del vecchio database (progetto `lohczjdiawjryuopncwc`, tabella `gestionale.documents`: una sola tabella con colonne `collection`, `id`, `data` jsonb; 396.186 righe in tutto). Il sito vecchio non si apre (serve il login): niente è stato visto a schermo.

Come leggere i marchi: **[codice]** = letto nel codice. **[dati]** = visto nei dati del vecchio database. **[non verificato]** = dedotto, da controllare.

Regole di sicurezza seguite: nessuna password, chiave, IBAN o codice fiscale riportati. Nomi di persone fisiche non riportati (solo ruoli, per esempio «studio del commercialista»).

## Indice

1. Documenti › Importa (`/documenti/import`)
2. Documenti › Archivio (`/documenti/archivio`)
3. Documenti › Atti amministrativi (`/documenti/atti`)
4. Documenti › Posta in arrivo (`/documenti/posta`)
5. Impostazioni F24 email (`/impostazioni-f24-email`)
6. Impostazioni AI (`/impostazioni-ai`)
7. Integrazione OpenAPI (`/integrazioni`)
8. Mittenti email attendibili (`/integrazioni/mittenti-email`)
9. Notifiche Telegram (`/impostazioni-notifiche`)
10. Admin sistema (`/admin`)
11. Elaborazioni (`/admin/elaborazioni`, `/admin/batch-processor`)
12. Utenti (`/utenti`)
13. Login (`/login`) e Gestione riservata (`/gestione-riservata`)
14. Motori automatici: scheduler, ciclo delle 07:00, engines e parsers
15. Riepilogo finale: presente / parziale / mancante nel nuovo

---

## 1. Documenti › Importa (`ImportDocumenti.jsx`)

**Scopo.** Un solo punto dove il titolare butta dentro file (PDF, XML, CSV, ZIP, JSON). Il gestionale riconosce il tipo dal contenuto e manda il file al motore giusto. Lo stesso smistatore (`upload_documento_automatico`, `app/routers/documenti.py` righe 3494-4650) è usato anche da: cartella Drive «DATI SOCIETA CERALDI», posta Gmail, PEC, ZIP, ripresa dopo riavvio. **[codice]**

**Dati letti/scritti.**
- Endpoint della pagina: `POST /api/documenti/upload-auto/ricevi` (riceve e risponde 202), `GET /api/documenti/upload-auto/ricevuti` (elenco ultime 72 ore, max 500 righe concluse), `POST .../ricevuti/{id}/riprova`, `GET/POST .../upload-auto/jobs...` (import interrotti, «Riprendi elaborazione»), `POST /api/documenti-inbox/auto-classify`, `import-f24-from-inbox`, `import-dipendenti-from-cu` (tutte con `dry_run`), e la scheda «Anno di importazione» (`/api/config/import/anno`, `importa-anno`). **[codice]**
- Tabelle (collezioni): `document_import_jobs` (un job per file, chiave = SHA-256 del contenuto), copie dei byte in `blobs`/archivio contenuti (chiave `import-coda:<sha256>`), `documents_inbox` (archivio dei documenti non contabili), `documenti_personali_esclusi`, più le collezioni dei singoli motori (fatture, F24, cedolini...). **[codice]**

**Logica passo per passo (cosa fa il browser).** **[codice]**
1. Il file scelto va nella coda del browser (`lib/codaImport.js`): salvata in IndexedDB; sopravvive a ricarica pagina o cambio pagina. Se il browser non può conservare i file, la pagina avvisa di non chiudere la scheda.
2. Si inviano al massimo 2 file alla volta, con ritentativi. Lo stesso file scelto due volte conta una volta.
3. Il server **non elabora dentro la richiesta**: salva la copia durevole, crea il job `ricevuto` e risponde 202. Se la copia non si salva, risposta 503 e il browser tiene il file e riprova.
4. La pagina legge lo stato dal server (anche da un'altra scheda). Stati mostrati: In attesa di invio, Invio in corso, Non inviato, Ricevuto, In elaborazione, Importato, Importato in parte, Doppione, Escluso: personale, Escluso, Errore.
5. «Riprova» riparte dalla copia sul server. «Togli dalla coda» vale solo per file ancora solo nel browser.
6. Gli import interrotti dal riavvio del server (job `interrotto` con copia disponibile) compaiono in «Import interrotti»: «Riprendi elaborazione» riparte dalla copia e i documenti già entrati si saltano per deduplica.
7. Per seguire un job lungo la pagina interroga lo stato ogni 2 secondi, massimo 15 minuti (30 per la ripresa). Nel primo minuto un 404 vuol dire «non ancora visibile». Timeout, rete e 502/503/504 sono temporanei: fino a 20 tentativi con attesa crescente (2 s × n, tetto 15 s).

**Limiti dei file.** **[codice]** PDF/XML/CSV: 50 MB. ZIP: 100 MB. Documento non riconosciuto salvato in `documents_inbox`: 10 MB (il record è base64). ZIP: massimo 1.000 file, 250 MB scompressi, rapporto di compressione massimo 200, un ZIP dentro uno ZIP (un solo livello; un terzo livello si ignora). Excel (`.xlsx .xlsm .xls .xlsb .ods`): rifiutato con 415 «I file Excel non si importano: carica il documento in PDF» (regola del 27/10/2026). File vuoto: 400. PDF non valido: errore di `verifica_pdf_reale`.

**Come si classifica un documento: ordine esatto dei controlli** (`detect_document_type`, `documenti.py` righe 2031-2490). **[codice]** Il nome del file non decide mai (regola del 06/11/2026): conta solo il contenuto. Il primo controllo che scatta vince.
1. Foglio Excel → `auto` (poi scartato). `.zip` → `archivio_zip`.
2. Istanza XBRL (anche dentro `.p7m`) → `bilancio_xbrl` (solo amministratore; deve avere la partita IVA della società; l'originale va prima su Drive).
3. XML/P7M: se contiene `DatiRT`, `DataOraRilevazione`, `CodiceFiscaleEsercente`, `PIVAEsercente` o `RegistratoreTelematicoComp` → `corrispettivo`. Se contiene `FatturaElettronica` → `fattura`. Altro XML → `auto`.
4. PDF: si legge il testo (prime 5 pagine più la coda). Se contiene una dichiarazione/cassetto fiscale (`cassetto_tax_documents`) o un documento Civis → `dichiarazione_fiscale`.
5. Scansione: se il testo è sotto 80 caratteri e il PDF ha da 1 a 4 pagine, si fa l'**OCR locale** (RapidOCR, motore creato solo per quel documento, pagina a doppia risoluzione, righe rimesse in ordine di lettura per colonna e altezza) e si decide sul testo letto. Per le ricevute Mooney si unisce testo nativo e OCR.
6. Poi, nell'ordine (ogni riga = un tipo): ricevuta UNILAV «CO Campania» → `comunicazione_unilav`; estratto POS dell'acquirer → `estratto_conto_pos`; ticket INPS → `corrispondenza_inps`; ricevuta MAV Banco BPM (movimenti consolidati + BWAY- + MAV) → `ricevuta_mav`; ricevuta email PagoPA o attestazione AdeR → `ricevuta_pagopa`; piano dilazione INPS → `dilazione_inps`; istanza dilazione INPS → `istanza_dilazione_inps`; prospetto contabile del consulente → `prospetto_contabile`; «elenco netti» → `elenco_netti`; nota rettifica INPS (frasi «NOTA DI RETTIFICA», «STAMPA SINTESI RETTIFICA», «MODELLO DMRA», «DIFFERENZE CONTRIBUTIVE») → `nota_rettifica_inps`; struttura quietanza F24 («QUIETANZA DI VERSAMENTO» o «RICEVUTA DI VERSAMENTO F24» o «ESITO DEL VERSAMENTO F24» più «CODICE TRIBUTO» o «SALDO DELEGA») → `quietanza_f24`; cedolino Zucchetti (almeno 3 di 4 caselle: NETTO DEL MESE, TOTALE COMPETENZE, TOTALE TRATTENUTE, PERIODO DI RETRIBUZIONE, anche con gli spazi scritti «s») → `cedolino`; atto giudiziario (sentenza, precetto, relata, attestazione) → `atto_giudiziario`; cartella di pagamento → `cartella_pagamento`; documenti AdeR (piano rateizzazione, dettaglio tributi, analitica posizione, richiesta informazioni, modulo F24 rateizzazione) → `ader_*`; contratto di lavoro → `auto` (resta da classificare, non è una busta).
7. Bonifici: ricevuta BPM del beneficiario; «Bonifico Singolo» con Mittente, IBAN addebito, IBAN accredito, Dati bonifico; bollettino postale pagato da home banking (Dati ordinante, Dati bollettino, Codice bollettino); «Vi informiamo che… stata disposta l'esecuzione… bonifico SEPA»; ricevuta di bonifico SumUp (Ricevuta di bonifico, Dettagli bonifico, Dati beneficiario); «Il seguente bonifico» con «registriamo a vostro debito» o «IBAN beneficiario» → `bonifici`.
8. Contabile di filiale BPM → `contabile_filiale`. Modulo di recesso → `dimissioni_telematiche`. Avviso TARI (frasi «AVVISO DI PAGAMENTO TARI» o servizio IMU e TARI con dettaglio rate/acconto/oggetti) → `tari_avviso`. Istanza di rimborso/compensazione TARI → `tari_istanza_compensazione`. «VISURA ORDINARIA SOCIETA» → `visura_camerale`. Carta d'identità → `documento_identita`. «SOSPENSIONE LEGALE DELLA RISCOSSIONE» → `ader_sospensione`. Adesione alla definizione agevolata / rottamazione quater → `ader_definizione_agevolata`. Verbale di accertamento o relazione di notificazione con «codice della strada» o «sanzione amministrativa» → `verbale_codice_strada`.
9. Ricevute di pagamento: CBILL (codice CBILL, «CBILL - PAGOPA», codice transazione CBILL) → `ricevuta_cbill`; «PAGAMENTO MAV» → `ricevuta_mav`; «PAGAMENTO RAV» → `ricevuta_rav`; bollettino postale con «Eseguito da» (anche scansione) o con COD.RIF / ID. POSTE → `ricevuta_bollettino_postale`; «ATTESTAZIONE DI PAGAMENTO», «ESITO : PAGAMENTO ESEGUITO», «IMPORTO TOTALE PAGATO», «RICEVUTA TELEMATICA», ricevuta Mooney, ricevuta dell'Agente della Riscossione → `ricevuta_pagopa`; quietanza ITB del bollettino → `ricevuta_bollettino_postale`.
10. F24 (modello): serve «DELEGA IRREVOCABILE» o «MODELLO DI PAGAMENTO UNIFICATO» **e almeno 2** di 5 segni (codice fiscale, codice tributo, saldo finale/delega, sezione erario/INPS/regioni, un anno a 4 cifre). La stampa del Cassetto fiscale («Data/Ore/Utente») è una `quietanza_f24`. F24 pagati 2018-2019 (testo che comincia con codice banca+data `B…` e righe ERARIO/INPS/REGIONI/TRIB.LOCALI) → `quietanza_f24`.
11. Avvisi di pagamento: moduli MAV/postali prestampati che citano «quietanza» (senza «verbale») e hanno moduli di pagamento leggibili, oppure «AVVISO DI PAGAMENTO» con PAGOPA/CBILL/IUV, «QUANTO E QUANDO PAGARE», «RATA UNICA ENTRO IL» → `avviso_pagopa`. Un avviso commerciale con «fattura quietanzata… al ricevimento del pagamento» → `auto`.
12. Fatture PDF: cedente + cessionario + imponibile/totale → `fattura`; oppure «Fattura n.» + imponibile + totale (solo se non è un estratto) → `fattura`; oppure «fattura/invoice» + partita IVA UE non italiana (almeno 7 cifre dopo il prefisso paese) → `fattura`.
13. Ultimo gruppo per PDF: il classificatore degli estratti (`classificazione_estratti`: pos_acquirer, nexi, paypal, mutuo, sumup, bank) guarda l'intestazione → `estratto_conto_pos/nexi/paypal/mutuo/sumup`, `estratto_conto`. Poi: F24 forte, cedolino («CEDOLINO», «BUSTA PAGA», «LIBRO UNICO»), «ESTRATTO CONTO» con struttura di estratto o «SALDO INIZIALE»+«SALDO FINALE», «BONIFICO» con CRO / «registriamo a vostro debito/credito» / ricevuta per ordinante o beneficiario → `bonifici`. Se niente scatta: `_tipo_dichiarazione` (770, quadro 770, IVA, LIPE, IRAP, Redditi SC, lettere 54-bis/36-bis, compliance, diffida INPS) → `dichiarazione_fiscale` o `componente_770`; altrimenti `auto`.
14. CSV: registro «Pagamenti buoni» canonico → `pagamenti_buoni`; colonne ID INVIO + MATRICOLA DISPOSITIVO + AMMONTARE DELLE VENDITE → `corrispettivi_csv_ade`; report fatture ricevute dell'AdE → `report_fatture_ricevute`; colonne Beneficiario + Importo + (Data esecuzione o IBAN) → `distinte_bpm`; export Numia/POS → `pos_terminal`; SumUp → `estratto_conto_sumup`; elenco movimenti con Data/Valuta + Causale/Descrizione + Importo/Dare/Avere → `estratto_conto`; altro `auto`.

**Parser e regole per tipo (che cosa scrive e dove).** **[codice]**
- `fattura` XML (anche P7M): decodifica con 4 codifiche; se l'emittente siamo noi → fattura emessa (`registra_fattura_emessa`); altrimenti `process_fattura_to_db` (collezione `invoices`). Regola anno: entrano solo le fatture dell'anno attivo (`sistema_stato.anno_importazione`, difetto anno corrente); le altre restano in archivio storico (`skipped_altro_anno`), tranne le **parcelle con ritenuta d'acconto di qualunque anno** (decisione 29/09/2026). Un file con più fatture si scompone. Doppione = stessa chiave contabile (`invoice_key` = numero + partita IVA + data) più, per la rilettura, stesso documento originale.
- `fattura` PDF: solo se ha partita IVA estera (fornitori esteri come SumUp); letta dall'AI (`process_fattura_estera_pdf`), registrata «da confermare» in Fatture estere da verificare. Un PDF di fattura italiana non si importa (la fattura entra dall'XML dello SDI): esito `fuori_contabilita`.
- `corrispettivo` XML (COR10): `parse_corrispettivo_xml` poi `ingest_corrispettivo_parsed` con anti-doppione rigido; scrive `corrispettivi` e Prima Nota Cassa/Banca. Chiusura di un anno diverso dall'attivo: non entra. Giornata scartata se il lordo dei riepiloghi supera contanti + elettronico senza voce «non riscosso» dichiarata.
- `f24`: `importa_modello_bytes` (registro canonico `f24_unificato`). `quietanza_f24`: `importa_quietanza` (valida i totali, deduplica, righe e crediti, collega modello e quietanza).
- `dichiarazione_fiscale`: `FiscalDocumentIngestionService.ingest` (idempotente per SHA-256, scrive `fiscal_documents`, `fiscal_document_versions`); una LIPE deposita anche i periodi IVA in `lipe_periodi` (anche se è un doppione).
- Atti e obbligazioni (`avviso_pagopa`, `nota_rettifica_inps`, `corrispondenza_inps`, `tari_*`, `visura_camerale`, `documento_identita`, `ader_sospensione`, `ader_definizione_agevolata`, `dimissioni_telematiche`, `comunicazione_unilav`): `_archive_non_payment_document` salva in `documents_inbox` con `evidence_role`, `is_payment_evidence=false`, `pagato=false`, `chiuso=false`, stato `da_verificare` (per l'esito PagoPA negativo: `pagamento_non_eseguito`). Id = `upload_<tipo>_<16 caratteri dello SHA-256>`. Mai promossi a pagamento da soli. Candidati di associazione: dimissioni → dipendente per codice fiscale; AdeR → cartelle per numero. Le dimissioni creano allerta HR e scadenza UNILAV a 5 giorni e chiudono il periodo di rapporto; l'UNILAV scrive l'evento di rapporto.
- `verbale_codice_strada`: archivia e poi `process_verbale_document` (associa per numero/IUV; collega moduli di pagamento). `avviso_pagopa` con moduli e numero verbale fa anche l'associazione al verbale.
- Ricevute di pagamento (`ricevuta_pagopa/cbill/mav/rav/bollettino_postale`): `import_receipt` (collezione `ricevute_pagopa`), con riconciliazione fiscale (rata e cartelle AdeR). Un «esito negativo» si archivia come `esito_pagopa_negativo`.
- `cedolino`: `processa_tutti_cedolini_pdf` (motore unico; parser a più template: CSC fino al 2018, Zucchetti classico 2018-2022, Zucchetti nuovo dal 2022, TeamSystem). Esiti: buste registrate, già presenti, foglio senza importo (non è errore), presenze/fuori periodo (non è errore), oppure errore.
- `bonifici`: copia in `documents_inbox` + `importa_pdf_bonifico` (collezione `bonifici_transfers`); associa al dipendente solo se **nome e importo esatti sono univoci**; altrimenti «da verificare». Un accredito in entrata del 2023 non si registra (decisione del titolare). Le distinte «beneficiari diversi» non si scartano né si associano da sole.
- Estratti: `estratto_conto` (Banco BPM/BNL, anche liste movimenti provvisorie), `estratto_conto_nexi` (carta), `estratto_conto_paypal` (PDF MSR/CSR e CSV), `estratto_conto_sumup` (carta SumUp: la prova è aritmetica, saldo precedente + entrate − uscite − commissioni = saldo della riga, altrimenti **non si importa**), `estratto_conto_mutuo`, `estratto_conto_pos`, `pos_terminal`. Gli estratti conto e gli ZIP grandi vanno in coda (`ELABORATORI_IN_CODA`).
- `distinte_bpm` (riconcilia con le buste paga), `pagamenti_buoni` (dedup per riferimento operazione), `corrispettivi_csv_ade` (dati provvisori: l'XML del registratore li sostituisce), `report_fatture_ricevute` (indice ufficiale: mostra gli XML mancanti), `contabile_filiale` (stati: collegata / in attesa dell'estratto / da verificare), `atto_giudiziario`, `cartella_pagamento` (da pagare entro 60 giorni dalla notifica), `elenco_netti`, `prospetto_contabile`, `dilazione_inps`, `istanza_dilazione_inps`, `componente_770`.
- Non riconosciuto (`auto`): se non è l'export «Spese» SumUp, si salva in `documents_inbox` (categoria `altro`, stato `nuovo`, `processed=false`) dopo controllo doppioni tra canali (MD5 per trovare, SHA-256 per decidere); emette l'evento `documento.acquisito`.

**Barriere prima di ogni lettore.** **[codice]**
- Documento personale (regola del 10/11/2026): per i tipi fiscali (F24, quietanze, avvisi, AdeR, INPS, TARI, verbali, ricevute di tributi...) si legge tutto il testo (OCR compreso) e si cerca un codice fiscale di persona fisica; se il documento non porta il codice fiscale della società, è escluso per sempre (impronta SHA-256 in `documenti_personali_esclusi`, file in «FILE PERSONALI» su Drive). Senza codice di persona letto non si esclude nulla. Cedolini e UNILAV non passano di qui.
- Token di anteprima: la rotta diretta richiede l'anteprima confermata (token con durata 2 ore, legato a SHA-256 e tipo); lo smistatore interno (Drive, posta, coda) lo crea da solo.
- ZIP: per ogni file dentro, `rileva_tipo_documento`, token, poi lo stesso smistatore. File tecnici (metadati SdI `MetadatiInvioFile`, `metadatiFattura`, `daticert`) scartati. ZIP INPS e archivio PartenoPay hanno lettori propri. Cartelle fiscali `<categoria>/<anno>/file.pdf` vanno direttamente al deposito fiscale. Esito: importati / duplicati / errori / scartati / fuori anno / entrati in parte; «parziale» se c'è anche un solo componente escluso o in errore.
- JSON: manifesto MINISITO (solo amministratore).

**Stato di un file in pagina (da esito del job).** **[codice]** `escluso_personale` se `personale`; `doppione` se `duplicate` o `action=duplicate`; `escluso` se `fuori_contabilita`, `arretrato`, `skipped_altro_anno`, `non_registrato`; `parziale` se `partial` o errori componenti > 0; `errore` se `success=false`; altrimenti `importato`. Job in attesa di anno operativo: `escluso_configurazione` (riprovabile dopo il cambio anno).

**Azioni dell'utente.**
- Trascina/seleziona file: li mette in coda come sopra.
- «Classifica la posta»: anteprima (`dry_run`) poi conferma. Scandisce `documents_inbox` e assegna `categoria` **dal nome file, oggetto e mittente** con 19 espressioni regolari in ordine (f24, cu, cedolino, verbale/pagopa, contributi_inps, pec_notifica, avviso_bonario, dichiarazione_iva, cartella_esattoriale, bonifico, scontrino, satispay, fattura_servizi, fattura_estera, ricevuta_estera, estratto_conto, xml_sdi, qr_pagamento, rimborso). **[codice]** Questa è la logica «vecchia» che il titolare ha vietato nel nuovo (non si classifica dal titolo). Per cedolini e CU cerca il dipendente (codice fiscale esatto, oppure cognome ≥ 3 lettere, punteggio ≥ 3). Per F24 prende importo e scadenza dal testo e crea una riga in `f24_tributi` se non c'è già (scadenza + importo). Nota: il testo si estrae solo se `pdf_data` è di tipo bytes, ma nel database è una stringa base64: nel codice letto il testo quasi mai si estrae. **[codice, non verificato nei dati]**
- «F24 dalla posta»: per ogni F24 con `categoria=f24` e `totale_versato>0` crea una riga `f24_tributi` per ogni tributo con importo = debito − credito > 0; chiave anti-doppione = (data pagamento, importo, codice tributo).
- «Collaboratori dalle CU»: crea anagrafiche in `dipendenti` leggendo il **nome del file** CU con il formato `<CF> - <anno> - <COGNOME NOME> (<CF>-<progressivo>)`; con più di 3 parole divide a metà cognome/nome. **[codice]**
- «Comunicazioni del rapporto di lavoro» (`RiletturaRapportiLavoro`): rilegge UNILAV e recessi già in archivio dal contenuto; l'anteprima non scrive.
- «Anno di importazione»: imposta l'anno attivo (`PUT /api/config/import/anno`, solo admin, 2000-2100) e «importa anno» lancia i sync Drive (fatture e corrispettivi) e promuove nel flusso attivo i documenti dell'anno già in archivio storico (`stato_import="archivio_storico"`).

**Casi limite e regole nascoste.**
- Esito riuscito ma con `duplicate`: in cartella unica va in «DOPPIONI»/archivio, non in errore.
- «Distinta riepilogativa» di bonifici: mai scartata, va «DA VERIFICARE».
- Documento di un anno precedente a quello attivo che nessun lettore riconosce: va in ARRETRATO con il motivo (l'anno si legge dal contenuto; senza anno resta in ERRORI).
- Un esito `success=false` con uno dei segnali (duplicato, personale, fuori contabilità, arretrato, altro anno, non registrato, parziale) **non** è un errore da riprovare.
- Una richiesta HTTP non può impostare il ruolo interno: i bilanci XBRL da fuori li importa solo l'amministratore.

**Numeri reali.** **[dati]** `document_import_jobs`: 168 job (164 completati, 3 interrotti, 1 fallito; dal 08/10 al 06/11/2026). Registro della cartella unica Drive (`drive_cartella_unica`): 103.323 righe. Esiti: 50.885 doppione cestinato, 37.677 elaborato, 6.416 arretrato, 4.737 errore, 2.122 non trovato, 811 tecnico conservato, 346 tecnico cestinato, 187 personale, 97 rimesso in coda, 41 da verificare. Tipi riconosciuti (righe con tipo): cedolino 14.953, fattura 11.353, non riconosciuto 9.017, bonifici 3.695, quietanza F24 3.434, corrispettivo 3.353, F24 1.585, dichiarazione fiscale 1.298, ader_dettaglio_tributi 476, estratto conto 468, contabile di filiale 423, Nexi 241, prospetto contabile 224, documento personale 187, avviso PagoPA 175, verbale 172. Motivo di errore più frequente: «tipo di documento non riconosciuto» (4.287). `documents_inbox`: 5.103 righe; categorie maggiori: bonifico 1.733 (elaborato), fiscale 1.020, altro/nuovo 970 (da classificare), riscossione 129. Documenti personali esclusi: 189.

**Nel nuovo.** **Parziale.**
- Presente: lettori per tipo letti dal contenuto (cron `riconosci-documenti`, `drive-leggi-*`, censimento dal contenuto `censimento_contenuto`); pagina «Importa» (`#/s2/importa`, `p-importa`).
- Mancante: la pagina nuova accetta solo XML e ZIP di fatture: i PDF passano da Drive «00 DA LEGGERE» (lettura ogni 5 minuti). Non c'è la coda a due invii con ripresa del browser, né lo stato per file (Importato / Doppione / Escluso / Errore), né «Riprova», né «Import interrotti». Non c'è l'elenco dei limiti (ZIP anti-bomba, 1.000 file). Non c'è il barriera automatica «documento personale» per impronta in tutti i canali (esiste «FILE PERSONALI», da controllare). Non ci sono i pulsanti «Classifica la posta», «F24 dalla posta», «Collaboratori dalle CU» (giusto non portare quelli dal nome file). Non c'è un selettore «anno di importazione» con promozione dall'archivio storico. **Da portare come ragionamento:** stati per file con motivo, ARRETRATO per anno precedente (letto dal contenuto), distinta «beneficiari diversi» da verificare, esiti non-errore.

---

## 2. Documenti › Archivio (`Documenti.jsx`)

**Scopo.** Elenco in sola lettura di tutto ciò che sta in `documents_inbox`: provenienza, stato, collegamenti, anomalie. Non modifica niente. **[codice]**

**Dati letti.** `GET /api/documenti/lista` (parametri: `categoria`, `status`, `anno` obbligatorio dalla pagina, `search` ≤ 120 caratteri, `limit` 50-200, `skip`); `GET /api/documenti/archivio/risolvi?nome=...&documento=...`; download originale via lettore canonico `/api/originale`. Collezione `documents_inbox` (campi `pdf_data`, `file_base64`, `xml_content`, `raw_content`, `content` mai restituiti nella lista). **[codice]**

**Logica passo per passo.** **[codice]**
1. La pagina chiede 50 righe alla volta, ordinate per `downloaded_at`, `created_at`, `id` decrescenti.
2. Filtro anno: vale solo per **la data del documento** (campi `anno`, `periodo` che comincia con l'anno, `document_date`, `data_documento`), mai per la data della mail o di acquisizione.
3. Filtro stato: 3 stati canonici `nuovo`, `processato`, `errore`, che raccolgono le varianti vere: `processato` = `processato` + `elaborato`; `errore` = `errore` + `errore_parser`.
4. Ricerca: testo letterale (non regex) senza distinzione maiuscole su filename, email_subject, email_from, category_label, fonte, source, processed_to.
5. Per riga: `source_label` = fonte, oppure source, oppure «email» se c'è `email_from`, altrimenti «non_indicata». Periodo = periodo, oppure anno, oppure primi 7 caratteri della data. Data di acquisizione = email_date, oppure downloaded_at, oppure created_at. Dimensione = size_bytes o file_size.
6. **Anomalie calcolate**: identificativo mancante; errore di elaborazione (stato errore o `processing_error` o `error`); classificazione da verificare (categoria assente, `auto` o `altro`); collegamento mancante (`processed` senza `processed_to`); duplicato segnalato; periodo da verificare.
7. «Collegato a» = `processed_to` o `destinazione`.
8. Il link di consultazione è `/documenti/archivio/<nome>?documento=<id>`: `risolvi` accetta un nome solo se **univoco** (409 con elenco se più documenti hanno lo stesso nome); esclude documenti `deleted/eliminato/annullato` e di un'altra azienda.
9. In alto la pagina mostra le categorie (conteggio per categoria e per stato sul filtro corrente).

**Categorie e stati mostrati.** Categorie con icona: F24, Fattura, Fattura estera, Cedolino (busta_paga), Estratto conto, Quietanza, Bonifico, Cartella, Avviso bonario, Dichiarazione IVA, Satispay, INPS, CU, Verbale, PagoPA, PayPal, Altro. Stati: nuovo «Da collegare», processato «Processato», errore «Errore»; uno stato sconosciuto si mostra com'è. **[codice]**

**Azioni.** Apri documento (visore con originale), scarica originale, reset filtri, paginazione. Nessuna scrittura. Nel backend esistono anche azioni non usate dalla pagina: `cambia-categoria`, `processa`, `annulla-processamento`, eliminazione singola e `elimina-processati`. **[codice]**

**Numeri reali.** **[dati]** `documents_inbox` 5.103 righe. Stati davvero presenti: elaborato 1.769, processato 1.519, nuovo 972, da_verificare 458, archiviato 285, da_revisionare 83, importato 14, più 3 righe con stati singoli (pagamento_non_eseguito, da_processare, da_associare_originale). Cioè molti stati **non canonici** (`elaborato`, `archiviato`, `da_verificare`, `da_revisionare`, `importato`, `pagamento_non_eseguito`): la pagina li mostra come «Da collegare» (se mancano) o con l'etichetta grezza, perché i filtri conoscono solo 3 stati. Fonti: upload_manuale 1.887, upload_automatico 1.770, documenti_upload_auto 413, drive_cartella_unica 323, drive_original_recovery 221, ader_archive 111.

**Nel nuovo.** **Presente ma diverso.** Il titolare il 18/11/2026 ha deciso che «Archivio documenti» non serve (`AUDIT_FUNZIONI_VECCHIO_NUOVO.md` 2.20). Nel nuovo esiste «Archivio» (`p-archiviodoc`): tutti i documenti con tipo letto dal contenuto, ricerca per nome e dentro il testo (≥ 4 lettere, 300 risultati), e «Scheda protocollo» (percorso di un documento). Manca solo, volendo, l'elenco delle anomalie per riga (classificazione da verificare, collegamento mancante) e il filtro per stato canonico.

---

## 3. Documenti › Atti amministrativi (`AttiAmministrativi.jsx`)

**Scopo.** Vista documentale di TARI, riscossione AdeR, dimissioni/UNILAV e «Personale / Famiglia». Gli atti sono **prove di obbligazione o di trasmissione**: nessun atto prova da solo un pagamento o chiude un rapporto di lavoro. I verbali stradali stanno solo nel fascicolo noleggi/verbali. **[codice]**

**Dati letti.** `GET /api/documenti/amministrativi?area&anno&search&review_only&limit≤500` (pagina chiede 500). Due fonti, nell'ordine: (1) l'**indice Drive** (`drive_document_index.list_administrative_documents`, registro dei PDF su Drive); se ha almeno un documento amministrativo, risponde da lì; (2) in mancanza, `documents_inbox` per categoria. **[codice]**

**Logica passo per passo.** **[codice]**
1. Le 4 aree e le categorie di `documents_inbox`: `tributi_locali` = tari_avviso + tari_istanza_compensazione; `riscossione` = ader_sospensione + ader_definizione_agevolata + cartella_esattoriale; `personale` = dimissioni_telematiche + comunicazione_unilav; `famiglia` = nessuna categoria (si decide solo dall'indice Drive).
2. Dall'indice Drive: si considerano solo i PDF. L'area si decide dalla **collocazione Drive** (Dominio, Categoria, Nome file, Percorso Drive) con parole: tributi locali (tributi locali, tari, tares, tarsu), riscossione (cartelle esattoriali, agenzia riscossione, ader), personale (dimission, unilav). Il percorso storico dentro il pacchetto non promuove un allegato ad atto amministrativo.
3. Regola «famiglia»: se nel testo cercato compare una persona dell'anagrafica familiare (registro `personal_family_registry`) e il contesto non è aziendale, il documento va in «Personale / Famiglia» ed è **escluso dalla contabilità** (bilanci, costi, Prima Nota, riconciliazioni). Un contesto di rapporto di lavoro resta aziendale anche se il lavoratore è un familiare. Per la legale rappresentante, un atto AdeR resta aziendale. Le eccezioni sono fissate per SHA-256 (un avviso TARI personale è nel codice).
4. «Da verificare» (`requires_review`): stato «da verificare/errore», oppure anno mancante, oppure categoria «esistente su drive» o «documento».
5. Anno: confronta l'anno dell'indice (o dei metadati: anno tributo, data trasmissione, data decorrenza recesso, data documento, data email). Ricerca: nome, categoria, codice fiscale lavoratore, protocollo, codice contribuente, numeri cartella, percorso archivio; l'indice Drive espande i termini con la famiglia.
6. Conteggi: card per area (con totali dell'intera archivio, non solo del filtro) e «Da verificare».
7. Identità mostrata: famiglia = contribuente; personale = persona o cognome+nome o CF lavoratore; tributi locali = protocollo o codice contribuente; riscossione = numeri cartella.
8. Per riscossione mostra società, CF società, richiedente e ruolo, ricevuta di presentazione, cartelle, «tutti i carichi». Per le definizioni agevolate mostra «Informazioni e prove attese»: esito AdeR, piano/importo dovuto, pagamento cartella (con scadenza sconto).

**Azioni.** Cerca, filtra per area/anno, «Da verificare», «Apri originale» (visore; per l'indice Drive per SHA-256, altrimenti per id). Nessuna scrittura. **[codice]**

**Numeri reali.** **[dati]** `documents_inbox`: ader_definizione_agevolata 44 (12 da rivedere), ader_sospensione 8, comunicazione_unilav 1, dimissioni_telematiche 29, tari_avviso 12, tari_istanza_compensazione 3 (tutte da rivedere). Totale 97 atti.

**Nel nuovo.** **Parziale.** La pagina `p-atti` legge la tabella `avvisi` (tipo, per, testo, scadenza, stato) e basta: niente aree, niente anno, niente famiglia esclusa dalla contabilità, niente «Da verificare», niente originale, niente «prove attese». Manca anche la regola dell'archivio familiare separato.

---

## 4. Documenti › Posta in arrivo (`PostaInArrivo.jsx`)

**Scopo.** Registro in sola lettura di ogni email vista dai lettori Gmail: dove è finito ogni allegato o perché è stato scartato (decisione del 29/10/2026: «mi occorre solo leggere la posta per capire cosa entra»). Da qui non si importa niente. **[codice]**

**Dati letti/scritti.** Lettura: `GET /api/registro-posta` (filtri `esito`, `motivo`, `q`, `limit` ≤ 200, `offset`), `/riepilogo`, `/famiglia`. Scrittura (solo admin): `PUT /api/registro-posta/famiglia` (max 50 indirizzi). Collezione: `email_message_index` (stessa dell'indice «già scaricato»; una riga per `message_id`); impostazione `settings.chiave=registro_posta` con elenco famiglia. **[codice]**

**Come si legge la posta (il motore, non la pagina).** **[codice]**
1. Accesso IMAP a Gmail (`imap.gmail.com`), cartella aperta in sola lettura, con `BODY.PEEK` (il messaggio non diventa «letto»). Credenziali: salvate cifrate in `settings.chiave=gmail` (utente, password per app, host) oppure variabili d'ambiente. Mai in chiaro.
2. **Un solo scaricatore riprendibile** (`scarica_posta_con_cursori`): legge **tutte le cartelle/etichette** (si parte da INBOX). Per ogni cartella tiene un cursore (`uidvalidity`, UID alto, UID basso, completo) in `sistema_stato` (`gmail_cursori_cartelle`). Fase 1: messaggi nuovi sopra l'UID alto. Fase 2: storico all'indietro dal più recente, **fino a 5 giorni fa** (`GIORNI_STORICO_POSTA`). A storico completo, ogni giro rilegge gli ultimi **2 giorni** (`GIORNI_RILETTURA`) per recuperare messaggi sfuggiti. Budget di un giro: 600 s, max 400 messaggi scaricati; un errore su un messaggio ferma la cartella (il messaggio non viene saltato per sempre).
3. **Filtri sul messaggio** (in ordine): cartelle inviate/bozze non sono «posta in arrivo» (nel registro si saltano); senza allegati → scartato `senza_allegati` salvo mittenti di tipo F24, commercialista, IVA, recupero crediti, PagoPA (la lettera può stare nel solo testo), famiglia; nello storico, mittente non in elenco → `mittente_non_attendibile` (salvo busta PEC annidata, ricevute PEC «CONSEGNA:/ACCETTAZIONE:», PagoPA, famiglia, trusted).
4. **Mittente attendibile = vangelo** (regola 18/07/2026): si scarica **solo** dai mittenti attivi in `mittenti_email`; lista vuota = nessun download. Il confronto è «il pattern è contenuto nell'indirizzo». Per una PEC il mittente vero è quello del messaggio annidato (`postacert.eml`): il trasportatore PEC da solo non è attendibile. Il vecchio filtro a parole chiave è **tolto** dal 29/10/2026 per i mittenti attendibili (restano solo per il recupero storico limitato a certi tipi).
5. Percorsi speciali prima dei PDF: schede tecniche dei produttori (mittente tipo `scheda_tecnica`); dilazione INPS (piano in `Allegato.zip`); società di recupero crediti (tutto salvato come documento di supporto alla riconciliazione, categoria `sollecito_recupero_crediti`); notifica PEC di cartella (la data della notifica sta solo nella mail: da lì partono i 60 giorni); comunicazioni IVA (compensazioni) dal testo; modulo dimissioni (nome file o oggetto: «recesso rapporto di lavoro», «dimissione telematica»).
6. **Per ogni allegato PDF** (mittente attendibile): file tecnici PEC/SDI (`daticert.xml`, `postacert.eml`, `smime.p7m/p7s`, `*_MT_nnn.xml`) e XML SDI grezzi non si archiviano; il PDF va allo **smistatore unico** (stesso della pagina Importa), che decide il tipo dal contenuto. Esito per allegato: `salvato`, `doppione`, `fattura_solo_pec` (le fatture arrivano solo da PEC/XML), `fuori_dal_recupero`, `formato_non_letto` (allegato non PDF), `non_rilevante` (tipo non riconosciuto).
7. **Esito del messaggio**: `entrata` se almeno un allegato è salvato; altrimenti `scartata` con motivo, oppure `da_decidere` (famiglia). Un esito più forte non è mai declassato da una lettura successiva.
8. **Motivi di scarto**: senza allegati; nessuna parola chiave amministrativa; mittente non nei Mittenti attendibili; fattura (entra solo da PEC/XML); allegati già in archivio; nessun allegato in un formato letto; nessun documento amministrativo riconosciuto; tipo escluso dal recupero richiesto; nessun documento salvato; mittente di famiglia (decide il titolare).
9. **Privacy**: nelle cartelle `PRIVATA` (e sottocartelle, registrate come «PRIVATA») il registro conta il messaggio ma **non conserva mittente, oggetto né nomi degli allegati**, salvo che un allegato sia entrato o il mittente sia della famiglia. Gli indirizzi Gmail si confrontano senza punti e senza `+tag`.
10. Al termine di un giro con successo parte la **pipeline post-download**: F24 → cedolini → verbali → quietanze → certificati di malattia → riconciliazione verbali (vedi sezione 14).
11. Un login IMAP rifiutato apre l'allerta `POSTA_NON_RAGGIUNGIBILE` (e Telegram); un errore apre `POSTA_ACQUISIZIONE_INCOMPLETA`; si chiudono da soli al giro riuscito.
12. Storico completo (richiesta del titolare): `recupero storico` dal 2003-01-01, a lotti notturni.

**Azioni dell'utente.** Filtro per esito (Entrata, Da decidere, Scartata), per motivo, ricerca (mittente, oggetto, nome allegato), «Aggiorna», «Mostra altre 50», gestione elenco **Famiglia** (aggiungi/togli indirizzo con conferma). In ogni allegato salvato c'è il link alla pagina di destinazione (Modelli F24, Quietanze, Cedolini, Verbali, Bonifici, Estratti, Cartelle, Avvisi bonari, Dichiarazioni IVA, Da associare, Documenti › Importa). **[codice]**

**Numeri reali.** **[dati]** `email_message_index`: scartata/mittente_non_attendibile 7.606; entrata 458; scartata/senza_allegati 451; nessun_documento 252; solo_doppioni 192; da_decidere/famiglia 176; nessun_pdf 75; non_rilevante 59; solo_fatture 3; 10 righe storiche senza esito. Recupero storico completato (30/10/2026): 34.542 messaggi controllati, 9.379 scaricati, 1.010 PDF salvati, 5 errori, 283 lotti. Ultimo giro normale: 21/11/2026 06:06, 162 cartelle, 163 messaggi controllati, 0 errori.

**Nel nuovo.** **Presente e più ampia.** `p-posta` (mittenti attendibili, «Leggi la posta adesso») e `p-postaleggere` / funzione `posta-parole` (parole chiave da qualunque mittente, salva oggetto e testo in `posta_messaggi`, scarica sempre gli allegati in «00 DA LEGGERE», giudica dal contenuto «da elaborare/da cestinare/da valutare», scarta mittenti rumorosi con `posta_mittenti_scartati`). Mancano: il **registro per messaggio con l'esito** (entrata / scartata / da decidere + motivo + esito per ogni allegato + link alla pagina di destinazione), la regola **famiglia = da decidere**, la **privacy della cartella PRIVATA**, gli avvisi `POSTA_NON_RAGGIUNGIBILE` e `POSTA_ACQUISIZIONE_INCOMPLETA`, l'aggancio automatico delle **notifiche PEC di cartella** (data notifica = inizio dei 60 giorni), il percorso speciale **recupero crediti** come solo supporto alla riconciliazione.

