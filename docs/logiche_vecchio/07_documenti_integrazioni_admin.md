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


---

## 5. Impostazioni F24 email (`ImpostazioniF24Email.jsx`)

**Scopo.** Due schede in una pagina: (a) credenziali Gmail IMAP; (b) lettore automatico degli F24 dalle email dello studio del commercialista e dello studio del consulente del lavoro. **[codice]**

**Dati letti/scritti.** `GET/POST /api/settings/gmail`, `POST /api/settings/gmail/test` (solo admin, collezione `settings`, chiave `gmail`: utente, password per app **cifrata**, host); `GET/POST /api/f24-email-settings/impostazioni`, `aggiungi-mittente`, `rimuovi-mittente/{email}`, `toggle-auto-scan`, `scan-manuale`, `stato-sistema`, `log-scansioni` (collezioni `f24_email_settings` riga `tipo=f24_settings`, `f24_scan_log`, `f24_unificato`, `email_allegati`). **[codice]**

**Logica passo per passo.** **[codice]**
1. **Credenziali Gmail**: «Salva» richiede utente e password (almeno 8 caratteri senza spazi); la password si cifra (`encrypt_credential`) e **subito dopo si prova il login IMAP** (porta 993). Esito `ok` o `salvato_con_errore`. «Prova connessione» ripete la prova con le credenziali salvate (o quelle dell'ambiente se il database è vuoto). La password non è mai restituita: solo `has_password`.
2. **Impostazioni F24**: mittenti (email, nome, tipo = commercialista / consulente_lavoro / altro, categoria F24 = fiscale / contributivo / altro, parole chiave, attivo), «intervallo scansione» (default 10 minuti), «giorni indietro» (default 7), «scansione automatica» sì/no. Se non c'è niente nel database, i default sono tre mittenti (una commercialista fiscale e due del consulente del lavoro contributivo). Una scrittura crea la riga con i default prima di modificarla.
3. **Scansione manuale** (`scarica_e_processa`): (1) scarica gli allegati PDF delle email dei mittenti configurati per gli ultimi N giorni (N = «giorni indietro» salvato); (2) **non** usa più la propria tabella: i modelli F24 entrano nel Drive canonico (`import_downloaded_accountant_attachments`), con controllo dei documenti personali **prima** di Drive; il mittente configurato prova la **provenienza** del modello, mai il pagamento; (3) `processa_allegati_f24`: per ogni allegato `processato=false` prova prima come **quietanza forte** (protocollo telematico di 17 cifre e data pagamento o ABI) → `importa_quietanza`; altrimenti come modello → `importa_modello_bytes` (collezione `f24_unificato`). Risultato: F24 inseriti, quietanze inserite, errori.
4. **Stato sistema**: conta gli F24 non eliminati; «pagati» se hanno evidenza di pagamento (quietanza collegata, `stato_evidenza_pagamento`), il resto «da pagare»; allegati ancora da processare; ultima scansione.
5. **Chi lancia la scansione automatica**: l'unico agganciamento nel codice letto è il giro completo di `email_monitor_service.run_full_sync` (passo 2: «se `auto_scan_attivo`»). Lo scheduler attuale (`start_scheduler`) **non** avvia più `run_full_sync` né la scansione F24 a intervalli (ritirati l'11/10/2026 e il 24/10/2026). Quindi il campo «intervallo» non governa più nulla. **[codice]**

**Azioni.** Salva credenziali; prova connessione; attiva/disattiva scansione; salva intervallo e giorni; aggiungi/rimuovi mittente (indirizzo duplicato → 400); modifica parole chiave; «Scansiona ora»; vedi log ultime 10 scansioni. **[codice]**

**Numeri reali.** **[dati]** `f24_email_settings`: 1 riga (3 mittenti attivi, `giorni_indietro=365`, `scan_interval_minuti=10`, `auto_scan_attivo=true`, creata 11/10/2026, ultima modifica 12/10/2026). `f24_email_attachments`: 152 righe. `f24_unificato`: 285.

