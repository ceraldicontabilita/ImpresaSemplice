# Audit funzioni: vecchio «Ceraldi ERP» contro ImpresaSemplice

Iniziato il 21/11/2026. Versione unita (21/11/2026): unisce i due rami di audit (`audit-vecchio-nuovo` e `audit-vecchio-nuovo-assegni`) e applica la regola del titolare: dove il nuovo è migliore resta il nuovo; dove il vecchio ha regole più precise o automatiche si importa il ragionamento, non i dati. Solo analisi nel documento; la migrazione `0570` è stata applicata al database il 21/11/2026 (solo funzioni).

Fonti: codice vecchio `ceraldicontabilita/GestionaleCloud` (revisione `57be6c4`, 20/11/2026), vecchio database `lohczjdiawjryuopncwc` (sola lettura), vecchio sito aperto nel browser del titolare; codice nuovo `public/index.html` e migrazioni (revisione `49e9ae8`), nuovo database `qswbzkfyphpzivjogthe`, nuovo sito.

Come leggere le prove: **visto** = guardato sul sito o misurato con una query; **dal codice** = letto nel codice, non provato sul sito; **non verificato** = da controllare.

## Stato delle aree

| Area | Stato |
|---|---|
| 2. Banca: Eccezioni, «Classifica e collega», Regole banca, Riconciliazione | analizzata (2.1-2.9, 2.25) |
| 2. Banca: Assegni | analizzata; livelli 2-4 costruiti (0570, applicata, non ancora automatica) |
| 2. Banca: Fatture estere, pagamenti confermati, Stipendi | analizzate; da costruire o completare (2.13, 2.14, 2.21) |
| 2. Banca: PagoPA, PayPal, Prima nota, riepilogo, Conti | analizzate in parte; logiche da importare (2.17-2.24, 2.26) |
| 2. Banca: pagina «Banca» a 390 px, Documenti | **non verificata** a 390 px; Documenti: eliminare (2.20) |
| 1, 3-12 | da fare |

## Elenco delle funzioni da costruire (in ordine)

| N. | Funzione | Perché prima | Dimensione | Scheda |
|---|---|---|---|---|
| 1 | Correggere tre errori del nuovo (vedi «Segnalazioni») | Oggi danno numeri sbagliati | piccola | S1-S3 |
| 2 | «Riconosciuto: …» sulle causali chiare (versamento contanti, giroconto, rata mutuo, F24, assegno, rate AdE, tassa auto, utenze, incasso di fattura emessa) | Toglie 89 righe su 360 dall'elenco «da chiarire» senza che il titolare faccia nulla | media | B1 |
| 3 | «Classifica e collega»: scegliere a mano che cos'è un movimento e a quale documento va legato | È la funzione segnalata dal titolare; nel nuovo si può legare solo una fattura | grande | B2 |
| 4 | Filtri della lista (entrate/uscite, stato, ricerca nella causale) e riga per riga invece che a gruppi | Serve a lavorare la lista dal telefono | piccola | B3 |

---

## Area 2. Banca

### 2.1 Che cosa c'è nel vecchio (visto)

Due pagine diverse mostrano gli stessi movimenti non riconciliati:

| Pagina vecchia | Indirizzo | Che cosa fa | Screenshot |
|---|---|---|---|
| «Eccezioni da riconciliare» (menu Cassa e banca › Movimenti banca) | `/riconciliazione/movimenti-banca` | Lista dei movimenti senza documento, con etichetta «Riconosciuto: …» o «Da classificare» e pulsante «Classifica» | `audit/banca_eccezioni_vecchio_1544.jpg` |
| «Banca» (menu Riconciliazione › Banca) | `/riconciliazione/banca` | Stessi movimenti («39 di 385»), con «Vedi prova», «Apri estratto», «Escludi dalla coda», «Analizza anomalie» | `audit/banca_riconciliazione-banca_vecchio_1544.jpg` (pagina **non ancora analizzata**) |
| «Regole di riconoscimento banca» | `/riconciliazione/regole-banca` | Per ogni movimento senza categoria: scegli un fornitore o scrivi una categoria, «Salva regola per i prossimi» | `audit/banca_regole-banca_vecchio_1544.jpg` |

Numeri del vecchio, anno 2026 (query sul vecchio database, 21/11/2026):

| Che cosa | Quanti |
|---|---|
| Movimenti di banca 2026 (senza carta Nexi), ultimo del 18/11/2026 | 2.033 |
| Riconciliati dal motore con una prova | 1.648 |
| Non riconciliati | 385 |
| …di cui con scelta a mano | 22 |
| …di cui in lista «Da classificare» (il sito mostra «363») | 363 |
| Scelte a mano con un documento collegato | **0** |
| Regole imparate salvate | **0** |

Nota sincera: la finestra «Classifica e collega» è stata usata **una volta sola**, il 10/11/2026: un versamento di contanti segnato «Altro» e la stessa scelta applicata a 21 versamenti simili (80.320 € in tutto). Nessun documento è mai stato collegato da lì. La parte che lavora davvero ogni giorno è l'etichetta «Riconosciuto: …», che è automatica.

### 2.2 «Eccezioni da riconciliare»: elementi della pagina (visto)

Codice: `frontend/src/pages/VerificaMovimentiBanca.jsx` righe 317-432; dati da `GET /api/prima-nota/indice-operazioni` (`app/routers/prima_nota_module/operation_index.py` righe 463-563).

