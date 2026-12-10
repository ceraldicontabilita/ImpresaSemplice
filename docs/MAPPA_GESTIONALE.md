# Mappa del gestionale

Generata da `node strumenti/genera_mappa_gestionale.js` (non si scrive a mano). Dice, per ogni pagina: quale funzione la carica, quali tabelle/viste/funzioni del database usa, quali scrive.

Fonte: il codice in `src/js`. I dati per pagina sono in `docs/mappa/pagine.json` (e in `public/mappa-pagine.json`, da cui la pagina Sistema > Mappa li carica nel database).

**Come si legge.** «Legge» = tabelle o viste interrogate dalla pagina o dalle funzioni del suo stesso file. «Scrive» = tabelle con insert/update/upsert/delete. «Funzioni» = RPC chiamate. «Anche via» = oggetti raggiunti passando da funzioni di altri file (per esempio il clic che apre una fattura). `dinamico` = il nome è in una variabile e non si legge dal codice.

Pagine: 128 · con caricatore: 126 · vuote (solo scheda): 2 · oggetti del database usati dalle pagine: 206 · funzioni del database chiamate: 121


## Pagine iniziali

### s1/cose-da-guardare · Cose da guardare
- Si apre con `caricaGuardare()` in `src/js/56-cose-da-guardare.js`
- Funzioni: `controllo_giornaliero_avanzamento()`, `cose_da_guardare()`, `da_caricare()`
- Anche via altre pagine: `corrispettivi_iva`, `posta_allegati`, `posta_messaggi`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`

### s1/dashboard · Dashboard
- Si apre con `caricaDashboard()` in `src/js/74-dashboard-e-alert.js`
- Funzioni: `dashboard_riepilogo()`

### s1/alert · Alert
- Si apre con `caricaAlert()` in `src/js/74-dashboard-e-alert.js`
- Legge: `documenti_alert_lettura`
- Funzioni: `alert_riepilogo()`

### s1/inserisci · Inserisci
- Si apre con `caricaInserisci()` in `src/js/72-inserisci.js`
- Legge: `prima_nota`
- Funzioni: `prima_nota_annulla_manuale()`

### s1/importa · Importa
- Si apre con `preparaFileImporta()` in `src/js/73-importa.js`


## Fatture e documenti

### s2/fatture · Fatture
- Si apre con `caricaMese()` in `src/js/01-copia-locale-delle-liste-che-crescono.js`
- Legge: `corrispettivi_iva`, `fatture`, `fatture_archivio`, `fatture_iva`, `fatture_righe`, `fornitori_volume_anni`, `posta_allegati`, `posta_messaggi`, `prezzi_acquisto_storico`
- Scrive: `posta_messaggi`
- Funzioni: `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`, `riscossione_rata_candidati()`
- Anche via altre pagine: `corrispettivi_giorni_senza`, `f24_banca_collegati`, `f24_banca_movimenti_senza_f24`, `f24_righe`, `fatture_elenco`, `fatture_emesse_corrispettivo`, `fattura_emessa_corrispettivi()`, `riscossione_collega_rata()`, `riscossione_scollega_rata()`

### s2/estere · Fatture estere
- Si apre con `caricaEstere()` in `src/js/58-fatture-estere.js`
- Legge: `fatture_estere_autofattura_controllo`, `fatture_estere_ravvedimento_proposto`, `paypal_elenco`
- Funzioni: `fattura_estera_autofattura_non_dovuta()`, `fattura_estera_registra_autofattura()`, `fattura_estera_togli_autofattura()`
- Anche via altre pagine: `riscossione_rate_stato`

### s2/emesse · Fatture emesse
- Si apre con `caricaEmesse()` in `src/js/81-fatture-emesse.js`
- Legge: `fatture_emesse`
- Funzioni: `fattura_emessa_corrispettivi()`
- Anche via altre pagine: `fattura_emessa_decidi()`

### s2/righeacquisti · Righe acquisti
- Si apre con `caricaRigheAcquisti()` in `src/js/75-corrispettivi-e-righe-acquisti.js`
- Legge: `prezzi_acquisto_righe`

### s2/corrispettivi · Corrispettivi
- Si apre con `caricaCorrispettivi()` in `src/js/75-corrispettivi-e-righe-acquisti.js`
- Legge: `corrispettivi`

### s2/fornitori · Fornitori
- Si apre con `caricaFornitori()` in `src/js/10-fornitori.js`
- Legge: `corrispettivi`, `fatture_da_pagare`, `fatture_elenco`, `fatture_estere_autofattura_controllo`, `fornitori_scheda`, `fornitori_volume_anni`, `incassi_date_storico`, `incassi_operativi`, `incassi_riscontri`, `movimenti_banca`, `note_record`, `preventivi_pagamenti`
- Funzioni: `carta_addebito_dettaglio()`, `fornitore_esclusioni_salva()`, `fornitore_salva()`, `incasso_collega()`, `incasso_menu_data()`, `incasso_scollega()`, `nota_record_aggiungi()`, `nota_record_elimina()`
- Anche via altre pagine: `fattura_estera_autofattura_non_dovuta()`, `fattura_estera_registra_autofattura()`, `fattura_estera_togli_autofattura()`

### s2/listini · Listini fornitori
- Si apre con `caricaListini()` in `src/js/76-listini-dei-fornitori.js`
- Legge: `listini_elenco`, `nomi_nostri`
- Funzioni: `listino_collega()`
- Anche via altre pagine: `mese_nota_salva()`, `scheda_tecnica_salva()`, `tributo_fascicolo_salva()`

### s2/archivio · Archivio
- Si apre con `caricaArchivioDoc()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_anni`, `archivio_elenco`, `archivio_tipi`, `cataloghi_fornitori_articoli`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`