**Nel nuovo.** **Parziale (la funzione c'è, la pagina no).** Il nuovo legge F24 e quietanze dai PDF in Drive e dalla posta (`posta-leggi`, `posta-parole`, mittente studio commercialista tra i mittenti attendibili, cron `leggi-f24`, `leggi-f24-modelli`). Mancano: la scheda delle **credenziali Gmail con prova di connessione** dentro il gestionale (oggi sono segreti di Supabase/Vault), il pulsante «Scansiona ora» e lo stato «F24 da pagare / pagati / allegati da processare» in una sola scheda. Il collegamento F24 ↔ quietanza per protocollo da 17 cifre esiste nella lettura delle quietanze.

---

## 6. Impostazioni AI (`ImpostazioniAI.jsx`)

**Scopo.** Dire quale chiave AI usa la chat e la lettura dei documenti, e provarla. **[codice]**

**Dati letti/scritti.** `GET /api/settings/anthropic`, `POST .../anthropic/test`; `GET/POST/DELETE /api/settings/openai`, `POST .../openai/test` (tutte solo admin, collezione `settings`, chiavi `anthropic` e `openai`, chiave API cifrata). **[codice]**

**Logica.** **[codice]**
1. La chiave **Anthropic** è quella «in uso»: si legge dall'ambiente di Render (`ANTHROPIC_API_KEY`); la pagina mostra solo `configurata`, `fonte` (env o database), `modello`. Il salvataggio da pagina (`POST /anthropic`) esiste nel backend (accetta solo chiavi che iniziano per `sk-`, la cifra, la prova con una chiamata da 8 token), ma la pagina scritta oggi la tratta come di sola lettura e rimanda a Render.
2. Chiave **OpenAI** (facoltativa): deve cominciare con `sk-`; se comincia con `sk-ant-` si rifiuta con 400 («è una chiave Anthropic, non va incollata qui»: errore del 06/11/2026). Modello di default `gpt-4o-mini`. Si prova con una chiamata da 8 token, timeout 20 s. «Rimuovi chiave» richiede `?confirm=RIMUOVI_CHIAVE` e toglie solo la chiave salvata nel database, non quella dell'ambiente.
3. Priorità provider della chat (`chat_ai_engine.risolvi_provider`): preferenza a OpenAI se configurata, altrimenti Anthropic; «provider attivo» è mostrato in pagina.
4. Dove si usa l'AI: chat/assistente (`chat_ai_engine`), lettura di fatture estere in PDF, `ai_document_parser`, rielaborazione documenti, elaborazione batch email (`/api/ai-parser/process-email-batch`, 503 se manca `ANTHROPIC_API_KEY`). Il modello per i documenti = `document_model_name()`.

**Azioni.** «Prova la chiave Anthropic», «Salva chiave OpenAI», «Prova OpenAI», «Rimuovi». La chiave non viene mai restituita al browser.

**Numeri reali.** **[dati]** `agenti_ai_chiamate`: 1.183 chiamate registrate; `ai_decisions` 3.841; `ai_decision_events` 6.057; `chat_history` 9 righe. Le chiavi non si riportano.

**Nel nuovo.** **Mancante come pagina.** Le chiavi stanno nei segreti di Supabase (`create_edge_function_secret`): non c'è una scheda «Impostazioni AI», né prova chiave, né scelta modello. Non è una perdita funzionale se la chat AI non è nel nuovo; da decidere con il titolare. Da copiare, se si costruisce la scheda: rifiuto di chiavi di un altro fornitore, prova con chiamata minima, mai mostrare la chiave.

---

## 7. Integrazione OpenAPI (`IntegrazioniOpenAPI.jsx`)

**Scopo.** In realtà non è una pagina di Open Banking: la pagina nuova mostra solo **bilanci XBRL della Camera di Commercio** tramite il servizio a pagamento OpenAPI.it (visure e bilancio ottico). **[codice]**

**Dati letti/scritti.** `GET /api/openapi/xbrl/status`; `POST .../xbrl/richiedi-bilancio`; `GET .../xbrl/bilancio/{id}`; `GET .../xbrl/storico-richieste`; download `/xbrl/download/{id}[/pdf|xbrl|verbale]`. Collezione `richieste_bilanci` (**0 righe nei dati**). Chiave API da variabile d'ambiente `OPENAPI_IT_KEY`, ambiente `sandbox` o produzione (`OPENAPI_IT_ENV`). **[codice, dati]**

**Logica.** **[codice]**
1. Stato: `api_key_configured` vero/falso; servizio indicato come costo stimato € 2,95-4,50 a bilancio; tassonomia 2018-11-04.
2. «Richiedi bilancio»: la **partita IVA è fissa** (quella della società, `FISCAL_COMPANY_ID`): qualunque altra è rifiutata con 400 (regola del 06/11/2026: «deve essere della mia azienda»). Anno di chiusura facoltativo (se vuoto, l'ultimo disponibile). Chiama `POST /bilancio-ottico` del servizio visure; risposta 200/201/202 → salva `richieste_bilanci` (id, partita IVA, anno, stato `pending`) e dice «disponibile in 10-15 minuti».
3. «Controlla stato»: `GET /bilancio-ottico/{id}`; se `completed` mostra denominazione, anno, data deposito e i file disponibili (XBRL, PDF, verbale assemblea). Lo stato non aggiorna lo storico salvato.
4. Altre rotte nel backend ma non usate dalla pagina: bilancio **riclassificato** (con indici), visure camerali, **AISP (Open Banking PSD2)**: `aisp/status`, `aisp/connetti-conto` (richiesta di consenso con IBAN e codice banca, valida fino al 31/12/2027, salva `conti_bancari_aisp`), `aisp/movimenti` (richiede consenso `valid`). **Non risulta nessun lavoro pianificato né scrittura automatica da queste rotte.** **[codice]**
5. **Open Banking vero (Enable Banking):** nel vecchio gestionale c'è un secondo motore (`enable_banking_giro`, `enable_banking_rilettura` nei nomi dei lavori centralizzati). Il 27/10/2026 il titolare ha **tolto** la lettura diretta della banca («API scaduta», `riepilogo_mattutino.py`); lo scheduler attuale non lo avvia. Restano in archivio **35 movimenti** di `estratto_conto_movimenti` con `fonte=enable_banking` (su 14.001); gli altri sono PDF/CSV BPM/BNL (`estratto_bnl_pdf` 1.010) o senza campo fonte. Dove un movimento ha doppia fonte (estratto e Enable Banking), il motore sceglie l'estratto ufficiale. **[codice, dati]**

**Azioni.** «Aggiorna stato», «Richiedi bilancio» (anno), «Controlla stato» su ogni richiesta, apri file scaricabili.

**Quando sincronizza.** Mai da solo: ogni richiesta è manuale. Nessun cron. **[codice]**

**Numeri reali.** **[dati]** `richieste_bilanci` 0; `conti_bancari_aisp` assente; movimenti banca 14.001, di cui `enable_banking` 35.

**Nel nuovo.** **Parziale.** Esiste la funzione `bilanci-importa` (importa i bilanci XBRL, `revisione_utile`) e la pagina Bilancio. Mancano: richiesta del bilancio al servizio OpenAPI.it, storico richieste, partita IVA fissa. La sincronizzazione banca nel nuovo è `movimenti-online`/`movimenti-online-drive` (da leggere in altra scheda). Il titolare ha spento l'Open Banking: nessun obbligo di portarlo.

---

## 8. Mittenti email attendibili (`MittentiEmail.jsx`)

**Scopo.** L'elenco degli indirizzi dai quali la posta si legge da sola. È il «vangelo» (regola 18/07/2026): lista vuota = **zero** download. **[codice]**

**Dati letti/scritti.** `GET/POST /api/email-download/mittenti`, `PUT/DELETE /api/email-download/mittenti/{id}`, `GET /mittenti/check`. Collezione canonica `mittenti_email` (prima c'era anche `mittenti_attendibili`, unita da P2-2). **[codice]**

**Campi di un mittente.** `pattern` (indirizzo o dominio, minuscolo), `canale` (`gmail` o `pec`), `tipo_documento`, `descrizione`, `attivo`, `builtin`, `created_at`. Chiave di unicità: (pattern, canale): duplicato → 409. **[codice]**

**Logica.** **[codice]**
1. **Confronto**: «il pattern è contenuto nell'indirizzo mittente» (sottostringa), quindi `@dominio.it` vale per tutto il dominio. Nelle regole per documento si accetta anche il formato `*@dominio`. Per una PEC conta anche il mittente del messaggio annidato.
2. **Tipo documento** nel menu: fattura estera (PDF), PagoPA, INPS, INAIL, PayPal, cartella esattoriale, avviso bonario, verbale, cedolino, F24, bolletta energia, recupero crediti. È solo un **ripiego**: il tipo vero lo decide il contenuto dell'allegato (`_risolvi_tipo_documento_email`: il tipo rilevato prevale; il tipo del mittente vale solo per «fattura estera/XML» e se il tipo rilevato è «fattura»). Il tipo `recupero_crediti` cambia il percorso: tutto ciò che mandano è un documento di supporto, mai fattura/debito/pagamento.
3. **Mittenti predefiniti** (`builtin`, creati all'avvio con `$setOnInsert`, non si cancellano, si possono solo disattivare): dimissioni telematiche (Ministero del Lavoro, PEC), polizia locale e ASIA Napoli, ufficio sanzioni di un noleggiatore, comando di polizia municipale, prefettura (verbali), PartenoPay e ricevute PagoPA, bolletta energia (Enel), studio del commercialista (F24), INPS PEC (dilazione, piano in Allegato.zip), fornitore di schede tecniche prodotti. Il trasportatore PEC `posta-certificata@pec.aruba.it` **non** è attendibile da solo.
4. **Cancellazione**: i `builtin` non si cancellano (403); per gli altri `DELETE`. Le email già scaricate non si toccano. Si modificano sempre `attivo` e `descrizione`; pattern, tipo e canale solo per i non-builtin.
5. **Pulizia** (`POST /pulizia-non-attendibili`, solo admin, `dry_run` di default): scorre le collezioni degli allegati e `documents_inbox`; elimina i documenti il cui mittente non è nella lista e i file tecnici PEC/SDI; elimina anche gli alert collegati. Senza mittente non si giudica.
6. Il job che legge la posta e applica la lista è la fase `mittenti` del ciclo delle 07:00 (`sync_email_documents`, ultimi 5 giorni) più `scarica_posta_con_cursori` (fase `gmail`, vedi sezione 4). Il testo della pagina dice «ogni ora»: oggi non è vero (cicli alle 07:00 e notturni).

**Azioni.** Aggiungi (pattern, canale, tipo, descrizione), attiva/disattiva, elimina (con conferma), link alla coda «Fatture estere da verificare».

**Numeri reali.** **[dati]** `mittenti_email`: 33 righe, tutte attive (verbale 5, cartella_esattoriale 5, recupero_crediti 5, generico 4, pagopa 3, pagopa_tari 2, dimissioni 1, dilazione_inps 1, paypal 1, fattura_xml 1 (canale PEC), inail 1, bolletta_energia 1, scheda_tecnica 1, f24 1, fattura_estera_pdf 1). Builtin: 12.

**Nel nuovo.** **Parziale (sola lettura).** `p-mittenti`, tabella `mittenti_attendibili` (indirizzo, tipo, canale, destinazione, attivo; avvisa «indirizzo da completare» se finisce con `@`): per aggiungere o spegnere si chiede in chat. Manca la gestione dalla pagina (aggiungi/spegni), il confronto per dominio `@...`, l'unicità (pattern, canale), il blocco di cancellazione dei predefiniti, la pulizia dei documenti da mittenti non attendibili, la regola «tipo del mittente = solo ripiego».

---

## 9. Notifiche Telegram (`ImpostazioniNotifiche.jsx`)

**Scopo.** Scegliere, per ogni gruppo di avvisi, se arriva con suono, silenziosa o spenta (richiesta del 04/11/2026). **[codice]**

**Dati letti/scritti.** `GET/POST /api/settings/telegram-notifiche` (solo admin); collezione `settings`, chiave `telegram_notifiche` (`categorie`, `aggiornato_da`, `aggiornato_il`). Token e chat id del bot sono variabili d'ambiente `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`. **[codice]**

**Logica.** **[codice]**
1. 11 gruppi, in quest'ordine: Riepilogo del mattino, Scadenze F24, Rate di mutui e finanziamenti, Ritenute d'acconto, Ordini e richieste merce, B&B e colazioni, Verbali, Fonti ferme e controlli, Posta, Agenti di controllo, Problemi del sistema.
2. Modi: `suono` (default), `silenziosa` (`disable_notification`), `spenta`.
3. «Problemi del sistema» **non si spegne** (400 se si prova); se arriva `spenta` per quel gruppo diventa `silenziosa`.
4. Ogni invio dichiara il suo gruppo (`send_notification(..., categoria=...)`). Decisione: gruppo sconosciuto o mancante = si invia come richiesto; preferenze illeggibili = si invia come prima (non si spegne nulla); gruppo spento = risposta `success=True, spenta=True` (non è un guasto, e **non** fa partire l'email di riserva). Cache delle preferenze 60 secondi.
5. La pagina salva **al tocco**, un gruppo per volta (POST con `{categorie: {gruppo: modo}}`), senza pulsante «Salva». Avvisi in pagina: «Telegram non è configurato su Render» e «scelte non leggibili: le notifiche arrivano tutte».

**Quando partono davvero** (cosa invia ogni gruppo e da dove). **[codice]**
- **Riepilogo del mattino**: fase `riepilogo` del ciclo delle 07:00 (una volta al giorno, ultimo passo). Contiene conteggi delle fasi (completate, parziali, errore...), avvisi nuovi (max 10) per gravità, testo fino a 3.500 caratteri; può contenere nomi e importi (canale riservato, decisione 26/10/2026). Se Telegram non accetta il messaggio la fase va in errore e si riprova alle 08, 09, 10.
- **Rate di mutui**: fase `mutui_scadenze` (07:00): per ogni rata **non pagata** un messaggio a **2 giorni** e uno a **1 giorno** dalla scadenza (giorni di calendario, fuso Roma), con nome mutuo, numero rata, data, importo del piano, conto di addebito. Niente avviso se la rata è già pagata o vista addebitata in banca. Chiave di idempotenza per (mutuo, rata, scadenza, -2/-1); prenotazione «in_invio» oltre 15 minuti si riprende; scadenza di sabato/domenica/festivo: il testo dice che la banca addebita il primo giorno lavorativo dopo.
- **Scadenze F24**: la funzione `invia_notifiche_scadenze` manda Telegram + email per F24 non pagati con livello SCADUTA, CRITICA (oggi), ALTA (≤ 3 giorni), MEDIA (≤ 7 giorni), considerando F24 fino a 15 giorni avanti e fino a 30 giorni indietro, esclusi quelli con quietanza. La descrizione della scheda dice «5 giorni prima»; il codice usa 7. Però il lavoro `f24_scadenze_check` è **ritirato** (policy 11/10/2026): nel ciclo giornaliero la fase `f24_scadenze` fa solo gli **alert** (`controlla_scadenze_f24`, `segnala_f24_in_ritardo`, `chiudi_alert_f24_gia_pagati`) e **non** manda Telegram. **[codice: i messaggi F24 oggi non partono da soli]**
- **Ritenute**: quando si registra una fattura con ritenuta da versare e quando una ritenuta risulta pagata (`ritenute.py`).
- **Verbali**: nuovi verbali trovati (scansione email verbali) e promemoria PartenoPay; la scansione `verbali_email_scan` oggi è ritirata.
- **Fonti ferme e controlli**: nuovo avviso di fonte ferma (corrispettivi, banca, estratti che non arrivano più) e nuovi avvisi dei controlli incrociati (`notifiche_esterne` è però falso nella fase del ciclo: parte solo se richiesto).
- **Posta**: «sync completato» con nuovi documenti/nuove fatture Aruba (solo se ci sono novità); fine della lettura dello storico; accesso alla posta non riuscito.
- **Agenti di controllo**: avviso urgente di un agente; **riepilogo orario** dei controlli automatici (`WINDOW_SECONDS` 3.600: nuove osservazioni, non più rilevate, errore persistente dopo 3 fallimenti; ripete dopo 15 minuti se non consegnato; se Telegram fallisce, email all'amministratore).
- **Ordini e richieste merce / B&B**: proposte d'ordine dei reparti (Lotti), richieste di merce, ordini degli hotel e avvisi operativi (colazioni).
- **Problemi del sistema**: ciclo del mattino non riuscito nemmeno dopo le riprove delle 08, 09, 10: **un solo avviso al giorno** con i soli nomi delle fasi (Telegram, e l'email solo se Telegram non risponde); errore critico; prova connessione.

**Azioni.** Per ogni gruppo tre bottoni (Con suono / Silenziosa / Spenta); «Spenta» disabilitato per i problemi del sistema. **[codice]**

**Numeri reali.** **[dati]** `notification_log`: 176 righe (ultima 25/10/2026, senza categoria). `notifiche_scadenze`: 14. `sistema_stato`: 9 avvisi di fallimento del ciclo (11/11-20/11/2026).

**Nel nuovo.** **Mancante.** Nel nuovo non c'è nessun canale Telegram né email dal gestionale (la migrazione `0446` lo dice: «né Telegram né email dal gestionale»; `0285` registra come promemoria che al bar non arriva più l'avviso degli ordini degli albergatori). Non c'è la pagina «Notifiche Telegram» né le preferenze per gruppo. Gli avvisi vivono solo a schermo: pagina «Da fare» e «controllo della mattina» (`controllo-mattina`, migrazione `0514`, ogni giorno alle 05:30 UTC). Da portare, se il titolare vuole il telefono: tre modi per gruppo, gruppo di sistema non spegnibile, avviso a 2 giorni e a 1 giorno prima di ogni rata non pagata, un solo avviso al giorno per un ciclo fallito, riepilogo del mattino.

---

## 10. Admin sistema (`Admin.jsx`)

**Scopo.** Pagina «Amministrazione» con 8 schede: App collegate, Email, Parole chiave, Rollback dati, Collaudo, Riferimenti bancari, Riparazioni, Manutenzione dati. Tutto riservato all'amministratore: il middleware blocca `/api/admin/`, `/api/admin-rollback/`, `/api/rollback/`, `/api/config/`, `/api/finanziamenti-soci/dividendi` a chi non è admin. **[codice]**

**Dati letti.** All'apertura `GET /api/admin/dashboard-summary` (poi ogni 5 minuti): conteggi fatture, fornitori, dipendenti, Prima Nota cassa e banca, F24; alert non letti e non risolti; segnalazioni degli agenti non lette; avviso commercialista (nei **primi 10 giorni del mese** mostra «invio del mese precedente»); stato salute fisso «healthy». **[codice]**

**Scheda «App collegate».** Tre link: HACCP e Lotti (`/lotti/#impostazioni`), Personale e HR (`/hr/`), Menu (`/menu/admin`). **[codice]**

**Scheda «Email».** Gli **account email configurati** (`/api/config/email-accounts`): nome, indirizzo, server, porta, utente, password, cartelle (default INBOX), parole chiave, attivo; «Prova connessione» per account. Il testo avverte: gli account servono solo a leggere; si conservano solo allegati amministrativi riconosciuti; classificati dal contenuto; copia sulla cartella Drive corrispondente; il tipo del mittente non sovrascrive una classificazione certa. **[codice]**

**Scheda «Parole chiave».** Elenco globale per categoria (generale, fatture, F24, buste paga) con aggiungi/rimuovi (`/api/config/parole-chiave`). Nel codice letto le parole servono ancora solo al recupero storico per tipo e al vecchio classificatore: per i mittenti attendibili il filtro a parole è stato tolto il 29/10/2026. **[codice]**

**Scheda «Rollback dati».** Elimina i dati di un periodo per sezione (`/api/admin/rollback/...`): sezioni Corrispettivi, Fatture, PayPal, Cedolini, Prima Nota Cassa, Prima Nota Banca/Estratto conto, F24, Assegni, Verbali noleggio, Bonifici, Magazzino (movimenti). Periodi: 1 giorno, 1 settimana, 1 mese, anno 2023, 2024, 2025. Sempre in due tempi: **conta** (sola lettura, «stai per eliminare N record») poi **elimina** con conferma; solo admin. Più la card «Pulizia cartella Drive fatture per anno»: incolli l'URL della cartella, scegli gli anni (2023-2025), **conta** (nessun file toccato) e solo dopo sposta nel **Cestino** Drive (recuperabile 30 giorni); l'anno si legge dalla data nel documento XML, i file senza anno leggibile non si toccano. **[codice]** *Nota: nel nuovo vale la regola «mai drop/delete/truncate», quindi questa scheda non va portata.*

**Scheda «Collaudo».** `POST /api/collaudo/esegui` (un solo collaudo alla volta, tetto 175 secondi, genera/risolve gli alert), `GET /ultimo`, `GET /storico`. Esegue **19 controlli di invarianti** in sola lettura (collezione `collaudo_report`): fatture pagate in banca senza movimento, movimenti banca orfani o doppi, POS giornaliero, documenti fuori whitelist, badge, ritenute scadute, fatture duplicate, Prima Nota con collegamenti rotti, salari riconciliati senza banca, movimenti malformati, trasferimento POS speculare, trascrizione manuale di corrispettivo, assegni (integrità), liquidazioni IVA (integrità), classificazione IVA delle fatture, F24 pagati senza banca, cespiti senza documento d'acquisto, accrediti POS senza controparte, movimento proiettato due volte. Girano anche nella fase `invarianti` del ciclo delle 07:00. **[codice]**

**Scheda «Riferimenti bancari».** Regole `bank_supplier_rules`: dicitura bancaria (≥ 8 caratteri, normalizzata solo A-Z 0-9) → fornitore (≥ 2 caratteri), partita IVA facoltativa. «Riprocessa pagamenti anno»: per ogni **uscita non riconciliata** dell'anno con la dicitura, cerca una fattura non pagata dell'anno con: fornitore uguale (o P.IVA), importo uguale al centesimo (tolleranza 0,005 €), data fattura ≤ data movimento; prende la più recente. Se due candidate hanno la stessa data → «ambigua» (non associa). Se nessuna → «senza fattura». L'associazione usa `reconcile_invoice_bank_movement` con motivo «Regola Admin SDD». Ritorna associate, ambigue, senza fattura. **[codice]**

**Scheda «Riparazioni»** (`PannelloRiparazioni`): 6 lavori in ordine: (1) fatture mai registrate in Prima Nota (ripubblica l'evento `fattura.created`, idempotente); (2) registra il pregresso nel libro giornale (`/api/piano-conti/registra-pregresso`); (3) incassi POS Numia dagli estratti conto (ricostruisce la chiusura sommando gli accrediti per giorno operativo, solo anni 2025-2026); (4) togliere le scadenze inventate dalle fatture fornitore (le fatture fornitore non hanno scadenza: decide il titolare, 19/09/2026); (5) importare le LIPE del commercialista (periodo con quadro VP che non quadra non si deposita); (6) doppioni di cedolini, quietanze F24, bonifici (copie in quarantena «da eliminare», resta quella pagata o abbinata). Ogni lavoro ha prova (`dry_run=true`) poi «Esegui» con conferma; uno solo alla volta. **[codice]**

**Scheda «Manutenzione dati»** (`PannelloManutenzioneDati`): servizi di manutenzione con Prova / Esegui / Stato (archivio storico cedolini, riordino Drive, ecc.). **[codice, non letti i dettagli di ogni servizio]**

**Altre rotte admin (non in pagina).** Reset di collezioni (`/api/admin/reset-collections`, conferma testuale `RESET_SELECTED_COLLECTIONS`, max 20 collezioni, protette: users, settings, sistema_stato, audit_log...; scrive `admin_destructive_audit`), bonifica doppioni Prima Nota, riallineamento pagamenti fatture, pagamenti dichiarati, rimetti in coda documenti, import ZIP Drive, stato automazioni. **[codice]**

**Numeri reali.** **[dati]** `collaudo_report` 28 esecuzioni; `audit_log` 21.013; `bank_supplier_rules` presente (non contato qui); `admin_destructive_audit`: nessuna riga; `migration_runs` 10.

**Nel nuovo.** **Parziale.** `p-controlli` (verifiche di coerenza e domande al titolare), `p-sistema` (stato del sistema: controlli, letture, operazioni automatiche, database), `p-collegamenti`, `p-regolebanca` (regole banca), `p-verificapn`. Mancano: le **19 verifiche di invarianti** con storico e allerte; la regola «riferimento bancario → fornitore → fattura con importo al centesimo e data» (c'è nell'audit tra le cose da importare, voce 7 e 2.8); i 6 lavori di riparazione con prova/esecuzione. Da non portare (scelta del titolare): rollback, reset, cancellazioni.

---

## 11. Elaborazioni (`AdminElaborazioni.jsx`, `BatchProcessor.jsx`, `BatchReprocessing.jsx`)

**Scopo.** Due schede: «Elaborazione automatica» (lancia a mano una serie di lavori) e «Rielaborazione documenti» (rilegge i documenti già in archivio con il motore più nuovo). **[codice]**

**Elaborazione automatica (`BatchProcessor`).** **[codice]**
1. Pulsante «Avvia elaborazione batch»: esegue in sequenza **4 task automatici**: (a) *Download email* `POST /api/email-download/start-full-download?days_back=30` (scarica le email degli ultimi 30 giorni); (b) *Elaborazione AI* `POST /api/ai-parser/process-email-batch?limit=20` (classifica e processa 20 documenti da email con l'AI; 503 se manca la chiave); (c) *Auto-associazione* `POST /api/email-download/auto-associa` (collega PDF a fatture, F24, cedolini esistenti: `smart_auto_associate`); (d) *Riconciliazione F24* `POST /api/f24-riconciliazione/riconcilia-tutto` (associa F24 in banca con quietanze).
2. Un quinto task, *Categorizzazione* (`POST /api/estratto-conto-movimenti/ricategorizza-batch`), **non parte da solo**: richiede un clic con conferma («scrive sui dati reali»). Dopo il POST la pagina interroga fino a 15 volte ogni 2 secondi `/backfill-categorie/stato` e mostra «N movimenti categorizzati su M esaminati» con il dettaglio per categoria.
3. Se un task risponde `success=false` mostra l'errore; se il browser non riceve risposta entro 2 minuti dice «il server potrebbe stare ancora lavorando».
4. Contatori in pagina: documenti processati (`processed`, `emails_processate` o `riconciliati`), creati (`fatture_create`, `created`), errori; log degli ultimi 100 messaggi; barra di avanzamento.
5. **Recupero storico posta**: campo «Dal» (default 2003-01-01) e pulsante: `POST /start-full-download?data_inizio=...` registra una richiesta di recupero storico di **tutte le cartelle**; lo stato si legge ogni 5 secondi da `/api/email-download/status` (`historical`). Il recupero lo esegue il giro notturno (sezione 14).

**Rielaborazione documenti (`BatchReprocessing`).** `GET /api/batch-reprocess/preview` (conta per categoria i documenti con originale rielaborabile: `pdf_data`, `file_base64`, `pdf_base64`, `content`, `raw_content`), `GET /status`, `POST /start?dry_run=true|false&categoria=...`, `POST /cedolini-only`. **[codice]**
1. Un solo lavoro alla volta; uno stato «in corso» fermo da più di **30 minuti** si considera stallato e si può riavviare. Stato in `job_state` (chiave `batch_reprocessing`).
2. Per ogni documento sceglie il parser dalla categoria: fattura/nota di credito → «fattura»; F24 → «f24»; cedolino/busta paga/LUL → «busta_paga»; verbale/PagoPA/multa/sanzione → «verbale»; altro → «auto». Rilegge con l'AI e **salva l'esito accanto al documento** (versione `universale-v2`): non crea eventi economici.
3. Un tipo che il parser non sa leggere resta «da verificare», senza perdere l'originale. In simulazione non scrive nulla.
4. Il lavoro specializzato sui cedolini rilegge le buste col motore unico `cedolini_motore.leggi_pdf`; per gli F24 non esiste più (un solo lettore, un solo ingresso).

**Numeri reali.** **[dati]** `email_monitor_runs`: 1.395 completati, 10 falliti, 9 «running» fermi (11/10-21/11/2026). `agenti_document_reads` 104.

**Nel nuovo.** **Parziale.** I lavori sono automatici (cron `riconosci-documenti`, `censimento-contenuto`, `posta-parole`, `drive-leggi-*`, `unilav-leggi`), ma non c'è una pagina per lanciarli a mano né una «rielaborazione» con prova (`dry_run`) e stato. C'è «Sistema» con le operazioni automatiche e l'ultimo esito. Mancano: pulsante «rileggi con la prova», stallo dopo 30 minuti, un solo lavoro per volta.

---

## 12. Utenti (`Utenti.jsx`)

**Scopo.** Creare account con PIN personale e ruolo. L'amministratore principale entra con il PIN di ambiente e **non** compare in lista. **[codice]**

**Dati letti/scritti.** `GET/POST /api/utenti`, `PUT/DELETE /api/utenti/{id}`; collezione `utenti_pin` (id, nome, ruolo, `pin_salt`, `pin_hash`, attivo, created_at, updated_at). Tutte le rotte sono admin (`richiedi_admin`). La lista non restituisce mai salt e hash. **[codice]**

**Ruoli e permessi.** **[codice]**
- `admin`: può tutto (cancellazioni di massa, impostazioni).
- `operatore`: usa e inserisce (POST/PUT/PATCH) ma non entra negli endpoint amministrativi e distruttivi (prefissi riservati: `/api/admin/`, `/api/admin-rollback/`, `/api/rollback/`, `/api/config/`, `/api/finanziamenti-soci/dividendi`).
- `sola_lettura`: solo GET/HEAD: ogni scrittura è bloccata (403 «Account in sola lettura»).
- Il vecchio ruolo `user` vale come operatore. Un ruolo assente o sconosciuto = `non_autorizzato`: nessun privilegio (fallisce chiuso).
- I ruoli del portale dipendenti (dipendente, responsabile turni) **non** sono ruoli del gestionale: sono un'altra applicazione (`/hr`) con login e JWT propri; un loro token non vale su `/api/`.

**Regole del PIN.** **[codice]**
1. Solo cifre, da **4 a 12**. Il PIN non si conserva in chiaro: `sha256(salt + pin)` con salt casuale per utente; verifica a tempo costante.
2. Il PIN deve essere **unico** fra gli utenti attivi e **diverso** dal PIN amministratore centrale.
3. Il nome è obbligatorio. La pagina dice «PIN 4-12 cifre» (il commento del modulo dice 6: vale 4-12).
4. «Cambia PIN» apre un dialogo (non `window.prompt`). Un utente disattivato non può entrare ma non si cancella.
5. Eliminare un utente è un `delete`.

**Azioni.** Crea (nome, ruolo, PIN), cambia ruolo da menu, attiva/disattiva, cambia PIN, elimina (con conferma).

**Numeri reali.** **[dati]** `utenti_pin`: 0 righe (nessun utente aggiuntivo creato); c'è 1 riga `mfa_settings` (verifica in due passaggi dell'admin).

**Nel nuovo.** **Parziale e diverso.** `p-utentiacc` (`utenti_ammessi` con email + PIN dei collaboratori `accessi_pin_collaboratori`, PIN sbagliati). Il nuovo non ha ruoli admin/operatore/sola lettura: l'accesso è per elenco di email ammesse (funzione `ammesso()`). Manca la distinzione operatore / sola lettura (scritture bloccate) e il blocco a prefissi riservati. Da decidere con il titolare se servono.

---

## 13. Login (`Login.jsx`) e Gestione riservata (`GestioneRiservata.jsx`)

### Login

**Scopo.** Entrare col solo PIN. Il vecchio login email + password è stato tolto. **[codice]**

**Logica.** **[codice]**
1. Tastierino PIN (4-12 cifre). `POST /api/auth/pin-login`: IP = primo `X-Forwarded-For` o indirizzo del client. **Anti brute force**: 5 tentativi sbagliati nella finestra, poi blocco IP di **300 secondi** (429 «Troppi tentativi, riprova tra Ns»); in memoria del processo.
2. PIN non numerico o fuori lunghezza: 400 e conta come tentativo. PIN errato: 401, scrive un registro di sicurezza (`login_fallito`). Nessuna identità PIN configurata: 503 «Login PIN non configurato».
3. L'autenticazione è nel servizio unico `pin_authentication`: prima il PIN amministratore (variabile d'ambiente, hash `PIN_HASH_ADMIN`; il PIN in chiaro non è più supportato dal 18/07/2026), poi `utenti_pin`.
4. **Verifica in due passaggi (MFA)** per l'admin, se attiva: il PIN è solo il primo fattore; si risponde con `mfa_required` e un `challenge_token`; la pagina chiede il codice (6-32 caratteri) e `POST /api/auth/mfa/login`; solo allora si emettono token e cookie. Rotte: stato, iscrizione, verifica, step-up e disattivazione.
5. **Sessione**: token JWT firmato HS256 con `sub`, ruolo, `sid` (id di sessione), `auth_method`, `mfa_verified`; cookie `access_token` httpOnly (+ `session_active`) e anche header `Authorization: Bearer` dal browser. Durata 60 minuti, **scorrevole**: a ogni richiesta il middleware rinnova; dopo 1 ora di **inattività** → 401 → torna il PIN. Il segreto di firma è unico e condiviso (`settings.SECRET_KEY`, anche nel registro di sistema) per non avere token incoerenti fra login e middleware.
6. **Logout**: revoca sia cookie sia bearer (hash in `token_blacklist`, con la scadenza vera) e la **sessione intera** (`sid`), quindi chiude anche HR, Lotti e Menu (token derivati dalla stessa sessione). Se la revoca non riesce: 503, non si finge il logout. Un token malformato non va in blacklist.
7. **Verifica** (`GET /api/auth/verify`): ritorna utente, ruolo normalizzato, metodo di accesso, stato MFA; 401 se scaduto o revocato; 503 se la blacklist non risponde.
8. Dopo il login si torna all'app del gruppo da cui si arrivava solo se `next` è un percorso interno di `hr`, `lotti`, `menu`, `convenzioni` (o l'avvio dell'autorizzazione Drive): mai indirizzi esterni.
9. Messaggi di errore chiari: errore tecnico 5xx non è «PIN errato».

**Numeri reali.** **[dati]** `token_blacklist` 8 righe; `audit_log` 21.013; MFA configurata (1 riga).

### Gestione riservata

**Scopo.** Annotare incassi e spese **non fatturati** e calcolare un «volume d'affari reale». **[codice]**

**Dati.** Collezione `gestione_riservata` (**0 righe nei dati**); rotte `/api/gestione-riservata/login`, `/movimenti` (GET/POST/PUT/DELETE), `/riepilogo`, `/volume-affari-reale`. **[codice, dati]**

**Logica.** **[codice]**
1. Accesso con un **codice** diverso dal PIN (variabile d'ambiente `GESTIONE_RISERVATA_CODE`). Se non configurato: 503 (l'area è chiusa). Il confronto è a tempo costante; il codice non si scrive nel log.
2. Il browser conserva il codice solo nella `sessionStorage` della scheda e lo manda in ogni richiesta nell'header `X-Reserved-Code`: l'autorizzazione è **sul server**, non solo nella pagina.
3. Movimento: data, tipo (`incasso` / `spesa`), descrizione, importo, categoria (mance, vendita extra, catering, acquisti, altro), note. `anno` e `mese` derivano dalla data. Cancellazione = **soft delete** (`entity_status=deleted`).
4. Riepilogo: somma per tipo (e numero di movimenti); saldo netto = incassi − spese; filtri per anno e mese.
5. **Volume d'affari reale** = corrispettivi dell'anno (o del mese) + incassi non fatturati − spese non fatturate. Le fatture emesse sono «già dentro i corrispettivi»; le fatture ricevute sono costi e non entrano. **[codice]**

**Nel nuovo.** **Mancante.** Non esiste «Gestione riservata»; nel vecchio non ha dati (0 movimenti). Nel nuovo la regola è l'opposto: nessuna contabilità non fatturata nel gestionale. Da non portare se il titolare non la usa (domanda da fare, non una perdita).

**Nel nuovo (login e sessioni).** **Diverso.** Il nuovo usa l'accesso Supabase con elenco `utenti_ammessi` e PIN per i collaboratori (portale). Manca nel nuovo: blocco dopo 5 tentativi per IP (300 s), MFA a due passaggi, sessione scorrevole di 1 ora, revoca della sessione nel logout. Da verificare cosa offre Supabase Auth.

---

## 14. Motori automatici (`app/scheduler.py`, `app/scheduler_policy.py`, `app/engines`, `app/parsers`)

### 14.1 Come gira lo scheduler (regole generali) **[codice]**

- Un solo `AsyncIOScheduler` (APScheduler, fuso **Europe/Rome**) con una regola che lo chiude da dentro: `SchedulerConLease.add_job` **non registra** un lavoro se `scheduler_job_enabled(id)` è falso. Fa partire solo l'elenco `ALWAYS_ENABLED_JOBS`. Una variabile d'ambiente o un riavvio **non possono** riattivare i lavori ritirati.
- Serializzazione: lock locale (un lavoro alla volta nel processo; se occupato il lavoro è «rinviato») più **lease su Supabase** (`scheduler_lease`) per i rolling deploy. Il ciclo delle 07, il fiscale, le riprove, le due Drive e l'asporto condividono **la stessa lease** (`controlli_giornalieri`): se uno gira, gli altri saltano quel turno.
- Guardia: ogni lavoro passa da `guardia_attivita_documentale`: se è in corso un import o un riallineamento il lavoro viene rinviato.
- Parametri tipici: `max_instances=1`, `coalesce=True`, `misfire_grace_time` 30-300 s.
- Lo scheduler parte solo se `ENABLE_SCHEDULER` e ruolo/ambiente lo consentono. Alla partenza lancia due recuperi: `riprendi_ciclo_dopo_riavvio_task` e `_recupera_versamenti_dopo_riavvio`.
- **Decisione del titolare 24/10/2026:** le cadenze autonome precedenti sono sostituite dal ciclo delle 07:00 e dal fiscale ogni due ore. **Ritiro 11/10/2026:** 57 lavori ERP, 2 HR, 9 Lotti (elenco in `scheduler_policy.py`).

### 14.2 Lavori registrati oggi (e che girano davvero) **[codice]**

| Nome (id) | Quando (Europe/Rome) | Che cosa fa | Che cosa scrive |
|---|---|---|---|
| `controlli_giornalieri` | ogni giorno 07:00 | Ciclo sequenziale di 49 fasi (vedi 14.3). Parte solo se il minuto è 07:00. Prenota la chiave `controlli_giornalieri:<giorno>` (un solo ciclo al giorno, anche dopo riavvii). | `sistema_stato` (record del ciclo con le fasi e i loro esiti, battito ogni 60 s) |
| `controlli_giornalieri_riprova` | 08:05, 09:05, 10:05 | Rifà solo le fasi del ciclo del giorno **non riuscite** (errore, timeout, interrotte, mai partite; anche `fonte_non_disponibile`). Dopo la riprova delle 10: se resta qualcosa, un solo avviso (Telegram, poi email). Non parte se il ciclo è «in_corso» o «sospeso». | `sistema_stato`, `avviso_fallimento` |
| `commercialista_fiscale` | 01, 03, 05, 09, 11, 13, 15, 17, 19, 21, 23 (alle 07 è dentro il ciclo) :00 | Solo 2 fasi: specialista `CommercialistaFiscale` e `fonti`. Un quietanza o estratto caricato a metà giornata chiude il suo avviso senza aspettare il giorno dopo. | `sistema_stato`, alert |
| `storico_posta_notturno` | 22:20, 23:20, 00:20 ... 05:20 | Fa avanzare lo **storico completo** della posta (dal 2003-01-01) a lotti, budget 2.700 s. Riprende un recupero fermo per errore al massimo 3 volte per notte. A storico completo non fa nulla. | `sistema_stato` (`gmail_recupero_storico`), allegati nelle collezioni di destinazione |
| `drive_cartella_unica_notturno` | 22:10 ... 05:10 | Svuota la cartella Drive «DA ELABORARE» a lotti da 30 file, budget fino a 2.400 s; si ferma **20 minuti prima** del turno fiscale successivo (se mancano meno di 5 minuti netti, non parte). | registro `drive_cartella_unica`, e tutte le collezioni dei motori |
| `drive_cartella_unica_giorno` | ogni ora al minuto :40, dalle 10 alle 21 | Piccoli gruppi: 5 file, 240 s, profilo «leggero» (un download alla volta). | come sopra |
| `bb_asporto_scadenze` | ogni 5 minuti | Regola dell'asporto delle colazioni (B&B): riprende fonti qualificate, mai lo storico senza ordine/comando; 100 candidati per giro, budget 30 s. Funziona solo con cutoff e gate espliciti (altrimenti «inattivo»). Richiede lease durevole. | `sistema_stato` (cursore `prossimo_id`), ordini |

Non registrati dal vecchio `start_scheduler` ma presenti come funzioni (comandi manuali o chiamati dal ciclo): `scan_verbali_email_task` (ogni ora, verbali via Gmail, PEC e Telegram), `verbali_notifications_task`, `check_scadenze_partite_task` (partite aperte scadute → alert `F24_SCADUTO`, `BNK_POS_NON_RICONCILIATO`, ...; le fatture fornitore **sono escluse**: non hanno scadenza), `check_scadenze_f24_task` (Telegram + email F24), `check_fornitori_duplicati_task`, `unifica_fornitori_duplicati_task`, `paypal_recupera_fatture_email_task`, `gmail_full_scan_task` (alle 5:45, con cursori; poi la pipeline post-download). **Sono nell'elenco dei ritirati.** **[codice]**

### 14.3 Le fasi del ciclo delle 07:00 (nell'ordine) **[codice]**

Ogni fase ha un timeout (900 s di default; 3.600 s per Drive, 1.800 s per le riconciliazioni; 120 s per il riepilogo). L'esito di una fase è `completato`, `parziale` (errori o copertura incompleta), `saltato`, `errore`, `interrotto`, `senza_esito`. Una fase `fonte_non_disponibile` si riprova come un errore. Un ciclo «in_esecuzione» senza battito da più di 300 s è un processo morto (600 s per i record vecchi): si segna `interrotto`. Dopo un riavvio il ciclo **riprende solo le fasi non concluse** (massimo 3 interruzioni per fase; non dopo le 21:00).

Gruppo **acquisizioni**:
1. `riaggancio_movimenti` (in testa, solo database): riagganci dei riferimenti ai movimenti tolti come doppioni.
2. `gmail`: lettura Gmail con cursori (sezione 4); a storico completo rilegge 2 giorni; più il recupero storico richiesto (300 s).
3. `mittenti`: `sync_email_documents` (5 giorni) con la lista dei mittenti attendibili + allineamento dello stato dei documenti.
4. `drive`: cartella unica Drive (budget 3.300 s, apre giri fino a 55 minuti).
5. `cartelle_drive`: cartelle documentali configurate (import ZIP da Drive).
6. `inventario_drive`: inventario dei file Drive visti dal titolare e dal service account (tabella `drive_inventario`).
7. `paypal`: movimenti PayPal via API (spento se manca la chiave o `PAYPAL_SYNC_ENABLED=false`).
8. `elaborazione_documenti`: la pipeline post-download (F24 → cedolini → verbali → quietanze → malattie → riconciliazione verbali).
9. `fatture_doppioni`: archivia i doppioni **provati** (stessa impronta o stesso originale) e ne storna le scritture; se un'archiviazione fallisce la fase dà errore (si riprova alle 08, 09, 10).

Gruppo **riconciliazioni**:
10. `pos_numia`: ricostruisce le chiusure POS Numia mancanti dagli accrediti in banca; solo fino a **ultima data dell'estratto conto − 7 giorni** (gli accrediti arrivano qualche giorno dopo la vendita).
11. `riconciliazioni`: SumUp (API 30 giorni e storico), abbina movimenti SumUp, pagamenti bancari certi alle fatture (allocazioni deterministiche), ritenute, incassi delle fatture emesse, bonifici stipendi, F24 ↔ banca (confronto incrociato), registrazioni bancarie semantiche, versamenti di contanti (con segnalazione «da verificare»). Timeout dei singoli passi 180 s.
12. `cassa_contanti_hr`: completa le uscite di Cassa dei contanti pagati ai collaboratori rimaste a metà.
13. `riconciliazioni_documentali_<passo>` (7 fasi, una per passo, 1.800 s ciascuna): assegni (intenti dalle fatture e abbinamento), bonifici PDF arrivati dopo, salari, PayPal importato, ricevute CBILL/PagoPA, attese e finanziamenti dei soci, allocazioni fatture-banca.
14. `carta`: estratti carta Nexi e addebiti cumulativi. 15. `giroconti`: gamba sull'altro conto entro 3 giorni.

Gruppo **controlli**:
16. `fonti`: fonti ferme o mancanti (per esempio corrispettivi o estratti che non arrivano più; tolleranza di 2 giorni per i corrispettivi, 7 giorni di ponte, fonti mensili misurate sul mese mancante). 17. `fornitori`: possibili duplicati di anagrafica. 18. `incroci`: beneficiari, doppi pagamenti, importi anomali, estratti e RT mancanti. 19. `incroci_fiscali`: LIPE, IVA annuale, IRAP, comunicazioni e note INPS. 20. `invarianti`: 19 controlli di integrità (collaudo, sezione 10). 21. `partite`: partite aperte scadute → alert. 22. `f24_scadenze`: alert F24 imminenti e in ritardo, chiusura alert dei già pagati. 23. `mutui_scadenze`: avvisi Telegram 2 giorni e 1 giorno prima. 24. `stipendi`: stipendi non pagati entro il **10 del mese successivo**. 25. `cedolini_bloccati`: cedolini arrivati e non elaborati. 26. `scadenze_hr`: contratti e periodi di prova in scadenza. 27. `pos`: POS, corrispettivi, calendario accrediti (tolleranza 0,50 €). 28. `noleggio`: regolarità delle fatture dei canoni. 29. `haccp`: rilevazioni HACCP del giorno e giornate non rilevate. 30. `lotti_data_inizio`: i lotti nati da fatture prima della data di inizio escono dalla gestione (archiviati, non cancellati; regola 27/10/2026). 31. `riconvalida_avvisi`: chiude gli avvisi aperti il cui problema non c'è più.

Gruppo **specialisti** (11 «consulenti» con timeout 1.000 s, `run_specialist(full_scan=True)`; leggono e segnalano, non scrivono contabilità): Amministrativo, Banca, Paghe, Magazzino, Documentale, **Posta**, Drive, Fornitori, Auto, Riscossione, e CommercialistaFiscale.

Gruppo **riepilogo**: `riepilogo` (Telegram del mattino).

**Esiti reali del ciclo.** **[dati]** `sistema_stato`: `controlli_giornalieri` 132 record (73 interrotti, 52 parziali, 5 completati, 2 «in_esecuzione» vecchi); `commercialista_fiscale` 270 (268 parziali, 2 in esecuzione); 9 avvisi di ciclo fallito (11/11-20/11/2026). Per fase (conteggio su tutti i giri): sempre completate `carta` (27/29), `fornitori` 27, `partite` 27, `invarianti` 27, `incroci_fiscali` 27, `haccp`, `pos`, `noleggio`, `stipendi`; spesso **parziali**: `gmail` (28 su 29), `cartelle_drive` (28 su 28), `riconciliazioni` (27 parziali, 13 interrotte), `bonifici_pdf` (26), `specialista_CommercialistaFiscale` (26), `ConsulenteDocumentale` (26); spesso **errore**: `fonti` 33, `riepilogo` 31 (Telegram), `drive` 9 errori + 13 interrotti + 16 saltati. In sintesi: il ciclo del vecchio gestionale quasi mai chiude tutto «verde».

### 14.4 Pipeline post-download (`post_download_pipeline.py`) **[codice]**
Dopo ogni giro Gmail riuscito (o parziale): (1) F24 non processati di `f24_email_attachments`/`documents_inbox` → `importa_modello_bytes` (se `ENABLE_EMAIL_F24_SYNC`); (2) cedolini → motore unico (se `ENABLE_EMAIL_CEDOLINI_SYNC`); (3) verbali → link per targa → veicolo → conducente → trattenuta in busta paga (se `ENABLE_EMAIL_VERBALI_SYNC`); (4) quietanze → collegate agli F24 e segnati pagati; (5) certificati di malattia e comunicazioni INPS → giorni nel foglio presenze; (6) riconciliazione stretta dei verbali con banca/PagoPA. Ogni passo si ferma da solo in errore senza fermare gli altri; i documenti non processabili restano con il motivo.

### 14.5 Engines (`app/engines`: «punti unici di verità») **[codice]**
- **`iva_engine`** (periodo IVA di un acquisto, per competenza): date essenziali mancanti → `DA_VERIFICARE`. **D** (anno ricezione > anno operazione): periodo = mese di ricezione («mai retroattribuire all'anno precedente»). Anno ricezione < anno operazione: mese di ricezione. **A**: stesso mese → mese di ricezione. **B**: ricezione nel mese successivo all'operazione, **entro il giorno 15** sia ricezione sia registrazione, stesso anno → mese dell'operazione. **C**: tutti gli altri casi → mese di ricezione. Separato, `controllo_emissione_12_giorni`: fattura trasmessa allo SDI **oltre 12 giorni** dall'operazione = anomalia del fornitore (non cambia il periodo).
- **`iva_fatture`**: arricchisce la fattura con periodo IVA, regola, stato detrazione; per le fatture periodiche usa la data di **fine periodo** come operazione; non cambia `iva_utilizzata`.
- **`liquidazione_iva_engine`**: seleziona le fatture del periodo (periodo attribuito = periodo; `iva_utilizzata` falso, **divieto di duplicazione**; `iva_detraibile` ≠ 0; stati di detrazione ammessi `DA_INSERIRE`, `RINVIATA`; `DA_VERIFICARE`/`NON_VALUTATA` bloccano il mese); **note di credito** (TD04, TD08) con segno **negativo**; stati liquidazione: bozza, calcolata, da_verificare, confermata, trasmessa, riaperta, rettificata; confermata o trasmessa non si sovrascrive senza riapertura; movimenti IVA per fattura: attribuzione, utilizzo, esclusione, rettifica, recupero annuale.
- **`riepilogo_iva_engine`**: riepilogo annuale per categoria, totali del calcolo annuale, anomalie bloccanti e di avviso (confronto con le liquidazioni mensili confermate).
- **`prima_nota_engine`** (decisione 03/08/2026): metodo di pagamento del fornitore normalizzato a **cassa / banca / misto**. Cassa: «cassa», «contanti», «cash», «mp01», «contrassegno». Misto: «misto». Banca: bonifico, sepa, rid, riba, sdd, assegno, carta, credit/debit, domiciliazione, paypal, stripe, mav, rav, f24, mp0x-mp2x. Destinazione di una fattura: cassa → Prima Nota Cassa; **banca → Prima Nota Provvisoria finché non c'è un movimento reale dell'estratto**; misto → provvisoria; fornitore senza metodo → `None` (si genera un alert, mai instradare «a caso»).
- **`tributi_engine`**: tabella normativa dei codici tributo (ritenute 1001, 1002, 1012 = debito verso Erario, mai nuovo costo; 1701 credito; 8906 sanzione; addizionali 3802, 3847, 3848 = trattenute; 1075 «non validato», bloccato; INPS DM10 = costo parziale (solo quota datoriale), CXX gestione separata, RC01 regolarizzazione di un periodo precedente; INAIL «P» premio deducibile; codici di ravvedimento = sanzione). **Scadenza naturale = 16 del mese successivo**; stato pagamento: `in_scadenza` o `non_pagato` (senza data), `pagato_nei_termini`, `pagato_in_ritardo` con giorni di ritardo. Associazione F24 ↔ cedolini con motivazione; confronto DM10 ↔ RC01 e rilevazione di possibile doppio pagamento.

### 14.6 Parsers (`app/parsers`) **[codice]**
- `fattura_elettronica_parser`: FatturaPA XML (FPR12), qualunque namespace o prefisso; mappa dei TipoDocumento dello standard; note di credito TD04/TD08.
- `corrispettivi_parser`: telematico COR10 (dati trasmissione, riepilogo IVA, contanti, elettronico).
- `estratto_conto_bpm_parser`: PDF Banco BPM deterministico (data contabile, data valuta, descrizione, importo con segno, righe di dettaglio): negativo = uscita, positivo = entrata. `lista_movimenti_bpm_parser`: lista movimenti dell'home banking (PDF «ListMovimenti» e CSV «ElencoEntrateUsciteAndamento») come prova **provvisoria**; l'estratto trimestrale ufficiale è quello che conferma.
- `estratto_conto_bnl_parser`: ingresso compatibile; il lettore vero è `services/estratto_conto_bnl_parser` (verso dalla colonna, Decimal, saldi verificati); resta qui la carta BNL Business.
- `estratto_conto_nexi_parser`: carta Nexi (Data | Descrizione | Importo euro | Importo valuta | Cambio). `estratto_conto_sumup_parser`: carta SumUp letta **per posizione**, con controllo aritmetico dei saldi di ogni riga; se non torna, non si importa.
- `paypal_msr_parser` (PDF MSR e CSR) e `paypal_csv_parser` (CSV, due layout in inglese e in italiano nello stesso file): stesso schema di uscita.
- `busta_paga_multi_template`: 4 template (CSC fino al 2018, Zucchetti 2018-2022, Zucchetti nuovo dal 2022 con separatori «s», TeamSystem); `RIQUADRO_NETTO` = etichette della cella del netto; `payslip_parser_v2` (nome, periodo, competenza, netto, lordo, detrazioni, IBAN pagamento); `cedolino_voci`: voci codificate (C00001, F09081...), ratei 13a e 14a, indennità L.207/24, trattamento integrativo L.21; filtra la filigrana Zucchetti.
- Servizi che funzionano come lettori: F24 (`f24_parser`, `f24_canonico`), PagoPA/CBILL/MAV/RAV (`pagopa_receipts`: nativo, PyMuPDF, poi OCR RapidOCR locale), cartelle di pagamento (`cartelle_pagamento`), atti giudiziari, prospetti contabili, elenchi netti, dilazioni INPS, snapshot AdeR, UNILAV e dimissioni (`administrative_document_parser`), verbali (`verbali_document_import`), dichiarazioni (`fiscal_domain.classify_document`, `componenti_770`, `lipe_deposito`), mutui (`mutui_document_import`), POS acquirer (`pos_acquirer_statement`), Numia (`pos_terminal_import`).

---

## 15. Riepilogo: che cosa c'è nel nuovo

| Pagina / motore del vecchio | Nel nuovo | Che cosa manca esattamente |
|---|---|---|
| Documenti › Importa | **Parziale** | Pagina solo per XML/ZIP di fatture; PDF da Drive. Mancano coda del browser con ripresa, stato per file con motivo, «Riprova», import interrotti, barriera automatica «documento personale» per impronta, anno attivo con ARRETRATO, esiti non-errore |
| Classificazione dal contenuto | **Presente** (censimento e lettori) | Verificare le regole più fini: avviso commerciale non è debito, distinta «beneficiari diversi», PDF di fattura italiana non si importa, scansione breve con OCR (soglia 80 caratteri / 4 pagine), quietanza con struttura (non dal nome) |
| Archivio documenti | **Presente in altra forma** (decisione 18/11: eliminare l'archivio per stato) | Anomalie per riga e stato canonico |
| Atti amministrativi | **Parziale** | Aree, anno, famiglia esclusa dalla contabilità, «Da verificare», originale, prove attese |
| Posta in arrivo | **Parziale / più ampia** | Registro per messaggio con esito e motivi, famiglia = da decidere, privacy cartella PRIVATA, avvisi di posta non raggiungibile, notifica PEC cartella (60 giorni), recupero crediti come supporto |
| Impostazioni F24 email | **Parziale** | Credenziali Gmail con prova connessione, «Scansiona ora», stato F24 da pagare/pagati |
| Impostazioni AI | **Mancante** | Pagina chiavi, prova, modello (da decidere se serve) |
| Integrazione OpenAPI | **Parziale** | Richiesta bilancio all'API e storico; l'Open Banking è spento anche nel vecchio |
| Mittenti attendibili | **Parziale (sola lettura)** | Aggiungi/spegni dalla pagina, confronto per dominio, unicità, predefiniti non cancellabili, pulizia |
| Notifiche Telegram | **Mancante** | Intero canale (3 modi per 11 gruppi, mutui 2 giorni e 1 giorno prima, avviso unico ciclo fallito) |
| Admin sistema | **Parziale** | 19 invarianti con storico/allerte, riferimenti bancari → fattura, 6 riparazioni con prova. Rollback e reset **da non portare** |
| Elaborazioni | **Parziale** | Pagina per lanciare/ripetere con prova (`dry_run`), stallo a 30 minuti, un lavoro per volta |
| Utenti | **Parziale / diverso** | Ruoli operatore e sola lettura; PIN utente con unicità |
| Login | **Diverso** | Blocco 5 tentativi / 300 s, MFA, sessione scorrevole 1 ora, logout con revoca sessione |
| Gestione riservata | **Mancante** (0 dati nel vecchio) | Da non portare senza richiesta del titolare |
| Ciclo delle 07:00 | **Parziale** | Nel nuovo sono cron separati; mancano riprove 08-09-10 con avviso unico, ripresa dopo riavvio, lease condivisa, esiti per fase in una sola vista |
| Engines | **Da confrontare** | IVA per competenza (A/B/C/D, giorno 15, note di credito negative), `prima_nota_engine` (banca = provvisoria finché manca il movimento), `tributi_engine` (16 del mese dopo, RC01 non è costo): verificare che le stesse regole stiano nelle viste del nuovo |

## Cosa non è stato verificato

- Nessuna schermata del sito vecchio (serve il login): tutto da codice e dati.
- `PannelloManutenzioneDati` e i singoli servizi di manutenzione: letti solo i titoli.
- Contenuto di `registri_markdown`, `schede_markdown` (7.290 righe) e `agenti_*`: fuori dal mio elenco.
- Non ho confrontato riga per riga le funzioni SQL del nuovo con gli engines (IVA, tributi, prima nota): dato il tempo, solo la presenza delle pagine e delle funzioni principali.
- Le funzioni Telegram nel nuovo: dal codice e dalle migrazioni non risulta nessun invio (0285, 0446).
