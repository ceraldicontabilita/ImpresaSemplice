# ImpresaSemplice: passaggio di consegne completo

Documento per un'altra chat (o per una ripartenza). Scritto l'11/11/2026. I numeri della sezione 4 sono stati letti dal database in quella data; il resto viene dalle regole scritte dal titolare e dal lavoro svolto.
Lingua: sempre italiano. Titolare: Vincenzo Ceraldi (bar «Ceral di Caffè», Napoli).

**Come usarlo.** Leggi prima le sezioni 1 e 2 (regole e ruoli): non si ricomincia da capo e non si rinegozia ciò che è scritto lì. Se una richiesta va contro quelle regole: fermarsi e chiedere.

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
28. **Per ora non si creano pull request**: si lavora direttamente su main nel repository ImpresaSemplice.
29. Prima della scrittura in produzione, anteprima. Un solo filo di lavoro. «Fatto» = pagina aperta in produzione, azione eseguita, dato giusto dopo il refresh. Prima di un lavoro lungo si dice quanto costa. Se non si può consegnare una correzione funzionante, dirlo e fermarsi.
30. **Verificare sui dati prima di affermare.** Non chiedergli informazioni che stanno nei documenti. Non fargli ripetere regole già scritte. Dire un giudizio sincero sulle idee e sui video che porta, e implementare quelli utili.
31. Non chiedere di cambiare il PIN né di revocare il token Telegram. Togliere la verifica MFA e non riproporla. Su Render c'è un solo workspace: non chiedere quale.

---

## 2. Ruoli e sicurezza

- **Schema del database**: lo gestisce la chat «Ricostruzione IMPRESASEMPLICE». Le altre chat **non scrivono nel database**: propongono modifiche come migrazione nel repository, dopo aver letto lo stato reale. Questa chat ha applicato le migrazioni fino a 0024.
- **Il sistema di sicurezza blocca `apply_migration`** come «Production Deploy». Non aggirarlo. Le migrazioni si fanno applicare al titolare nell'editor SQL di Supabase, oppure lui abilita il permesso.
- **Mai incollare la chiave del service account Google.** È già salvata in Supabase dal titolare.
- Il PIN del vecchio gestionale lo digita il titolare, non l'assistente.
- Il vecchio gestionale si apre solo in lettura.

## 3. Coordinate

| Cosa | Valore |
|---|---|
| Repository | ceraldicontabilita/ImpresaSemplice, ramo main (copia di lavoro: /home/claude/impresasemplice) |
| Supabase | progetto qswbzkfyphpzivjogthe |
| Sito | https://impresasemplice.onrender.com, servizio Render srv-dbptip15efls73913umg, si pubblica da solo a ogni commit; file unico `public/index.html` |
| Accesso al sito | indirizzo ceraldicontabilita@gmail.com |
| Vecchio gestionale (solo lettura) | repo ceraldicontabilita/GestionaleCloud, regole in `AGENT_RULES.md` (fisco §4 righe ~518–783, menu §8 righe ~1229–1452); sito impresasemplice.online con PIN; progetto Supabase lohczjdiawjryuopncwc |
| Funzioni edge | `drive-estratti`, `drive-fatture`, `drive-ordina` (cartella `supabase/functions`) |

## 4. Stato verificato del database (11/11/2026)

Migrazioni **applicate** fino a `f24_sportello_riga_totali` (file locale 0024). **Non applicate**: 0025, 0026, 0027 (file nel repository, provate su Postgres 16 locale).

| Dato | Righe |
|---|---|
| documenti | 17.464 |
| fatture / righe fattura | 6.689 / circa 39.500 |
| corrispettivi | 1.309 |
| conti bancari | 4: Banco BPM 5627, Banco BPM 5462, BNL 2380, BNL 3192 |
| estratti conto | 49, dal 02/10/2017 al 30/09/2026 |
| movimenti banca | 12.763, dal 02/10/2017 al 30/09/2026 |
| F24 / righe F24 | 773 / circa 2.470 |
| cedolini | 89 |
| dichiarazioni 770 | 24 (quadri circa 51, righi circa 577) |
| soggetti | circa 419 |

Tabelle in uso: documenti, documenti_testo, documenti_riferimenti, documenti_posizioni, drive_file, drive_pdf (coda), cartelle_drive, conti, estratti, movimenti_banca, fatture, fatture_righe, fatture_iva, fatture_scadenze, corrispettivi, corrispettivi_iva, f24, f24_righe, cedolini, dichiarazioni_770, d770_quadri, d770_righi, soggetti, impostazioni, utenti_ammessi. Viste: caricamento_estratti, caricamento_stato, conti_riepilogo, controllo_770, corrispettivi_elenco, corrispettivi_mesi, drive_da_spostare, estratti_elenco, f24_per_codice, fatture_elenco, fatture_mesi.