### s2/atti · Atti amministrativi
- Si apre con `caricaAtti()` in `src/js/77-atti-amministrativi.js`
- Legge: `avvisi`
- Anche via altre pagine: `corrispettivi_iva`, `posta_allegati`, `posta_messaggi`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`

### s2/protocollo · Scheda protocollo
- Si apre con `caricaProtocollo()` in `src/js/78-scheda-protocollo.js`
- Legge: `avvisi`, `collegamenti_bidirezionali`, `documenti`, `documenti_collegati`, `documenti_originali_storage`, `documenti_posizioni`, `documenti_riferimenti`, `documenti_testo`, `prima_nota_prove`
- 1 accessi con nome dinamico

### s2/posta · Posta in arrivo
- Si apre con `caricaPosta()` in `src/js/82-posta-in-arrivo.js`
- Legge: `mittenti_attendibili`
- Anche via altre pagine: `posta_stato()`

### s2/posta-parole · Posta da leggere
- Si apre con `caricaPostaLeggere()` in `src/js/83-posta-da-leggere.js`
- Legge: `impostazioni_leggibili`, `posta_allegati`, `posta_allegati_conteggi`, `posta_da_leggere`, `posta_messaggi`, `posta_mittenti_scartati`, `posta_regole`
- Scrive: `posta_messaggi`, `posta_mittenti_scartati`, `posta_regole`
- Anche via altre pagine: `corrispettivi`, `corrispettivi_iva`, `movimenti_banca`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`


## Cassa, banca e pagamenti

### s3/registrazioni · Prima nota
- Si apre con `caricaPrimaNota()` in `src/js/39-prima-nota.js`
- Legge: `prima_nota`, `prima_nota_scarti`
- Anche via altre pagine: `pos_registri_giorni`

### s3/verificapn · Verifica prima nota
- Si apre con `caricaVerificaPN()` in `src/js/79-verifica-prima-nota.js`
- Legge: `prima_nota`

### s3/conti · Conti
- Si apre con `caricaBanca()` in `src/js/02-pratica-aperta-da-un-indirizzo-esterno.js`
- Legge: `conti_riepilogo`

### s3/collegare · Da collegare
- Si apre con `caricaCollegare()` in `src/js/04-da-collegare.js`
- Legge: `banca_proposte_collegamento`, `fatture_da_collegare_dettaglio`, `fatture_pagamento_controllo`
- Funzioni: `banca_collega()`, `banca_collega_paypal()`, `fornitore_salva()`
- Anche via altre pagine: `fatture_elenco`

### s3/riconc · Riconciliazione banca
- Si apre con `caricaRiconc()` in `src/js/80-riconciliazione-banca.js`
- Legge: `banca_movimenti_spiegati`, `banca_verifiche_elenco`, `estratti_quadratura`

### s3/cassa · Cassa
- Si apre con `caricaCassa()` in `src/js/02-pratica-aperta-da-un-indirizzo-esterno.js`
- Legge: `cassa_riporti`, `cassa_saldo_giornaliero`, `corrispettivi_giorni_senza`, `corrispettivi_iva`, `corrispettivi_mesi`, `fatture_emesse_corrispettivo`
- Funzioni: `cassa_riporto_imposta()`, `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`
- Edge function: fattura-xml
- Anche via altre pagine: `posta_allegati`, `posta_messaggi`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`

### s3/coerenza · Coerenza POS
- Si apre con `caricaCoerenza()` in `src/js/03-coerenza-pos.js`
- Legge: `coerenza_pos_giornaliera`, `pos_crediti_sumup`, `pos_registri_giorni`

### s3/assegni · Assegni
- Si apre con `caricaAssegni()` in `src/js/38-assegni.js`
- Legge: `assegni_banca`, `assegni_non_transitati`, `assegni_numeri_mancanti`, `assegni_prove_storiche`, `banca_proposte_collegamento`, `fornitori_anagrafica`, `report_fatture_2026`
- Funzioni: `assegno_compila()`, `assegno_conferma()`, `banca_scollega()`
- Anche via altre pagine: `assegni_da_confermare`, `documenti`, `documenti_collegati`, `documenti_originali_storage`, `documenti_posizioni`, `documenti_riferimenti`, `documenti_testo`, `banca_collega()`

### s3/carnet · Carnet
- Si apre con `caricaCarnet()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `assegni_carnet_riepilogo`, `assegni_registro`, `assegni_salti`, `assegni_serie_rilevate`, `conti`
- Funzioni: `assegni_carnet_crea()`, `assegni_carnet_foto()`, `assegni_carnet_stato()`
- File (storage): assegni

