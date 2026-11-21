# Controllo delle pagine con numeri veri (21/11/2026)

Fatto il 21/11/2026 sul sito in produzione (`public/index.html` alle 20:16 del 21/11/2026: 1.024.236 byte, uguale al file pubblicato su Render; il file viene aggiornato da altre sessioni mentre si lavora, quindi i totali valgono per questo istante) e sul database Supabase `qswbzkfyphpzivjogthe`. Solo letture: nessuna scrittura, nessun commit, nessuna pagina modificata.

## 1. Riepilogo

**Schede del menu: 127** (22 sezioni). Di queste 125 hanno una pagina costruita e 2 sono segnaposto. Le schede costruite aprono **108 pannelli diversi** (alcune schede aprono lo stesso pannello: Bonifici e Distinta bonifici, PagoPA nelle sezioni 3 e 5, Ordini/Richieste/Confronto prezzi, Fascicoli e Costi noleggio, le 13 schede del Pannello HR). In più ci sono **8 pagine pubbliche** (`albergatore`, `banco`, `carta`, `cookie`, `magazzino`, `ospite`, `portale`, `privacy`).

### Esito sulle schede del menu

**105 funzionanti su 127, 13 vuote, 4 non funzionanti, 3 parziali, 2 segnaposto.** (Somma: 127.)

Contati per pannello distinto (108): 88 funzionanti, 13 vuote, 4 non funzionanti, 3 parziali.

### Esito sulle pagine pubbliche

**8 funzionanti su 8** (0 non funzionanti). Nessuna è stata provata con un accesso vero (PIN, QR): vedi sezione 5.

### Totale generale

**113 funzionanti su 135 pagine** (127 schede del menu + 8 pagine pubbliche); **4 non funzionanti**, **3 parziali**, **13 vuote**, **2 segnaposto**.

### Che cosa vuol dire ogni esito

- **FUNZIONANTE**: tutte le fonti esistono, l'utente ammesso può leggerle e almeno una dà righe vere.
- **VUOTA**: le fonti si leggono ma i dati propri della pagina sono a 0 righe. Per ognuna dico se è normale o un'anomalia (sezione 6).
- **NON FUNZIONANTE**: una fonte manca o non si può leggere e la pagina si ferma con «Lettura non riuscita».
- **PARZIALE**: la pagina si apre ma una sua scheda interna o una parte non si legge.
- **SEGNAPOSTO**: scheda `vuota`, solo testo.

### I numeri della verifica

- **241 tabelle e viste** lette dal codice delle pagine: **235 esistono, leggibili dall'utente ammesso e con le colonne giuste; 6 non sono leggibili** (vedi sezione 3). Righe contate come utente ammesso (con le regole di sicurezza vere), non come amministratore.
- **127 funzioni del database** chiamate dal gestionale: **tutte esistono e l'utente ammesso può eseguirle**. 12 sono di sola lettura e sono state provate (11 danno risposta; `produzione_anteprima` ha risposto con un errore di regola, «la ricetta non ha il peso del pezzo»); le altre 115 scrivono e **non sono state provate**.
- **631 + 58 colonne** scritte esplicitamente nelle richieste (`select`, filtri, ordinamenti) sono state confrontate con le colonne vere: **0 colonne mancanti**. Anche le 9 relazioni incorporate (per esempio `ordini` → `ordini_righe`) hanno la chiave esterna e le colonne giuste.
- **36 funzioni del server** (Edge Functions) sono pubblicate e attive; le **12** chiamate dalle pagine esistono tutte. 47 lavori pianificati: 28 attivi (0 falliti nelle ultime 24 ore, 3 mensili non ancora partiti), 19 spenti.
- **8 pagine pubbliche** in produzione: tutte rispondono HTTP 200 e si aprono senza errori a 390 e 1280 px (con dati finti). Provate dal vivo `carta_pubblica` (30 categorie, 348 prodotti) e `bb_ospite_apri` come utente anonimo.
- **Prova con dati finti, su tutte le schede**: nessun errore JavaScript né pannello mancante (vedi sezione 7).

### Le sei cose da riparare

Nessuna pagina è rotta da un oggetto mancante. Le 4 pagine che non si aprono e le 3 che si aprono a metà hanno **la stessa famiglia di causa: un permesso di lettura che l'utente ammesso non ha**.

| Oggetto | Cosa succede | Pagine colpite |
|---|---|---|
| tabella `utenti_ammessi` | `select` tolto all'utente `authenticated` (migrazione `0004`) | Utenti e accessi |
| tabella `impostazioni` | stesso motivo; contiene anche chiavi riservate, non va riaperta per intero | B&B Impostazioni, B&B Offerte, B&B Pagine dell'ospite, Posta da leggere (parziale) |
| vista `accessi_pin_errori_giorno` | legge `magazzino_pin_errori`, senza `select` | Utenti e accessi |
| viste `permessi_mensili_elenco`, `ferie_permessi_saldi` | leggono `dipendenti`, senza `select` | Foglio presenze (schede Permessi e Saldi) |
| vista `bonifici_dipendenti_da_associare` | legge `dipendenti`, senza `select` | Fascicolo paghe (scheda Bonifici da chiarire) |

Nota di metodo: le colonne e gli oggetti sono stati confrontati con il database vero. Le prove con dati finti fatte nei giorni scorsi (`DEBUG_21_11_2026.md`, le 123 rotte) non potevano trovare questi sei casi, perché non toccavano i permessi. Questo controllo li trova perché ripete ogni lettura **come utente ammesso**.

## 2. Tabella di tutte le pagine

Righe = numero vero nel database, contato come utente ammesso. Una funzione «di scrittura non provata» non è stata eseguita per non toccare i dati. Il gruppo è la sezione del menu (`#/sN/scheda`).

### 2.1 Schede del menu

