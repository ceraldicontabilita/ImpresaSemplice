# ImpresaSemplice: passaggio di consegne

> **Storico, superato (12/11/2026).** I passaggi di consegne in uso sono in `docs/HANDOFF_*.md`; l'elenco aggiornato è in `docs/INDICE.md`. Le regole del titolare qui sotto vanno lette insieme a `docs/AGENT_RULES.md`, che prevale se c'è differenza. In questo file il commit diretto su `main` «senza pull request» vale solo per chi lavora senza un ramo assegnato.

Documento per una nuova chat. Aggiornato il **12/11/2026**: i numeri della sezione 4 sono stati letti dal database quel giorno.
Lingua: sempre italiano. Titolare: Vincenzo Ceraldi (bar «Ceraldi Caffè», Napoli), lavora dallo smartphone.

**Come usarlo.** Leggi le sezioni 1 e 2: non si ricomincia da capo e non si rinegozia ciò che c'è scritto. Poi `docs/AGENT_RULES.md` (regole dettagliate, sezioni ImpresaSemplice del 12/11/2026) e `docs/PIANO_TRIBUTI.md`. Se una richiesta va contro le regole: fermarsi e chiedere.

---

## 1. Regole del titolare (non negoziabili)

### Dati e Drive
1. I dati entrano **solo dagli originali su Drive (XML/PDF)** letti dal nuovo sistema. Dal vecchio GestionaleCloud non si copia nessun dato; se ne può leggere la logica.
2. I documenti nuovi vanno in «ImpresaSemplice/00 DA LEGGERE». Il sistema li legge ogni 5 minuti e li sposta da solo. **Non spostare né rinominare a mano** i file dentro ImpresaSemplice. Ciò che è stato spostato in ImpresaSemplice è già letto.
3. **Non cancellare niente.** Le copie vanno in «Copie da eliminare» e le cancella lui.
4. I documenti non leggibili o di tipo diverso da quello cercato **non si scartano mai**: si conservano, perché possono servire ad agganciare altri documenti arrivati dopo (estratti ALD, Equitalia, avvisi INPS, quietanze, carta Nexi).
5. Gli Excel non si importano: si leggono PDF (o al massimo txt/json). I pagamenti caricati dagli Excel vanno eliminati.
6. I giri Drive del vecchio gestionale restano spenti. Il Cestino di Drive non si legge.
7. Un **estratto conto entra solo se saldo iniziale + movimenti = saldo finale, al centesimo.**
8. Tutte le fatture e tutti i corrispettivi devono entrare, anche del 2024 e prima. Fatture ed estero: dalla posta entrano solo le fatture estere; le italiane arrivano da PEC/XML; le copie di cortesia non si salvano.
9. Corrispettivi: nello stesso giorno ce ne possono essere più d'uno. Conta il numero progressivo di chiusura: stesso numero = duplicato; numero diverso = si inseriscono tutti. Un XML dei corrispettivi è valido anche se il venduto supera i pagamenti: si registra e si segnala con colore diverso.

### Contabilità
10. **La contabilità parte dal 2026.** Fatture e corrispettivi degli anni precedenti sono dati storici (statistiche e confronti) e **non entrano nei calcoli di pagato/non pagato né in cassa o banca.**
11. Registrazioni sempre alla **data del fatto** (fattura, pagamento, bonifico), mai alla data in cui il pagamento viene trovato.
12. Cassa: il saldo al 1° gennaio lo inserisce lui. Se durante il giorno anticipa contanti e la sera la cassa torna positiva, va bene; se resta negativa è un finanziamento soci per quella data.
13. **Doppi pagamenti** (fattura, cedolino, F24, verbale pagati due volte): segnalare e ricordare di chiedere il rimborso; se si trova il rimborso, chiudere la segnalazione e confermare lo storno.
14. Terminologia: «dilazione» = rateizzazione dei debiti INPS; «rateizzazione» = rate delle cartelle dell'Agenzia delle Entrate-Riscossione. Sono cose diverse. Si dice «cedolino», non «busta paga». «Prestito» = anticipo della società a un dipendente, non è finanziamento soci.
15. Cedolini: entrano solo dal 2023; per Valerio e Vincenzo Ceraldi anche dicembre 2022. I precedenti vanno in «Copie da eliminare». I Libri Unici multipagina si dividono per codice fiscale. L'eccedenza di un bonifico va nel partitario del dipendente.
16. F24 e verbali si tengono dal 2015. F24 con chiave unica = protocollo telematico. Dal cassetto fiscale servono le quietanze dal 2015, un documento per mese, anno e codice tributo (pagato e mancante); i codici tributo si pagano ogni mese. 770 dal 2015.
17. **POS**: serve solo il totale del giorno, mai il dettaglio delle transazioni. Totale ufficiale dall'XML dei corrispettivi. Per la banca vale l'incasso Numia (dai file «Commissioni», accredito al lordo, commissioni con fattura a parte) e, da inizio agosto 2026, l'API SumUp. Le chiusure si scrivono dall'API SumUp, non dall'estratto. L'XML va solo in «Coerenza POS».

### Fisco (regole del vecchio AGENT_RULES §4)
18. La quietanza da sola prova il pagamento. **Nessun aggancio per solo importo/data.** Avviso bonario: 30/60/90 giorni, sospensione 1 agosto–4 settembre, sanzione ridotta 10% fino al 31/08/2024 poi 8,33%, codici 9001/9002, codici sanzione 8906 prima del 03/07/2023 poi 8947. Azioni sulla riga: Paga / Chiedi correzione CIVIS / 770 integrativo / Da verificare. Una cartella è una posizione strutturata: prima si controlla se il tributo era già pagato o ravveduto. Piano → rate solo dalla lettera di accettazione. Lo stato del fascicolo è quello del pezzo peggiore. La LIPE prevale. Nessun «omesso» senza una fonte che quantifichi il dovuto.
19. Cartelle esattoriali: non si accetta «da verificare/da pagare» quando il pagamento c'è. Si ricontrollano tutte, si agganciano i pagamenti alle cartelle e le ricevute si cercano nella posta.