### s3/registro-assegni · Registro assegni
- Si apre con `caricaRegAssegni()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `assegni`, `assegni_banca`, `assegni_candidati_banca`, `assegni_carnet_riepilogo`, `assegni_da_confermare`, `assegni_fatture`, `assegni_prima_nota_provvisoria`, `assegni_registro`, `assegni_riconciliazioni`, `assegni_storico`, `conti`, `f24_elenco`, `fatture`, `riscossione_rate_stato`
- Funzioni: `assegni_genera_carnet()`, `assegno_annulla()`, `assegno_associa_fattura()`, `assegno_compila()`, `assegno_conferma_riconciliazione()`, `assegno_dissocia_fattura()`, `assegno_emetti()`, `assegno_foto()`, `assegno_rettifica()`, `assegno_sostituisci()`, `assegno_storna()`
- File (storage): assegni
- Anche via altre pagine: `corrispettivi_iva`, `fatture_estere_autofattura_controllo`, `fatture_estere_ravvedimento_proposto`, `posta_allegati`, `posta_messaggi`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`

### s3/pagare · Da pagare
- Si apre con `caricaDaPagare()` in `src/js/16-da-pagare.js`
- Legge: `fatture_da_pagare`
- Anche via altre pagine: `fatture_elenco`

### s3/previsione · Previsione di cassa
- Si apre con `caricaPrevisione()` in `src/js/85-previsione-di-cassa.js`
- Legge: `estratti_quadratura`, `previsione_cassa`
- Anche via altre pagine: `corrispettivi_iva`, `fatture_elenco`, `posta_allegati`, `posta_messaggi`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`

### s3/cartepers · Carte personali
- Si apre con `caricaCartePers()` in `src/js/23-carte-personali.js`
- Legge: `carte_personali_elenco`, `carte_personali_riepilogo`, `carte_personali_rimborsi_cassa`, `fatture`
- Funzioni: `carta_personale_registra()`, `carte_personali_abbina_rimborsi()`, `rimborso_carte_personali_registra()`

### s3/estratti-tutti · Estratti
- Si apre con `caricaEstrattiTutti()` in `src/js/21-estratti.js`
- Legge: `documenti_originali_storage`, `estratti_documenti`
- Funzioni: `paypal_estratto_documento()`
- File (storage): archivio-originali
- Anche via altre pagine: `corrispettivi_iva`, `posta_allegati`, `posta_messaggi`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`

### s3/pacchetto · Pacchetto commercialista
- Si apre con `caricaPacchetto()` in `src/js/20-pacchetto-mensile-per-il-commercialist.js`
- 4 accessi con nome dinamico

### s3/riconc-stipendi · Riconciliazione: stipendi
- Si apre con `caricaRiconcStip()` in `src/js/37-hr-assunzione-e-contratti.js`

### s3/riconc-documenti · Riconciliazione: documenti
- Si apre con `caricaRiconcDoc()` in `src/js/37-hr-assunzione-e-contratti.js`

### s3/bonifici · Bonifici
- Si apre con `caricaBonifici()` in `src/js/37a-bonifici-e-regole-banca.js`

### s3/distinta-bonifici · Distinta bonifici
- Si apre con `caricaBonifici()` in `src/js/37a-bonifici-e-regole-banca.js`

### s3/pagopa · PagoPA
- Si apre con `caricaPagopa()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `pagopa_pagamenti_elenco`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`

### s3/paypal · PayPal
- Si apre con `caricaPaypal()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- 1 accessi con nome dinamico
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`

### s3/regole-banca · Regole banca
- Si apre con `caricaRegoleBanca()` in `src/js/37a-bonifici-e-regole-banca.js`
- Legge: `banca_movimenti_spiegati`, `banca_regole`
- Funzioni: `banca_regola_annulla()`, `banca_regola_anteprima()`, `banca_regola_salva()`


## Contabilità e prospetti