| N. | Gruppo | Scheda | Indirizzo | Esito | Fonti (righe vere) | Note |
|---:|---|---|---|---|---|---|
| 1 | s1 Pagine iniziali | Le stanze | `#/s1/stanze` | funzionante | banca_proposte_collegamento 0; dipendenti_elenco 55; fatture_da_pagare 80; fatture_pagamento_controllo 1.172; lavagna_magazzino 0; ordini_carrello 0 | Cruscotto di ingresso. Banca da collegare, lavagna e carrello a 0: normale oggi. |
| 2 | s1 Pagine iniziali | Da fare | `#/s1/dafare` | funzionante | banco_giornata_elenco 0; carte_personali_riepilogo 1; controllo_mattina 36; dipendenti_elenco 55; fatture_da_pagare 80; lavagna_magazzino 0; magazzino_articoli 322; ordini_carrello 0; schede_tecniche_mancanti 222 | Elenco «da fare» dalle viste di controllo. Banco giornata, lavagna e carrello a 0. |
| 3 | s1 Pagine iniziali | Dashboard | `#/s1/dashboard` | funzionante | rpc dashboard_riepilogo (letta, provata: ok) | Funzione di sola lettura provata: risponde (documenti 31.754, 5 allarmi). |
| 4 | s1 Pagine iniziali | Alert | `#/s1/alert` | funzionante | rpc alert_riepilogo (letta, provata: ok) | Funzione provata: 5 allarmi (14 registrazioni con fattura non letta, 36 fatture da collegare, 14 avvisi aperti, 77 documenti da guardare, 6.251 scartati). |
| 5 | s1 Pagine iniziali | Inserisci | `#/s1/inserisci` | funzionante | prima_nota 1.248; 1 funzioni di scrittura non provate (prima_nota_annulla_manuale) | Modulo di registrazione manuale: la scrittura (`prima_nota_inserisci`) non è stata provata. |
| 6 | s1 Pagine iniziali | Importa | `#/s1/importa` | funzionante | nessuna lettura propria | Modulo di caricamento XML/ZIP: nessuna lettura propria. Usa la funzione edge `fatture-carica` (esiste, attiva). Caricamento non provato. |
| 7 | s2 Fatture e documenti | Fatture | `#/s2/fatture` | funzionante | fatture_elenco 6.933; fatture_iva 9.381; fatture_mesi 96; fatture_righe 41.122; fatture_scadenze 6.219; fornitori_scheda 490 | Archivio fatture: 6.933 (copia locale). Scarico XML con la funzione edge `fattura-xml` (esiste, attiva). |
| 8 | s2 Fatture e documenti | Fatture estere | `#/s2/estere` | funzionante | fatture_estere_elenco 32 | 32 fatture estere. |
| 9 | s2 Fatture e documenti | Fatture emesse | `#/s2/emesse` | funzionante | fatture_emesse 68 | 68 fatture emesse (2021-2026). |
| 10 | s2 Fatture e documenti | Righe acquisti | `#/s2/righeacquisti` | funzionante | fatture_righe 41.122 | 41.122 righe di fattura. |
| 11 | s2 Fatture e documenti | Corrispettivi | `#/s2/corrispettivi` | funzionante | corrispettivi 1.347; corrispettivi_elenco 1.347; corrispettivi_giorni_senza 3; corrispettivi_iva 6.735 | 1.347 corrispettivi. |
| 12 | s2 Fatture e documenti | Fornitori | `#/s2/fornitori` | funzionante | fornitori_scheda 490; 2 funzioni di scrittura non provate (fornitore_esclusioni_salva, fornitore_salva) | 490 fornitori in scheda; 2 funzioni di scrittura non provate. |
| 13 | s2 Fatture e documenti | Listini fornitori | `#/s2/listini` | funzionante | listini_elenco 999; nomi_nostri 285 | 999 righe di listino, 285 nomi nostri. |
| 14 | s2 Fatture e documenti | Archivio | `#/s2/archivio` | funzionante | archivio_anni 23; archivio_elenco 31.751; archivio_tipi 83; rpc archivio_cerca_testo (letta, provata: ok) | 31.751 documenti; ricerca nel testo provata (300 risultati per «fattura»). |
| 15 | s2 Fatture e documenti | Atti amministrativi | `#/s2/atti` | funzionante | avvisi 19 | Legge `avvisi` (19). |
| 16 | s2 Fatture e documenti | Scheda protocollo | `#/s2/protocollo` | funzionante | documenti 31.751 | Legge `documenti` (31.751). |
| 17 | s2 Fatture e documenti | Posta in arrivo | `#/s2/posta` | funzionante | mittenti_attendibili 19; rpc posta_stato (letta, provata: ok) | 19 mittenti attendibili; stato della lettura posta provato: fase «storico», 1.048 messaggi letti, 139 da leggere. |
| 18 | s2 Fatture e documenti | Posta da leggere | `#/s2/posta-parole` | **PARZIALE** | **impostazioni: NON LEGGIBILE** (come proprietario 44 righe); posta_allegati 2.966; posta_da_leggere 1.982; posta_mittenti_scartati 12; posta_regole 138 | Funziona per messaggi e allegati; le impostazioni (`impostazioni`) non si leggono: vedi checklist P3. |
| 19 | s3 Cassa, banca e pagamenti | Prima nota | `#/s3/registrazioni` | funzionante | prima_nota 1.248; prima_nota_cassa_libro 1.020; prima_nota_scarti 196; 1 funzioni di scrittura non provate (banco_chiusura_registra) | 1.248 righe di prima nota, 1.020 nel libro cassa, 196 scarti. |
| 20 | s3 Cassa, banca e pagamenti | Verifica prima nota | `#/s3/verificapn` | funzionante | prima_nota 1.248 | Legge `prima_nota` (1.248). |
| 21 | s3 Cassa, banca e pagamenti | Conti | `#/s3/conti` | funzionante | conti_riepilogo 4 | 4 conti. |
| 22 | s3 Cassa, banca e pagamenti | Da collegare | `#/s3/collegare` | funzionante | banca_proposte_collegamento 0; fatture_da_collegare_dettaglio 46; fatture_pagamento_controllo 1.172; 1 funzioni di scrittura non provate (banca_collega_paypal) | 46 fatture da collegare; 0 proposte di collegamento (normale: le proposte nascono solo con candidato unico). |
| 23 | s3 Cassa, banca e pagamenti | Riconciliazione banca | `#/s3/riconc` | funzionante | banca_movimenti_spiegati 2.032 | 2.032 movimenti spiegati. |
| 24 | s3 Cassa, banca e pagamenti | Cassa | `#/s3/cassa` | funzionante | cassa_riporti 1; cassa_saldo_giornaliero 325; corrispettivi_mesi 46 | 325 giorni di saldo, 1 riporto. |
| 25 | s3 Cassa, banca e pagamenti | Coerenza POS | `#/s3/coerenza` | funzionante | coerenza_pos_giornaliera 1.742; pos_crediti_sumup 102 | 1.742 giorni di confronto POS. Errore di logica già segnalato in `00_INDICE_E_MANCANZE.md` (voce 4.1.4), non un guasto di lettura. |
| 26 | s3 Cassa, banca e pagamenti | Assegni | `#/s3/assegni` | funzionante | assegni_banca 567; assegni_da_confermare 14; assegni_non_transitati 0; assegni_numeri_mancanti 68; banca_proposte_collegamento 0; fornitori_anagrafica 502; report_fatture_2026 1.152; 4 funzioni di scrittura non provate (assegno_compila, assegno_conferma, banca_collega, banca_scollega) | 567 assegni; 14 da confermare; 68 numeri mancanti; 0 non transitati. |
| 27 | s3 Cassa, banca e pagamenti | Carnet | `#/s3/carnet` | funzionante | assegni 567; assegni_carnet_riepilogo 0; assegni_registro 567; assegni_salti 0; assegni_serie_rilevate 38; conti 4; 3 funzioni di scrittura non provate (assegni_carnet_crea, assegni_carnet_foto, assegni_carnet_stato) | 0 carnet registrati ma 38 serie rilevate: i carnet non sono ancora stati creati a mano. |
| 28 | s3 Cassa, banca e pagamenti | Registro assegni | `#/s3/registro-assegni` | funzionante | assegni_carnet_riepilogo 0; assegni_prima_nota_provvisoria 0; assegni_registro 567; conti 4 | 567 assegni nel registro. |
| 29 | s3 Cassa, banca e pagamenti | Da pagare | `#/s3/pagare` | funzionante | fatture_da_pagare 80 | 80 fatture da pagare. |
| 30 | s3 Cassa, banca e pagamenti | Carte personali | `#/s3/cartepers` | funzionante | carte_personali_elenco 1; carte_personali_riepilogo 1; carte_personali_rimborsi_cassa 1; fatture 6.933; 3 funzioni di scrittura non provate (carta_personale_registra, carte_personali_abbina_rimborsi, rimborso_carte_personali_registra) | 1 carta personale, 1 rimborso: poche righe vere. |
| 31 | s3 Cassa, banca e pagamenti | Estratti | `#/s3/estratti-tutti` | funzionante | estratti_documenti 375; rpc paypal_estratto_documento (letta, provata: ok) | 375 estratti (PDF) per società e mese; funzione estratto PayPal provata. |
| 32 | s3 Cassa, banca e pagamenti | Pacchetto commercialista | `#/s3/pacchetto` | funzionante | assegni_registro 567; estratti_documenti 375; f24_elenco 973; fatture_estere_elenco 32; pacchetto_bonifici_emessi 1.562; prima_nota_cassa_libro 1.020; ritenute_fatture 42; ritenute_mese 23 | Pacchetto mensile per il commercialista: legge 8 fonti. |
| 33 | s3 Cassa, banca e pagamenti | Riconciliazione: stipendi | `#/s3/riconc-stipendi` | funzionante | paghe_cedolini 1.618; paghe_pagamenti 1.291 | 1.618 cedolini e 1.291 pagamenti. |
| 34 | s3 Cassa, banca e pagamenti | Riconciliazione: documenti | `#/s3/riconc-documenti` | funzionante | attese_documentali_elenco 187; bonifici_elenco 2.325; collegamenti_riepilogo 35 | 187 attese documentali, 2.325 bonifici. |
| 35 | s3 Cassa, banca e pagamenti | Bonifici | `#/s3/bonifici` | funzionante | bonifici_elenco 2.325; elenco_bonifici_titolare 464 | 2.325 bonifici, 464 elenchi del titolare. Le due schede (Bonifici e Distinta bonifici) aprono lo stesso pannello. |
| 36 | s3 Cassa, banca e pagamenti | Distinta bonifici | `#/s3/distinta-bonifici` | funzionante | bonifici_elenco 2.325; elenco_bonifici_titolare 464 | 2.325 bonifici, 464 elenchi del titolare. Le due schede (Bonifici e Distinta bonifici) aprono lo stesso pannello. |
| 37 | s3 Cassa, banca e pagamenti | PagoPA | `#/s3/pagopa` | funzionante | pagopa_pagamenti_elenco 83 | 83 pagamenti PagoPA. Le due schede (sezioni 3 e 5) aprono lo stesso pannello. |
| 38 | s3 Cassa, banca e pagamenti | PayPal | `#/s3/paypal` | funzionante | paypal_elenco 414 | 414 transazioni PayPal. |
| 39 | s3 Cassa, banca e pagamenti | Regole banca | `#/s3/regole-banca` | funzionante | banca_movimenti_spiegati 2.032; banca_regole 0 | 0 regole salvate: nessuna regola banca è ancora stata creata. |
| 40 | s4 Contabilità e prospetti | Bilancio | `#/s4/bilancio` | funzionante | bilanci_4sezioni_elenco 8; bilancio_conti 1.921 | 8 bilanci a 4 sezioni, 1.921 conti. |
| 41 | s4 Contabilità e prospetti | Piano dei conti | `#/s4/piano-dei-conti` | funzionante | piano_dei_conti_elenco 655 | 655 conti. |
| 42 | s4 Contabilità e prospetti | Finanziaria | `#/s4/finanziaria` | funzionante | rpc finanziaria_riepilogo (letta, provata: ok) | Funzione provata: saldi per registro. Valori: banca entrate 1.335 € contro uscite 305.456 €; cassa entrate 129 € contro uscite 105.888 €: sembrano incompleti (entrate mancanti in prima nota): da guardare. |
| 43 | s4 Contabilità e prospetti | Controllo mensile | `#/s4/controllomese` | funzionante | controllo_mensile_giorni 275; controllo_mensile_mesi 10; prima_nota_cassa_libro 1.020 | Pagina rifatta (migrazione 0592): 10 mesi e 275 giorni. Nel database mancano i corrispettivi di febbraio 2026 (i mesi presenti sono gennaio e da marzo a novembre): da verificare. Esito «intervento» per tutti i mesi sul registratore. |
| 44 | s4 Contabilità e prospetti | Dividendi ai soci | `#/s4/dividendi` | funzionante | finanziamenti_soci 21; movimenti_soci 50 | 21 finanziamenti, 50 movimenti soci. |
| 45 | s4 Contabilità e prospetti | Analitiche | `#/s4/analitiche` | funzionante | analitiche_articoli 851; analitiche_mesi 86; analitiche_prezzi 314; banco_vendite_elenco 0; smaltimenti 0 | 851 articoli, 86 mesi. Banco e smaltimenti a 0. |
| 46 | s4 Contabilità e prospetti | Previsioni | `#/s4/previsioni` | segnaposto | nessuna (solo testo «da costruire») | Scheda `vuota`: titolo, cosa conterrà, fonte, stato. Nel menu è nascosta se la sezione ha altre schede costruite (Previsioni); la sezione 7 la mostra perché è l'unica. |
| 47 | s4 Contabilità e prospetti | Mutui e finanziamenti | `#/s4/beni` | funzionante | mutui_addebiti_banca 157; mutui_documenti_elenco 145; mutui_elenco 4; mutui_rate_elenco 144; mutui_rendiconti 11 | 4 mutui, 144 rate, 157 addebiti. |
| 48 | s5 Tributi e cartelle | Tributi | `#/s5/tributi` | funzionante | cartelle_righe_tributi 512; codici_tributo 136; tributi_dovuto_versato 1.672; tributi_fascicolo 1.672 | 1.672 righe dovuto/versato. |
| 49 | s5 Tributi e cartelle | Avvisi e cartelle | `#/s5/avvisi` | funzionante | atti_riscossione 18; riscossione_elenco 392; tributi_locali_elenco 229 | 392 letture di riscossione, 229 tributi locali. |
| 50 | s5 Tributi e cartelle | PagoPA | `#/s5/pagopa` | funzionante | pagopa_pagamenti_elenco 83 | 83 pagamenti PagoPA. Le due schede (sezioni 3 e 5) aprono lo stesso pannello. |
| 51 | s6 Altre pagine fiscali | F24 | `#/s6/f24` | funzionante | f24_elenco 973; f24_righe 3.777 | 973 F24, 3.777 righe. |
| 52 | s6 Altre pagine fiscali | 770 e dichiarazioni | `#/s6/770` | funzionante | dichiarazioni_770_elenco 24 | 24 dichiarazioni. |
| 53 | s6 Altre pagine fiscali | IVA | `#/s6/iva` | funzionante | iva_credito_catena 11; iva_liquidazioni_versamenti 114; lipe_periodi 111 | 111 periodi LIPE, 114 versamenti. |
| 54 | s6 Altre pagine fiscali | INPS | `#/s6/inps` | funzionante | inps_comunicazioni_elenco 232; inps_dilazioni_elenco 7; inps_dilazioni_rate_stato 32; inps_f24_documenti_elenco 30; inps_f24_riepilogo_annuo 14 | 232 comunicazioni, 7 dilazioni. |
| 55 | s6 Altre pagine fiscali | Ritenute | `#/s6/ritenute` | funzionante | ritenute_fatture 42; ritenute_mese 23 | 23 mesi, 42 fatture. |
| 56 | s6 Altre pagine fiscali | Calendario e scadenze | `#/s6/calendario` | funzionante | calendario_scadenze 50 | 50 scadenze. |
| 57 | s7 Vecchie voci fiscali | Vecchie voci fiscali | `#/s7/vecchie-voci-fiscali` | segnaposto | nessuna (solo testo «da costruire») | Scheda `vuota`: titolo, cosa conterrà, fonte, stato. Nel menu è nascosta se la sezione ha altre schede costruite (Previsioni); la sezione 7 la mostra perché è l'unica. |
| 58 | s8 Noleggi e veicoli | Fascicoli noleggio | `#/s8/fascicoli-noleggio` | funzionante | noleggi_contratti 10; noleggi_costi_verificati 36; noleggi_fatture_targa 18; noleggi_offerte 6; noleggi_pagamenti 4; noleggi_riconciliazione_targa 10; noleggi_veicoli_documenti_elenco 220; noleggi_veicoli_elenco 12 | 12 veicoli, 10 contratti, 36 costi verificati. Due schede (Fascicoli e Costi) aprono lo stesso pannello. |
| 59 | s8 Noleggi e veicoli | Auto e conducenti | `#/s8/auto-e-conducenti` | funzionante | veicoli_conducenti_elenco 13 | 13 abbinamenti auto-conducente. |
| 60 | s8 Noleggi e veicoli | Verbali dei noleggi | `#/s8/verbali-dei-noleggi` | funzionante | verbali_altri 68; verbali_conducente 66; verbali_elenco 66; verbali_senza_pagamento 29 | 66 verbali, 29 senza pagamento. |
| 61 | s8 Noleggi e veicoli | Costi dei noleggi | `#/s8/costi-dei-noleggi` | funzionante | noleggi_contratti 10; noleggi_costi_verificati 36; noleggi_fatture_targa 18; noleggi_offerte 6; noleggi_pagamenti 4; noleggi_riconciliazione_targa 10; noleggi_veicoli_documenti_elenco 220; noleggi_veicoli_elenco 12 | 12 veicoli, 10 contratti, 36 costi verificati. Due schede (Fascicoli e Costi) aprono lo stesso pannello. |
| 62 | s9 Controlli, consulente e assistenza | Controlli e consulente | `#/s9/controlli-e-consulente` | funzionante | controlli_coerenza 17; promemoria_titolare 109; richieste_documenti 66 | 17 controlli di coerenza, 109 promemoria al titolare, 66 richieste documenti. |
| 63 | s10 Impostazioni e integrazioni | Utenti e accessi | `#/s10/utenti` | **NON FUNZIONANTE** | accessi_pin_collaboratori 55; **accessi_pin_errori_giorno: NON LEGGIBILE** (come proprietario 1 righe); **utenti_ammessi: NON LEGGIBILE** (come proprietario 1 righe) | NON SI APRE: vedi checklist N1. |
| 64 | s10 Impostazioni e integrazioni | Collegamenti | `#/s10/collegamenti` | funzionante | rpc collegamenti_stato (letta, provata: ok) | Funzione provata: Drive 52.056 file; posta ogni 5 minuti; PayPal fino al 21/11/2026 17:11; SumUp aggiornato. |
| 65 | s10 Impostazioni e integrazioni | Sistema | `#/s10/sistema` | funzionante | sistema_database 1; sistema_letture 83; sistema_operazioni 47; sistema_stato_dati 8; sistema_tabelle 302 | 47 lavori pianificati (28 attivi, 19 spenti), 302 tabelle. |
| 66 | s10 Impostazioni e integrazioni | Da dove arrivano i dati | `#/s10/fonti-dati` | funzionante | fonti_dati 21; 1 funzioni di scrittura non provate (fonti_dati_stato) | Pagina nuova (migrazione 0591): 21 fonti, funzione di stato provata (42 lavori collegati, 6 spenti). |
| 67 | s10 Impostazioni e integrazioni | Mittenti email attendibili | `#/s10/mittenti` | funzionante | mittenti_attendibili 19 | 19 mittenti. |
| 68 | s11 Collaboratori e paghe: persone | Anagrafica | `#/s11/anagrafica` | funzionante | anagrafica_collaboratori 55; cedolini_elenco 648 | 55 collaboratori, 648 cedolini. |
| 69 | s11 Collaboratori e paghe: persone | Documenti personali | `#/s11/documenti-personali` | funzionante | anagrafica_collaboratori 55; documenti_personali 2.803; documenti_senza_persona 330 | 2.803 documenti personali, 330 senza persona (da assegnare). |
| 70 | s11 Collaboratori e paghe: persone | Assunzione e contratti | `#/s11/contratti` | funzionante | anagrafica_collaboratori 55; contratti_modelli 2; rapporti_dettaglio 55 | 55 rapporti, 2 modelli di contratto. |
| 71 | s11 Collaboratori e paghe: persone | Foglio presenze | `#/s11/presenze` | **PARZIALE** | anagrafica_collaboratori 55; **ferie_permessi_saldi: NON LEGGIBILE** (come proprietario 13 righe); **permessi_mensili_elenco: NON LEGGIBILE** (come proprietario 13 righe); presenze 0; presenze_codici 8; presenze_consulente_ultimo 9.326; presenze_invii 0; 1 funzioni di scrittura non provate (permessi_proponi) | Foglio e confronto con lo studio funzionano (9.326 giorni letti dallo studio); le schede Permessi e Saldi non si aprono: vedi checklist P1. `presenze` (il tuo foglio) = 0 righe: nessuna presenza ancora segnata a mano. |
| 72 | s11 Collaboratori e paghe: persone | Turni | `#/s11/turni` | **VUOTA** | anagrafica_collaboratori 55; presenze 0; turni 0; turni_tipi 0 | `turni` e `turni_tipi` a 0: nessun turno creato. Normale: anche nel vecchio erano a 0. |
| 73 | s11 Collaboratori e paghe: persone | Ferie e permessi | `#/s11/ferie` | **VUOTA** | anagrafica_collaboratori 55; presenze 0; richieste_assenza 0 | `richieste_assenza` a 0. Normale: nessuna richiesta ancora inserita. |
| 74 | s11 Collaboratori e paghe: persone | Timbrature | `#/s11/timbrature` | **VUOTA** | anagrafica_collaboratori 55; sedi 0; timbrature 0 | `timbrature` a 0 e `sedi` a 0: la sede (coordinate) non è stata impostata, quindi il portale non può timbrare entro la sede. |
| 75 | s11 Collaboratori e paghe: persone | Missioni | `#/s11/missioni` | **VUOTA** | anagrafica_collaboratori 55; missioni 0 | `missioni` a 0. Normale: sezione nuova. |
| 76 | s12 Collaboratori e paghe: retribuzioni | Fascicolo paghe | `#/s12/fascicolo-paghe` | **PARZIALE** | anagrafica_collaboratori 55; **bonifici_dipendenti_da_associare: NON LEGGIBILE** (come proprietario 0 righe); cedolini_pagamento_stato 1.618; pagamenti_cedolino_stato 1.258; paghe_cedolini 1.618; paghe_pagamenti 1.291; partitario_pagamenti_natura 1.291 | Funziona (1.618 cedolini, 1.291 pagamenti); la scheda «Bonifici da chiarire» non si legge: vedi checklist P2. |
| 77 | s12 Collaboratori e paghe: retribuzioni | Paghe (netti) | `#/s12/cedolini` | funzionante | cedolini_elenco 648; rapporto_eventi 114 | 648 cedolini, 114 eventi di rapporto. |
| 78 | s12 Collaboratori e paghe: retribuzioni | 13ª e 14ª | `#/s12/tredicesima` | funzionante | cedolini_voci_elenco 644 | 644 voci di cedolino. |
| 79 | s12 Collaboratori e paghe: retribuzioni | TFR | `#/s12/tfr` | funzionante | cedolini_voci_elenco 644 | 644 voci di cedolino. |
| 80 | s12 Collaboratori e paghe: retribuzioni | Calcola F24 | `#/s12/calcola-f24` | funzionante | calcola_f24_modelli 179; calcola_f24_stime 276; cedolini_voci_elenco 644 | 179 modelli, 276 stime. |
| 81 | s13 Portale collaboratori | Portale collaboratori | `#/s13/portale-collaboratori` | funzionante | anagrafica_collaboratori 55; richieste_assenza 0; sedi 0; timbrature 0 | 55 collaboratori; richieste, sedi e timbrature a 0. Il portale (portale.html) è pubblico: vedi pagine pubbliche. |
| 82 | s22 Collaboratori e paghe: archivio salari e controlli | Pannello di controllo | `#/s22/pannello-hr` | funzionante | anagrafica_collaboratori 55; bonifici_elenco 2.325; conti_riepilogo 4; documenti_senza_persona 330; missioni 0; movimenti_soci 50; paghe_cedolini 1.618; paghe_pagamenti 1.291; presenze_codici 8; presenze_consulente_ultimo 9.326; presenze_invii 0; recuperi_acconto_cedolino 47; richieste_assenza 0; sedi 0; turni_tipi 0 | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 83 | s22 Collaboratori e paghe: archivio salari e controlli | Diagnostica | `#/s22/diagnostica-hr` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 84 | s22 Collaboratori e paghe: archivio salari e controlli | Impostazioni | `#/s22/impostazioni-hr` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 85 | s22 Collaboratori e paghe: archivio salari e controlli | Riepilogo salari | `#/s22/riepilogo-salari` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 86 | s22 Collaboratori e paghe: archivio salari e controlli | Da controllare | `#/s22/da-controllare` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 87 | s22 Collaboratori e paghe: archivio salari e controlli | Documenti azienda | `#/s22/documenti-azienda` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 88 | s22 Collaboratori e paghe: archivio salari e controlli | Verifica estratti | `#/s22/verifica-estratti` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 89 | s22 Collaboratori e paghe: archivio salari e controlli | Rapporti finanziari | `#/s22/rapporti-finanziari` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 90 | s22 Collaboratori e paghe: archivio salari e controlli | Consulente | `#/s22/consulente` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 91 | s22 Collaboratori e paghe: archivio salari e controlli | Riconciliazione pagamenti | `#/s22/riconciliazione-pagamenti` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 92 | s22 Collaboratori e paghe: archivio salari e controlli | Prove bancarie | `#/s22/prove-bancarie` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 93 | s22 Collaboratori e paghe: archivio salari e controlli | Acquisizioni bancarie | `#/s22/acquisizioni-bancarie` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 94 | s22 Collaboratori e paghe: archivio salari e controlli | Riconciliazione estratti | `#/s22/riconciliazione-estratti` | funzionante | come «Pannello di controllo» (stesso pannello `hrcontrolli`) | Pannello unico con 13 viste (Pannello, Diagnostica, Impostazioni, Riepilogo salari…): 15 fonti, tutte leggibili. `missioni`, `presenze_invii`, `richieste_assenza`, `sedi`, `turni_tipi` a 0. |
| 95 | s14 HACCP e Lotti: produzione, scorte, acquisti | Fornitori e dizionario | `#/s14/associa` | funzionante | lotti_fornitori_elenco 491 | 491 fornitori letti per il magazzino; dizionario di 285 nomi nostri. |
| 96 | s14 HACCP e Lotti: produzione, scorte, acquisti | Magazzino | `#/s14/magazzino` | funzionante | magazzino_articoli 322; magazzino_movimenti 0; ordini_carrello 0 | 322 articoli, 740 lotti; `magazzino_movimenti` a 0 (nessun prelievo registrato). |
| 97 | s14 HACCP e Lotti: produzione, scorte, acquisti | Ricette | `#/s14/ricette` | funzionante | ricette 244; ricette_archivio_collegamenti 0; ricette_elenco 244; ricette_ingredienti_scheda 1.821; 1 funzioni di scrittura non provate (menu_da_ricetta) | 244 ricette, 1.821 ingredienti. |
| 98 | s14 HACCP e Lotti: produzione, scorte, acquisti | Archivio Dolce | `#/s14/archivio-dolce` | funzionante | ricette_archivio_collegamenti 0; ricette_elenco 244 | File `archivio_dolce.json` provato (217 ricette + 32 preparazioni base, prod. HTTP 200) + 244 ricette; 0 collegamenti ricetta-archivio. |
| 99 | s14 HACCP e Lotti: produzione, scorte, acquisti | Costi acquistati | `#/s14/costiacq` | funzionante | prodotti_acquistati_costi 42 | 42 prodotti acquistati con costo. |
| 100 | s14 HACCP e Lotti: produzione, scorte, acquisti | Produzione | `#/s14/produzione` | **VUOTA** | produzioni 0; ricette 244; 1 funzioni di scrittura non provate (produzione_annulla) | 244 ricette da produrre; `produzioni` = 0: nessuna produzione registrata. Funzione di anteprima: fallisce con «la ricetta non ha il peso del pezzo» (errore di regola, non guasto). |
| 101 | s14 HACCP e Lotti: produzione, scorte, acquisti | Ordini | `#/s14/ordini` | funzionante | fornitori_scheda 490; ordini 0; ordini_carrello 0; ordini_richieste 1 | Tre schede (Ordini, Richieste, Confronto prezzi) aprono lo stesso pannello. 490 fornitori, 4.119 prezzi ultimi; `ordini` e carrello a 0; 1 richiesta. |
| 102 | s14 HACCP e Lotti: produzione, scorte, acquisti | Lavagna magazzino | `#/s14/lavagna` | **VUOTA** | lavagna_magazzino 0; nomi_nostri 285; 1 funzioni di scrittura non provate (lavagna_annulla) | Lavagna a 0 (nessuna richiesta aperta). Normale. |
| 103 | s14 HACCP e Lotti: produzione, scorte, acquisti | Richieste da ordinare | `#/s14/richieste` | funzionante | fornitori_scheda 490; ordini 0; ordini_carrello 0; ordini_richieste 1 | Tre schede (Ordini, Richieste, Confronto prezzi) aprono lo stesso pannello. 490 fornitori, 4.119 prezzi ultimi; `ordini` e carrello a 0; 1 richiesta. |
| 104 | s14 HACCP e Lotti: produzione, scorte, acquisti | Cataloghi fornitori | `#/s14/cataloghi` | funzionante | cataloghi_fornitori_riepilogo 490 | 490 cataloghi fornitore (10.944 articoli). |
| 105 | s14 HACCP e Lotti: produzione, scorte, acquisti | Confronto prezzi | `#/s14/comparatore` | funzionante | fornitori_scheda 490; ordini 0; ordini_carrello 0; ordini_richieste 1 | Tre schede (Ordini, Richieste, Confronto prezzi) aprono lo stesso pannello. 490 fornitori, 4.119 prezzi ultimi; `ordini` e carrello a 0; 1 richiesta. |
| 106 | s14 HACCP e Lotti: produzione, scorte, acquisti | Scorte minime | `#/s14/scorte` | **VUOTA** | fornitori_scheda 490; nomi_nostri 285; scorte_minime 0; 1 funzioni di scrittura non provate (scorta_salva) | `scorte_minime` a 0: nessuna scorta minima impostata. |
| 107 | s15 HACCP e Lotti: registri e controlli | Libro allergeni | `#/s15/allergeni` | funzionante | allergeni 14; menu_prodotti_elenco 622; ricette_ingredienti 1.821 | 14 allergeni, 622 prodotti, 1.821 ingredienti. |
| 108 | s15 HACCP e Lotti: registri e controlli | HACCP | `#/s15/haccp` | **VUOTA** | haccp_anomalie 0; haccp_punti 0; haccp_registrazioni 0; haccp_registri 14; 5 funzioni di scrittura non provate (haccp_anomalia_azione, haccp_archivia, haccp_punto_salva, haccp_registra…) | 14 registri definiti ma 0 punti di controllo, 0 registrazioni, 0 anomalie: **anomalia** (senza punti non si può registrare nulla). |
| 109 | s15 HACCP e Lotti: registri e controlli | Lotti e archivio | `#/s15/archivio` | **VUOTA** | produzioni 0; produzioni_origini 0 | Lotti e archivio: `produzioni` e origini a 0 (nessuna produzione, quindi nessun lotto prodotto). |
| 110 | s15 HACCP e Lotti: registri e controlli | Smaltimenti | `#/s15/smaltimenti` | **VUOTA** | smaltimenti 0 | `smaltimenti` a 0. Normale. |
| 111 | s15 HACCP e Lotti: registri e controlli | Etichette | `#/s15/etichette` | funzionante | allergeni 14; etichette_stampe 0; prodotti 622; produzioni 0; produzioni_origini 0; produzioni_schede 0; ricette_ingredienti 1.821; 1 funzioni di scrittura non provate (etichetta_registra) | 622 prodotti, 14 allergeni; nessuna stampa registrata (0). |
| 112 | s16 HACCP e Lotti: impostazioni | Impostazioni HACCP | `#/s16/impostazioni-haccp` | funzionante | lotti_haccp_stato 12 | 12 righe di stato HACCP. |
| 113 | s17 Home operativa dei reparti: tablet | Home reparti | `#/s17/home-reparti` | funzionante | lotti_haccp_stato 12 | 12 righe di stato HACCP. |
| 114 | s18 Menu digitale: carta e servizio | Vetrina Menu | `#/s18/vetrina` | funzionante | menu_vetrina 622 | 622 prodotti in vetrina. |
| 115 | s18 Menu digitale: carta e servizio | Prodotti | `#/s18/prodotti` | funzionante | allergeni 14; menu_categorie 31; menu_prodotti_elenco 622 | 622 prodotti, 31 categorie. |
| 116 | s18 Menu digitale: carta e servizio | Carta e QR | `#/s18/carta` | funzionante | menu_prodotti_elenco 622; rpc carta_pubblica (letta, provata: ok) | 622 prodotti; funzione `carta_pubblica` provata (30 categorie, 348 prodotti). |
| 117 | s18 Menu digitale: carta e servizio | Ordini del locale | `#/s18/ordini-locale` | funzionante | menu_ordini 1; menu_ordini_righe 3; menu_sale 0; menu_vetrina 622; 2 funzioni di scrittura non provate (ordine_crea, ordine_pagamento) | 1 ordine, 3 righe; `menu_sale` a 0 (nessuna sala creata). |
| 118 | s19 Colazioni B&B: area del titolare | Strutture | `#/s19/strutture` | funzionante | bb_borsellino 3; bb_ricariche 12; bb_rimborsi 0; bb_strutture 3; sumup_ricariche_da_assegnare 2 | 3 strutture, 12 ricariche, 2 ricariche SumUp da assegnare. |
| 119 | s19 Colazioni B&B: area del titolare | Camere | `#/s19/camere` | **VUOTA** | bb_camere 0; bb_strutture 3; 1 funzioni di scrittura non provate (bb_camera_attiva) | `bb_camere` a 0: nessuna camera inserita. |
| 120 | s19 Colazioni B&B: area del titolare | Offerte | `#/s19/offerte` | **NON FUNZIONANTE** | bb_offerte_prodotti 0; **impostazioni: NON LEGGIBILE** (come proprietario 44 righe); menu_prodotti_elenco 622; 1 funzioni di scrittura non provate (bb_offerta_imposta) | NON SI APRE: vedi checklist N3. |
| 121 | s19 Colazioni B&B: area del titolare | Ordini del giorno | `#/s19/ordini-del-giorno` | **VUOTA** | bb_asporto 0; bb_voucher 0; 2 funzioni di scrittura non provate (bb_tit_asporto_annulla, bb_tit_voucher_annulla) | `bb_asporto` e `bb_voucher` a 0. Normale: nessun ordine asporto né QR emesso. |
| 122 | s19 Colazioni B&B: area del titolare | Ricariche | `#/s19/ricariche` | funzionante | bb_ricariche 12; bb_rimborsi 0 | 12 ricariche, 0 rimborsi. |
| 123 | s19 Colazioni B&B: area del titolare | Incassi | `#/s19/incassi` | funzionante | bb_borsellino 3; bb_riepilogo_mensile 0 | 3 borsellini; `bb_riepilogo_mensile` a 0. |
| 124 | s19 Colazioni B&B: area del titolare | Banco | `#/s19/banco` | **VUOTA** | bb_voucher 0 | `bb_voucher` a 0: niente da leggere al banco. |
| 125 | s19 Colazioni B&B: area del titolare | Impostazioni | `#/s19/impostazioni-bb` | **NON FUNZIONANTE** | **impostazioni: NON LEGGIBILE** (come proprietario 44 righe); 1 funzioni di scrittura non provate (bb_impostazione_salva) | NON SI APRE: vedi checklist N2. |
| 126 | s20 Colazioni B&B: area dell'albergatore | Area dell'albergatore | `#/s20/area-albergatore` | funzionante | bb_asporto 0; bb_borsellino 3; bb_notifiche 0; bb_voucher 0; 3 funzioni di scrittura non provate (bb_struttura_invito, bb_tit_telefoni, bb_tit_telefoni_scollega) | 3 borsellini, 0 avvisi, 0 voucher, 0 asporti. |
| 127 | s21 Colazioni B&B: pagine pubbliche e dell'ospite | Pagine dell'ospite | `#/s21/pagine-ospite` | **NON FUNZIONANTE** | bb_voucher 0; **impostazioni: NON LEGGIBILE** (come proprietario 44 righe); 1 funzioni di scrittura non provate (bb_impostazione_salva) | NON SI APRE: vedi checklist N4. |