**Importante:** la banca è già dentro (12.763 movimenti con rimando all'estratto). **Manca lo strato di aggancio** tra movimento e documento. Non esiste ancora nessuna tabella di collegamento.

Schema RLS: policy `lettura_ammessi` con `using ((select public.ammesso()))`; viste con `security_invoker=true`; RPC `security definer` con controllo `ammesso()`, `execute` tolto a public/anon e dato ad authenticated.

### Cosa fanno le migrazioni in attesa
- **0025_lotti_da_associare**: fornitori di merce, nomi_nostri (id uuid), articoli_fornitore, lotti_chiave, trigger sulle righe fattura, proposte, viste lotti_fornitori_elenco / lotti_coda / lotti_dizionario, RPC lotti_segna_fornitore / lotti_associa / lotti_escludi / lotti_rimetti_in_coda.
- **0026_viste_pagine_f24_770_cedolini**: policy su 770, controllo_770 security_invoker, viste f24_elenco, dichiarazioni_770_elenco, cedolini_elenco.
- **0027_menu_ricette**: ricette, ricette_ingredienti, ricette_basi, allergeni (14 codici), menu_categorie, prodotti (codice PRD-… generato), funzioni di allergeni proposti e di salvataggio con blocco ottimistico, viste menu_prodotti_elenco e ricette_elenco.

## 5. Sito (public/index.html)

11 sezioni con 37 schede, accorpate dalle 190 pagine del vecchio gestionale (elenco del titolare: 81 ERP, 58 Lotti, 22 Personale, 12 Menu, 17 B&B). Mappa vecchio → nuovo: `piani/pagine_vecchio_nuovo.html` (era costruita su 181 pagine: il confronto esatto con le 190 non è ancora fatto).
**Funzionano (in attesa di 0026/0027/0025):** F24, 770, Cedolini, Fornitori da associare, Dizionario, Prodotti, Ricette. Tastierino numerico e data gg/mm/aaaa sono comportamenti globali su `input.importo` e `input.datait`. Valore di partenza: sezione «vendite».
**Segnaposto vuoti:** Oggi›Da fare, Documenti›Archivio, Acquisti›Fornitori, Banca›Da collegare/Da pagare, Fisco›Tributi/IVA/Avvisi e cartelle/INPS, Bilancio (4 schede), Personale›Collaboratori/Presenze, Lotti›Magazzino/Produzione/Etichette/HACCP, Menu›Carta e QR/Cassa e sale, B&B (3 schede), Impostazioni (3 schede).

## 6. Come deve funzionare (progetto concordato)

**Principio:** ogni dato entra una volta dall'originale; le pagine mostrano collegamenti, mai copie riscrivibili. L'ordine di arrivo non conta.

**La banca è il centro.** Ogni movimento resta «senza documento» finché un documento lo spiega; a ogni documento nuovo il sistema ricontrolla le righe aperte. Tipi di aggancio:
- fattura: numero nella causale, IBAN del fornitore, importo al centesimo;
- bonifico cumulativo: un movimento paga più fatture, si aggancia se la somma torna al centesimo (caso del recupero crediti);
- assegno: aggancio dal DDT (Kimbo paga con assegno sul DDT, senza numero fattura);
- pagamento per cassa: nessuna riga in banca, pulsante proposto «segna pagata per cassa»;
- stipendi: sui cedolini del mese;
- F24, cartelle, rate, PagoPA: quietanza, codice atto, codice del bollettino;
- POS: totale del giorno, Numia lordo o SumUp.

**Tre esiti:** si aggancia da solo (un solo candidato + segno sicuro, motivo scritto, scollegabile); chiede al titolare (più candidati o solo importo uguale: «se i candidati sono più d'uno non si sceglie»); aspetta (nessun documento, con giorni di attesa, mai inventare né chiudere per pulire). Nulla viene cancellato.
**Da confermare dal titolare:** l'uso dell'IBAN del fornitore come segno sicuro per le fatture è una mia proposta.

**Navigazione:** ogni cifra è un collegamento al dato che la spiega; riquadro «Collegato a» in ogni scheda; «Indietro» riporta alla pagina di partenza con gli stessi filtri. Esempio di percorso: tributo 6099 → F24 → quietanza (PDF su Drive) → movimento banca → estratto conto.

**Fisco:** catena obbligo → scadenza → quietanza → avviso → cartella → piano/rottamazione → rata. Pagina di riferimento del vecchio gestionale «Avvisi, rate, rottamazioni» (letta live l'11/11/2026): contatori (25 avvisi bonari, 2 senza pagamento, 8 piani, 3 rottamazioni), lista «Da verificare», per ogni avviso codice atto/richiesto/pagato/resta/rate con date, «più interessi di rateazione», per ogni piano rate totali/pagate/provate dalla banca/scadute senza prova e cartelle del piano (SALDATI, DA_SALDARE, CARTELLA NON PRESENTE IN ARCHIVIO), identità del piano non letta = niente assegnazione degli addebiti, rottamazioni con carico/sgravio/pagato/stralcio/residuo, anomalie LIPE con tre importi (dovuto LIPE, versato secondo l'Agenzia, versato nel registro). Piano completo: `piani/fisco_piano.html`.

## 7. Da fare, in ordine

1. **Far applicare 0025 → 0026 → 0027** (titolare, editor SQL Supabase). Poi verificare con query e aprire le pagine.
2. **Migrazione 0028: aggancio banca** (tabella collegamenti movimento ↔ documento con motivo, stato e autore; viste Da collegare / Da pagare; regole sopra). Leggere prima lo stato reale; la propone la chat che gestisce lo schema.
3. **Fisco**: lettori PDF per avvisi bonari, cartelle, rateizzazioni, LIPE, rottamazioni, diffide; poi tabelle atti/righe/piani/rate/collegamenti e le pagine con le azioni di riga.
4. **Verifica pagina per pagina del vecchio gestionale** (190 pagine) per vedere cosa manca. Il titolare ha aperto la scheda e inserito il PIN. Pagine già lette: dashboard (13.376 alert aperti) e «Avvisi, rate, rottamazioni».
5. **Lotti**: Magazzino da 1/9/2026, ricette complete (nel Ricettario ce ne sono solo 28 modificate: la fonte completa va decisa), Produzione con consumo registrato, Etichette/stampanti, HACCP.
6. **Menu** Carta e QR, Cassa e sale; **B&B**; **Oggi›Da fare**; **Documenti›Archivio**; **Bilancio**; **Personale**; **Impostazioni**.
7. Correggere 4 associazioni fornitore sbagliate nel Ricettario (Prezzemolo, Farina Caputo, Zucchero Eridania, Uova → mascarpone).
8. Finire la lettura degli F24 «sportello» (confronto di tutti i 314 con il CSV) e rifare il confronto 770 2014–2024.
9. Chiarire con il titolare cosa intende per «conto pixel» (non l'ho identificato; ho preso a modello il back office del vecchio Menu).

## 8. Errori già fatti, per non ripeterli
- Non affermare numeri senza averli controllati: ho scritto che l'elenco del titolare «aggiungeva una decina di pagine» alle mie 181 senza averlo verificato.
- Ho detto che «la banca non c'era»: i movimenti ci sono; manca l'aggancio.
- Non salvare gli allergeni a ogni salvataggio del prezzo: vanno inviati solo se spuntato «Confermo questi allergeni».
- Postgres: una CTE ricorsiva non può richiamarsi nel termine non ricorsivo (usare `union all` con `cross join lateral`); `nome_nostro_id` è uuid.
- Il test della pagina con jsdom è in `/tmp/prova2b.cjs` e `/tmp/prova3.cjs` (non nel repository; vanno ricreati se la sessione riparte).

## 9. Artefatti già pubblicati
- Come funziona (questo progetto): https://claude.ai/artifact/GjmsaeoNbDmpB5iJaLE8Ji
- Fisco: https://claude.ai/artifact/J7STe9m2eejueMEXdrD6MW
- Pagine vecchio → nuovo: https://claude.ai/artifact/Hfvo7vVK8aaHtfcooCVAcZ
- Lotti piano: https://claude.ai/artifact/Wp8ZWtu5qknDDBVWqFnFwb
- Mappa pagine: https://claude.ai/artifact/FCzBhpBn68MmW1xBByM71t
- Lotti da associare, schermate: https://claude.ai/artifact/H3mivBMDmFfBVkYiXVso76
- Documento di flusso Lotti per altra chat: `FLUSSO_per_altra_chat.md` (riferito al vecchio repository)