### s4/bilancio · Bilancio
- Si apre con `caricaBilancio()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `bilanci_4sezioni_elenco`, `bilanci_depositati_elenco`, `bilancio_conti`, `bilancio_depositato_voci`

### s4/piano-dei-conti · Piano dei conti
- Si apre con `caricaPianoConti()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `piano_dei_conti_elenco`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`

### s4/finanziaria · Finanziaria
- Si apre con `caricaFinanziaria()` in `src/js/84-finanziaria-e-controllo-mensile.js`
- Funzioni: `finanziaria_riepilogo()`

### s4/controllomese · Controllo mensile
- Si apre con `caricaControlloMensile()` in `src/js/84-finanziaria-e-controllo-mensile.js`
- Legge: `controllo_mensile_giorni`, `controllo_mensile_mesi`, `prima_nota_cassa_libro`

### s4/dividendi · Dividendi ai soci
- Si apre con `caricaSoci()` in `src/js/37-hr-assunzione-e-contratti.js`

### s4/analitiche · Analitiche
- Si apre con `caricaAnalitiche()` in `src/js/26-analitiche.js`
- Funzioni: `mese_nota_salva()`

### s4/previsioni · Previsioni
- Pagina ancora vuota (solo scheda).

### s4/beni · Mutui e finanziamenti
- Si apre con `caricaMutui()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`


## Tributi e cartelle

### s5/tributi · Tributi
- Si apre con `caricaTributi()` in `src/js/59-tributi.js`
- Legge: `f24_unici`, `tributi_pagina`
- Funzioni: `tributo_fascicolo_salva()`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `listino_collega()`, `mese_nota_salva()`, `riscossione_rata_candidati()`, `scheda_tecnica_salva()`

### s5/avvisi · Avvisi e cartelle
- Si apre con `caricaCartelle()` in `src/js/37-hr-assunzione-e-contratti.js`

### s5/pagopa · PagoPA
- Si apre con `caricaPagopa()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `pagopa_pagamenti_elenco`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`


## Altre pagine fiscali

### s6/f24 · F24
- Si apre con `caricaF24()` in `src/js/57-f24.js`
- Legge: `codici_tributo`, `f24_banca_collegati`, `f24_banca_movimenti_senza_f24`, `f24_codice_atto`, `f24_righe`
- Funzioni: `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`
- Anche via altre pagine: `corrispettivi_iva`, `posta_allegati`, `posta_messaggi`, `fattura_emessa_decidi()`

### s6/770 · 770 e dichiarazioni
- Si apre con `carica770()` in `src/js/60-770.js`
- Legge: `controllo_770`, `d770_quadri`, `dichiarazioni_770_elenco`

### s6/iva · IVA
- Si apre con `caricaIva()` in `src/js/37-hr-assunzione-e-contratti.js`

### s6/inps · INPS
- Si apre con `caricaInps()` in `src/js/37-hr-assunzione-e-contratti.js`

### s6/ritenute · Ritenute
- Si apre con `caricaRitenute()` in `src/js/17-ritenute-d-acconto.js`
- Legge: `ritenute_fatture`, `ritenute_mese`

### s6/calendario · Calendario e scadenze
- Si apre con `caricaCalendario()` in `src/js/22-calendario-e-scadenze.js`
- Legge: `calendario_scadenze`


## Vecchie voci fiscali

### s7/vecchie-voci-fiscali · Vecchie voci fiscali
- Pagina ancora vuota (solo scheda).


## Noleggi e veicoli

### s8/fascicoli-noleggio · Fascicoli noleggio
- Si apre con `caricaVeicoli()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `fatture_elenco`, `noleggi_contratti`, `noleggi_costi_verificati`, `noleggi_fatture_targa`, `noleggi_offerte`, `noleggi_pagamenti`, `noleggi_riconciliazione_targa`, `noleggi_veicoli_documenti_elenco`, `noleggi_veicoli_elenco`, `veicoli_personali`, `verbali_personali`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`

### s8/auto-e-conducenti · Auto e conducenti
- Si apre con `caricaConducenti()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`

### s8/verbali-dei-noleggi · Verbali dei noleggi
- Si apre con `caricaVerbali()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `veicoli_conducenti`, `veicoli_conducenti_elenco`, `veicoli_personali`, `verbali_adempimenti_operativo`, `verbali_altri`, `verbali_pec_adempimenti`, `verbali_personali`, `verbali_ricevute_operativo`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`

### s8/costi-dei-noleggi · Costi dei noleggi
- Si apre con `caricaVeicoli()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `fatture_elenco`, `noleggi_contratti`, `noleggi_costi_verificati`, `noleggi_fatture_targa`, `noleggi_offerte`, `noleggi_pagamenti`, `noleggi_riconciliazione_targa`, `noleggi_veicoli_documenti_elenco`, `noleggi_veicoli_elenco`, `veicoli_personali`, `verbali_personali`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`


## Controlli, consulente e assistenza

### s9/controlli-e-consulente · Controlli e consulente
- Si apre con `caricaControlli()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`


## Impostazioni e integrazioni

### s10/utenti · Utenti e accessi
- Si apre con `caricaUtentiAcc()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `archivio_elenco`, `cataloghi_fornitori_articoli`, `veicoli_conducenti`, `veicoli_conducenti_elenco`
- Funzioni: `archivio_cerca_testo()`, `conducente_annulla()`, `conducente_assegna()`, `conducente_chiudi()`
- Anche via altre pagine: `fattura_emessa_corrispettivi()`, `fattura_emessa_decidi()`