### 2.2 Pagine pubbliche

| N. | Pagina | A cosa serve | Fonti | Esito | Note |
|---:|---|---|---|---|---|
| 1 | `albergatore.html` | Area dell'albergatore (QR ospite, borsellino, asporto) | edge `bb-albergatore` (attiva, senza JWT) → rpc `bb_alb_accedi`, `bb_alb_sessione`, `bb_alb_borsellino`, `bb_alb_emetti_servizio`, `bb_alb_asporto_crea`, `bb_alb_asporto_annulla`, `bb_alb_voucher_annulla`, `bb_alb_avvisi_letti`, `bb_alb_invito_stato`, `bb_alb_imposta_pin`, `bb_alb_esci`, `bb_ricarica_prepara_bonifico`, `bb_ricarica_prepara_carta`, `bb_ricarica_riconcilia_bonifici`; diretta `rpc/bb_alb_camere` (anon: sì) | funzionante | Tutte le 15 funzioni esistono; la funzione edge risponde (OPTIONS 204); le funzioni del server sono eseguibili solo dal ruolo di servizio, come deve essere. Dati veri: 3 strutture, 3 borsellini, 12 ricariche; 0 voucher e 0 camere (B&B senza uso reale). Non provato l'accesso con PIN (scrive il contatore errori). |
| 2 | `banco.html` | Banco: lettura QR colazioni e asporto | edge `bb-banco-tablet` (attiva, senza JWT) → rpc `bb_banco_accedi`, `bb_banco_leggi`, `bb_banco_ultime`, `bb_banco_asporto_apri`, `bb_banco_asporto_consegna`, `bb_banco_esci` | funzionante | Le 6 funzioni esistono (solo ruolo di servizio); edge risponde (204). Dati: 0 asporti, 0 voucher: nessuna prova con un QR vero. Non provato l'accesso con il PIN del banco. |
| 3 | `carta.html` | Carta pubblica dei clienti (QR) | rpc `carta_pubblica(p_ora)` chiamata dal browser con la chiave pubblica | funzionante | Provata dal vivo: HTTP 200, 103.513 byte, 30 categorie, 348 prodotti, allergeni compresi. `anon` ha il permesso. |
| 4 | `cookie.html` | Informativa cookie | nessuna (pagina statica) | funzionante | Produzione HTTP 200 (2.023 byte); si apre senza errori a 390 e 1280 px. |
| 5 | `magazzino.html` | Lavagna del magazzino da tablet | edge `magazzino-tablet` (attiva, senza JWT) → rpc `magazzino_pin_sessione`, `lavagna_elenco_tablet`, `lavagna_prendi` | funzionante | Le 3 funzioni esistono (solo ruolo di servizio); edge risponde (204). Dati: `lavagna_magazzino` = 0 righe: la lavagna è vuota (normale, nessuna richiesta aperta). Non provato l'accesso con PIN. |
| 6 | `ospite.html` | Pagina dell'ospite (QR colazione) | rpc `bb_ospite_apri(p_codice)` dal browser con chiave pubblica | funzionante | Provata come anonimo con un codice finto: risponde `non_trovato` (corretto). Nessun QR vero da provare (0 voucher). `anon` ha il permesso. |
| 7 | `portale.html` | Portale dei collaboratori (PIN, timbra, turni, ferie, cedolini) | edge `portale` (attiva, senza JWT) → rpc `portale_entra`, `portale_dati`, `portale_timbra`, `portale_richiesta`, `portale_documento`, `portale_esci` | funzionante | Le 6 funzioni esistono (eseguibili anche da `anon`, protette dal PIN); edge risponde (204). Nel database: 55 collaboratori in elenco accessi, `timbrature` 0, `turni` 0, `richieste_assenza` 0 (le schede Turni, Ferie, Timbrature nel portale partono vuote). Non provato l'ingresso con PIN. |
| 8 | `privacy.html` | Informativa privacy | nessuna (pagina statica) | funzionante | Produzione HTTP 200 (2.662 byte); si apre senza errori a 390 e 1280 px. |