### Lotti
20. Un solo **nome nostro** si unisce ai prodotti di più fornitori; il FIFO sceglie il lotto più vecchio tra tutti quelli uniti a quel nome. Ogni prodotto nuovo che entra deve essere associato a un nome del dizionario (coda «da associare»); prima il titolare sceglie quali fornitori vendono merce, poi in coda vanno solo i loro prodotti.
21. Le fatture XML diventano **carichi di magazzino dal 1° settembre 2026**; le precedenti servono solo al dizionario.
22. **Tracciabilità**: sull'etichetta si stampa solo il consumo **registrato** allo scarico della produzione. «Il FIFO di oggi non è prova di cosa si è usato in una produzione passata»: mai usarlo per ricostruire una produzione storica. Proposta di dizionario scritta «(catalogo, da verificare)». Dato mancante = vuoto.
23. Ricette: impasto base + altre ricette base (crema, bagna/punch); si modifica una ricetta e si ritrova ovunque. Le varianti mostrano gli ingredienti della base e contengono solo gli **extra per singolo pezzo**. Il sistema calcola i pezzi (peso impasto ÷ peso pezzo). La bagna si prepara come lotto al mattino; producendo si scalano ingredienti, rateo di bagna assorbita e punch rimasto. Ingredienti da fattura XML o carico manuale (anche senza fattura, con scontrino). Ricettario da correggere con nomi normalizzati del dizionario, con file separato interattivo (foto, ricetta, ingredienti, scrittura predittiva).
24. Magazzino: bottiglie e merce del bar scendono con la Lavagna; merce del laboratorio dalla produzione delle ricette. Inventario generale 2026 con giacenza contata, durata, scorta minima, collegato al carrello.

### Menu e B&B (vecchio AGENT_RULES §8)
25. Un prodotto condiviso da Menu/Lotti/B&B/Cassa, codice PRD-000123 assegnato dal database. Prodotti prodotti: gestiti da Lotti/ricette; non prodotti: gestiti dal Menu. Prezzi banco e tavolo mai copiati l'uno nell'altro. Allergeni: proposti in automatico ma sempre da confermare (mancante ≠ nessuno). Preparazioni interne (bagne, impasti) fuori dal Menu. Nomi senza «(base)» e «(variante di …)». B&B: wallet, QR ospite/asporto, offerte 4/5/6/7/12 € dai prezzi banco del Menu.

### Interfaccia
26. Un unico modello grafico per ERP, Lotti, Menu, HR, B&B. Bottoni (Salva, Indietro) sempre in vista, mai in sottopagine; caratteri non piccoli; niente chiaro su chiaro. Testate compatte. **Importi a mano: si apre il tastierino numerico. Date sempre gg/mm/aaaa.** A una mano: dove possibile si toccano valori proposti invece di digitare. A 390 e 840 px.
27. Le proposte di pagine si mostrano come **artefatti visivi (schermate)**, altrimenti non le capisce.

### Lavoro
28. **Non si creano pull request**: si lavora direttamente su main nel repository ImpresaSemplice; ogni migrazione applicata si salva nel repository con lo stesso nome.
29. Prima della scrittura in produzione, anteprima. Un solo filo di lavoro. «Fatto» = pagina aperta in produzione, azione eseguita, dato giusto dopo il refresh. Prima di un lavoro lungo si dice quanto costa. Se non si può consegnare una correzione funzionante, dirlo e fermarsi.
30. **Verificare sui dati prima di affermare.** Non chiedergli informazioni che stanno nei documenti. Non fargli ripetere regole già scritte. Dire un giudizio sincero sulle idee e sui video che porta, e implementare quelli utili.
31. Non chiedere di cambiare il PIN né di revocare il token Telegram. Togliere la verifica MFA e non riproporla. Su Render c'è un solo workspace: non chiedere quale.

---