### s10/collegamenti · Collegamenti
- Si apre con `caricaCollegamenti()` in `src/js/37-hr-assunzione-e-contratti.js`
- Funzioni: `collegamenti_stato()`

### s10/sistema · Sistema
- Si apre con `caricaSistema()` in `src/js/37b-sistema.js`
- Legge: `mappa_collegamenti`, `mappa_tabella_pagine`
- Funzioni: `mappa_pagine_scrivi()`

### s10/fonti-dati · Da dove arrivano i dati
- Si apre con `caricaFonti()` in `src/js/19-da-dove-arrivano-i-dati.js`
- Legge: `fonti_dati`
- Funzioni: `fonti_dati_stato()`

### s10/mittenti · Mittenti email attendibili
- Si apre con `caricaMittenti()` in `src/js/18-mittenti-email-attendibili.js`
- Legge: `mittenti_attendibili`


## Collaboratori e paghe: persone

### s11/anagrafica · Anagrafica
- Si apre con `caricaDipendenti()` in `src/js/28-hr-anagrafica-dei-collaboratori.js`
- Legge: `anagrafica_collaboratori`, `cedolini_elenco`
- Funzioni: `dipendente_anagrafica_salva()`, `dipendente_cessa()`, `dipendente_nuovo()`, `dipendente_pin_genera()`, `dipendente_rapporto()`, `dipendente_riattiva()`, `dipendente_unilav_visto()`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`

### s11/documenti-personali · Documenti personali
- Si apre con `caricaDocPers()` in `src/js/30-hr-documenti-personali.js`
- Legge: `anagrafica_collaboratori`, `documenti_personali`, `documenti_senza_persona`
- Funzioni: `ammesso()`

### s11/contratti · Assunzione e contratti
- Si apre con `caricaHrContr()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `anagrafica_collaboratori`, `contratti_modelli`, `rapporti_dettaglio`

### s11/presenze · Foglio presenze
- Si apre con `caricaHrPresenze()` in `src/js/31-hr-foglio-presenze.js`
- Legge: `anagrafica_collaboratori`, `presenze`, `presenze_codici`, `presenze_consulente_ultimo`, `presenze_invii`
- Funzioni: `presenze_riepilogo_mese()`

### s11/turni · Turni
- Si apre con `caricaHrTurni()` in `src/js/32-hr-turni.js`
- Legge: `anagrafica_collaboratori`, `presenze`, `turni`, `turni_tipi`
- Funzioni: `turni_genera_settimana()`, `turno_imposta()`, `turno_tipo_salva()`

### s11/ferie · Ferie e permessi
- Si apre con `caricaHrFerie()` in `src/js/33-hr-ferie-e-permessi.js`
- Legge: `anagrafica_collaboratori`, `presenze`, `richieste_assenza`

### s11/timbrature · Timbrature
- Si apre con `caricaHrTimb()` in `src/js/34-hr-timbrature.js`
- Legge: `anagrafica_collaboratori`, `sedi`, `timbrature`
- Funzioni: `timbrature_presenze_mese()`

### s11/missioni · Missioni
- Si apre con `caricaHrMiss()` in `src/js/35-hr-missioni.js`
- Legge: `anagrafica_collaboratori`, `missioni`
- Funzioni: `missione_salva()`, `missione_stato()`


## Collaboratori e paghe: retribuzioni

### s12/fascicolo-paghe · Fascicolo paghe
- Si apre con `caricaFascPaghe()` in `src/js/29-hr-fascicolo-paghe.js`
- Legge: `paghe_bonifici_estratto`, `paghe_cedolini`, `paghe_pagamenti`

### s12/cedolini · Paghe (netti)
- Si apre con `caricaCedolini()` in `src/js/62-cedolini.js`
- Legge: `rapporto_eventi`

### s12/tredicesima · 13ª e 14ª
- Si apre con `caricaHrMens()` in `src/js/36-hr-13a-e-14a-tfr-calcola-f24.js`
- Legge: `anagrafica_collaboratori`, `cedolini_voci_elenco`