## 3. Cosa non si legge: le 6 fonti rotte, con la prova

Prova fatta come utente ammesso (ruolo `authenticated` con l'email ammessa), una lettura per volta.

| Fonte | Tipo | Errore ottenuto | Causa | Righe vere (proprietario) |
|---|---|---|---|---:|
| `utenti_ammessi` | tabella | `permission denied for table utenti_ammessi` | `select` tolto a `authenticated` (migrazione `0004`) | 1 |
| `impostazioni` | tabella | `permission denied for table impostazioni` | come sopra | 44 |
| `accessi_pin_errori_giorno` | vista | `permission denied for table magazzino_pin_errori` | vista `security_invoker` su tabella senza `select` | 1 |
| `permessi_mensili_elenco` | vista | `permission denied for table dipendenti` | vista `security_invoker` su `dipendenti` (nessuna colonna leggibile) | 13 |
| `ferie_permessi_saldi` | vista | `permission denied for table dipendenti` | come sopra | 13 |
| `bonifici_dipendenti_da_associare` | vista | `permission denied for table dipendenti` | come sopra | 0 |

Altre due viste hanno lo stesso difetto ma **non sono usate da nessuna pagina**: `censimento_nomi_cu_proposta` e `censimento_nomi_presenze_proposta` (leggono `dipendenti`). Non bloccano nulla oggi.

Le viste che funzionano e leggono comunque dati dei dipendenti (`dipendenti_elenco`, `anagrafica_collaboratori`, `documenti_personali`, `rapporti_dettaglio`, `sistema_*`) non sono `security_invoker`: è la strada giusta e va ripetuta per le sei rotte.

Funzioni del database: nessun problema di permesso. Le funzioni di scrittura che l'utente anonimo può eseguire (`prima_nota_inserisci`, `dipendente_nuovo`, `timbratura_registra` e altre 44) controllano tutte `ammesso()` dentro il codice: sono protette. Le funzioni di lettura `alert_riepilogo`, `archivio_cerca_testo`, `controllo_mensile`, `dashboard_riepilogo`, `finanziaria_riepilogo`, `paypal_estratto_documento` risultano eseguibili anche dall'anonimo, ma leggono con i permessi di chi le chiama: provato come anonimo, `dashboard_riepilogo` risponde `permission denied for view fatture_pagamento_controllo`. Non espongono dati.

## 4. Checklist di controllo delle pagine non funzionanti o parziali

Ogni checklist dice: cosa succede, la causa esatta, la correzione proposta e come provarla. **Nessuna correzione è stata fatta in questo controllo** (le migrazioni vanno scritte, applicate e salvate in `supabase/migrations/` da chi le esegue; niente `drop`, `delete`, `truncate`, `revoke`).

### N1 · Utenti e accessi · NON FUNZIONANTE

Pagina: `#/s10/utenti` (sezione 10, pannello `utentiacc`)

**Cosa si vede e perché**
- [ ] La pagina legge tre fonti insieme (`Promise.all`): `utenti_ammessi`, `accessi_pin_collaboratori`, `accessi_pin_errori_giorno`. Se una sola fallisce, la pagina mostra «Lettura non riuscita» e nessuna delle tre schede (Chi può entrare, PIN dei collaboratori, PIN sbagliati) si disegna.
- [ ] **Causa 1.** `utenti_ammessi`: l'utente `authenticated` non ha il permesso `select` (tolto dalla migrazione `0004_accesso_pagine_e_viste_fatture.sql`, riga `revoke select on public.impostazioni, public.utenti_ammessi from anon, authenticated`). Provato: `permission denied for table utenti_ammessi` come utente ammesso. Righe vere (lette come proprietario): 1.
- [ ] **Causa 2.** `accessi_pin_errori_giorno`: è una vista `security_invoker`; legge `magazzino_pin_errori`, su cui `authenticated` non ha `select`. Provato: `permission denied for table magazzino_pin_errori`. Righe vere (come proprietario): 1.
- [ ] `accessi_pin_collaboratori` funziona: 55 righe.

**Correzione proposta**
- [ ] Decidere la correzione con una migrazione nuova (solo `grant`/`create`, nessun `revoke`): per `utenti_ammessi` una vista o funzione `utenti_ammessi_elenco()` che controlla `ammesso()` e mostra solo `email` e `aggiunto_il`; per `accessi_pin_errori_giorno` rendere la vista non `security_invoker` con controllo `ammesso()` (come `dipendenti_elenco`), oppure dare `select` su `magazzino_pin_errori` con una policy `ammesso()`.
- [ ] Non dare `select` a tutta la tabella `utenti_ammessi` senza una policy `ammesso()`.

**Come provarla**
- [ ] Dopo la migrazione, ripetere come utente ammesso: `select count(*) from utenti_ammessi_elenco` e `select count(*) from accessi_pin_errori_giorno` (attesi 1 e 1).
- [ ] Aprire `#/s10/utenti` (Ctrl+F5): le tre schede devono mostrare «Persone ammesse: 1», 55 collaboratori e l'elenco dei PIN sbagliati.
- [ ] Salvare la migrazione in `supabase/migrations/` e annotare in `docs/REGISTRO_RIORDINO.md`.

### N2 · B&B › Impostazioni · NON FUNZIONANTE

Pagina: `#/s19/impostazioni-bb` (pannello `bbimpost`)

**Cosa si vede e perché**
- [ ] Legge `impostazioni` con `chiave like 'bb\_%'` e, se c'è un errore, si ferma con «Lettura non riuscita».
- [ ] **Causa.** `impostazioni`: `authenticated` non ha il permesso `select` (migrazione `0004`). Provato: `permission denied for table impostazioni`. Righe vere (come proprietario): 44 in tutto.
- [ ] Attenzione: la tabella contiene anche chiavi riservate (per esempio `drive_script_url`): non va aperta per intero.

**Correzione proposta**
- [ ] Creare una vista o una funzione di sola lettura (per esempio `impostazioni_lettura(prefisso)`) che controlla `ammesso()` e restituisce solo le chiavi che iniziano per `bb_`, `posta_parole` e le altre usate dalle pagine. Una sola correzione ripara anche N3, N4 e P3.
- [ ] Nessun `revoke`: la tabella resta chiusa come adesso.

**Come provarla**
- [ ] Come utente ammesso: leggere le chiavi `bb_%` dalla nuova vista (attese le righe `bb_*` già presenti).
- [ ] Aprire `#/s19/impostazioni-bb`: devono comparire i valori delle impostazioni B&B; cambiarne uno con `bb_impostazione_salva` (funzione già esistente, non provata qui perché scrive) e controllare che si salvi.

### N3 · B&B › Offerte · NON FUNZIONANTE

Pagina: `#/s19/offerte` (pannello `bboff`)

**Cosa si vede e perché**
- [ ] Legge `impostazioni` (chiave `bb_offerte`), `menu_prodotti_elenco` (622 righe) e `bb_offerte_prodotti` (0 righe) insieme; l'errore su `impostazioni` ferma tutta la pagina («Lettura non riuscita»).
- [ ] **Causa.** Stessa di N2: `impostazioni` senza `select` per `authenticated`.

**Correzione proposta**
- [ ] Ripara con la stessa vista/funzione di N2 (la chiave `bb_offerte` deve essere tra quelle ammesse).

**Come provarla**
- [ ] Aprire `#/s19/offerte`: devono comparire gli importi del menu (4, 5, 6, 7, 12 € se la chiave non c'è) e i prodotti con il segno B&B.
- [ ] Dato: `bb_offerte_prodotti` ha 0 righe, quindi nessuna offerta è ancora assegnata a un prodotto: è normale prima del primo uso, ma è il dato da inserire per iniziare.

### N4 · B&B › Pagine dell'ospite · NON FUNZIONANTE

Pagina: `#/s21/pagine-ospite` (pannello `bbospite`)

**Cosa si vede e perché**
- [ ] Legge `impostazioni` (chiave `bb_recensioni_link`) e `bb_voucher` (0 righe) insieme; l'errore su `impostazioni` ferma la pagina.
- [ ] **Causa.** Stessa di N2.

**Correzione proposta**
- [ ] Ripara con la stessa vista/funzione di N2 (aggiungere `bb_recensioni_link`).

**Come provarla**
- [ ] Aprire `#/s21/pagine-ospite`: devono comparire i collegamenti alle quattro pagine pubbliche e il link delle recensioni.
- [ ] `bb_voucher` è vuota: l'elenco degli ultimi buoni resterà vuoto finché non si emette un QR.

### P1 · Foglio presenze (schede interne Permessi e Saldi) · PARZIALE

Pagina: `#/s11/presenze` (pannello `hrpresenze`)

**Cosa si vede e perché**
- [ ] Il Foglio e le altre schede interne leggono `presenze`, `presenze_codici`, `presenze_consulente_ultimo`, `presenze_invii`: funzionano.
- [ ] La scheda **Permessi** legge la vista `permessi_mensili_elenco` e la scheda **Saldi** la vista `ferie_permessi_saldi`. Entrambe sono `security_invoker` e leggono `dipendenti`, su cui `authenticated` non ha `select`. Provato: `permission denied for table dipendenti`. Righe vere (come proprietario): 13 e 13.
- [ ] Anche la scheda Permessi chiama `permessi_proponi`, una funzione che scrive: non provata.

**Correzione proposta**
- [ ] Rifare le due viste senza `security_invoker`, con controllo `ammesso()`, come già fatto per `dipendenti_elenco` e `anagrafica_collaboratori` (che funzionano). Non dare `select` su `dipendenti`: contiene dati personali e PIN.

**Come provarla**
- [ ] Come utente ammesso: `select count(*)` sulle due viste (attese 13 e 13).
- [ ] Aprire `#/s11/presenze`, schede Permessi e Saldi: devono comparire le righe e non «Lettura non riuscita».
- [ ] Regola del 21/11/2026: le ferie e i permessi si leggono solo dal cedolino; controllare che la scheda Saldi mostri «—» dove il cedolino non dice nulla.

### P2 · Fascicolo paghe (scheda «Bonifici da chiarire») · PARZIALE

Pagina: `#/s12/fascicolo-paghe` (pannello `fascpaghe`)

**Cosa si vede e perché**
- [ ] Le schede Saldi, Partitario, Cedolini, Pagamenti, Cedolini e bonifici leggono `paghe_cedolini` (1.618), `paghe_pagamenti` (1.291), `cedolini_pagamento_stato` (1.618), `pagamenti_cedolino_stato` (1.258), `partitario_pagamenti_natura` (1.291): funzionano.
- [ ] La scheda **Bonifici da chiarire** usa la vista `bonifici_dipendenti_da_associare` (`security_invoker`, legge `dipendenti`): `permission denied for table dipendenti`. Il codice ignora l'errore e mostra l'elenco vuoto: la scheda sembra «tutto chiarito» ma è solo illeggibile. Righe vere (come proprietario): 0, quindi oggi anche il dato corretto sarebbe vuoto.

**Correzione proposta**
- [ ] Stessa correzione di P1 per la vista `bonifici_dipendenti_da_associare`.
- [ ] Far mostrare un avviso se la lettura fallisce, invece di una lista vuota (correzione nel codice della pagina, non in questo controllo).

**Come provarla**
- [ ] Come utente ammesso: `select count(*) from bonifici_dipendenti_da_associare` deve riuscire (atteso 0).
- [ ] Aprire la scheda «Bonifici da chiarire»: deve dire che non c'è nulla da chiarire per dato, non per errore.

### P3 · Posta da leggere (parole e impostazioni) · PARZIALE

Pagina: `#/s2/posta-parole` (pannello `postaleggere`)

**Cosa si vede e perché**
- [ ] Messaggi (`posta_da_leggere` 1.982), allegati (`posta_allegati` 2.966), regole (`posta_regole` 138) e mittenti scartati (12) si leggono. Le impostazioni della lettura (`impostazioni` con chiave `posta_parole%`) no: `permission denied for table impostazioni`; il codice non mostra l'errore e usa un elenco vuoto, quindi le impostazioni risultano mancanti senza avviso.

**Correzione proposta**
- [ ] Stessa vista/funzione di N2, con la chiave `posta_parole%`.

**Come provarla**
- [ ] Aprire `#/s2/posta-parole`: la riga delle impostazioni deve mostrare i valori veri e non quelli di partenza.
- [ ] Provare la lettura posta con il pulsante solo dopo aver visto i valori (la funzione `posta-parole` scrive: non provata).

### Ordine di lavoro consigliato per le correzioni

- [ ] 1. Una sola migrazione per `impostazioni` (vista o funzione con elenco di chiavi ammesse e controllo `ammesso()`): ripara N2, N3, N4, P3.
- [ ] 2. Una migrazione per le tre viste su `dipendenti` (`permessi_mensili_elenco`, `ferie_permessi_saldi`, `bonifici_dipendenti_da_associare`): ripara P1 e P2.
- [ ] 3. Una migrazione per `utenti_ammessi` e `accessi_pin_errori_giorno`: ripara N1.
- [ ] 4. Dopo ogni migrazione ripetere la prova come utente ammesso (stessa query del controllo) e aprire la pagina con Ctrl+F5.
- [ ] 5. Far mostrare un avviso, e non una lista vuota, quando una lettura secondaria fallisce (Fascicolo paghe, Posta da leggere): oggi l'errore sparisce in silenzio.

## 5. Pagine pubbliche e funzioni del server

### 5.1 Funzioni del server (Edge Functions): 36 pubblicate

Sono tutte `ACTIVE`. Il repository ne ha 35 in `supabase/functions/`: **manca `registro-api`**, pubblicata ma non salvata (regola: ogni funzione pubblicata va salvata anche nel repository). Non è chiamata da nessuna pagina.

| Funzione | Chiamata da | Senza accesso (JWT) | Esito |
|---|---|---|---|
| `bb-albergatore` | albergatore.html | sì (pubblica) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `bb-banco` | index.html (B&B › Banco, rimborsi asporto) | no (serve il login) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `bb-banco-tablet` | banco.html | sì (pubblica) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `magazzino-tablet` | magazzino.html | sì (pubblica) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `portale` | portale.html | sì (pubblica) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `bb-ricarica-sumup` | index.html (B&B › Ricariche) | sì | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `bb-rimborso` | index.html (B&B › Ricariche) | no (serve il login) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `fatture-carica` | index.html (Importa) | no (serve il login) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `ordine-email` | index.html (Ordini) | no (serve il login) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `posta-leggi` | index.html (Posta in arrivo) | sì | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `posta-parole` | index.html (Posta da leggere) | sì | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |
| `fattura-xml` | index.html (Fatture › scarica XML) | no (serve il login) | esiste, attiva; non invocata (può scrivere). Pubbliche: risposta OPTIONS 204 provata per `bb-albergatore`, `bb-banco-tablet`, `magazzino-tablet`, `portale` |

Le altre 24 funzioni (`drive-*`, `paypal-sync`, `sumup-sync`, `movimenti-online*`, `bilanci-importa`, `estratti-pdf-mensili`, `paypal-estratto-pdf`, `ricette-immagini`, `fornitori-contatti`, `google-autorizza`, `bb-ricarica-manuale`, `bb-ricarica-paypal`, `paypal-sandbox-prova`, `drive-pdf-prova`, `drive-p7m`…) non sono chiamate dalle pagine: le avviano i lavori pianificati o il titolare. Non provate.

### 5.2 Lavori pianificati (cron del database)

47 lavori: **28 attivi** e **19 spenti**. Per ogni attivo l'ultimo esito è `succeeded`; **0 lavori falliti nelle ultime 24 ore**. Tre lavori mensili (`estratto-nexi-mensile` il 20, `estratto-sumup-mensile` e `paypal-estratto-mensile` il 5) non sono ancora mai partiti: normale, mancano le date. I 19 spenti sono tutti spenti col metodo giusto (`active = false`), per esempio i quattro lavori delle ricariche B&B (`bb-ricariche-*`, `bb-rimborsi-sumup`, fermi dal 14/11/2026): **non verificato se sia voluto**; se le ricariche B&B per bonifico devono riconciliarsi da sole vanno riaccesi.

### 5.3 Le 8 pagine pubbliche

Vedi la tabella 2.2. Provato: apertura in produzione (HTTP 200 per tutte e 8, più `sw.js` e `archivio_dolce.json`); apertura con Chromium a 390 e 1280 px con dati finti (nessun errore JavaScript, nessuno scorrimento laterale); `carta_pubblica` dal vivo (HTTP 200, 30 categorie, 348 prodotti); `bb_ospite_apri` come anonimo (risposta `non_trovato` corretta per un codice finto); le funzioni edge pubbliche rispondono alla verifica CORS. **Non provato**: accesso con PIN (albergatore, banco, magazzino, portale) e lettura di un QR vero, perché scrivono contatori di errori e non ci sono voucher (`bb_voucher` = 0).

## 6. Pagine VUOTE: normali o anomale

Una pagina è «vuota» quando le sue fonti si leggono ma i dati propri sono a 0 righe. In tutte e 13 la pagina si apre senza errori.

| Pagina | Dati propri a 0 | Normale o anomalia | Commento |
|---|---|---|---|
| Turni (`#/s11/turni`) | `turni` 0, `turni_tipi` 0 | **normale** | Anche nel vecchio gestionale `turni` era a 0 (08 §7). Prima serve il generatore (voce 4.5.6). |
| Ferie e permessi (`#/s11/ferie`) | `richieste_assenza` 0, `presenze` 0 | **normale** | Nessuna richiesta inserita; il portale non ne ha ancora ricevute. |
| Timbrature (`#/s11/timbrature`) | `timbrature` 0, `sedi` 0 | **anomalia** | `sedi` è vuota: senza una sede con coordinate il portale non può convalidare la timbratura. Va inserita la sede (funzione `sede_salva`). |
| Missioni (`#/s11/missioni`) | `missioni` 0 | **normale** | Sezione nuova, nessuna missione registrata. |
| Produzione (`#/s14/produzione`) | `produzioni` 0 (ricette: 244) | **normale** | Nessuna produzione registrata dal nuovo sistema; i lotti prodotti si riempiono solo registrando le produzioni. |
| Lavagna magazzino (`#/s14/lavagna`) | `lavagna_magazzino` 0 | **normale** | Nessuna richiesta di merce aperta in questo momento. |
| Scorte minime (`#/s14/scorte`) | `scorte_minime` 0 | **anomalia** | Nessuna scorta minima impostata: il riordino automatico (voce 4.4.9) non ha dati su cui lavorare. |
| HACCP (`#/s15/haccp`) | `haccp_punti` 0, `haccp_registrazioni` 0, `haccp_anomalie` 0 (registri: 14) | **anomalia** | 14 registri definiti ma 0 punti di controllo (`haccp_punti`): non si può registrare nessuna temperatura. Obbligo di legge per un locale: è la voce 4.4.1. |
| Lotti e archivio (`#/s15/archivio`) | `produzioni` 0, `produzioni_origini` 0 | **normale** | Conseguenza di `produzioni` = 0. |
| Smaltimenti (`#/s15/smaltimenti`) | `smaltimenti` 0 | **normale** | Nessuno smaltimento registrato; il magazzino non ha movimenti (0). |
| Camere (`#/s19/camere`) | `bb_camere` 0 (strutture: 3) | **anomalia** | Le strutture sono 3 ma le camere 0: senza camere non si possono creare i QR ospite. Serve inserirle (o dirlo all'albergatore). |
| Ordini del giorno (`#/s19/ordini-del-giorno`) | `bb_asporto` 0, `bb_voucher` 0 | **normale** | Nessun QR né asporto emesso: il B&B non ha ancora dati d'uso reali (nel vecchio: 0 QR, 2 strutture di prova). |
| Banco (`#/s19/banco`) | `bb_voucher` 0 | **normale** | Stessa causa di Ordini del giorno: nessun voucher. |

Anomalie vere da portare al titolare (promemoria): **HACCP senza punti di controllo**, **Scorte minime vuote**, **sede delle timbrature mancante**, **camere B&B mancanti**.

### Altre pagine con una parte vuota (ma funzionanti)

- **Regole banca**: `banca_regole` = 0 (nessuna regola salvata).
- **Collegare / Assegni**: `banca_proposte_collegamento` = 0 (le proposte nascono solo con candidato unico; con 357-360 movimenti da chiarire questo numero è coerente con la nota di `00_INDICE_E_MANCANZE.md` 4.1.1).
- **Carnet**: `assegni_carnet_riepilogo` = 0 ma 38 serie rilevate: i carnet non sono stati creati a mano.
- **Magazzino**: `magazzino_movimenti` = 0 (nessun prelievo registrato).
- **Ordini del locale**: `menu_sale` = 0 (nessuna sala).
- **Foglio presenze**: `presenze` = 0 (nessuna presenza segnata a mano; lo studio ne ha 9.326).
- **Etichette**: `etichette_stampe` = 0 (nessuna stampa registrata).
- **Controllo mensile**: il mese 2026-02 non c'è proprio (10 mesi su 11): mancano i corrispettivi di febbraio 2026, mentre la banca ha uscite di 92.934 € in quel mese. Dato mancante da verificare.
- **Finanziaria**: entrate in banca 1.335 € contro uscite 305.456 € nel registro «banca» della prima nota: le entrate sembrano incomplete; da confrontare con i corrispettivi. Non è un errore della pagina.

## 7. Prove con dati finti su tutte le schede

Ripetute oggi sul file attuale (127 schede, schermo 390 px) con il browser Chromium e il database sostituito da risposte finte: una volta con tabelle vuote e una con ogni chiamata in errore.

| Prova | Schede aperte | Errori JavaScript | Pannelli mancanti o nascosti | Note |
|---|---:|---:|---:|---|
| Tabelle vuote, funzioni senza risposta | 127 | 0 | 2 | I 2 «mancanti» sono le schede segnaposto (usano `#p-vuota`): previsto |
| Ogni chiamata al database in errore | 127 | 0 | 2 | Stesso esito: nessuna pagina va in errore non gestito |

Questa prova dice che le pagine **non si rompono** quando i dati mancano o la lettura fallisce. Non dice che i dati veri si leggano: per quello servono le sezioni 3 e 4. È anche il motivo per cui le sei fonti rotte non erano emerse prima: con i dati finti l'errore di permesso non esiste.

## 8. Cosa NON ho potuto provare

- **Scritture**: nessuna delle 115 funzioni di scrittura del database è stata eseguita, né le funzioni del server che scrivono (`fatture-carica`, `bb-ricarica-sumup`, `posta-leggi`, `posta-parole`, `portale`…). Il segnale «non provata (scrive)» vale per tutte.
- **Accessi con PIN**: albergatore, banco, magazzino e portale non sono stati provati con un PIN vero (ogni tentativo sbagliato scrive nel database) né con un QR vero (nessun buono esiste).
- **Aspetto e uso a mano**: ho controllato fonti, permessi, righe e assenza di errori; non ho guardato ogni schermata né provato i pulsanti. Per l'aspetto serve la verifica con le schermate (skill `controllo-pagine`).
- **Sezioni interne cliccate**: le schede interne (24 gruppi di schede `…-tabs`) sono state cliccate fino a 14 per pagina con dati finti, per scoprire altre fonti; le fonti che compaiono solo dopo azioni dell'utente (filtri, dettagli aperti, ricerche) sono coperte dalla lettura statica del codice (tutte le chiamate `.from()`, `.rpc()`, `listaCopia`), non da una prova.
- **Contenuto dei dati**: ho contato le righe, non verificato che i dati siano giusti (per esempio gli importi della Finanziaria). Le tre osservazioni sui numeri (Finanziaria, Controllo mensile, Turni) sono da guardare, non da considerare errori.
- **Funzioni del server non chiamate dalle pagine** (24): esistenza e stato `ACTIVE` verificati, funzionamento no (lo mostra il ritmo dei lavori pianificati, tutti riusciti).
- **Le righe vere come `authenticated`** sono quelle viste con la sicurezza di riga: per le viste `security_invoker` il numero dipende da quello che ammette `ammesso()`. Il sito reale usa l'email ammessa `ceraldicontabilita@gmail.com`: è l'unico utente ammesso.

## 9. Come ripetere il controllo

1. Elenco delle schede: array `SEZIONI` di `public/index.html` (127 voci al momento del controllo).
2. Fonti: lettura statica di ogni funzione `carica…` e delle funzioni che chiama, più registrazione delle chiamate fatte davvero aprendo ogni scheda in Chromium con un database finto che annota `from()`, `rpc()` e colonne.
3. Verifica sul database (`execute_sql`, sola lettura): esistenza (`pg_class`, `pg_proc`), permessi (`has_table_privilege`, `has_function_privilege`, dipendenze delle viste `security_invoker`), colonne (`information_schema.columns`), righe come utente ammesso (`set_config('role','authenticated')` e `request.jwt.claims` con l'email ammessa, `count(*)`).
4. Funzioni di lettura provate una per una; funzioni di scrittura solo controllate (esistenza e permesso).
5. Il file `PAGINE_DA_REALIZZARE.md` raccoglie le pagine non ancora fatte.