| Elemento | Com'è |
|---|---|
| Titolo e testo | «Eccezioni da riconciliare» · «Qui restano i movimenti non ancora collegati a un documento (fattura, F24, assegno…). Dove la causale è chiara la natura è già indicata: manca solo il collegamento.» |
| Etichetta verde in alto | «Automatico con prova · manuale per eccezione» |
| Ricerca | «Cerca nella causale…» (Invio per cercare) |
| Filtro 1 | Entrate e uscite · Solo entrate · Solo uscite |
| Filtro 2 (parte da «Da classificare») | Tutti gli stati · Riconciliati da EC · Da classificare · Classificati · Collegati |
| Pulsante | «Aggiorna» |
| Contatore | «200 di 363 operazioni caricate · anno 2026» |
| Colonne, in ordine | Data · Tipo (Entrata verde / Uscita rossa) · Operazione bancaria · Importo · Indice scelto · Azione |
| Etichette nella colonna «Indice scelto» | «Riconciliato da EC» (verde) · «Riconosciuto: F24» ecc. (grigio-verde) con sotto «Manca il documento da collegare» oppure «Nessun documento necessario: è un addebito della banca» · «Da classificare» (beige) · il nome della scelta fatta a mano · «Prova: …» |
| Azione | «Classifica» (o «Modifica» se c'è già una scelta); «Nessuna azione richiesta» se riconciliato |
| In fondo | «Carica altre operazioni» (200 per volta) |
| Stato vuoto | «Nessuna operazione per questi filtri.» |
| Esportazioni | nessuna |

Non sono riuscito a guardare la pagina a 390 px: la finestra del browser non si è ristretta. Dal codice (riga 363): sotto i 760 px la tabella diventa schede, una per movimento. **Non verificato.**

### 2.3 Come il vecchio decide l'etichetta (dal codice, poi misurato)

Ordine dei controlli per ogni movimento (`operation_index.py` righe 509-513 e 442-460):

1. `riconciliato = true` sul movimento → «Riconciliato da EC» (lo ha collegato il motore con una prova).
2. C'è una scelta a mano con documento → «Collegati». Senza documento → «Classificati».
3. Altrimenti si legge **solo la causale** (mai l'importo): `categorizza_movimento_bancario` in `app/services/categorizzazione_movimenti.py` righe 258-315.
4. Se nessuna parola è riconosciuta, o se ne trova di due categorie diverse → «Da classificare».

Parole cercate (copiate dal codice, righe 65-170; si cercano come parola intera):

| Etichetta | Scatta quando la causale contiene | Righe |
|---|---|---|
| Incasso fattura emessa | È un'entrata che cita una fattura con serie FPR, FPA, FEP o AFA, e non contiene «rimborso/storno». Con «acconto» scrive «(acconto)». Sotto: «Si collega alla fattura citata nella causale» oppure che cosa manca | `operation_index.py` 365-439 |
| F24 | `F24`, `F 24`, `MOD.F24`, `MOD F24`, `DELEGA F24`, `I24 AGENZIA ENTRATE`, `PAGAMENTO F24`, `VERSAMENTO F24`. Se trova un codice tributo del registro lo aggiunge al motivo | 65-68, 234-243 |
| Commissioni bancarie | `COMMISSIONI`, `COMMISSIONE`, `COMM.SU`, `COMM.SDD`, `COMM.BON`, `COMM. BON`, `COMM.FISSA`, `SPESE E COMM`, `SPESE BANCARIE`, `SPESE TENUTA CONTO`, `CANONE CONTO`, `CANONE MENSILE C/C`, `CANONE TRIMESTRALE C/C`, `CANONE CARTA`, `IMPOSTA DI BOLLO`, `IMPOSTA BOLLO`, `IMP.BOLLO`, `IMP. BOLLO`, `I.BOLLO`, `BOLLO C/C`, `INTERESSI PASSIVI`, `INT.PASSIVI`, `INTERESSI DEBITORI`, `INT.DEB`, `COMPETENZE TRIMESTRALI`, `COMPETENZE BANCARIE`, `RILASCIO CARNET`; oppure la causale è solo `COMPETENZE`. Mai «BOLLO» da solo | 79-93, 194 |
| Utenze | `ENEL`, `ENI GAS`, `ENI SPA`, `A2A`, `EDISON`, `SORGENIA`, `HERA SPA`, `ACEA`, `IREN`, `TELECOM ITALIA`, `TIM`, `VODAFONE`, `WINDTRE`, `WIND TRE`, `FASTWEB`, `ACQUEDOTTO` | 95-99 |
| Fatture | `SALDO FATTURA`, `SALDO FT`, `PAGAM.FATT`, `PAGAMENTO FATTURA`, `PAGAMENTO FORNITORE`, `ADD. FATT`, `ADD.FATT`, `ASSICURAZ`, `POLIZZA`, `PREMIO ASSICURATIVO`, `CANONE LOCAZIONE`, `AFFITTO`, `LOCAZIONE UFFICIO`, `LOCAZIONE NEGOZIO`, `AMAZON PAYMENTS EUROPE`. Mai il solo «BONIFICO» | 107-116 |
| Corrispettivi POS | `INC.POS CARTE CREDIT`, `INCAS. TRAMITE P.O.S`, `INCAS.TRAMITE P.O.S`, `INCASSO TRAMITE POS`; oppure `NUMIA-<circuito> DEL gg/mm/aa`; oppure `REMUNERAZIONE DCC` | 123-126, 164 |
| Assegni | `PRELIEVO ASSEGNO`, `VOSTRO ASSEGNO`, `ADDEBITO ASSEGNO` | 127 |
| Rateizzazioni AdE | `CBILL AGENZIA DELLE ENTRATE` | 132 |
| Tassa automobilistica | `CBILL REGIONE CAMPANIA` | 134 |
| Addebito carta di credito | `SPESA CON CARTA DI CREDITO NEXI`, `ADDEBITO NEXI` | 140 |
| Versamento Banca | contiene `CONTANT` e «VERS…», e **non** `STORNO` | `estratto_conto.py` 143-160 |
| Prelevamento Banca | `PRELIEVO`/`PRELEV` insieme a `BANCOMAT`, `CONTANT`, `SPORTELLO` o `ATM` | `estratto_conto.py` 354-361 |
| Pagamento PayPal | la parola `PAYPAL` (ma se c'è anche una parola di commissione vince «Commissioni») | 189, 291 |
| Rata mutuo | `MUTUO N. <numero> … RATA` | 170 |
| Giroconto | `GIROCONTO`, `MASTERCARD SUMUP`, `BON.DA CERALDI GROUP` | 168-169 |

Regole che contano:
- **Due categorie insieme = ambiguo = «Da classificare»** (righe 294-298). Non sceglie a caso.
- **Una regola imparata dal titolare vince su tutto** (righe 278-283), ma oggi non ce n'è nessuna.
- **Gli stipendi non hanno etichetta**: il vecchio li lascia «Da classificare» apposta (righe 21-25) perché li abbina un altro motore (nome + importo + periodo). Visto: tutti i bonifici «stip luglio 2026» sono «Da classificare».
- Riga sotto l'etichetta: «Nessun documento necessario» solo per **Commissioni bancarie** e **Prelevamento Banca** (`prima_nota_module/common.py` righe 754-762). Per tutte le altre: «Manca il documento da collegare».

Che cosa esce sui 385 non riconciliati del 2026 (misurato con le stesse parole, in SQL):

| Etichetta | Movimenti | Importo |
|---|---|---|
| Da classificare (nessuna parola) | 169 | 382.341,25 € |
| Commissioni bancarie | 36 | 70,06 € |
| Corrispettivi POS | 34 | 2.591,47 € |
| F24 | 27 | 86.182,25 € |
| Fatture | 22 | 1.620,57 € |
| già scelti a mano («Altro») | 22 | 80.320,00 € |
| Rata mutuo | 19 | 29.577,50 € |
| Pagamento PayPal | 12 | 699,82 € |
| Assegni | 11 | 12.369,98 € |
| Versamento Banca | 10 | 44.050,00 € |
| Rateizzazioni AdE | 9 | 7.726,50 € |
| Utenze | 7 | 8.983,24 € |
| Giroconto | 5 | 57.000,00 € |
| Addebito carta di credito, Tassa auto | 1 + 1 | 76,77 € + 503,19 € |

### 2.4 «Classifica e collega»: le 10 scelte

Finestra: `VerificaMovimentiBanca.jsx` righe 25-315. Salvataggio: `PUT /api/prima-nota/indice-operazioni/{id}` → `save_manual_operation_decision` (`operation_index.py` righe 708-759). Screenshot: `audit/banca_classifica-e-collega_vecchio_1544.jpg`, `…classifica-f24…`, `…classifica-simili…`.

Che cosa si vede (visto): titolo con data e importo; riquadro «Movimento originale» con la causale; testo «La banca ha registrato questo movimento ma il gestionale non ha saputo dire a che cosa si riferisce: qui lo dici tu. La scelta resta come indicazione e non crea pagamenti né scritture.» (per le entrate aggiunge che di solito è un rimborso, un acconto o un incasso POS); passo **1 «Che cos'è?»** con le 10 scelte; passo **2** «A quale dato preciso va collegata?» (ricerca «Cerca nome, numero fattura, targa, driver, periodo…», elenco con pallino) oppure «Aggiungi una nota, se serve»; «Nota facoltativa» (500 caratteri); in basso «Nessuna scrittura o stato “pagato” viene creato automaticamente.», «Annulla», «Conferma scelta».

| Scelta | Dove cerca il documento (vecchia tabella) | Campi di ricerca | Importo mostrato | Che cosa scrive |
|---|---|---|---|---|
| Fornitore (senza fattura) | `suppliers` | ragione sociale, nome, P.IVA, codice fiscale | nessuno | scelta + relazione movimento → fornitore. Ha il tasto «Vedi le fatture» → «Collega a questa fattura» (passa alla scelta sotto) |
| Fornitore / fattura | `invoices` | fornitore, P.IVA, numero fattura | totale fattura; mostra anche «Metodo fornitore: …» | scelta + relazione movimento → fattura |
| Cedolino / collaboratore | `cedolini` | nome, codice fiscale, periodo | netto | scelta + relazione movimento → cedolino |
| F24 | `f24` | periodo, codice fiscale, contribuente | saldo finale | scelta + relazione movimento → modello F24 |
| Noleggio / veicolo | `veicoli_noleggio` | targa, marca, modello, driver, contratto | nessuno | scelta + relazione movimento → veicolo |
| Verbale | `verbali_noleggio` | numero verbale, targa, driver | importo verificato | scelta + relazione movimento → verbale |
| Corrispettivo / POS | `corrispettivi` | data, numero, matricola | pagato POS | scelta + relazione movimento → chiusura del giorno |
| Commissione bancaria | — | — | — | solo la scelta, con la nota |
| Trasferimento interno | — | — | — | solo la scelta, con la nota |
| Altro | — | — | — | solo la scelta, con la nota |

Che cosa scrive, di preciso (dal codice, righe 641-705):
- una riga in `bank_operation_manual_index` (una per movimento): categoria, documento scelto, nota, importo in centesimi, stato `linked_index` (con documento) o `classified` (senza), **numero di versione**, chi e quando. La scelta di prima va nello **storico** della stessa riga;
- se c'è un documento: una relazione `manually_indexed_as` (stato `confirmed`, regola `manual_operation_index.v1`, prove: id del movimento + scelta dell'operatore). Se cambi documento, la relazione vecchia viene **revocata**, non cancellata (righe 649-660);
- **non tocca** il movimento (`riconciliato` resta falso), **non** segna pagata la fattura, **non** scrive prima nota. La risposta lo dichiara: `source_unchanged: true`, `payment_status_changed: false` (righe 757-758). Misurato: i 22 movimenti scelti a mano hanno ancora `riconciliato = falso`.

Controlli che fa:
- la scelta deve essere una delle 10; per le prime 7 il documento è obbligatorio («Scegli il dato esatto da collegare») e deve esistere;
- se due persone modificano la stessa riga, la seconda riceve «La scelta è stata modificata: ricarica la riga» (controllo sulla versione, righe 730-733).

Controlli che **non** fa (dal codice):
- **non confronta importo, data o verso** tra movimento e documento: l'elenco dei candidati sono gli ultimi 500 documenti per data, filtrati solo dal testo cercato (righe 583-590). Si può legare un movimento da 46,97 € a un F24 da 9.000 €;
- non controlla se il documento è già legato a un altro movimento.
- **Non verificato**: se altre pagine del vecchio leggono poi questa relazione per mostrare la fattura come pagata.

Che cosa vede il titolare dopo: la riga esce da «Da classificare»; con il filtro «Collegati» o «Classificati» mostra l'etichetta della scelta (verde se c'è il documento), sotto il nome del documento, e il tasto diventa «Modifica».

**«Applica anche ai N movimenti simili»** (decisione del titolare 28/09/2026; righe 141-214 e 741-749). Compare solo per le 3 scelte senza documento. «Simili» = stesso anno, stesso verso, non riconciliati, senza scelta, stessa **famiglia di causale**: la parte prima di « - » (o prima dei due punti), tolti i numeri. Prima mostra quanti sono e i primi 4.
Rischio visto sul sito: aprendo un F24 da 46,97 € e toccando «Commissione bancaria», la finestra offre «Applica anche ai 16 movimenti simili («I AGENZIA ENTRATE»)». Un tocco sbagliato segna 16 F24 come commissioni. Nel nuovo non va copiato così.

### 2.5 «Regole banca» del vecchio (visto + dal codice)

`frontend/src/pages/RegoleRiconoscimentoBanca.jsx`, `app/routers/bank/regole_riconoscimento.py`, `app/services/regole_riconoscimento_banca.py`.

- Colonne: Data · Causale · Importo · Categoria attuale · Cosa è. Per riga: «Cosa potrebbe essere?», elenco dei fornitori, «oppure» categoria libera, «Salva regola per i prossimi». Spunta «Solo senza categoria». Sotto: «Regole salvate» (Pattern · A chi appartiene · Categoria · Creata · Azioni). Oggi: «Nessuna regola salvata».
- Il testo della regola lo ricava da solo dalla causale: toglie riferimenti (`RIF. …`), date, importi, codici lunghi e trattini, e tiene il pezzo di testo più lungo (righe `estrai_pattern_da_causale`). Minimo 4 caratteri.
- **Rifiuta le regole troppo generiche**: se restano solo parole comuni della banca (commissione, bonifico, addebito, SDD, favore… l'elenco è nel codice, `_PAROLE_GENERICHE_BANCARIE`) dice che la regola catturerebbe movimenti di altri.
- Un fornitore senza categoria vale «Fatture». Stessa regola salvata due volte = una sola. Se più regole combaciano vince il testo più lungo. Eliminare una regola non cambia i movimenti già segnati.
- «Cosa potrebbe essere?» (`/proposte/{id}`, righe 140-199): mostra verbali, cartelle e fatture non pagate con **lo stesso importo al centesimo** (massimo 8 per tipo), solo come suggerimento, e per l'addebito Nexi dice se quadra con l'estratto della carta.

### 2.6 Che cosa c'è nel nuovo (visto)

| Pagina nuova | Che cosa fa | Prova |
|---|---|---|
| «Riconciliazione banca» (`#/s3/riconc`) | Tre numeri (Movimenti dal 2026, Spiegati, Da chiarire), «Come si legge», lista **a gruppi** per tipo di causale; toccando un gruppo si vedono i movimenti. Sola lettura: nessun pulsante per chiarire | `index.html` 9591-9641; `audit/banca_riconciliazione-banca_nuovo_1440.jpg` |
| «Da collegare» (`#/s3/collegare`) | Parte dalle **fatture**: propone il movimento con lo stesso importo al centesimo («Un solo candidato», «Più candidati»), «Conferma collegamento», «Conferma tutte»; fornitori senza metodo (Cassa/Banca/Misto). Scrive `banca_collegamenti` con `banca_collega` (si ritira con `banca_scollega`) | `index.html` 2381-2470; migrazione `0028`; `audit/banca_da-collegare_nuovo_1440.jpg` |
| «Regole banca» (`#/s3/regole-banca`) | Regole fisse con conteggio, «Le tue regole», «Movimenti da insegnare» con tasto «Insegna»: testo da cercare → categoria libera, «Vedi quanti movimenti spiega» obbligatorio prima di «Salva la regola», «Annulla» (la regola resta con la data) | `index.html` 5300-5345; migrazione `0377`; `audit/banca_regole-banca_nuovo_1440.jpg` |

La «spiegazione» del nuovo è una vista sola (`banca_movimenti_spiegati`, migrazioni `0348` e `0377`), in quest'ordine: fattura collegata → prima nota → F24 (stesso importo e «DATA INCASSO» uguale alla data di versamento) → PayPal → incasso POS (`sumup|numia|nexi|incasso pos|accredito pos`) → commissioni e spese (`comm.|commissioni|imposta di bollo|bollo|canone|competenze|spese tenuta|spese di`) → stipendi (`stipend`) → regola del titolare.

Numeri del nuovo, 2026 (query 21/11/2026): 2.032 movimenti; fattura 261, prima nota 6, F24 31, PayPal 31, incasso POS 959, commissioni 381, stipendi 3; **da chiarire 360** (666.673,58 €). Regole del titolare: 0.

### 2.7 Stesso movimento, vecchio e nuovo (visto)

| Movimento (2026) | Vecchio | Nuovo | Giudizio |
|---|---|---|---|
| 18/11, uscita 46,97 €, «I24 agenzia entrate» | Riconosciuto: F24 · manca il documento | da chiarire | il nuovo lo riconosce solo quando ha la quietanza con lo stesso importo |
| 18/11, entrata 2.000,00 €, «vers. contanti» | Riconosciuto: Versamento Banca | da chiarire | manca nel nuovo |
| 16/11, entrata 13.000,00 €, giroconto della società | Riconosciuto: Giroconto | da chiarire | manca nel nuovo |
| 26/10, uscita 512,17 €, «mutuo n. … rata» | Riconosciuto: Rata mutuo | da chiarire | manca nel nuovo |
| 15/10, entrata 310,80 €, «acconto su fattura n FPR 18/25» | Riconosciuto: Incasso fattura emessa FPR 18/25 (acconto) | da chiarire | manca nel nuovo |
| 16/11, uscita 76,77 €, «spesa con carta di credito Nexi» | Riconosciuto: Addebito carta di credito | **incasso POS** | **errore del nuovo** (S2) |
| 18/11, uscita 1.384,72 €, «prelievo assegno … num …» | Riconosciuto: Assegni · manca il documento | fattura (collegata) | il nuovo fa di più |
| 27/10, uscita 4.459,58 €, SDD di un fornitore di energia | Riconosciuto: Utenze · manca il documento | fattura (collegata) | il nuovo fa di più |
| 16/11, uscita 5.800,00 €, bonifico con «stipendio» in causale | Da classificare | stipendi | il nuovo fa di più (la parola è nella causale della banca) |

Sui 360 «da chiarire» del nuovo, le parole del vecchio ne riconoscerebbero 89: versamenti di contanti 32 (124.370,00 €), rate mutuo 19 (29.577,50 €), rate AdE 9 (7.726,50 €), giroconti 7 (57.000,00 €), assegni 6, fatture per parola chiave 6, F24 5 (23.526,58 €), PayPal 4, tassa auto 1. Restano 271: 189 bonifici in uscita (217.882,46 €), 16 bonifici in entrata (188.322,33 €), 66 altri (7.384,91 €). Anche il vecchio questi li lascia «Da classificare».

### 2.8 Tabella delle funzioni

| Funzione | Vecchio | Nuovo | Stato | Scheda |
|---|---|---|---|---|
| Lista dei movimenti senza documento | riga per riga, 200 per volta | a gruppi, sola lettura | **parziale**: mancano la riga con azione, i filtri e la ricerca | B3 |
| Etichetta «Riconosciuto: …» dalla causale | 15 nature | 3 per parola (POS, commissioni, stipendi) + 4 per collegamento | **parziale**: mancano versamento contanti, giroconto, rata mutuo, assegni, rate AdE, tassa auto, utenze, incasso fattura emessa, addebito carta, prelievo, F24 senza quietanza | B1 |
| «Manca il documento» / «Nessun documento necessario» | sì | no: «spiegato» vale per tutti | **mancante** | B1 |
| Causale con due nature = non decide | sì | no: vince la prima regola dell'elenco | **mancante** | B1 |
| «Classifica e collega» a mano, 10 scelte | sì | solo fattura (da «Da collegare», partendo dalla fattura) | **parziale** | B2 |
| Collegare a F24, cedolino, verbale, veicolo, corrispettivo, fornitore senza fattura | sì (senza controlli) | no | **mancante** | B2 |
| Nota sulla scelta, storico delle modifiche, ritiro senza cancellare | sì | motivo e ritiro sì (`banca_collega`/`banca_scollega`); storico delle scelte no | **parziale** | B2 |
| «Applica ai simili» con anteprima | sì, per famiglia di causale | sì, con le regole (testo → categoria) e anteprima obbligatoria | **migliorata** (l'anteprima è obbligatoria e la regola vale anche per i prossimi) | — |
| Regola imparata legata a un fornitore | sì | no: solo categoria libera | **parziale** | B2 |
| Rifiuto delle regole troppo generiche | sì (elenco di parole) | solo «almeno 3 caratteri» | **mancante** | B1 |
| «Cosa potrebbe essere?» (candidati per importo: verbali, cartelle, fatture) | sì | funzione `documenti_candidati(importo, data)` esiste, ma non è in queste pagine | **parziale** | B2 |
| Proposte fattura ↔ movimento per importo, conferma una o tutte | no in queste pagine | sì | **migliorata** | — |
| F24 riconosciuto con importo e data della quietanza | no (solo parola) | sì | **migliorata** | — |
| Scelta a mano senza confronto di importo | sì | — | **da non ricostruire** così: nel nuovo importo al centesimo o avviso chiaro | B2 |

### 2.9 Segnalazioni: errori visti nel nuovo (S1-S3 corrette il 21/11/2026, migrazione `0577` e `public/index.html`; sotto il testo originale dell'audit)

**Esito della correzione (chat di costruzione):** S1 corretta (la pagina «Riconciliazione banca» ora legge a pagine: stessi 2.032 movimenti di «Regole banca»); S2 corretta (`incasso POS` solo per le entrate e non per i giroconti; l'addebito Nexi è «carta di credito»: 11 movimenti, 15.651,58 €, come nell'audit; i giroconti, 9 per 90.000,00 €, sono «giroconto»; le commissioni Numia sono «commissioni e spese»); S3 corretta (`bollo` e `canone` da soli non bastano più). Da chiarire: da 360 a 357.

| N. | Errore | Prova |
|---|---|---|
| S1 | «Riconciliazione banca» mostra **1.000 movimenti e 163 da chiarire**; «Regole banca» mostra **2.032 e 360** sulla stessa vista. I due numeri li ho visti sul sito. Causa dedotta dal codice: la prima pagina chiede fino a 6.000 righe in una volta e ne riceve 1.000; la seconda legge a pagine | visto sul sito; `index.html` riga 9607 contro riga 5304 (`tutteLePagine`) |
| S2 | La regola «incasso POS» cerca `nexi` e `sumup` ovunque: **45 uscite** sono segnate «incasso POS» (11 addebiti della carta Nexi, 15.651,58 €; altre 34, 3.196,13 €) e **2 giroconti da SumUp** (33.000,00 €) | query sul nuovo database; migrazione `0348` |
| S3 | La regola «commissioni e spese» cerca `bollo` e `canone` da soli: può prendere un canone di locazione o un bollo auto. Il vecchio lo vieta apposta. Non ho trovato casi nel 2026 (381 movimenti, 1.172,50 € in tutto): **rischio, non errore visto** | migrazione `0348`; vecchio `categorizzazione_movimenti.py` righe 73-78 |

### 2.10 Schede di costruzione

#### B1. «Riconosciuto: …» dalle causali chiare (media)

- **A cosa serve**: il titolare apre la lista e vede già che cos'è ogni movimento chiaro. Restano da guardare solo quelli davvero sconosciuti.
- **Dati**: vecchio `estratto_conto_movimenti.descrizione` → nuovo `movimenti_banca.descrizione`. Nel nuovo servono due colonne nuove della vista: `natura` (che cos'è) e `serve_documento` (sì/no). Oggi c'è solo `spiegazione`.
- **Regole**: la tabella del punto 2.3, così com'è, con parola intera. In più: due nature insieme = nessuna natura; uno storno non è un versamento; «incasso POS» solo se è un'entrata; le rate AdE (CBILL) non sono F24; l'addebito Nexi è «carta di credito», da riscontrare con l'estratto Nexi.
- **Come appare**: etichetta «Riconosciuto: Versamento di contanti» e sotto «Manca il documento» oppure «Non serve documento: è un addebito della banca».
- **Prova di accettazione**: 18/11/2026 entrata 2.000,00 € «vers. contanti» → «Riconosciuto: Versamento di contanti»; 26/10/2026 uscita 512,17 € → «Rata mutuo»; 16/11/2026 uscita 76,77 € Nexi → «Addebito carta di credito», non «incasso POS». I «da chiarire» scendono da 360 a circa 271.
- **Rischi**: «riconosciuto» non vuol dire «spiegato»: un F24 riconosciuto ma senza quietanza deve restare nell'elenco di lavoro. Nessuna scrittura automatica.

#### B2. «Classifica e collega» (grande)

- **A cosa serve**: quando il gestionale non capisce un movimento, il titolare dice che cos'è e lo lega al documento giusto, con due tocchi.
- **Dati**: vecchio `bank_operation_manual_index` + relazione `manually_indexed_as` → nel nuovo una tabella nuova per le scelte (movimento, natura, documento, nota, chi, quando, ritirata il) e la tabella `collegamenti` che esiste già. Documenti: `fatture`, `f24`, `cedolini`, `corrispettivi`, `soggetti`, `assegni` ci sono. **Non verificato** dove stanno nel nuovo verbali e veicoli a noleggio (area 7).
- **Regole dal vecchio**: 10 scelte (punto 2.4); documento obbligatorio per le prime 7; la scelta è un'indicazione: non segna pagato e non scrive prima nota; si modifica e si ritira senza cancellare; resta lo storico.
- **Regole in più per il nuovo** (il vecchio non le ha): elenco dei candidati ordinato per importo uguale al centesimo e data vicina (`documenti_candidati`); se l'importo è diverso, avviso «Importo diverso: X contro Y» e conferma esplicita; un documento già legato a un altro movimento si mostra come tale. «Applica ai simili» solo con l'anteprima, e mai se la natura riconosciuta dei simili è diversa da quella scelta.
- **Come appare**: come la finestra vecchia (screenshot), a schermo pieno sul telefono: «Che cos'è?» (10 riquadri), «A quale documento?», «Nota», «Conferma scelta». Testo fisso: «Non crea pagamenti né scritture.»
- **Prova di accettazione**: 18/11/2026 uscita 6.614,46 € «I24» → scelgo F24 → il primo candidato è l'F24 con lo stesso importo, se c'è; confermo; la riga mostra «F24 · <periodo>» e «Modifica»; la fattura o l'F24 **non** cambia stato da solo.
- **Rischi**: collegamenti sbagliati per importo diverso; doppioni se lo stesso documento si lega due volte; nomi di dipendenti nella lista dei cedolini (dati personali: mostrare solo nome e mese).

#### B3. Lista riga per riga con filtri (piccola)

- **A cosa serve**: lavorare l'elenco dal telefono senza aprire i gruppi uno a uno.
- **Come appare**: ricerca nella causale; «Entrate e uscite / Solo entrate / Solo uscite»; stato «Da chiarire / Riconosciuti / Collegati / Tutti»; una scheda per movimento con data, importo, causale, etichetta e tasto «Classifica». La vista a gruppi resta come seconda scelta.
- **Prova di accettazione**: con «Da chiarire» il contatore dice 360 (oggi), uguale a «Regole banca».

### 2.11 Esclusione dalla coda e analisi anomalie

**Vecchio, dal codice (non ancora provato nel browser sul movimento):**

- «Escludi dalla coda» (`frontend/src/pages/RiconciliazioneUnificata.jsx`, righe 700-738): chiede un motivo tra 5 scelte (duplicato, già pagato, non pertinente, movimento non bancario, da verificare) più testo libero. Per «duplicato» chiede anche l'ID del movimento da conservare.
- Backend `_ignora_movimento` (`app/routers/operazioni_module/__init__.py`, righe 86-135): imposta `ignorato`, `escluso_dalla_coda`, motivo e data. Per «duplicato» salva `duplicate_of_id`. Scrive su `estratto_conto_movimenti` **e anche su `prima_nota_salari`** (riga 130): escludere un movimento dalla coda può toccare anche una riga stipendio con lo stesso ID. È un effetto collaterale: non so ancora se l'ID può coincidere in pratica (da verificare nel database).
- «Analizza anomalie» (`app/routers/operazioni_module/smart.py`, righe 305-353): è un report in sola lettura (`nessun_dato_modificato: true`). Cerca 3 casi: stessa impronta (`fingerprint_duplicato`), «riconciliato senza collegamento» (`riconciliato_senza_target`), allocazione alle fatture non uguale all'importo (`allocazione_non_quadrata`). Esamina al massimo 500 righe, le più recenti.

**Nuovo, visto e misurato:**

- Nel codice `public/index.html` non c'è né «Escludi» né «Analizza anomalie» per i movimenti bancari (ricerca per parole chiave: nessun risultato nella pagina banca).
- Nel database (`qswbzkfyphpzivjogthe`, sola lettura) non esiste una funzione di esclusione né una colonna `ignorato`/`escluso`/`coda` sui movimenti. Le funzioni banca sono: `banca_collega`, `banca_scollega`, `banca_regola_*`, `banca_candidati`, `banca_controlla_quote`, `banca_aggancia_automatici`.
- Il nuovo ha già un controllo sulle quote (`banca_controlla_quote`), che copre in parte il caso «allocazione non quadrata». I casi «fingerprint duplicato» e «riconciliato senza collegamento» non risultano coperti (dedotto dai nomi delle funzioni, non verificato sui dati).

**Stato:** da costruire, ma con un dubbio da chiarire prima: il vecchio tiene i movimenti «esclusi» e i duplicati con un campo dedicato, il nuovo non ha ancora questo concetto. Serve una scelta tua (vedi domanda sotto).

### 2.12 Distinta bonifici fornitori: esclusa dal lavoro

**Decisione del titolare (21/11/2026):** la distinta SEPA (file da caricare a mano nell'home banking) non serve. Non si costruisce. Restano visibili nel vecchio solo per memoria: `app/services/distinta_bonifici.py` e `frontend/src/pages/DistintaBonifici.jsx`.

Nel nuovo non esiste ed è corretto così. La voce «Bonifici» del nuovo (`bonifici_elenco`, migrazione 0377) elenca i bonifici già letti dai PDF della banca e non va confusa con la distinta.

### 2.13 Fatture estere: abbinamento ai pagamenti

**Vecchio, visto (screenshot del 21/11/2026, `gestionalecloud.onrender.com/fatture-estere-verifica`):** per ogni fattura estera si apre «Movimenti per fattura» e si sceglie a mano il movimento da collegare con «Collega». Esempio visto: fattura da 327,42 € con un solo movimento dello stesso importo, marcato «Solo importo: verifica necessaria». Quindi nel vecchio ogni abbinamento è un clic del titolare.

**Nuovo, visto nel codice e nel database (sola lettura):**

- Funzione `aggancia_fatture_estere()` (migrazione 0050 e successive, versione attuale nel database).
- Abbina **in automatico**, senza conferma, solo se trova **un solo candidato**:
  - PayPal: stesso valore e stesso segno del netto, data da 5 giorni prima a 30 dopo, nome del fornitore nella controparte o nell'email.
  - Banca (solo in euro): importo tra il totale e il totale + 2 €, data da 5 giorni prima a 45 dopo, nome del fornitore nella descrizione del movimento.
- Se i candidati sono due o più, o il nome non coincide, **non abbina e non chiede**. Resta senza pagamento.
- La pagina «Fatture estere» legge soltanto (commento nel codice: «La pagina legge e basta»). Non ha nessun bottone per confermare gli incerti.
- **Gap 1: non parte da sola all'arrivo di un estratto bancario.** La funzione è chiamata da `leggi_fatture_estere`, `leggi_paypal` e `dopo_paypal_api`. Non trovo nessuna chiamata dall'import della banca (`leggi_banca`). Quindi una fattura estera pagata con un movimento che arriva dopo resta aperta finché non arriva una nuova fattura o un import PayPal. Da verificare con un caso reale.
- **Gap 2: il pagamento con carta non si aggancia da solo.** La funzione guarda solo i movimenti di banca e PayPal. Il pagamento con carta è in un altro archivio (estratti carta).
- **Dati (visto nel database, 21/11/2026):** 32 fatture estere in tutto. 9 hanno un pagamento agganciato. 23 no, di cui 4 del 2026. Le 23 comprendono le storiche (prima del 2026) che, secondo la tua regola del 12/11, vanno comunque agganciate a PayPal o carta.
- Non ho trovato nessuna pianificazione automatica (cron) per queste funzioni.

**Stato:** da costruire o da completare, con questa logica:

1. Abbinamento automatico quando c'è un solo candidato (già nel nuovo: da tenere).
2. Richiamare l'abbinamento anche quando arriva un estratto bancario o carta (gap 1).
3. Aggiungere il caso carta (gap 2).
4. Elenco degli incerti (più candidati o nome non coincidente): solo questi chiedono una conferma, con i candidati da scegliere (in tutto il resto nessuna conferma).

**Domanda per il titolare:** per gli incerti, vuoi vedere il candidato più probabile già scelto dal sistema, con un solo tasto «Conferma»? Oppure la lista di tutti i candidati senza preferenza?

### 2.14 Pagamenti confermati dal titolare (dichiarazioni in chat): automatico

**Vecchio, visto nel codice (`app/services/pagamenti_confermati_titolare.py`, 1.397 righe; `frontend/src/pages/PagamentiConfermati.jsx`, 177 righe; router `app/routers/invoices/pagamenti_confermati.py`, 70 righe):**

- Il titolare dichiara in chat, fattura per fattura, come e quando ha pagato. Un assistente prepara un file JSON con le righe (fattura, metodo, data, importo, riferimento del movimento). Il gestionale non legge fogli Excel o TSV: riceve solo il JSON.
- Prima c'è un'anteprima, poi «Applica». Le righe vengono classificate in cinque gruppi:
  - **A**: aperta o provvisoria nel gestionale, pagata per il titolare. Si sposta.
  - **B**: già pagata e coerente, o aperta in entrambi. Nessuna azione.
  - **C**: pagata nel gestionale con metodo o data diversi. Si segnala e non si tocca. Un collegamento bancario provato vince sulla dichiarazione.
  - **D**: da pagare per il titolare, ma pagata nel gestionale. Si segnala.
  - **E**: fattura assente o abbinamento non univoco.
- Scrive solo con i writer esistenti: contanti in Cassa, assegni con addebito certo, bonifici/SDD/carta con movimento certo in banca. Senza movimento certo usa «pagata per dichiarazione, in attesa di riscontro banca», e i motori bancari la cercano dopo.
- È idempotente (una chiave per fattura e origine) e annullabile: le righe di Prima nota si **archiviano**, non si cancellano. Ha un registro.
- Accesso solo amministratore (`get_current_admin_user`) su anteprima, applica, annulla e registro.

**Nuovo, visto nel database (21/11/2026):** nessuna funzione per registrare o annullare pagamenti dichiarati. Nessuna pagina per caricare o confermare questo tipo di dichiarazione. Nel database esistono solo `pagamento_stipendio_conferma` e `ordine_pagamento` (per gli stipendi, non per le fatture).

**Stato:** da costruire in automatico. Il titolare ha stabilito (21/11/2026): tutto automatico, domande solo quando una scrittura è dubbia. Le scritture certe (gruppo A) si fanno da sole; le dubbie (gruppi C, D, E) restano in attesa di una sua conferma.

### 2.15 Assegni: carnet, registro, abbinamento

**Vecchio, visto nel codice (`app/routers/bank/assegni.py`, 2.000+ righe, 25 endpoint; `app/routers/bank/assegni_auto_match.py`; `app/routers/bank/assegni_learning.py`; pagina `GestioneAssegni.jsx`, 3.593 righe):**

- Stati, generazione del carnet, emissione, incasso, annullo, storno, rettifica, foto fronte e retro, collegamento a più fatture.
- Matcher automatico a **quattro livelli**, con vincolo sulla P.IVA del fornitore e tolleranza di mezzo centesimo:
  - L1: un assegno = una fattura, stesso importo.
  - L2: N assegni uguali dello stesso fornitore = una fattura divisa in parti uguali (finestra max 4 mesi, max 4 rate).
  - L3: 2-4 assegni di importi diversi dello stesso fornitore = una fattura.
  - L4: un assegno = 2-4 fatture dello stesso fornitore.
- Se trova più candidati validi non decide: segnala «ambiguo» nella lista da confermare.
- «Learning»: dagli assegni già collegati impara le parole chiave per fornitore (`/learn`).
- Il 28/09/2026 ha tolto abbinamenti per importo con 5 € di tolleranza, e la pulizia che cancellava con `delete_one` (dal commento del file).

**Nuovo, visto nel database (21/11/2026):**

- Funzioni presenti: carnet (`assegni_carnet_crea`, `assegni_genera_carnet`, `assegni_carnet_stato`, `assegni_carnet_foto`), emissione, compilazione, annullo, storno, rettifica, associazione a fattura, sostituzione, riconciliazione con la banca, controllo, riassegnazione. Copre quasi tutte le operazioni del vecchio.
- Abbinamento automatico (`assegni_aggancia_esatti`, definizione di 3.102 caratteri, letta per intero): due soli inserimenti.
  - Primo: un assegno = una fattura, stesso importo al centesimo, solo movimenti dal 2026.
  - Secondo: un movimento = una sola fattura candidata, data entro 150 giorni prima, esclusi i fornitori marcati «non si paga».
- **Non trovo i livelli 2, 3 e 4** (gruppi uguali, somma, un assegno per più fatture). Nessuna funzione «learning» per fornitore.
- **Non trovo una cancellazione di pulizia** (il vecchio la aveva). Va bene così: la regola del gestionale è non cancellare.
- Le funzioni hanno la stessa sicurezza (`ammesso()` per gli utenti autenticati).

**Stato:** la parte base è fatta. I livelli 2-4 sono costruiti (vedi 2.16). Resta da decidere l'apprendimento per fornitore (vedi 2.25, punto 8).

**Scheda B5. Assegni: livelli 2-4 (media).** Costruita e applicata al database il 21/11/2026 (migrazione `0570`); non ancora collegata all'import della banca.

### 2.16 Assegni: misura e costruzione dei livelli 2-4 (21/11/2026)

Misurato nel database nuovo (sola lettura): **6 assegni del 2026 non ancora collegati**. Nessuno ha più di un'operazione (`volte = 1`). La tabella delle righe assegno-fattura (`assegni_fatture`) ha **0 righe**. Quindi oggi **nessun caso** ricadrebbe nei livelli 2, 3 e 4 (gruppi uguali, somma, un assegno per più fatture).

**Costruito (21/11/2026) e applicato al database:** `supabase/migrations/0570_assegni_gruppi_e_somme.sql` nel ramo `audit-unito` (il file si chiamava `0560` prima della fusione con la posta, che ha già preso `0560`).

- `assegni_gruppi_proposte()`: sola lettura. Trova i gruppi e le somme (livelli 2 e 3: una fattura = 2-4 assegni dello stesso fornitore; livello 4: un assegno = 2-4 fatture). Propone solo le combinazioni **uniche**: se ce ne sono più di una, non propone nulla.
- `assegni_gruppi_applica()`: scrive in `banca_collegamenti` solo le proposte, con esito «automatico» e il motivo. Non cancella niente.
- Limite: massimo 10 elementi per gruppo, finestra di 150 giorni, tolleranza 0,005 € per elemento.

**Verifica fatta (21/11/2026):**

- Sintassi e compilazione: riuscite, dentro una transazione annullata con ROLLBACK. Nel database non è rimasto nulla.
- Esecuzione sui dati reali (sola lettura): **0 proposte**. Coerente con i dati: nel database non ci sono assegni non collegati con fornitore.
- **Non verificata** sui casi veri: nessun caso reale per ora. Va provata con dati di prova in un ramo Supabase prima di applicarla.
- **Applicata** al database il 21/11/2026 (solo creazione delle due funzioni; nessun dato scritto). Verificato dopo: funzioni presenti, 0 proposte, 0 collegamenti automatici.
- **Non ancora automatica**: nessun automatismo la chiama. Va agganciata all'import della banca, da decidere.
- **Nel repository**: il file `0570` è nel ramo unito (vedi intestazione). Il caricamento su GitHub dipende dal permesso di scrittura (vedi sezione 2.27).

### 2.17 PagoPA: ricevute e associazioni

**Vecchio, visto nel codice (`app/routers/pagopa.py`, 536 righe; `frontend/src/pages/GestionePagoPA.jsx`, 869 righe):**

- Carica le ricevute (`/ricevute/upload`) e le elenca (`/ricevute`).
- Cambia la natura del pagamento (`/ricevute/{id}/natura`): per esempio multa, tributo, cartella.
- Associa a mano una ricevuta a un verbale o a una cartella (`/ricevute/associa-manuale`).
- Associa in automatico (`/auto-associa`).
- Cerca i movimenti di banca compatibili (`/cerca-movimenti-pagopa`).
- Notifica le cartelle (`/cartelle/{id}/notifica`), statistiche (`/stats`) e movimenti dell'Agenzia delle Entrate (`/movimenti-agenzia-entrate`).

**Nuovo, visto nel database e nel codice:**

- Pagina «PagoPA» che legge soltanto: funzioni `pagopa_leggi` e `pagopa_mese`, vista `pagopa_pagamenti_elenco`. Il commento in pagina dice «pagamenti letti dalle ricevute».
- **Mancano**: cambio della natura, associazione manuale a verbale o cartella, associazione automatica, ricerca dei movimenti di banca, notifica delle cartelle.

**Stato:** da costruire la parte di associazione. Serve prima verificare sui dati quante ricevute restano senza associazione nel nuovo (non ancora misurato).

### 2.18 PayPal: movimenti e collegamenti

**Vecchio, visto nel codice e nella pagina (`frontend/src/pages/RiconciliazionePaypal.jsx`, 407 righe):**

- Stati di ogni pagamento PayPal: «Associata validata», «Da rivalidare», «Non associata», «Nessuna prova bancaria».
- Collega a mano un pagamento a un addebito in banca («Collega a un addebito in banca», «Collega questo»).
- Mostra la prova bancaria, o scrive che manca.
- Unifica le fonti duplicate («Fonti duplicate unificate»), con la fonte API o il file.

**Nuovo, visto nel database e nel codice:**

- Pagina con l'elenco dei movimenti e tre filtri (anno, tipo, controparte o email). Totali di entrate, uscite e tariffe. Legge soltanto.
- Il collegamento automatico esiste nel database (`banca_collega_paypal`, `aggancia_paypal_banca`), ma **la pagina non mostra lo stato** del collegamento (associata, da rivalidare, non associata).
- Generazione dell'estratto PayPal del mese (`paypal_estratto_documento`): c'è.
- Non ho trovato il collegamento manuale e l'unificazione delle fonti duplicate. Da verificare su dati reali prima di costruirli.

**Stato:** da completare: far vedere lo stato dei collegamenti in pagina. Il collegamento automatico va verificato con un caso reale.

### 2.19 Prima nota: pagina e riepilogo (parziale)

**Vecchio:** `frontend/src/pages/PrimaNota.jsx` (2.838 righe). Dalle etichette visibili: vendite e accrediti SumUp, quadratura con l'estratto SumUp, riferimenti dei payout, pagamento parziale, rimborsi, dare e avere, archivio della traccia del lotto. Il riepilogo mensile (`PrimaNotaRiepilogo.jsx`, 32 righe) ha IVA, pagamenti elettronici e chiusure POS, accrediti bancari e chiusure Numia.

**Nuovo, visto nel database e nel codice:** inserimento (`prima_nota_inserisci`), prima nota da report (`prima_nota_da_report`), pagine «Verifica e pulizia» (doppioni e registrazioni senza fattura né movimento) e «Saldi per registro» (disponibilità contabile dal 2026).

**Stato:** parziale. Non ho ancora confrontato la quadratura SumUp e il dare/avere della pagina vecchia con il nuovo. Da fare prima di dare un giudizio.

### 2.20 Documenti: archivio (decisione già presa)

Il titolare ha già deciso il 18/11/2026: «Archivio documenti» non gli serve e va eliminata nel nuovo. Il vecchio `Documenti.jsx` (521 righe) è proprio l'archivio con filtri per categoria, stato e «Da collegare». Nel nuovo la funzione va eliminata come da decisione, senza sostituzione.

### 2.21 Stipendi: bonifici contro cedolini

**Vecchio, visto nel codice (`RiconciliazioneUnificata.jsx`, ramo «Stipendi»; `app/routers/operazioni_module/smart.py`, funzione `cerca_stipendi_per_associazione`):**

- Elenca i bonifici degli stipendi e i cedolini del mese. Chi usa la pagina sceglie la modalità: **acconto, saldo o multiplo**.
- Un dato incoerente resta sospeso: la conferma è bloccata finché non si sceglie la modalità.
- Ogni abbinamento è un clic del titolare.

**Nuovo, visto nel database (`abbina_cedolini_pagamenti`, definizione letta):**

- **Abbinamento automatico** a livelli: esatto (cedolino e acconto con lo stesso importo, entro 20 giorni prima e 75 dopo), somma, finanziamento, lontano. Scrive in `cedolini_abbinamenti` con un numero di giro.
- Ogni giro rende invalidi i giri precedenti (`valido = false`): il risultato è sempre quello dell'ultimo giro.
- Le righe incerte sono in stato «da confermare» (`certezza`). Su queste la pagina mostra «È giusto» e «Non è stipendio» (con il motivo).
- Accesso: solo per utenti ammessi o per il servizio.

**Stato:** il nuovo fa già più del vecchio (automatico, con i livelli). Da verificare: quanti abbinamenti restano «da confermare» dopo un giro reale, per dire quanti dubbi restano al titolare.

**Punto di attenzione:** la pagina usa `confirm()` e `prompt()` del browser per «È giusto» e «Non è stipendio». Va bene per un caso alla volta, ma non sul telefono in serie. Da valutare con la tua regola (domande solo sui dubbi).

### 2.22 Riepilogo mensile (parziale)

**Vecchio:** `frontend/src/pages/PrimaNotaRiepilogo.jsx` (32 righe). Per ogni mese: giorni registrati, pagamenti elettronici e chiusure POS, accrediti bancari e chiusure Numia (differenza banca meno POS), IVA del mese dal motore IVA canonico.

**Nuovo:** non ho ancora confrontato il riepilogo. Esistono `dashboard_riepilogo`, `alert_riepilogo` e `finanziaria_riepilogo` nel database. Da verificare: se coprono il riepilogo mensile del vecchio.

**Stato:** non verificato. Da completare.

### 2.23 Conti (non chiaro)

Nel menu nuovo «Conti» è una voce della sezione banca (`s3/conti`, legge la tabella `conti`: banca e IBAN). Nel vecchio non ho trovato una voce «Conti» con questo significato: ho cercato nel menu (`navigation.config.js`) e non c'è. Il vecchio ha il «Piano dei conti» (`PianoDeiConti.jsx`, 820 righe), che nel nuovo esiste come pagina separata (`p-pianoconti`).

**Stato:** da chiarire con il titolare: intendeva le schede dei conti correnti (banca), o il piano dei conti?

### 2.24 Piano dei conti

Nel nuovo esiste la pagina (`p-pianoconti`). Il vecchio ha 820 righe, con ricategorizzazione con AI e bilancio. Confronto da fare: non ancora fatto.

### 2.25 Cosa importare dal vecchio (regola del 21/11/2026)

Regola del titolare: dove il nuovo è migliore, resta il nuovo. Dove il vecchio ha regole più precise o automatiche, si importa il **ragionamento** (logica, stati, controlli), non i dati.

**Da importare (il vecchio è più preciso):**

1. **Controlli di anomalia** (vecchio `analizza_anomalie_banca`): movimento duplicato per impronta, «riconciliato senza collegamento», allocazione alle fatture che non torna con l'importo. Il nuovo non li ha. Vedi 2.11.
2. **Abbinamento solo per importo** (fatture estere, vecchio): quando c'è un solo candidato per importo ma il nome non coincide, il vecchio scrive «Solo importo: verifica necessaria». Nel nuovo non viene abbinato per nulla. Da importare come caso **incerto**: un candidato unico con sola corrispondenza di importo finisce nella lista da confermare, non viene scartato. Vedi 2.13.
3. **Stati dei pagamenti PayPal** (vecchio): «Associata validata», «Da rivalidare», «Non associata», «Nessuna prova bancaria». Il nuovo abbina in automatico ma non mostra lo stato. Da importare la logica di stato. Vedi 2.18.
4. **Gruppi A-E dei pagamenti confermati** (vecchio): il nuovo non li ha. Da importare la classificazione (chi si sposta, chi si segnala). Vedi 2.14.
5. **Natura e associazione PagoPA** (vecchio): cambio della natura, associazione manuale e automatica, ricerca dei movimenti. Da leggere il dettaglio di `auto-associa` in `app/routers/pagopa.py` prima di importarlo. Vedi 2.17.
6. **Categorie di causale** (vecchio, 15 nature, «ambiguo» se la causale ne dice due): è già nella scheda B1. Vedi 2.3.
7. **Rifiuto delle regole troppo generiche** (vecchio, `_PAROLE_GENERICHE_BANCARIE`): una regola fatta solo di parole come «commissione», «bonifico» o «addebito» viene rifiutata. Il nuovo accetta qualunque regola di almeno 3 caratteri. Da importare nella scheda B1 e nelle «Regole banca». Vedi 2.5 e 2.8.
8. **Apprendimento per fornitore** (vecchio, `assegni_learning.py`, automatico): impara le parole chiave per fornitore dagli assegni già collegati. Il nuovo non ce l'ha. Decisione da prendere con i dati: nel 2026 non ci sono assegni con fornitore non collegato (vedi 2.16), quindi oggi non serve; si importa la logica quando compare un caso. Vedi 2.15.
9. **Esclusione dalla coda con motivo** (vecchio, `_ignora_movimento`): ogni esclusione ha un motivo e, per il duplicato, il movimento da conservare. Il nuovo non ha questo concetto. Da importare nella forma del motivo; la domanda aperta (il movimento escluso resta visibile o sparisce) è in 2.11 e in 2.27.

**Da non importare (il nuovo è migliore):**

- **Stipendi**: il nuovo abbina in automatico con livelli (esatto, somma, finanziamento, lontano). Il vecchio chiede una scelta a ogni caso. Resta il nuovo. Vedi 2.21.
- **Assegni, abbinamento base**: il nuovo ha già il livello 1 automatico. Dal vecchio importati solo i livelli 2-4, già costruiti in migrazione 0570. Vedi 2.15-2.16.
- **Fatture estere con nome del fornitore**: il nuovo abbina in automatico con più controlli (importo, date, nome). Resta il nuovo. Vedi 2.13.

### 2.26 Chiusura del giro (21/11/2026): risultati

**PagoPA, logica di `auto-associa` (vecchio, `app/services/pagopa_receipts.py`, `find_bank_movement`):**

- Cerca il codice della bolletta (CBILL o IUV) nella descrizione del movimento.
- Importo uguale al centesimo.
- Il movimento deve essere un'**uscita** (un rimborso con lo stesso codice non vale).
- Deve esserci **un solo** candidato. Se sono due o più, non associa.
- Secondo tentativo con l'addebito totale (la banca addebita l'importo netto e la commissione a parte).
- Il nuovo non ha questa logica: la pagina PagoPA legge soltanto. **Da importare** come automatismo, con queste regole.

**PayPal, stati (vecchio, `app/routers/paypal_statements.py`):**

- «Associata validata»: il collegamento ha numero fattura, importo al centesimo e il fornitore in prova. Oppure: fornitore, importo e data entro 120 giorni, tutti univoci.
- «Da rivalidare»: c'è un collegamento ma le prove non bastano.
- «Non associata»: nessun collegamento.
- **Da importare** nel nuovo come stato calcolato, senza toccare i dati.

**Quadratura SumUp (vecchio, `app/routers/prima_nota_module/banca.py`, `_quadratura_estratto_sumup`):**

- Confronta la variazione del saldo dell'estratto con la variazione della prima nota, nello stesso periodo.
- Elenca le righe **da registrare** e le righe di prima nota **senza estratto**.
- Lo scarto che resta dopo queste voci va dichiarato, non nascosto.
- Il nuovo non ha questa quadratura (nessun testo «quadratura» nella pagina). **Da importare**.

**Riepilogo mensile (vecchio, `PrimaNotaRiepilogo.jsx`):**

- Il nuovo ha `dashboard_riepilogo`: conta le righe di prima nota per registro dal 2026, i conteggi delle fatture per stato e dei documenti. Non ha il riepilogo del mese (POS, Numia, IVA).
- **Mancante**: il riepilogo mensile. Il confronto della differenza banca-POS esiste solo nella pagina «Coerenza POS».

**Conti (visto sullo schermo del nuovo, 1440 px):**

- È la lista dei conti correnti: banca, IBAN, numero di estratti e movimenti, ultimo saldo, e un avviso «salti di saldo» (per esempio su un conto BNL).
- Nel vecchio non c'è una pagina con questo nome: il confronto resta da chiarire con il titolare (vedi 2.23).

**Vista a 390 px (pagina «Banca» e tutte le altre):**

- **Non verificata.** Il ridimensionamento della finestra del browser non ha funzionato (lo schermo è ancora 1440 px), per la seconda volta.
- Serve una prova su telefono reale, oppure un browser con la vista telefono.

**Resta aperto:**

- Prima nota: la quadratura SumUp (da importare, vedi sopra) e il resto della pagina vecchia, non ancora confrontato.
- PayPal: la pagina nuova non mostra gli stati; da importare (vedi sopra).

### 2.27 Aperti, domande e prossimi passi (versione unita, 21/11/2026)

**Domande per il titolare** (anche in `docs/PROMEMORIA_APERTI.md`; per le domande si usa solo la regola «domande solo sui dubbi»):

1. **Escludi dalla coda**: il movimento escluso resta visibile in una lista a parte, oppure sparisce dalla coda? (2.11)
2. **Fatture estere, incerti**: vuoi il candidato più probabile già scelto con un solo tasto «Conferma», oppure la lista di tutti i candidati senza preferenza? (2.13)
3. **Conti**: intendevi le schede dei conti correnti (banca) o il piano dei conti? (2.23)

**Da fare, in ordine:**

- Import della logica di PagoPA (2.17, 2.26), stati PayPal (2.18, 2.26), quadratura SumUp (2.19, 2.26), rifiuto delle regole generiche (2.25, punto 7).
- Costruire i pagamenti confermati in automatico (2.14): solo le scritture certe si fanno da sole, le dubbie chiedono conferma.
- Fatture estere: richiamare l'abbinamento all'arrivo di estratti e carte (gap 1 e 2 in 2.13).
- Stipendi: sostituire `confirm()` e `prompt()` della pagina con conferme in pagina (2.21).
- Riepilogo mensile (POS, Numia, IVA) (2.22).
- Documenti: eliminare la pagina «Archivio documenti» (decisione del 18/11, 2.20).
- Viste a 390 px: **non verificate**. Prova su telefono reale o con browser in vista telefono.

**Permessi:** il push su GitHub richiede il permesso di scrittura sul deposito ImpresaSemplice. Se manca, il lavoro resta nel ramo locale `audit-unito`; l'esito è in `docs/REGISTRO_RIORDINO.md`.