### s12/tfr · TFR
- Si apre con `caricaHrTfr()` in `src/js/36-hr-13a-e-14a-tfr-calcola-f24.js`
- Legge: `anagrafica_collaboratori`, `cedolini_voci_elenco`

### s12/calcola-f24 · Calcola F24
- Si apre con `caricaHrF24()` in `src/js/36-hr-13a-e-14a-tfr-calcola-f24.js`
- Legge: `anagrafica_collaboratori`, `calcola_f24_modelli`, `calcola_f24_stime`, `cedolini_voci_elenco`


## Portale collaboratori

### s13/portale-collaboratori · Portale collaboratori
- Si apre con `caricaHrPortale()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `anagrafica_collaboratori`, `richieste_assenza`, `sedi`, `timbrature`


## Collaboratori e paghe: archivio salari e controlli

### s22/pannello-hr · Pannello di controllo
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/diagnostica-hr · Diagnostica
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/impostazioni-hr · Impostazioni
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/riepilogo-salari · Riepilogo salari
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/da-controllare · Da controllare
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/documenti-azienda · Documenti azienda
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/verifica-estratti · Verifica estratti
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/rapporti-finanziari · Rapporti finanziari
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/consulente · Consulente
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/riconciliazione-pagamenti · Riconciliazione pagamenti
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/prove-bancarie · Prove bancarie
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/acquisizioni-bancarie · Acquisizioni bancarie
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`

### s22/riconciliazione-estratti · Riconciliazione estratti
- Si apre con `caricaHrControlli()` in `src/js/37-hr-assunzione-e-contratti.js`


## HACCP e Lotti: produzione, scorte, acquisti

### s14/associa · Fornitori e dizionario
- Si apre con `caricaAssocia()` in `src/js/65-schede-tecniche.js`
- Legge: `lotti_coda`

### s14/magazzino · Magazzino
- Si apre con `caricaMagazzino()` in `src/js/54-lotti-magazzino.js`

### s14/ricezione · Carico merci
- Si apre con `caricaRicezioneMerce()` in `src/js/06b-ricezione-merce.js`
- Legge: `magazzino_lotti`

### s14/ricette · Ricettario
- Si apre con `caricaRicette()` in `src/js/68-lotti-ricette.js`
- Legge: `nomi_nostri`, `ricette_elenco`, `ricette_ingredienti`, `ricette_ingredienti_costo`, `ricette_ingredienti_scheda`, `ricette_margini`, `ricette_nutrizione`
- Funzioni: `menu_seleziona_ricetta()`, `ricetta_fatture_ingrediente()`, `ricetta_riscontro_allergeni()`, `ricettario_scheda_modifica()`, `ricettario_variante_archivia()`
- Anche via altre pagine: `fatture_elenco`, `menu_prodotti_elenco`, `prodotti`, `libro_salva_composizione()`, `menu_importati_qromo()`

### s14/costiacq · Costi acquistati
- Si apre con `caricaCostiAcquistati()` in `src/js/76-listini-dei-fornitori.js`
- Legge: `prodotti_acquistati_costi`

### s14/produzione · Produzione
- Si apre con `caricaProduzione()` in `src/js/05-produzione.js`
- Legge: `produzioni`, `ricette`
- Funzioni: `produzione_annulla()`

### s14/banco · Banco e vendite
- Si apre con `caricaBancoV()` in `src/js/24-vendite-al-banco.js`
- Legge: `banco_giornata_elenco`, `banco_invii`, `banco_invio_lotti`, `banco_lotti_disponibili`, `banco_vendite_registrate`, `ricette`
- Funzioni: `banco_chiusura_registra()`, `banco_invio_annulla()`
- Anche via altre pagine: `produzioni`

### s14/cassa-pasticceria · Cassa pasticceria
- Si apre con `cpCarica()` in `src/js/09b-cassa-pasticceria.js`
- Funzioni: `cassa_pasticceria_leggi()`, `cassa_stampante_leggi()`
- Anche via altre pagine: `corrispettivi_iva`, `posta_allegati`, `posta_messaggi`, `f24_collega_banca_manuale()`, `f24_movimenti_candidati()`, `f24_scollega_banca()`, `fattura_emessa_decidi()`