### Aggiunte del 12/11/2026
32. **Regola unica dei lettori**: ogni file si legge una volta; un documento letto va subito nella cartella del suo tipo; uno non letto resta dov'è con il **motivo davanti al nome del file** (RIGHE MANCANTI, NON QUADRA, SALDO NON LETTO, DEBITO O CREDITO NON CHIARO, DATA NON LETTA, IBAN NON LETTO, DA DIVIDERE PER DIPENDENTE, CODICE FISCALE NON LETTO, MESE NON LETTO, FATTURA NON DELLA SOCIETÀ, CORTESIA SENZA XML, ESTERA TOTALE NON LETTO, ESTERA DATI MANCANTI, ESTERA CON IVA, NON LETTO). Un titolo nuovo si aggiunge solo in `titolo_anomalia`.
33. **Documenti di altri contribuenti** (familiari) → «File personali/…». Michele Ceraldi (CF CRLMHL50R01F352F) → «File personali/Michele Ceraldi». CF della società: 04523831214.
34. **Da eliminare** (vanno in «Copie da eliminare/…», li cancella il titolare): file metadato delle fatture, fatture di cortesia (solo se l'XML è già letto, altrimenti «CORTESIA SENZA XML»), anche le fatture stampate dall'XML; scansioni senza testo; immagini JPEG/PNG/TIFF di tutto il Drive; cedolini prima del 2023; copie identiche.
35. I documenti che nessuna regola riconosce si mostrano al titolare **a gruppi** (nome e prime righe) con la cartella proposta: lui conferma e la regola si scrive.
36. **Tributi**: dovuto dal 770; senza 770, provvisorio dal modello F24 del commercialista (posta di Marotta, Ferrantini, Grazia dello Studio Ferrantini), segnato «provvisorio»; pagato solo con quietanza; regola del centesimo anche sull'F24; lo scarto si calcola solo per il 1040. Pagine fiscali in sola lettura.
37. **Fatture estere**: entrano sempre in contabilità, vanno agganciate al pagamento (banca, carta o PayPal) **anche le storiche**, e quelle dal 2026 vanno sempre segnalate al commercialista (integrazione/autofattura allo SDI, TD17 servizi, TD18 beni UE, entro il 15 del mese dopo la ricezione). Dalla posta entra il PDF in «00 DA LEGGERE» col nome «aaaa-mm-gg_mittente_file.pdf».
38. **PayPal e SumUp**: PayPal da estratti PDF e da API, con la catena fattura → PayPal → banca o carta; POS dall'API SumUp. Le credenziali le mette il titolare come segreti Supabase, mai in chat o nei file.
39. «Procedi, non chiedere»: con una scaletta concordata si va avanti da soli; si chiede solo per decisioni che spettano al titolare.


---

## 2. Ruoli e sicurezza

- Si lavora **direttamente su main** di ceraldicontabilita/ImpresaSemplice. Le migrazioni si applicano con `apply_migration` sul progetto Supabase e si salva **lo stesso file** in `supabase/migrations` (numerazione progressiva, ultima 0052). Prima di applicare: leggere il file e controllare che non ricrei policy o viste esistenti; per cambiare le colonne di una vista serve `drop view` + `create view`.
- Prima di scrivere un lettore nuovo: **prova a secco** con funzioni in `pg_temp` dentro `execute_sql`, sui documenti veri, poi la migrazione.
- **Segreti**: mai in chat, nei file o nel codice. La chiave del service account Google è già in Supabase. Le chiavi PayPal e SumUp le mette il titolare (Supabase › Edge Functions › Secrets). La creazione dei segreti da parte dell'assistente è stata **negata dal sistema**: non aggirarlo.
- **Gmail**: in sola lettura, solo mittenti attendibili; niente bozze, etichette o spostamenti. Il connettore è sull'account ceraldigroupsrl@gmail.com. Le mail automatiche di Anthropic non sono visibili dal connettore.
- Il vecchio GestionaleCloud (repo ceraldicontabilita/GestionaleCloud, copia in /home/claude/gestionalecloud) si **legge** per capirne la logica; da lì non si copiano dati e non si tocca.
- Commit: messaggio in italiano, con in fondo
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` e `Claude-Session: <link della sessione>`.

## 3. Coordinate

| Cosa | Valore |
|---|---|
| Repository | ceraldicontabilita/ImpresaSemplice, ramo main (copia di lavoro /home/claude/impresasemplice) |
| Supabase | progetto `qswbzkfyphpzivjogthe` |
| Sito | https://impresasemplice.onrender.com (Render srv-dbptip15efls73913umg), si pubblica da solo a ogni commit; pagina unica `public/index.html` |
| Accesso al sito | ceraldicontabilita@gmail.com |
| Drive | cartella «ImpresaSemplice»; i nuovi documenti in «00 DA LEGGERE» (id `1txK2Iwzk3M5ViYXKs6IrV8LVPWjaApzb`, anche in `impostazioni`) |
| Funzioni edge | `drive-estratti`, `drive-fatture`, `drive-ordina` (sposta e rinomina su Drive, immagini), `fattura-xml`, `paypal-sync`, `sumup-sync` |
| Chiamata delle funzioni | `public.avvia_ordina(azione, limite)` e `public.avvia_funzione(nome, corpo)`, con la chiave `chiave_giro` di `impostazioni` |

## 4. Stato verificato del database (12/11/2026)

67 migrazioni applicate, ultima `paypal_api_aggancio_0052`. Tutto il codice è su main e pubblicato.

| Dato | Quantità |
|---|---|
| documenti | 29.577 (senza categoria: 2.415) |
| fatture XML / corrispettivi | 6.689 / 1.309 |
| estratti conto / movimenti banca | 49 / 12.763 |
| F24 (di cui quietanze) / modelli F24 del commercialista | 863 (355) / 324 |
| cedolini | 646 (31 dipendenti) |
| dichiarazioni 770 | 24 |
| righe Tributi (codice e periodo) | 1.254 |
| fatture estere | 31 (9 del 2026, le altre storiche) |
| avvisi aperti | 16 (per il commercialista e per il titolare) |
| PayPal: estratti / movimenti | 23 / 322 (dal 12/02/2023 al 28/02/2026) |

Giri automatici (pg_cron): leggi-f24, leggi-f24-modelli, leggi-cedolini, inventario-pdf, giro-estratti, giro-fatture, riconosci-documenti, riconosci-cortesia, leggi-fatture-estere, leggi-paypal, ordina-nuovi, ordina-sposta, ordina-pulizia, ordina-immagini, paypal-sync, sumup-sync (orari sfalsati per evitare blocchi).

### Cosa c'è (migrazioni principali)
- **0028–0032**: collegamenti banca-fatture, tracciabilità Lotti, sicurezza dei collegamenti, lettura 770 e cartelle, tributi dalle quietanze.
- **0033–0036 Tributi**: vista `tributi_dovuto_versato` (dovuto dal 770, altrimenti provvisorio dai modelli F24 della posta; pagato con quietanza; scarto solo 1040 con `interessi_legali`), tabelle `f24_modelli` e `f24_modelli_righe`.
- **0037–0049 Drive e riconoscimento**: titolo con il motivo, file personali, regola unica dei lettori, cedolini (Libri Unici divisi per dipendente), quietanze di stampa, sportello, immagini, `classifica_testo` con tre giri di regole confermate dal titolare.
- **0050 Fatture estere**: `analizza_fattura_estera`, `leggi_fatture_estere`, tabelle `fatture_estere`, `fatture_estere_scartate`, `avvisi`; vista `fatture_estere_elenco`.
- **0051–0052 PayPal e SumUp**: `analizza_paypal`, `carica_paypal_estratto`, `leggi_paypal`, `aggancia_paypal_banca`, `dopo_paypal_api`; tabelle `paypal_estratti`, `paypal_movimenti`, `sumup_transazioni`, `sumup_versamenti`; vista `sumup_giorni`.

### Risultati da sapere
- PayPal: 84 dei 89 versamenti dal conto agganciati all'addebito «PAYPAL EUROPE» su BPM; 3 restano (due da 36,40 € nello stesso giorno hanno due candidati).
- Fatture estere agganciate: 2 a PayPal (Flaschenland 11/2023, MongoDB 12/2025), 2 Microsoft a BNL. Le MongoDB 2026 aspettano l'API PayPal; Indeed, TarghetDirect, Fokus, Microsoft 2025 aspettano il lettore degli estratti delle carte.
- Delle 9 fatture estere del 2026, 7 hanno la scadenza di integrazione già passata: segnalato al titolare. Una fattura SumUp (13,30 €) ha IVA italiana addebitata (2,40 €): da chiedere al commercialista.
- Le funzioni `paypal-sync` e `sumup-sync` rispondono «non configurata» finché il titolare non mette i segreti.

## 5. Sito (public/index.html)

Schede costruite: Acquisti e vendite › Fatture, **Fatture estere**, Cassa; Banca › Conti; Documenti › Caricamento; Fisco › **Tributi**, F24, 770; Personale › Paghe; Lotti › Fornitori e dizionario, Ricette; Menu › Prodotti. Le altre schede sono segnaposto nel codice (array `SEZIONI`).
Per aggiungere una scheda: voce in `SEZIONI` con `pannello`, un `<div id="p-…">`, il nome del pannello nell'elenco che mostra/nasconde i pannelli in `scheda()` e il caricatore in `caricatori`. Le pagine leggono viste e non scrivono dati fiscali.
Controllo grafico: Playwright con un finto `window.supabase` (vedi /tmp/prova_pag, da ricreare), a 390 e 840 px, senza scorrimento orizzontale.

## 6. Da fare, in ordine

1. **Titolare**: mettere i segreti `PAYPAL_CLIENT_ID`, `PAYPAL_CLIENT_SECRET`, `SUMUP_API_KEY` (dal vecchio servizio Render › Environment) in Supabase › Edge Functions › Secrets; poi verificare `paypal_movimenti` con fonte «api», `sumup_transazioni` e l'aggancio delle MongoDB 2026.
2. **Lettore degli estratti delle carte** (Nexi e BNL, circa 130 PDF su Drive in «Carte di credito» e «POS e pagamenti elettronici»): stessa regola del centesimo; poi aggancio delle fatture estere pagate con carta e dei finanziamenti PayPal con carta.
3. **Prima nota banca e riconciliazione**: versamenti SumUp ↔ banca, totali POS del giorno, aggancio generale movimento ↔ documento (tre esiti: da solo con un solo candidato, chiede al titolare, aspetta).
4. **Posta automatica**: aspetta le credenziali Gmail che il titolare mette in Supabase; nel frattempo le fatture estere e i modelli F24 si cercano con il connettore e si copiano in «00 DA LEGGERE».
5. Copie di sportello F24 che non quadrano (89): serve un risolutore con i totali di sezione, come per i modelli.
6. Cedolini: 7 Libri Unici del vecchio formato da dividere, 38 con il mese non letto.
7. Documenti senza categoria (2.415, di cui circa 860 file metadato già destinati alla cancellazione): nuovi giri di regole, mostrando i gruppi al titolare.
8. Lotti (magazzino dal 1/9/2026, produzione, etichette, HACCP), Menu, B&B, Oggi › Da fare, Bilancio, Personale, Impostazioni.

## 7. Errori già fatti, per non ripeterli
- Affermare numeri senza averli controllati. Verificare sempre sul database prima di scrivere.
- Una scheda aggiunta in `SEZIONI` ma non nell'elenco dei pannelli di `scheda()` non si vede (era successo a Tributi).
- In PL/pgSQL `array || 'testo'` fallisce: usare `array_append(…, 'testo'::text)`.
- Giri cron allo stesso minuto vanno in stallo: sfalsarli.
- Lettori che rileggono a ogni giro gli stessi documenti: tenere un elenco dei già guardati (es. `fatture_estere_scartate`).
- Un'interrogazione di controllo non deve chiamare funzioni che scrivono (è successo con `carica_f24_quietanza`).
- `execute_sql` con più istruzioni restituisce solo l'ultimo risultato.

## 8. Documenti e artefatti
- Regole complete: `docs/AGENT_RULES.md`. Piano dei tributi: `docs/PIANO_TRIBUTI.md`. Piani e mappe: cartella `piani/`.
- Artefatti già pubblicati: Come funziona https://claude.ai/artifact/GjmsaeoNbDmpB5iJaLE8Ji · Fisco https://claude.ai/artifact/J7STe9m2eejueMEXdrD6MW · Pagine vecchio → nuovo https://claude.ai/artifact/Hfvo7vVK8aaHtfcooCVAcZ · Lotti https://claude.ai/artifact/Wp8ZWtu5qknDDBVWqFnFwb

## 9. Aggiornamento del 12/11/2026 (sera): B&B, movimenti on line, prima nota
- **Prima nota** (migrazioni 0083-0090): rapporto «Fatture ricevute 2026» caricato (1.152 righe, totali al centesimo), prime note Cassa/Banca/SumUp/Carte, scheda Bilancio › Prima nota; le fatture dichiarate contano come pagate (`pagata_dichiarata`).
- **Movimenti on line della banca** (0091-0094): CSV (virgola o punto e virgola) e PDF come estratto provvisorio; funzione `movimenti_online_carica` incrementale; lettore automatico da Drive `movimenti-online-drive` (ogni 15 minuti, cerca `MovimentiCC_OnLine*.csv`). Quando arriva l'estratto ufficiale di fine anno il provvisorio si sostituisce (`estratti.provvisorio`, `sostituito_il`).
- **B&B** (0093-0103, funzioni `bb-*`, pagina `public/albergatore.html`): borsellino, ricariche (PayPal sandbox, bonifico, contanti, carta SumUp, link SumUp con descrizione «Ricarica colazioni – nome»), rimborsi, nome struttura modificabile, anagrafica e invito con PIN scelto dall'albergatore, app sulla Home (manifest + service worker), QR ospite per camera con scelta prodotto+bevanda dal Menu, schermata del banco (B&B › Banco). La proposta `docs/bb_credito_colazioni_PayPal_proposta.md` è stata rimossa il 13/11/2026 perché superata; la regola B&B in vigore dal 12/11/2026 non è ancora nel repository. Tutto con denaro vero tranne PayPal (sandbox): nessuna ricarica vera è stata creata nelle prove.
- **Menu**: carta pubblica `public/carta.html` (migrazione 0104) e scheda Carta e QR. Il catalogo prodotti è vuoto: lo riempie il titolare da Menu › Prodotti.
- **Da fare B&B**: QR asporto (impegno e addebito alla consegna, consegna parziale), pagina del buono per l'ospite, notifiche all'albergatore, riga in Prima Nota Cassa per i contanti incassati, fattura/scontrino (attende il commercialista: ricarica = buono multiuso o monouso?).
- **Funzioni di prova** `paypal-sandbox-prova` (token sandbox): si può disattivare quando non serve più.

## 10. Aggiornamento 13/11/2026 — assegni, layout, Produzione
- **Fatture**: `drive-fatture` ha l'azione `nuovi`; cron `drive-fatture-nuovi` ogni 10 minuti. Su Drive non ci sono XML dopo l'08/10/2026.
- **Layout**: navigazione e pagine dentro card, bottoni centrati (`public/index.html`).
- **Assegni** (0113–0115): `assegni_aggancia_esatti()` (cron `assegni-esatti`, ogni 15 min) associa gli assegni transitati a una fattura ricevuta quando l'importo è uguale al centesimo e c'è una sola possibilità (anche fatture 2025, max 150 giorni prima; veto se il rapporto del titolare indica un'altra fattura). L'associazione è «da confermare» (riquadro blu): `assegno_conferma`, ritiro con `banca_scollega`. Le fatture 2025 restano di competenza 2025; il pagamento è del 2026 alla data del movimento.
- **Produzione** (0116, 0118, 0119): `produzioni`, `produzioni_ingredienti`, `conservazione_durate`; `produzione_anteprima`, `produzione_registra` (idempotente, lotto P+AAMMGG-NNN, scarico FIFO con conversione dei confezionamenti dalla descrizione della riga: «X 6», «CTX24», «CL33X24», «(CT 2CF)», «CF 5 KG»), `produzione_annulla` (storno). Scadenza = durata più breve (max 90 giorni) o «da definire». Ricette e nomi nostri sono ancora vuoti. Da chiedere al titolare: significato di «dosi base», tetto del frigo, conversione dei confezionamenti (CT, X6…).

## 11. Aggiornamento 13/11/2026 (sera) — colli a pezzi, unità dedotta, caricamento fatture
- **Colli a pezzi** (0120): le bevande si scaricano a pezzi («CL33X24» in CT = 24 pezzi). `lotto_base(descrizione, unità, famiglia)` dà i pezzi del collo o i kg/litri totali a seconda di cosa chiede chi scarica (ricetta in g/ml, banco in pezzi). `magazzino_scarica_base` è il motore FIFO in unità base. `magazzino_lotti` ha `pezzi_per_unita` e `pezzi_giacenza`; la pagina Magazzino scarica anche a pezzi.
- **Acqua**: nelle ricette «acqua» senza nome nostro è l'acqua del rubinetto (non si scarica); se si associa un nome nostro («acqua frizzante») si scarica come ogni prodotto.
- **Righe senza unità** (es. Metro, 0121): quantità con decimali = KG; quantità intera con misura nella descrizione («ML500», «G800», «5L», «GR70X12») = confezioni (CF) di quella misura; quantità intera senza misura resta senza unità. `unita_dedotta()` alimenta la vista.
- **Caricamento fatture XML/ZIP**: funzione `fatture-carica` (JWT + ammesso) e riquadro «Carica fatture XML» in Acquisti e vendite › Fatture. Lo ZIP «ExportFattureRicevute» del 13/11/2026 contiene 400 XML (25/08–12/11/2026).

## 12. Aggiornamento 13/11/2026 — Lotti e archivio, Libro allergeni, Etichette
- **Lotti e archivio** (0122, vista `produzioni_origini`): ricerca di lotti prodotti e lotti fornitore, scadenze, rintracciabilità per richiamo (elenco copiabile).
- **Libro allergeni**: sola lettura da `menu_prodotti_elenco` e `ricette_ingredienti`; stati Confermato / Da confermare (proposto dagli ingredienti) / Dato mancante (mai «nessun allergene» se non confermato); filtro per allergene, tabella, stampa. Si conferma in Menu › Prodotti.
- **Etichette** (0123, `etichette_stampe`, `etichetta_registra`): solo produzioni registrate con destinazione riserve/standard; prima volta «stampa», poi «ristampa», registrate con operatore e copie; stampa dalla finestra del dispositivo (misure etichetta salvate sul dispositivo). Allergeni sull'etichetta solo se confermati, altrimenti «DA CONFERMARE». Non c'è l'indirizzo IP della stampante: da un browser non si raggiunge una stampante di rete senza un ponte locale (da decidere col titolare).

## 13. Aggiornamento 13/11/2026 — anagrafica fornitori unica (0124, 0125)
- **Un solo motore**: `fornitori_anagrafica` (l'anagrafica del titolare) è la fonte per Fatture, Banca/Pagamenti e Lotti. Colonne nuove: `soggetto_id`, `pec`, `agente_nome/telefono/email`, `email_ordini`, `non_applicabile`, `origine` (anagrafica / fattura / storico), `aggiornato_il/da`.
- **Fattura nuova → scheda**: il trigger `fatture_fornitore` chiama `fornitore_assicura()`: aggancia o crea la scheda (origine «fattura» se l'ultima fattura è del 2026, altrimenti «storico») e il posto in `lotti_fornitori`; lo stato per Lotti deriva da `escluso_magazzino` (vero = non merce, falso = merce, vuoto = da decidere) senza sovrascrivere decisioni già prese in Lotti.
- **Un solo salvataggio**: `fornitore_salva(soggetto, campi)` per la pagina Acquisti e vendite › Fornitori; `lotti_segna_fornitore` aggiorna la stessa scheda. Vista `fornitori_scheda` con l'elenco dei dati mancanti (email, PEC, telefono, agente, email agente, email per gli ordini, modalità di pagamento).
- `banca_candidati` e `assegni_aggancia_esatti` leggono la nuova anagrafica; la vecchia tabella `anagrafica_fornitori` (0028) resta ma non è più letta.
- Stato dopo il riempimento: 74 fornitori merce, 166 non merce, 251 da decidere (239 storici, 11 senza decisione, 1 nuovo). Fornitori nuovi da completare: 1 (Any Lamp B.V.).
- Nome dell'azienda corretto in «Ceraldi»; sulle etichette «Prodotto da: Ceraldi Group SRL».

## 14. Aggiornamento 13/11/2026 — Ordini dall'applicazione Ordini, ricette dal Ricettario (0126)
- **Ordini, Lavagna richieste, Comparatore prezzi** (Lotti): si usano le applicazioni del titolare `ceraldi_ordini.html` e `ceraldi_richieste.html` (valerioceraldi-hub.github.io/Ceraldi), incorporate nelle schede; non le pagine del vecchio gestionale. L'applicazione Ordini ha il suo database (catalogo, prezzi, carrello, richieste dei dipendenti): non è ancora collegato al database di ImpresaSemplice.
- **Ricette**: importate dall'artefatto «Ricettario» (244 ricette, 1.846 ingredienti, 11 nomi nuovi): base = ricettario originale, sopra le 28 ricette modificate dal titolare (salvataggio 11/11/2026). Solo aggiunte (`ricettario_importa`). Il nome normalizzato del Ricettario è una proposta (`ricette_ingredienti.nome_proposto`), non un collegamento; collegati solo gli 11 nomi nuovi creati dal titolare. Le ricette segnate «elimina» (7) sono nascoste, non cancellate. Le 41 varianti non ancora riviste restano con gli ingredienti completi e senza base. Le associazioni fornitore → nome nostro salvate nel Ricettario non sono state applicate (alcune sembrano errate).
- Etichetta: «Prodotto da: Ceraldi Group SRL · Piazza Carità, 14 · 80134 Napoli · Tel. 081 552 3488».

## 15. Aggiornamento 13/11/2026 — Controlli HACCP (0128, 0129), ricette aggiornate (0127)
- **HACCP** (Lotti › HACCP): i 14 registri del manuale (`haccp_registri`), punti di controllo configurati dal titolare con versione e storia (`haccp_punti`, `haccp_punti_storia`), misure (`haccp_registrazioni`) con firma dall'identità autenticata, rettifiche con valore precedente e motivo (`haccp_registrazioni_storia`), archiviazione con motivo, anomalie (`haccp_anomalie`) che si chiudono solo con azione correttiva e verifica positiva. Esito «conforme» solo con soglia + fonte documentata; altrimenti «non valutabile». Nessun valore, soglia o firma inventati. Idempotenza per `request_id`.
- **Frigo 15 giorni**: `conservazione_salva` rifiuta più di 15 giorni in frigorifero (regola del titolare) e più di 90 giorni in assoluto.
- **Ricettario 13/11/2026** (35 ricette modificate): applicato con `ricettario_aggiorna` dopo backup in `ricettario_backup`; 3 nomi nostri nuovi (sugna, cacao, beretta wurst multipack). Associazioni fornitore → nome nostro non applicate.
- **Ordini / Lavagna / Comparatore**: si aprono in una nuova scheda (un'app con accesso Google non funziona dentro una pagina incorporata).
- Da fare: calendario e report HACCP, documenti HACCP (attestati e scadenze), collegamento delle anomalie ai lotti, Rosticceria e stampanti.

## 16. Aggiornamento 13/11/2026 — Ordini sul database di ImpresaSemplice (0130–0132)
- **Albergatore**: scelta Carta/Bonifico con stato selezionato e un solo pulsante di pagamento; `bb_ricarica_prepara_bonifico` riusa l'ordine in attesa con lo stesso importo (14 giorni); 10 doppioni annullati con nota (0130).
- **Ordini** (Lotti › Ordini, Lavagna richieste, Comparatore prezzi): catalogo dalle fatture (`ordini_prezzi_ultimi`: ultima riga con prezzo per fornitore e articolo, 4.141 articoli, 227 fornitori, 2.919 confrontabili), carrello per fornitore (`ordini_carrello`), invio WhatsApp/email/telefono con i contatti della scheda fornitore, storico (`ordini`, `ordini_righe`), lavagna (`ordini_richieste`). Confronto per kg/litro/pezzo con `prezzo_confronto` (un articolo a pezzi con la misura nella descrizione, es. «G.250», si confronta per kg).
- L'elenco di ciò che fa l'applicazione di Valerio e di ciò che resta da costruire è in `docs/ORDINI_DA_COSTRUIRE.md`. Per importare catalogo, prezzi concordati e storico serve il «Backup completo» dell'applicazione (Esporta › Backup completo): senza login non si leggono i suoi dati (le tabelle rispondono vuote).

## 17. Lavagna magazzino, PIN, scorte minime (13/11/2026)
- Migrazione 0133: `dipendenti` (da cedolini), PIN personale (hash, mostrato una sola volta, sessione 3 minuti, blocco dopo 10 errori/15 min), `lavagna_magazzino`, `scorte_minime`, trigger che mette nel carrello (automatica) l'articolo sotto scorta.
- Edge Function `magazzino-tablet` + pagina `public/magazzino.html` (tablet del magazzino).
- Admin in index.html: Personale › Dipendenti e PIN; Lotti › Lavagna magazzino, Scorte minime, Richieste da ordinare.
- Invio automatico email ordini: serve una chiave di un servizio email (non presente); oggi mailto/WhatsApp per fornitore.
- Menu: nel database ci sono solo 2 prodotti e 0 foto (le 43 immagini del Drive non sono pubblicate): da importare.

## 18. Menu importato, confronto compatto, invio email ordini (13/11/2026)
- 0134 `menu_importa_ricette()`: 218 ricette vendibili in Menu come prodotti NASCOSTI e senza prezzo (il titolare li completa in Vetrina Menu; la carta pubblica mostra solo prodotti con prezzo e visibilità «sempre»).
- Comparatore: card per unità (€/kg, €/l, €/pz) con «più conveniente», formati comprati e ultimo acquisto, tabella con i primi 5.
- Edge Function `ordine-email` (Gmail SMTP): servono i segreti Supabase EMAIL_SMTP_USER ed EMAIL_SMTP_PASS (Gmail, password per le app; facoltativo EMAIL_COPIA). Senza segreti il sito ripiega su mailto. L'ordine si registra solo se l'email parte.

## 19. Menu dal vecchio sito, immagini, fascicolo tributi, formati in Ordina (13/11/2026)
- 0136: Menu importato da https://impresasemplice.online/menu/api/menu/carta (511 prodotti, 30 categorie): prezzo unico → prezzo banco, allergeni «da confermare», foto copiate in Storage (bucket `ricette`, Edge Function `ricette-immagini`, azione `menu_foto`). 163 prodotti senza prezzo restano nascosti.
- Illustrazioni ricettario (Drive, 368 PNG): `ricette-immagini` azione `importa`; collegamento per nome esatto con `ricette_immagini_collega()`. Le cartelle sono escluse dal giro «Copie da eliminare» (impostazioni.drive_immagini_escludi).
- 0137 Fascicolo tributi (F24 / fonte / estratto conto / esito / ravvedimento) nella pagina Fisco › Tributi.
- 0138 Vault: `segreto(nome)`; chiavi nel Vault, mai nel repository. `ordine-email` legge EMAIL_SMTP_USER/PASS dal Vault.
- Ordina: stesso prodotto in più formati = una scheda con scelta del formato (collo / pezzo, 250 g / 500 g).

## 20. Verifica dei collegamenti (13/11/2026)
- Navigazione: 40 schede provate (390 px, dati di prova): ognuna apre il suo pannello, nessun errore. Segnaposto «da costruire»: Oggi, Impostazioni › Utenti e accessi / Collegamenti / Sistema.
- Fattura nuova → già automatico: fornitore in anagrafica, righe in articoli_fornitore, lotti/magazzino e prezzi (viste), ricontrollo banca.
- Reso automatico con 0139: collegamento banca → Prima Nota Banca; nome identico → dizionario/associazione.
- Ancora NON automatico: dizionario (10.939 articoli, 37 associati: serve la scelta del titolare o una coda di proposte), pagamenti con PayPal/carta/SumUp → prima nota, 252 fatture 2026 senza alcun pagamento registrato, 1.762 movimenti banca da collegare.

## 21. PayPal, carte, SumUp (13/11/2026)
- 0142: collegamento prudente PayPal/carte → prima nota (nel giro ogni 10 minuti). Primo giro: 1 carta riconciliata.
- PayPal 2026: 48 uscite; 14 sono lo specchio di pagamenti già riconciliati dalla banca (SDD); ambigue: Ricambi Manzo 0332 (3 addebiti uguali, 20,99) e Van Berkel (2 fatture da 597,55 e un solo trasferimento); le altre non hanno una fattura con lo stesso importo.
- Carte: estratti 2026 incompleti (7620 fino al 26/01, 9998 fino al 30/09; solo 3 uscite 2026); 29 pagamenti «carta» dichiarati senza movimento.
- SumUp: 48 pagamenti fornitori dichiarati (registro sumup) senza estratto del conto SumUp Business: manca la fonte.

## 22. Chiarimenti del titolare (13/11/2026)
- L'app Ordini non ha un backup: non c'è nulla da importare (catalogo e prezzi dalle fatture; storico ordini riparte dal nuovo sito).
- La BNL è chiusa da oltre 3 anni: non esistono conti correnti, carte ed estratti BNL da attendere. Restano da chiarire solo le carte Nexi 7620 e 9998 (estratti dopo 26/01 e 30/09/2026) e l'estratto SumUp Business 2026.

## 23. Schede tecniche (13/11/2026)
- 0144: tabella `schede_tecniche` (per nome nostro: ingredienti, allergeni, additivi, tracce, documento, confermata), RPC `scheda_tecnica_salva`, viste `schede_tecniche_mancanti`, `ricette_ingredienti_scheda`, `produzioni_schede`; gli allergeni delle schede entrano in `ricetta_allergeni_proposti`.
- Pagina: Lotti › Fornitori e dizionario › Schede tecniche (elenco dei prodotti usati senza scheda confermata; modulo per ingredienti, allergeni, additivi, tracce, documento).
- Ricetta: colonna «Scheda tecnica» per ingrediente (lista, additivi, allergeni, «Manca la scheda tecnica»).
- Etichetta: ingredienti come prima; origini «descrizione — fornitore, fattura N del data»; allergeni = quelli del prodotto + «Da schede tecniche»; avviso a schermo (non stampato) se manca la scheda di un ingrediente usato.
- Da fare: lettura automatica delle schede PDF (chiave Anthropic già nel Vault) con proposta da confermare.

## 24. Analitiche (13/11/2026)
- Bilancio › Analitiche: Vendite e acquisti (mese per mese, merce/vendite), Prezzi (rincari e cali, mediana e media), Acquisti (spesa per fornitore e per articolo).
- Spreco e Ricette più vendute: pagina che spiega il dato mancante. Servono: registrazione degli smaltimenti con motivo (Magazzino) e una fonte di vendite per prodotto (righe di scontrino o ordini Cassa/QR).
- Ottobre 2026: solo 12 giorni di corrispettivi letti (14.983 € netti contro 33.288 € di merce): mese incompleto, segnato a schermo.

## 25. Smaltimenti (13/11/2026)
- Lotti › Smaltimenti: si cerca il prodotto in magazzino, si sceglie il lotto, quantità e motivo; esce dal magazzino e si registra il valore perso. Annullo con motivo (storno).
- Bilancio › Analitiche › Spreco: incidenti, valore perso, prodotto più sprecato, per causa.
- Da fare: smaltimento anche dal tablet del magazzino con PIN personale.

## 26. Vendite al banco (13/11/2026)
- Lotti › Vendite al banco: per giorno, i prodotti mandati al banco (produzioni «al banco» + «Manda al banco») e i venduti registrati la sera o il giorno dopo; scarto = mandati − venduti.
- Bilancio › Analitiche › Ricette più vendute: classifica, scarto medio e per prodotto, media giornaliera e mensile, ricavo stimato per categoria (pz × prezzo banco). Il margine per categoria aspetta i costi delle ricette (dizionario e schede).
- Da fare: chiusura serale anche dal tablet del banco; scarto in valore (costo ricetta).

## 27. Magazzino ridisegnato (13/11/2026)
- Nel vecchio gestionale Preleva e carrello erano confusi. Ora ogni articolo ha tre azioni distinte e spiegate: Preleva (scarico), Ordina (carrello, giacenza invariata), Butta (smaltimento con motivo).
- Letto dal vecchio sito (accesso in sola lettura): confronto pagina per pagina nell'artifact «Vecchio gestionale e nuovo».

## 28. Oggi, Da pagare, Ricette con foto (13/11/2026)
- Oggi › Da fare: «Cosa devo fare oggi» (fatture senza pagamento, sotto scorta, lavagna, banco da chiudere, lotti vecchi, schede tecniche mancanti, dizionario, PIN). Ogni voce apre la sua scheda.
- Banca e pagamenti › Da pagare: vista fatture_da_pagare (82 fatture, 33.033 €), per fornitore.
- Lotti › Ricette: schede con foto (239 ricette hanno l'illustrazione), foto anche nel dettaglio.
- Ancora da costruire dal vecchio: Avvisi e cartelle, IVA, INPS, Collaboratori e Presenze, Beni e noleggi, Previsioni, Bilancio, Archivio documenti, Impostazioni, Gelati e semilavorati, Calcolatore impasti, Produzione consigliata, Lotti da usare oggi, Merce ferma, Ordini hotel, Omaggi ricevuti.

## 29. PASSAGGIO DI CONSEGNE FINALE (13/11/2026)
**Dove sta il lavoro**
- Repo `ceraldicontabilita/ImpresaSemplice`, commit direttamente su `main` (nessuna PR). Sito: `public/index.html` (pagina unica, funzioni in un solo ambito: controllare i nomi doppi), `public/magazzino.html` (tablet operatori), Render https://impresasemplice.onrender.com. Database Supabase `qswbzkfyphpzivjogthe` (migrazioni 0001–0153 in `supabase/migrations`, alcune solo come riassunto: il testo completo è nella cronologia di Supabase). Edge Function in `supabase/functions` (ordine-email, magazzino-tablet, ricette-immagini, drive-ordina, fatture-carica…).
- Vecchio gestionale (solo lettura): https://impresasemplice.online, codice in `/home/user/gestionalecloud`. Schermate e confronto pagina per pagina nell'artifact «Vecchio gestionale e nuovo».

**Regole del titolare**
- Rispondere in italiano; mai cancellare dati; mai inventare dati; dubbi = decide il titolare; dopo ogni costruzione schermate e collegamenti.
- Decisioni del titolare (13/11/2026):
  - Chiusura serale del banco anche dai tablet (sostituisce la regola precedente «solo amministratore»).
  - Gli operatori possono usare le pagine di produzione, oltre al magazzino, sul tablet (PIN personale, sessione 3 minuti).
  - Nessun dato di esempio (per esempio una sfogliatella) nel database.
- Contabilità dal 2026: i pagamenti del 2025 non entrano.
- Copiare struttura e ragionamento del vecchio gestionale, sul database pulito.

**Automatismi (pg_cron)**
- contabilita-giro ogni 10 minuti (rapporto Fatture ricevute 2026 → prima nota; collegamenti banca; PayPal/carte; nomi identici → dizionario). Import fatture, estratti, F24, PayPal, SumUp, immagini (esclusa la cartella delle illustrazioni).

**Segreti**
- Nel Vault di Supabase: ANTHROPIC_API_KEY, EMAIL_SMTP_USER, EMAIL_SMTP_PASS (lettura con `segreto(nome)`, solo ruolo di servizio). I segreti delle funzioni (SumUp, PayPal, Drive) sono già impostati. Il file .env è passato in chat: rigenerare le chiavi.

**Fatto di recente**: Magazzino (Preleva/Ordina/Butta), Smaltimenti, Vendite al banco, Analitiche, Schede tecniche, Dizionario con proposte, Fascicolo tributi, Da pagare, Oggi, Ricette con foto, Menu importato (511 prodotti, 400 con foto).
**Da fare**: Avvisi e cartelle, IVA, INPS, Collaboratori/Presenze, Beni e noleggi, Previsioni/Bilancio, produzione (gelati, impasti, consigliata, lotti da usare, merce ferma), Ordini hotel, Omaggi, Impostazioni; lettura automatica schede PDF; prezzo tavolo e allergeni del Menu da confermare; PIN dei 15 dipendenti; estratti Nexi (7620 dopo 26/01, 9998 dopo 30/09) e SumUp Business 2026; dichiarazione IRAP nel fascicolo; chiusura serale: decisa «invenduto» (13/11).
**Insidie**: apply_migration va in timeout con `drop`; le viste pesanti vanno materializzate (CTE `materialized`); execute_sql restituisce solo l'ultimo risultato; test con `do $t$ … raise exception 'RISULTATO …'` per il rollback.

## 30. STATO VERIFICATO (13/11/2026)
Controllato su `main` e sul database (sola lettura). Dove una riga del passaggio precedente non corrisponde, vale questa sezione.

**Fatto (verificato)**
- Magazzino: Preleva/Ordina/Butta (04bbddd), Smaltimenti (2bad844), Vendite al banco (9aed859), Analitiche (171dfe0), Schede tecniche (5771666), dizionario con proposte (3eaf090, 0141–0147), fascicolo tributi (0137), Da pagare (0153), Oggi (297e8e1), Ricette con foto (0135).
- Menu importato: **622 prodotti, 498 con foto** (le cifre 511 e 400 erano vecchie). 391 hanno foto e categoria.
- Automatismi: `contabilita-giro` gira ogni 10 minuti (`*/10 * * * *`). Le letture sono attive: estratti, F24, cedolini, fatture estere, PayPal, SumUp, Satispay, POS, immagini.
- Vault: `ANTHROPIC_API_KEY`, `EMAIL_SMTP_USER`, `EMAIL_SMTP_PASS` presenti. Le chiavi PayPal, SumUp e Drive non sono nel Vault: stanno negli Edge Function Secrets, che da qui non si leggono.
- Estratti carte: carta 7620 dal 30/09/2021 al 31/01/2026 (49 estratti); carta 9998 dal 31/03/2026 al 30/09/2026 (7 estratti).
- SumUp rendiconti: 77 dal 01/08/2026 al 09/11/2026.

**Non fatto o da verificare**
- Migrazioni nel repository: mancano i file 0146, 0147 e 0148, che sono già applicati sul database. Vanno salvati con lo stesso nome (regola 28). Il numero 0112 non esiste né nel repository né sul database.
- Estratti da completare: carta 7620 dopo il 31/01/2026 (il passaggio diceva «dopo il 26/01»: da confermare); carta 9998 dopo il 30/09/2026; SumUp Business da gennaio a luglio 2026.
- Pagine del sito non trovate: Gelati, Impasti, Produzione consigliata, Lotti da usare, Merce ferma, Omaggi, Ordini hotel. Le voci Avvisi e cartelle, IVA, INPS, Bilancio, Previsioni, Beni, Collaboratori, Presenze sono nel menu, ma non ho verificato se sono costruite o solo segnaposto.
- Lettura automatica delle schede tecniche in PDF: nessuna funzione dedicata nel repository.
- Documenti senza categoria: 19.372 su 30.466 (vedi analisi del 13/11).
- Credenziali PayPal Live: il collegamento risponde `401 invalid_client`. Da ricopiare dall'app Live, a pagina non tradotta.
- Cartella del vecchio gestionale `/home/user/gestionalecloud`: non presente in questa sessione.
- Chiusura serale: la regola è stata cambiata il 13/11 (anche dai tablet, vedi sopra). Decisione del titolare (13/11): chiusura serale con «invenduto».
- Chiavi `.env` da rigenerare e PIN del sito vecchio da cambiare: non verificabili da qui, da fare dal titolare.
- Prezzo tavolo del Menu: confermato dal titolare il 13/11 (i prezzi attuali vanno bene).
- Da confermare dal titolare: allergeni del Menu, PIN dei 15 dipendenti, dichiarazione IRAP nel fascicolo.

**Anagrafiche dipendenti (decisione del titolare, 13/11/2026)**: «per adesso importa le anagrafiche e diventano un dato statico nella pagina per i cedolini; i successivi si importano da Drive». Questo deroga alla regola 1 e vale solo per le anagrafiche, non per i PIN. Stato: il database vecchio (`lohczjdiawjryuopncwc`, 51 tabelle) non ha tabelle di dipendenti, quindi non è ancora chiaro da dove prendere i dati. Nel nuovo database ci sono già 31 dipendenti dai cedolini (15 attivi), tutti con codice fiscale e nessun PIN impostato.