### s14/ordini · Ordini
- Si apre con `caricaOrdini()` in `src/js/13-ordini-ai-fornitori-sul-database-di-im.js`
- Legge: `confronto_prezzi_fornitori`, `fornitori_scheda`, `ordini`, `ordini_carrello`, `ordini_prezzi_ultimi`, `ordini_richieste`
- Funzioni: `ordine_annulla()`, `ordine_invia()`, `ordini_carrello_aggiungi()`, `ordini_carrello_quantita()`, `richiesta_stato()`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`

### s14/lavagna · Lavagna magazzino
- Si apre con `caricaLavMag()` in `src/js/54b-lavagna-magazzino.js`
- Legge: `lavagna_magazzino`, `magazzino_saldi_canonici`, `nomi_nostri`
- Funzioni: `lavagna_annulla()`

### s14/richieste · Richieste da ordinare
- Si apre con `caricaOrdini()` in `src/js/13-ordini-ai-fornitori-sul-database-di-im.js`
- Legge: `confronto_prezzi_fornitori`, `fornitori_scheda`, `ordini`, `ordini_carrello`, `ordini_prezzi_ultimi`, `ordini_richieste`
- Funzioni: `ordine_annulla()`, `ordine_invia()`, `ordini_carrello_aggiungi()`, `ordini_carrello_quantita()`, `richiesta_stato()`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`

### s14/cataloghi · Cataloghi fornitori
- Si apre con `caricaCataloghi()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `cataloghi_fornitori_riepilogo`

### s14/comparatore · Confronto prezzi
- Si apre con `caricaOrdini()` in `src/js/13-ordini-ai-fornitori-sul-database-di-im.js`
- Legge: `confronto_prezzi_fornitori`, `fornitori_scheda`, `ordini`, `ordini_carrello`, `ordini_prezzi_ultimi`, `ordini_richieste`
- Funzioni: `ordine_annulla()`, `ordine_invia()`, `ordini_carrello_aggiungi()`, `ordini_carrello_quantita()`, `richiesta_stato()`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`

### s14/scorte · Scorte minime
- Si apre con `caricaScorte()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `fornitori_scheda`, `nomi_nostri`, `scorte_minime`
- Funzioni: `scorta_salva()`


## HACCP e Lotti: registri e controlli

### s15/allergeni · Libro allergeni
- Si apre con `caricaAllergeni()` in `src/js/07-libro-allergeni.js`
- Legge: `allergeni`, `menu_prodotti_elenco`, `ricette_ingredienti`

### s15/haccp · HACCP
- Si apre con `caricaHaccp()` in `src/js/12-haccp.js`
- Legge: `haccp_anomalie`, `haccp_punti`, `haccp_registrazioni`, `haccp_registri`
- Funzioni: `haccp_anomalia_azione()`, `haccp_archivia()`, `haccp_punto_salva()`, `haccp_registra()`, `haccp_rettifica()`

### s15/archivio · Lotti e archivio
- Si apre con `caricaArchivio()` in `src/js/06-lotti-e-archivio.js`
- Legge: `fatture_elenco`, `produzioni`, `produzioni_origini`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`

### s15/smaltimenti · Smaltimenti
- Si apre con `caricaSmaltimenti()` in `src/js/25-smaltimenti.js`
- Legge: `magazzino_lotti`, `smaltimenti`
- Funzioni: `smaltimento_annulla()`, `smaltimento_registra()`

### s15/etichette · Etichette
- Si apre con `caricaEtichette()` in `src/js/08-etichette-dei-lotti-prodotti.js`
- Legge: `allergeni`, `etichette_stampe`, `prodotti`, `produzioni`, `produzioni_origini`, `produzioni_schede`, `ricette_ingredienti`
- Anche via altre pagine: `etichetta_registra()`


## HACCP e Lotti: impostazioni

### s16/impostazioni-haccp · Impostazioni HACCP
- Si apre con `caricaImpHaccp()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `lotti_haccp_stato`


## Home operativa dei reparti: tablet

### s17/home-reparti · Home reparti
- Si apre con `caricaHomeReparti()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `lotti_haccp_stato`
- Anche via altre pagine: `fatture`, `fatture_iva`, `fatture_righe`, `riscossione_rata_candidati()`


## Menu

### s18/prodotti · Catalogo
- Si apre con `caricaProdotti()` in `src/js/67-menu-prodotti.js`
- Legge: `allergeni`, `menu_categorie`, `menu_prodotti_elenco`, `ricette_elenco`
- Funzioni: `menu_importati_qromo()`

### s18/carta · Carta e QR
- Si apre con `caricaCartaQr()` in `src/js/51-menu-carta-dei-clienti-e-qr.js`
- Legge: `menu_prodotti_elenco`
- Funzioni: `carta_pubblica()`
- Anche via altre pagine: `menu_importati_qromo()`

### s18/ordini-locale · Ordini del locale
- Si apre con `caricaOrdiniLocale()` in `src/js/37-hr-assunzione-e-contratti.js`
- Legge: `menu_ordini`, `menu_ordini_righe`, `menu_sale`, `menu_vetrina`
- Funzioni: `ordine_crea()`, `ordine_pagamento()`, `ordine_stato()`
- Anche via altre pagine: `corrispettivi`, `incassi_date_storico`, `incassi_operativi`, `incassi_riscontri`, `movimenti_banca`, `incasso_collega()`, `incasso_menu_data()`, `incasso_scollega()`


## Colazioni B&B: area del titolare

### s19/strutture · Strutture
- Si apre con `caricaBbStrutture()` in `src/js/41-b-b-strutture-borsellino-ricariche-e-r.js`
- Legge: `bb_borsellino`, `bb_ricariche`, `bb_rimborsi`, `bb_strutture`, `sumup_ricariche_da_assegnare`
- Funzioni: `bb_struttura_invito()`, `bb_struttura_rinomina()`
- Anche via altre pagine: `corrispettivi`, `incassi_date_storico`, `incassi_operativi`, `incassi_riscontri`, `movimenti_banca`, `riscossione_rate_stato`, `bb_struttura_aggiorna_anagrafica()`, `bb_struttura_fiscali()`, `incasso_collega()`, `incasso_menu_data()`, `incasso_scollega()`

### s19/camere · Camere
- Si apre con `caricaBbCamere()` in `src/js/45-b-b-camere.js`
- Legge: `bb_camere`, `bb_strutture`
- Funzioni: `bb_camera_attiva()`

### s19/offerte · Offerte
- Si apre con `caricaBbOfferte()` in `src/js/42-b-b-offerte-colazione-collegate-al-men.js`
- Legge: `bb_offerte_prodotti`, `impostazioni_leggibili`, `menu_prodotti_elenco`
- Funzioni: `bb_offerta_imposta()`

### s19/ordini-del-giorno · Ordini del giorno
- Si apre con `caricaBbOrdini()` in `src/js/46-b-b-ordini-del-giorno.js`
- Legge: `bb_asporto`, `bb_voucher`
- Funzioni: `bb_tit_asporto_annulla()`, `bb_tit_voucher_annulla()`

### s19/ricariche · Ricariche
- Si apre con `caricaBbRicariche()` in `src/js/43-b-b-ricariche-e-rimborsi-da-seguire.js`
- Legge: `bb_ricariche`, `bb_rimborsi`

### s19/incassi · Incassi
- Si apre con `caricaBbIncassi()` in `src/js/47-b-b-incassi-e-consumi-per-mese.js`
- Legge: `bb_borsellino`, `bb_riepilogo_mensile`

### s19/banco · Banco
- Si apre con `caricaBbBanco()` in `src/js/55-banco.js`
- Legge: `bb_voucher`

### s19/impostazioni-bb · Impostazioni
- Si apre con `caricaBbImpost()` in `src/js/48-b-b-impostazioni-del-servizio.js`
- Legge: `impostazioni_leggibili`
- Funzioni: `bb_impostazione_salva()`


## Colazioni B&B: area dell'albergatore

### s20/area-albergatore · Area dell'albergatore
- Si apre con `caricaBbAlb()` in `src/js/49-b-b-area-dell-albergatore-vista-dal-ti.js`
- Legge: `bb_asporto`, `bb_borsellino`, `bb_notifiche`, `bb_voucher`
- Funzioni: `bb_tit_telefoni()`, `bb_tit_telefoni_scollega()`
- Anche via altre pagine: `bb_struttura_invito()`


## Colazioni B&B: pagine pubbliche e dell'ospite

### s21/pagine-ospite · Pagine dell'ospite
- Si apre con `caricaBbOspite()` in `src/js/50-b-b-pagine-pubbliche-e-dell-ospite.js`
- Legge: `bb_voucher`, `impostazioni_leggibili`
- Funzioni: `bb_impostazione_salva()`


## Come collegare queste pagine al database (viste vive, sempre aggiornate)

Il database calcola da solo le relazioni; non si copiano a mano in nessun file. Dopo aver caricato la mappa (Sistema > Mappa > «Aggiorna la mappa dal codice») si interroga così:

- `select * from mappa_tabelle where stato_pagine = 'nessuna pagina la mostra'` → tabelle che nessuna pagina mostra
- `select * from mappa_tabelle where stato_collegamenti = 'nessun collegamento'` → tabelle senza nessun legame con altre
- `select * from mappa_tabella_pagine where tabella = 'fatture'` → quali pagine arrivano a una tabella e per che strada (diretta, vista, funzione)
- `select * from mappa_collegamenti where da_tabella = 'fatture' or a_tabella = 'fatture'` → chiavi esterne di una tabella
- `select * from mappa_viste_dipendenze where vista = 'fatture_da_pagare'` → da cosa dipende una vista
- `select * from mappa_funzioni_oggetti where funzione = 'fattura_emessa_corrispettivi'` → tabelle citate nel corpo di una funzione
- `select * from mappa_pagine_oggetti_elenco where pagina = 's3/previsione'` → cosa usa una pagina

Limiti: una funzione che ne chiama un'altra non è seguita; i nomi di tabella in variabile (`dinamico`) non si leggono dal codice.
