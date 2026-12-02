# Promemoria aperti per il titolare (copia del 15/11/2026)

Copia della tabella `promemoria_titolare` (stato «aperto», da riproporre il 16/11/2026). La fonte resta la tabella: se una voce viene chiusa, aggiornare lì (`update ... set stato = 'chiuso'`) e poi questo file.

### 1. Connettore Supabase: conferme manuali
Su aggiornamenti senza `where` e su `drop`/`delete`/`truncate`/`revoke` il connettore chiede una conferma che non arriva sul telefono e va in timeout. Evitarli.

### 2. Fatture estere: data Facebook e SumUp/Amazon
Facebook FBADS-103-100598362: data fattura non letta (il PDF riporta il pagamento del 01/05/2019). SumUp 1000466343: IVA applicata dal fornitore, chiedere al commercialista. Due note di credito Amazon del 08/02/2024 da -327,42 €: verificare che siano distinte.

### 4. Cartelle F24 quietanze
La cartella madre 04 Tributi e contributi/F24/Quietanze non ha id nel registro delle cartelle; il gestionale usa le sottocartelle per anno.

### 5. Ricevute PagoPA: sì per la tabella pagopa_ricevute
Le 13 ricevute sono multe CdS del Comune di Napoli (12 pagamenti per 11 verbali, 831,10 €; 1 tentativo non eseguito). Serve il sì per creare `pagopa_ricevute` (anteprima in `docs/ANTEPRIMA_RICEVUTE_PAGOPA.md`). Domande: 6 verbali mancanti nella cartella 04; le commissioni da 1,50 € sono comprese nell'importo?; con quale carta o conto sono stati pagati (Intesa, Mooney, Nexi)?

### 6. Vecchio gestionale: p7m ed e-mail senza md5
I 1.512 PDF del Vecchio Drive sono tutti unici. Per circa 616 .p7m, 95 e-mail, fogli Excel e zip il connettore Drive non dà l'md5: serve lo script 1 sul PC (vedi `docs/SCRIPT_DA_ESEGUIRE.md`).

### 7. Script da dare uno alla volta
`docs/SCRIPT_DA_ESEGUIRE.md`: script 1 inventario md5, script 2 inventario del codice, script 3 OCR (solo se richiesto). Il titolare li esegue e manda i risultati.

### 8. Cestino: script 4 di ripristino
Ancora nel cestino: pacchetto paghe (3 cartelle + 4 zip), CPB (2 copie), PASSAGGIO_DI_CONSEGNE, LIPE, VAODES del 07/08/2026 e 2 ricevute di bonifico. Il connettore non ripristina: eseguire lo script 4. Non svuotare il cestino prima.

### 9. Dividendi: documenti da chiedere
Mancano: verbale della delibera di dicembre 2022 (utili fino al 2017), verbale di agosto 2023, certificazioni CUPE (16/03/2023 e 16/03/2024), modello 69 delle due registrazioni. Candidati in `attese_documentali` (famiglia dividendi), vista `attese_mancanti`.

### 10. Ritenute dipendenti
1) Settembre 2026 scaduto il 16/10 senza quietanza (1001 con due modelli diversi): ravvedimento prima del 16/11/2026 (avviso 9751). 2) ~~Stampa versamenti 2014-2019~~: superato, ora serve solo il 2014 (punto 46 dell'elenco). 3) Modelli F24 diversi per 02/2025, 07/2025, 08/2025: quale vale (punto 49 dell'elenco).

### 12. IRES/IRAP: quietanze e dichiarazioni mancanti
Acconti 2ª rata 2019, 2020 e 2024 senza quietanza; saldo IRES 2019 pagato il doppio; ricevute di invio Redditi SC/IRAP e verbali di approvazione 2023-2025.

### 13. Tributi locali (TARI/IMU)
TARI 2022: pagato circa 2.328 € su 5.121 €; 2023-2025 versamenti in ritardo o inferiori; marzo 2026 due versamenti da 871,17 € contro un saldo di 915 €. Esito del reclamo 2014 e accertamenti 2015-2017 non trovati. IMU: mancano avvisi e visure.

### 14. INPS DM10
Settembre 2026 (4.588 €) scaduto il 16/10/2026 (avviso 9752); ottobre scade il 16/11/2026. Mesi senza versamento: 08/2020, 04/2023 (parziale), 06/2024, 07/2024, 11/2025 (20 € in meno). Dilazione del 02/12/2020 revocata il 27/12/2021 con 8 rate versate: serve l'avviso di addebito.

### 15. Avvisi bonari e cartelle: copie mancanti
Le 39 cartelle dell'impresa sono a residuo zero al 16/10/2026 (carico 211.808 €: sgravi 80.305, pagato 105.551, definizione agevolata 25.953). Mancano copie degli avvisi bonari 2021-2024, quietanze delle rate della definizione agevolata, contenuto delle 11 pratiche CIVIS.

### 16. Crediti in compensazione
F24 a saldo zero senza ricevuta Entratel: 4 del 2008, 1 del 2009, 2 del 2013 e 9 del 2022. F24 con crediti sopra 5.000 € (2022: 7, 2023: 5): dichiarazione IVA con visto di conformità. Origine del credito 6099 2023-2026.

### 17. Ritenute autonomi e registro
Febbraio 2016: 150,06 € versati in più. Settembre/ottobre 2015: 60 € con periodo sbagliato. Codici 1075 (2026) e 2501-2503 da confermare.

### 18. Avviso bonario IRAP 2022 (atto 15518672314)
Sei rate da 1.216,26 € (7.297,56 €) pagate fino al 30/04/2026: il piano era di 6 rate ed è concluso?

### 19. Credito IVA: 560 € usati in più nel 2018
Dichiarazione IVA 2017 sostituita a giugno 2018 (credito da 3.923 a 3.363 €, compensati 3.923 €). Servono anche la dichiarazione IVA 2024 leggibile, le dichiarazioni IVA fino al 2015, le ricevute Entratel di 215 F24 dal 2020.

### 20. IVA 2017-2020
F24 del primo trimestre 2017 e acconto di dicembre 2017 mancanti; LIPE del quarto trimestre 2019 e F24 di novembre-dicembre 2019; ritardi senza ravvedimento (luglio e agosto 2018, ottobre 2019); febbraio e marzo 2020 in cartella (sospensione Covid?).

### 21. IVA 2021-2024
Ottobre 2023 pagato due volte: credito 1.462 €, 962 € compensati, 500 € non trovati. Mancano F24 di giugno 2024, LIPE rettificate 2022; ravvedimenti di marzo e settembre 2023; LIPE in ritardo del 2022 e 2023.

### 22. IMU pagata due volte e credito IVA 2025 usato due volte (16/06/2026)
Due F24 con la stessa IMU (3.574 €) e 1.604,90 € di credito IVA ciascuno, oltre il disponibile. Compensare con l'IMU di dicembre (16/12/2026) e regolarizzare il credito.

### 23. Assicurazioni Generali
Bonifici del 17/10/2025 (1.053,80 €) e del 23/03/2026 (2.107,60 €) senza ricevuta; polizze vita 83166793 e 83168158 con addebiti SDD senza ricevuta; contratti 084369036 e 084369086 intestati a persone fisiche: costi dell'impresa?

### 24. Professionisti: documenti mancanti
Panarella 6 bonifici 2021-2022 (3.780,88 €); Ferrantini 1.500 € (10/05/2023); De Juliis 2.918,24 € (aprile 2025) e FPR 6/24 senza bonifico; Di Pietro 1.068,80 €; Campanile 2.760 €; De Palma 2 × 2.030,72 €; Alabiso 2.472 €; Vitelli 2 × 500 €; Parlunk 1.325 €. Marotta 1.122,24 € pagato due volte (16/05 e 27/05/2024)? Ciervo: nessun doppio pagamento (FPR 9/26 pagata in due rate); da verificare FPR 8/26 e 10/26.

### 25. Sicurezza: protezione delle tabelle del riordino
Applicare `supabase/migrations/0164_protezione_tabelle_riordino.sql` (12 tabelle e 7 viste leggibili senza accesso). Contiene `revoke`: incollarla nell'editor SQL di Supabase da computer, oppure approvare la richiesta nell'app Claude.

### 26. Riordino cartelle: 3 domande
1) Bollette Eni intestate a Liuzza Marina e Parisi Antonio (nei cedolini): bonus utenze 2022 ai dipendenti o file personali? 2) Fideiussione 2014 per Carcavale Salvatore: quale contratto? 3) Cartelle ADER di Michele e Antonietta Ceraldi (in File personali): se le ha pagate la società, vanno segnate come anticipi al socio.

### 27. Multe del Comune di Napoli: differenze da pagare e pagamenti non trovati
66 verbali letti dal testo dei PDF (tabelle `verbali_controllo`, `verbali_pagamenti`, vista `verbali_esito`). Pagati in tempo: 32. Pagati con importo ridotto ma in ritardo (differenza da pagare; verificare se il Comune l'ha chiesta): A24110270032 (7 giorni, mancano 12,60 €), A25111111375 (6 giorni, mancano 24,45 €), B21123222985 (6 giorni, mancano 26,10 €, pagamento trovato solo in banca). Totale 63,15 €. Nessun pagamento trovato per 30 verbali. Per 9 verbali (targa DW730ZF) manca la data di notifica. Verbale T23260465978: notificato il 23/03/2023, pagato il 28/03/2023, quindi in tempo. Domande: chi ha pagato i verbali senza ricevuta? Sono arrivate richieste di integrazione dal Comune?

### 28. Classificazione degli ultimi 816 PDF: decisioni e controlli
Classificati dal testo (`categorie_correzioni`, motivo «classificazione dal testo 15/11/2026»). 158 in «Da verificare» (atti legali, testi illeggibili, brochure, listini). Domande: 1) modelli INAIL intestati ad Antonietta Ceraldi senza partita IVA: file personali o INAIL? 2) fatture e ricevute Anthropic, OpenAI e Replit doppie: tenere solo la fattura? 3) servono categorie nuove per DVR e privacy, Mod. 69, note di debito dei fornitori? 4) un PDF con credenziali di accesso a un portale è in Da verificare: va protetto. 5) «codici pennetta.pdf» ha password e non è stato aperto. Decisioni del titolare 15/11/2026: i modelli INAIL con il codice fiscale di Antonietta Ceraldi restano file personali; le 45 ricevute doppie di fatture estere vanno tra le copie da eliminare (non cancellate); i PDF con credenziali restano in Da classificare. Aperte: domande 3 e 5. I file non sono stati spostati su Drive: 765 in coda in `drive_da_spostare`, serve il via del titolare.

### 29. Scansioni senza testo: 1.255 PDF da leggere con OCR (lunedì)
PDF che sono solo immagini. Il connettore Drive li legge con il riconoscimento del testo, ma un file alla volta. Piano: provare prima un campione di 50, poi decidere se leggerli tutti con assistenti in parallelo. **FATTO il 23/11/2026 (`0665`-`0667`): lette tutte le 1.254 scansioni, 117 non leggibili da guardare a mano; nessun estratto bancario.** **Campione di 50 letto il 23/11/2026** (`0660`): 47 letti, 3 no; nessun estratto bancario, quasi tutti documenti veri (verbali e ricevute di multe, ordinanze, TARSU, CU, polizza, DVR, lettere INPS): non sono da eliminare. Restano ~1.200 da leggere: costo alto (circa 100.000 token ogni 10 file), da decidere se tutte o per cartella. Nel frattempo restano in `99 Copie da eliminare/Scansioni senza testo`: non eliminarli prima della lettura, perché alcuni sono documenti veri (DURC, ricevute di versamento, documenti di cantiere). Poi rivedere tutte le classificazioni già fatte per cercare errori.

### 30. Fogli di calcolo troppo pesanti e dati personali nei fogli letti
5 fogli (1,6-3,3 MB) sono troppo pesanti per la lettura automatica e vanno letti con uno script sul computer: prima nota 2023, salari 2018-2023, Prima Nota Salari (2 copie), Gestore Attività PRO. Gli altri 119 fogli e csv sono nel database (prime 1.500 righe per foglio) e contengono dati personali dei dipendenti: riservati. 69 sono in «Da verificare» (report di fatture, corrispettivi, finanziamenti dei soci, budget, conteggi): da rivedere.

## Scadenze nello scadenzario (tabella `avvisi`)

- 16/11/2026, avviso 9750: ravvedimento addizionali e 1075 di settembre 2026 (415,38 € + sanzione 1,39% e interessi = 421,72 €).
- 16/11/2026, avviso 9751: ritenute 1001 di settembre 2026, due modelli diversi: stabilire l'importo e versare con ravvedimento.
- 16/11/2026, avviso 9752: INPS di settembre 2026 (6.689,80 €) con sanzioni civili.
- 16/11/2026: DM10 e ritenute di ottobre 2026 (scadenza ordinaria).
- 30/11/2026: LIPE del terzo trimestre 2026.
- 15/12/2026, avviso 4: integrazione TD17 della fattura estera SumUp MFNRDMC4202610 (568,22 €).
- 16/12/2026: IMU (da compensare con l'IMU pagata due volte il 16/06/2026).

## Domande per il titolare (16/11/2026, periodi di lavoro)
- Moscato Emanuele: è cessato il 01/07/2026? Serve la busta di luglio 2026?
- Murolo Mario: quando è finito il rapporto iniziato il 20/11/2024?
- Valerio e Vincenzo: buste paga di gennaio-aprile 2026 da cercare. Le hai?

## Domande per il titolare (16/11/2026, riepilogo dipendenti)
- Valerio e Vincenzo: rapporto co.co.co. dal 01/01/2024. Hai il contratto o l'UNILAV?
- Murolo: il primo rapporto (nov 2024) è un tirocinio da 800 €. I cedolini arrivano fino a ottobre 2025. Cosa era davvero?
- ~~Dias: netti negativi a ottobre e novembre 2024~~ Risolto il 16/11/2026 leggendo i cedolini: è il netto negativo riportato al mese dopo (voce ZP9970). Conta zero.
- ~~Guarino, novembre 2024: netto 2.344,86 €~~ Risolto il 16/11/2026: letto sul PDF, 2.344,86 € è giusto (busta di cessazione su due pagine).
- ~~Solla, giugno 2024~~ Risolto il 16/11/2026: letto sul PDF, il netto è 984,97 € (era sulla seconda pagina).
- Chakir, maggio 2024: netto 2.275,18 €. È giusto?
- Capezzuto, gennaio 2023: anticipo TFR 3.100 € e recupero acconto 2.500 €. Come si contabilizza?
- Cessazioni senza dimissioni in posta: Capezzuto (giu 2023), Iacovelli, Segreto. Erano dimissioni, licenziamenti o scadenze? (Trovati il 16/11/2026 i moduli di dimissioni di Capezzuto 13/11/2023, Solla 18/11/2023 e 06/06/2024, Liuzza 08/06/2023, D'Alma 13/06/2024, Moscato 01/07/2026, Pocci 31/08/2026.)
- Settembre 2024: non trovato. Hai il LUL?

## Domande per il titolare (16/11/2026, bonifici degli stipendi) — promemoria 31-36 (31, 32, 33 chiusi)
- ~~8 agosto 2023: due bonifici «beneficiari vari»~~ Risolto il 16/11/2026: 1.350 € a Dias, 1.450 € a Moscato.
- ~~8 agosto 2023: bonifico BNL di 1.400 € a Vespa~~ Risolto il 16/11/2026: è di Vespa.
- ~~5 giugno 2025: distinta di 2.469 €~~ Confermato il 16/11/2026: Parisi 1.215 € + Moscato 1.254 €.
- Conciliazioni del 06/12/2023: i saldi di Valerio (8.000 €) e Vespa (6.000 €) sono stati pagati? Come? Servono i verbali firmati (ho solo le bozze del consulente).
- Paghe di dicembre 2022: le aggiungo anche per gli altri dipendenti? I bonifici di gennaio-febbraio 2023 le pagano.
- Ottobre 2026: quando arrivano i cedolini definitivi vanno riletti.
- De Simone, settembre 2025: «Trattenute varie» 858 €. È il recupero di un acconto?
- Differenze grandi: Antonietta (nessun bonifico da luglio 2025), Liuzza (nessun bonifico dopo febbraio 2025), Iazzetta (nessun bonifico dal 2026), Vincenzo (pagato molto più del dovuto). Mancano bonifici, ci sono contanti o altri conti?
- Valerio, 04/10/2023: bonifico di 2.000 € con causale «stipendio 2023» ma segnato come prestito nel prospetto dei prestiti. Quale vale?

## Domande per il titolare (17/11/2026, bonifici dell'Excel senza estratto) — promemoria 45-46
- 45: 12 pagamenti dell'Excel dei bonifici (2023-2025) non si trovano né negli estratti su Drive né negli avvisi della banca in Gmail (altri 7 sono stati trovati il 17/11/2026 negli avvisi del 05/02/2024 e segnati certi). Servono gli estratti 2024-2025 del conto BPM 5627 e della BNL (per la BNL anche 2023), oppure dimmi da quale conto sono stati pagati. L'elenco è nel promemoria 45 del database.
- 46: assegno di 984,97 € del 28/06/2024 sul conto BPM 5462, uguale al pagamento di giugno 2024 di Solla. Confermi? Se hai la copia dell'assegno, caricala in Drive.

## Sicurezza (17/11/2026) — promemoria 47
- 47: in due file del vecchio gestionale su Drive ci sono chiavi scritte in chiaro: un token GitHub (dentro una guida; il testo dice anche di revocarlo subito) e i dati di accesso di un'app PayPal (ID cliente e chiave segreta). Dal database le ho tolte, ma i file su Drive sono come prima. Da fare tu: revocare il token su GitHub e generare di nuovo la chiave dell'app PayPal. Poi, se vuoi, si possono spostare o togliere i due file da Drive.

## Categorie grandi (17/11/2026) — promemoria 48
- 48: ricontrollate le categorie grandi; cambiata la categoria di 187 documenti, **nessun file spostato su Drive**. Da decidere: (1) 104 documenti (102 della riscossione e 2 verbali) senza la partita IVA della società e con il codice fiscale di una persona (soprattutto Vincenzo, poi Valerio, Pane Giuseppina e un'altra persona): per la tua regola sono «File personali»; li sposto in «95 File personali»? (2) circa 26 verbali intestati ad Antonietta (indirizzo della società, senza codice fiscale): azienda o personali? (3) 35 atti di causa nella nuova categoria «Atti legali e contenzioso»: vuoi una cartella apposita in «07 Società»? (4) 13 documenti della riscossione senza partita IVA né codice fiscale da leggere uno a uno.

## Stipendi dei soci (17/11/2026) — promemoria 49-50
- 49: Valerio, gennaio 2024: la busta di fine rapporto ha netto zero perché la voce «Prestito» di 7.950,84 € è stata recuperata in busta. Confermi che va contata come restituzione del prestito nel prospetto dei prestiti (e nelle domande per la commercialista)?
- 50: Valerio e Vincenzo non hanno buste paga da gennaio ad aprile 2026 (nelle email dello studio paghe non compaiono; ricompaiono da maggio 2026) ma in quei mesi ci sono bonifici a loro nome. Erano senza busta? Se esiste, mandami il PDF o dimmi di chiederlo allo studio; se non c'è, dimmi come contare quei mesi.

## B&B e colazioni (17/11/2026) — promemoria 52-56
Dal confronto con il vecchio gestionale (`docs/CONFRONTO_BB_VECCHIO_NUOVO.md`). Nel database i numeri sono 52-56.
- 52: avvisi al bar quando un albergatore crea QR o ordina (nel vecchio: Telegram). Li vuoi? Su quale canale (Telegram, WhatsApp, email)? Per Telegram o WhatsApp serve un tuo accesso.
- 53: servizio al tavolo per camera con maggiorazione (nel vecchio c'era). La vuoi? Quanto costa e chi la paga (l'albergo dal credito o l'ospite al banco)?
- 54: (1) sospendere una struttura senza cancellarla (niente nuovi QR né letture): la vuoi? (2) fattura o scontrino della ricarica: la regola è in attesa della commercialista (buono multiuso o monouso?); appena risponde costruisco l'elenco «fatture da emettere».
- 55: allergie e intolleranze per camera, come nota dell'albergatore. La vuoi, e deve vederla il banco alla lettura del QR?
- 56: link per le recensioni: mi dai il link «Scrivi una recensione» della scheda Google? Lo metti in B&B › Impostazioni. Gli inviti per WhatsApp (con consenso dell'ospite) del vecchio gestionale: li vuoi?

## Ricette: pesi medi (17/11/2026, aggiornato il 18/11/2026) — promemoria 57
- **Confermati dal titolare il 18/11/2026** (`0340`): uovo 55 g, tuorlo 20 g, limone 120 g, carota 80 g, cipolla 150 g, peperone 200 g, lime 70 g, ciliegia candita 5 g, bustina di vanillina 0,5 g; panna 1 kg al litro, latte 1,03, olio di oliva ed extravergine 0,915, passata 1,05, maionese 0,95, margarina 0,92.
- Restano da confermare: albume 33 g, mela 180 g, ananas 700 g di polpa, pacco di pasta 500 g (pasta secca, pasta mista, bucatini), coda d'aragosta 100 g, olio di semi 0,92 kg al litro, succo di limone 3 g di limone per ml.
- Prezzi in fattura ancora da sistemare: aglio, mirtilli, gocce di cioccolato (prezzo di un altro prodotto).

## Coda Lotti (18/11/2026) — promemoria 58
- Associati 1.458 prodotti della coda ai nomi nostri con regole sul testo della fattura (tabella `lotti_regole_associazione`, gruppi 1-5) ed esclusi 122 righe che non sono cibo (carta, stampi, vino, DDT). Restano **23 prodotti** che il testo non chiarisce: additivi da pasticceria con nome di marca (Svelto, Vigor, Sprint, Biesse+, Multi Tech, Trial-S, Sicao S 10, Chirico Granpastiera, Morellina), Elixir Fal, preparati dolci Sweet Drink, Halta spray, Valeria, Spicchio Moravia, cotolette agli spinaci, ciccioli, misto salumi e formaggi, una riga «Aromi» e una con testo illeggibile. Che cosa sono, o vanno esclusi?
- Nomi generici («Formaggi vari», «Aromi e essenze», «Cornetti e dolci da colazione surgelati», «Prodotti confezionati da rivendita»…): vanno bene per i lotti, non per il costo preciso. Quali vuoi separare?
- Miraglia S.r.l. (olive e capperi) è ora ammesso: «merce» e dentro il magazzino.

## Ricette: farina 00 o 0 (18/11/2026) — promemoria 59, CHIUSO
- Chiuso il 18/11/2026 (`0340`, `0341`): acqua di rubinetto senza costo; Margherita in grammi; Via Col Vento 1 litro; farina 0 per cornetto sfoglia, krapfen, panettone di Milano, pizza parigina e vesuvio, farina 00 per le altre 16 righe.

## Pagamenti dal conto SumUp (18/11/2026) — promemoria 60 — CHIUSO
- **Risposta del titolare (18/11/2026)**: i bonifici dal conto SumUp (19 stipendi e 20 altri pagamenti, 06/08-06/11/2026) vanno inseriti nel partitario. Le 103 ricevute Banco BPM nella categoria POS sono nel posto sbagliato: vanno spostate e la cartella su Drive corretta. I File personali restano su Drive nella cartella personale e non entrano nel gestionale.
- Lavoro da fare nella chat successiva: `docs/HANDOFF.md`, sezione 6, punto 0a. Da chiarire: il titolare ha scritto «137», i File personali nel database sono 347.

## Caricamenti da fare dopo la tua autorizzazione dal PC
- Completare i LUL di febbraio-dicembre 2023 e 2024 dalle cartelle Drive (centinaia di PDF da leggere).
- Leggere il file CERALDI.zip (19,7 MB) quando lo carichi in Drive o in chat.
- Leggere i LUL e i cedolini 2025-2026.
- Registrare nel database le proroghe e le trasformazioni che emergono dai cedolini.

### Domande per il titolare (16/11/2026, schede della commercialista)
- Valerio: il bonifico di 10.000 € del 27/12/2022 è un prestito (come lo registra la commercialista) o copre somme di novembre (come avevi confermato)? I prestiti 2022 della commercialista sommano 35.000 €.
- 8/8/2023: la commercialista scrive «Taiano 1.350» e «Parisi 1.450»; tu hai assegnato quei bonifici a Dias e Moscato. Confermi la tua versione?

## Accesso: il link «Password dimenticata» porta a localhost (19/11/2026) — promemoria 61
- L'email per cambiare la password arriva, ma il link apre `localhost:3000`. In Supabase › Authentication › URL Configuration il «Site URL» è ancora quello di prova: va messo `https://impresasemplice.onrender.com` e aggiunto `https://impresasemplice.onrender.com/**` tra i «Redirect URLs». Si fa solo dal pannello Supabase con l'accesso del titolare. Intanto: nel link sostituire a mano `localhost:3000` con `impresasemplice.onrender.com`.

## Documenti da scaricare dal cassetto fiscale e dai portali (19/11/2026) — promemoria 63
1) F24 con quietanza (Cassetto fiscale › Versamenti e rimborsi › F24 / Ricevute di pagamento): mancano le quietanze di 337 tributi. Per anno di versamento: 2014:34, 2015:36, 2016:34, 2017:54, 2018:60, 2019:66, 2020:6, 2021:6, 2022:3, 2023:2, 2024:13, 2025:9, 2026:14. Scaricare per ogni anno l'elenco dei versamenti con le ricevute (protocollo telematico).
2) Modello 770/2026 (imposta 2025), scadenza 02/11/2026 (Cassetto fiscale › Dichiarazioni presentate): ricevuta e quadri ST/SV/SX con i codici 1001, 1012, 1040 e le addizionali 3802 (34 righi senza fonte). I 770 delle imposte 2014-2024 ci sono.
3) Dichiarazioni annuali (Cassetto fiscale › Dichiarazioni e ricevute): nel gestionale ci sono già IRAP 2008-2016 e 2019-2024, IVA 2003-2005 e 2016-2025, REDDITI/UNICO società di capitali 2003-2024. Da scaricare: IRAP imposta 2017 e 2018; IRAP e REDDITI SC dell'imposta 2025 (presentate entro il 31/10/2026; riguardano i codici 3812, 3813, 2001, 2002 del 2025); IVA 2006-2015 solo se servono.
4) LIPE (comunicazioni liquidazioni periodiche IVA): nel gestionale ci sono già tutti i trimestri 2017-2026 tranne il 4° trimestre 2019; il 3° trimestre 2026 va presentato entro il 30/11/2026.
5) Corrispettivi (portale Fatture e Corrispettivi › Consultazione › Corrispettivi, XML): dal 06/11/2026 a oggi (mancano 13 giorni); dei periodi precedenti nel gestionale ci sono solo 2023-2026: se il registratore telematico c'era prima, servono anche 2019-2022.
6) Fatture elettroniche ricevute (portale Fatture e Corrispettivi › Consultazione): 2020 ha solo 148 fatture contro 837 del 2019 e 669 del 2021: controllare se manca un periodo e scaricare tutto il 2020; poi le fatture dal 17/11/2026 in poi. Fatture emesse: nel gestionale ce ne sono solo 24 (2022-2026): scaricare l'elenco delle emesse dal 2019.
7) Comunicazioni e avvisi nel cassetto (Cassetto fiscale › Comunicazioni / Avvisi telematici): avvisi bonari, esiti dei controlli automatizzati (770, LIPE, IVA) e comunicazioni di irregolarità dal 2018.
8) Agenzia delle Entrate-Riscossione (portale separato, non è il cassetto): cartelle, rateizzazioni, rottamazioni e «estratto di ruolo» aggiornato.
9) Cassetto previdenziale INPS (non è l'Agenzia delle Entrate): DM10 e Lista F24 per le righe INPS senza modello (codici DM10, DMRA), e il DURC/regolarità contributiva più recente.
10) Non sono nel cassetto: i modelli F24 della commercialista (Marotta) per IMU 3918, TEFA 3944/3931, TARI, COS/COC, RC01, 9001, 3850-3852 mancano per 42 periodi (2017-2026): chiederli a lei; le copie dei versamenti allo sportello stanno solo nelle ricevute della banca.

## Collegare Google Drive alla posta (19/11/2026) — promemoria 64
Supabase ha già l'account di servizio di Google, ma quell'account può solo leggere Drive: non può creare file (errore 403 «Service Accounts do not have storage quota»). Per far salvare gli allegati della posta in «00 DA LEGGERE» basta un piccolo programma sul tuo Drive (5 minuti, una volta sola, senza Google Cloud):
1) Con l'account ceraldicontabilita@gmail.com apri script.google.com › Nuovo progetto.
2) Cancella il testo e incolla il codice che ti ha dato Claude in chat (contiene una chiave segreta: non condividerlo). Salva.
3) «Distribuisci › Nuova distribuzione › App web»: «Esegui come: Me», «Chi ha accesso: Chiunque». Tocca «Distribuisci», «Autorizza l'accesso» e scegli l'account (se dice «app non verificata»: Avanzate › Vai al progetto).
4) Copia l'indirizzo dell'«App web» (finisce con /exec) e mandalo a Claude in chat: lo inserisce nel gestionale.
Dopo il passo 4 la posta parte da sola ogni 30 minuti. In alternativa, più lunga: autorizzazione OAuth con la funzione google-autorizza (vedi docs/HANDOFF.md).

## Tre PDF da guardare a mano (19/11/2026) — promemoria 65
1) Fac-simile INAIL del 12/02/2026 (studio Ferrantini): 159,18 euro, ditta 18506582, intestato a CERALDI ANTONIETTA. È della società o è personale? Se della società va in «Tributi e contributi», se personale in «File personali».
2) «F24 sig ceraldi M.pdf» (Marotta, 19/06/2026): solo immagine, da guardare a mano.
3) «DOC261112.pdf» (Ferrantini, 26/11/2012): solo immagine, da guardare a mano.

## Codici delle stampe di presenza dello studio paghe (19/11/2026) — promemoria 66
Nelle 333 stampe di controllo ogni giorno può avere un codice: AI (~1.680), AH (~1.040), FE (~380), RL (~60), PN (7), MO (4), PL (3). Probabili: FE = ferie, RL = ROL. Da spiegare: AI, AH, PN, MO, PL. Si risponde in HR › Foglio presenze › «Codici dello studio».

## Privacy e Cookie della carta (19/11/2026) — promemoria 69
Pagine pubbliche /privacy.html e /cookie.html scritte su quello che la carta fa davvero. Mancano i recapiti del titolare (indirizzo, email o PEC): dimmeli. Fai controllare i due testi dal consulente. Se la carta in futuro raccoglie dati, vanno rifatti.


## Censimento dal contenuto: script Gemini e casi da guardare (19/11/2026) — promemoria 68
Tutti i documenti sono stati censiti dal contenuto; nomi nuovi e spostamenti sicuri sono in corso. Da fare dal titolare:
1) installare lo script `strumenti/drive_censimento_gemini.gs` su script.google.com con la chiave `GEMINI_API_KEY` (legge scansioni e immagini che il gestionale non legge); passaggi in `docs/CENSIMENTO_CONTENUTO.md`;
2) dire se spostare i file personali e gli atti legali (promemoria 48): per ora restano fermi;
3) ~~guardare i 143 documenti con stato «il testo non conferma la categoria»~~ fatto il 19/11/2026: 8 spostati, 135 confermati.

## Documenti del personale senza persona (19/11/2026, promemoria DB, migrazione 0387)
337 file «Personale» non legati a una persona, letti dal contenuto: 82 riguardano 36 persone non in anagrafica (ex dipendenti): serve il via libera per creare le loro schede «non più in servizio» e legare i file. 192 «prospetti paghe» non sono cedolini di una persona (76 stampe dello studio Ferrantini, 116 senza intestazione): restano «da leggere». 3 bilanci finiti in «contratti».

Aggiunta del 19/11/2026 (sera) al promemoria 68: due pagamenti CBILL ad Agenzia delle entrate-Riscossione (20/09/2021, 62,79 €; 13/09/2022, 89,50 €) sono addebitati su conti intestati a persone. Sono rimasti in «Riscossione e cartelle»: dire se sono della società o personali.

## Leasys HB411GV: fatture e pagamenti da confermare (19/11/2026, promemoria DB, migrazioni 0408 e 0409)
Bonifici 9.781,51 €; fatture della targa 11.685,00 €. Domande aperte: (1) addebito automatico del 02/11/2026 di 1.131,68 € (canone + 12,20 €?); (2) canone di settembre non nell'archivio; (3) fattura 202512038938 (2.130,63 €) e residuo 89,10 € della 202511784332: di quale targa?; (4) canoni di agosto, ottobre, novembre e fattura 156,60 € senza pagamento: sono da pagare?; (5) 4 XML dei canoni in «Da eliminare - Fatture XML doppie» che non sono doppie: spostarle?

Aggiornamento del 19/11/2026 (sera) al promemoria 48: il titolare ha detto di spostare i file personali e gli atti legali. Fatto (122 file personali, 36 atti legali in «07 Società/Atti legali e contenzioso»). Resta aperto solo il punto 2: i verbali intestati ad Antonietta sono dell'azienda o personali?

Aggiornamento del 19/11/2026 (sera) al promemoria 48, punto 2: chiuso. Decide la targa: DW730ZF e DW203YV sono veicoli personali. Restano 13 solleciti del Comune intestati ad Antonietta senza targa letta, lasciati in «Verbali e sanzioni».

## Mutui: cosa manca nei documenti (19/11/2026, promemoria DB, migrazione 0416)
(1) mutuo 7629783 (50.000 € erogati il 25/07/2024): niente contratto né piano, 24 rate in banca fino al 25/07/2026, una sola quietanza: finito con luglio 2026? (2) mutuo 5217466: rata 60 del 24/02/2026 e rate 1–2 del 2021 solo in banca: chiuso? (3) mutuo 4851906: mancano le quietanze di dicembre 2023, settembre e ottobre 2026; (4) il mutuo BNL (700.000 €, estinto il 26/02/2021) è stato sostituito dal 5217466 (surroga del 24/02/2021)?; (5) cespiti: nessun documento li elenca.

Aggiunta del 19/11/2026 (sera) al promemoria 68: 251 documenti che stavano tra i prospetti paghe sono fogli presenze del Libro unico (stampa definitiva). Ora sono in «05 Personale/Presenze». **Risposta del titolare (19/11/2026): sì.** Caricati nel Foglio presenze (6.490 giorni, `0418`). Resta una domanda: per novembre 2023 ci sono due fogli del Libro unico della stessa persona con ore diverse (6,40 e 4,00 al giorno): **Risolto (titolare, 19/11/2026)**: valgono tutti e due perché è cambiato il contratto (cessato il 18/11/2023 a 6,40 ore, riassunto il 25/11/2023 a 4,00 ore). La pagina sceglie giorno per giorno il foglio del rapporto in corso (`0421`).

## 75 - F24 da far vedere al commercialista (19/11/2026)
1. **Gennaio 2017 risulta pagato due volte.** F24 del 16/02/2017 (saldo 1.409,27 €) e F24 del 04/04/2017 (saldo 987,69 €, con sanzioni da ravvedimento). Hanno le stesse righe: ritenute 1001 di gennaio 2017 (183,72), 1713 (12,87), addizionale regionale (168,47), addizionale comunale (23,66), gli stessi crediti usati (480,00 e 104,65) e l'INPS di gennaio 2017 (1.177,00). Tributi pagati due volte: 388,72 €, più l'INPS. Gli estratti conto in archivio partono da ottobre 2017: in banca non si può controllare. **Domanda per il commercialista: il primo F24 è stato davvero addebitato? Se sì, c'è un credito da recuperare.**
   - **Approfondimento del 20/11/2026.** Il doppio pagamento è vero: tutte e due le deleghe sono nel Cassetto fiscale. Quello in più è il secondo, del 04/04/2017 (987,69 € netti). Il titolare lo sapeva: nella mail del 03/12/2021 al commercialista («Re: Avviso 770/2018») aveva scritto «1001 gennaio deve diventare giugno», cioè usare il doppione per coprire giugno 2017, che non risultava pagato (importi quasi uguali: 173,41 + 168,47 + 23,66). **Lo spostamento non è stato fatto**: l'avviso è diventato la cartella 071 2023 00063004 67 «Controllo modello 770 anno 2017» (2.822,50 €), pagata per intero il 14/02/2024 (2.875,84 €). Dentro c'è proprio giugno 2017, con sanzioni al 30% e interessi, e il recupero del credito 1655 per 800,00 € più 240,00 € di sanzione. Quindi giugno è stato pagato con la cartella e il secondo pagamento di gennaio è rimasto inutilizzato. **Da chiedere al commercialista**: i 388,75 € di tributi e i 1.177,00 € di INPS pagati in più si possono ancora recuperare? Per i rimborsi di solito il termine è 48 mesi dal versamento: può essere scaduto. Per l'INPS guardare nel Cassetto previdenziale.
2. **Dicembre 2018, addizionale comunale (tributo 3848, Comune E906).** Nell'F24 del 16/01/2019 è scritto 442,72 €, lo stesso identico importo dell'addizionale regionale sulla stessa delega. Il 770/2019 dice dovuto 135,27 €. Differenza 307,45 €. **Domanda per il commercialista: importo sbagliato nella delega (pagato in più al Comune) o 770 da correggere?**

## 76 - TARI 2014-2018, Comune di Napoli: 5 F24 del Comune CHIUSO: per il Comune i pagamenti sono regolari (19/11/2026)
- **CHIUSO il 19/11/2026.** Trovata nella casella Gmail la PEC dell'ufficio TARI del 29/04/2025 («RE: Richiesta posizione codice contribuente 1917342»), firmata dalla Dirigente: «in allegato il saldo 2024 dovuto. **I pagamenti delle precedenti annualità sono regolari**». Per il Comune non c'è niente da pagare per gli anni prima del 2024. Quello che segue resta come storia.
- Nel 2018 il Comune ha chiesto 9.534,00 € (2015), 9.369,00 € (2016) e 9.286,00 € (2017): aveva messo due volte il locale di Piazza Carità (145 mq e 215 mq). La società ha chiesto la rettifica in autotutela.
- Quello che il Comune scrive di aver incassato coincide con l'archivio: 2016 = 3.224,00 € e 2017 = 3.140,00 €, uguali al centesimo. Per il 2015 il Comune dice 3.226,00 € e tra gli F24 in archivio ci sono solo 911,00 €. **Trovate il 19/11/2026 nel libro giornale** le 4 rate ordinarie: 03/11/2015 = 581,00; 05/01/2016 = 578,00; 08/03/2016 = 578,00; 20/04/2016 = 578,00 (totale 2.315,00; con i 911,00 fa 3.226,00, uguale al Comune). Non manca nessun pagamento: mancano solo i 4 PDF degli F24, da scaricare dal Cassetto fiscale e caricare su Drive.
- In archivio ci sono **5 F24 del Comune con TARI, interessi e sanzioni, senza data della banca**: 2014 = 1.362,00 €; 2015 = 1.143,00 €; 2016 = 1.141,00 €; 2017 = 1.140,00 €; 2018 = 1.025,00 €. **Totale 5.811,00 €.** Dal nome dei file risultano arrivati dal Comune il 01/07/2019 (dato preso dal nome, non dal contenuto). Sembrano gli avvisi rettificati dopo l'autotutela.
- Negli F24 pagati e nei movimenti di banca questi importi non ci sono (mancano però gli estratti BNL del 2019).
- **Domanda: sono stati pagati? Se no, il Comune può averli mandati alla riscossione.**
- **Ricerca in riscossione (19/11/2026)**: in archivio non c'è nessun atto di riscossione per la TARI 2014-2018. Le cartelle dell'Agenzia Riscossione con il Comune di Napoli sono altre (2013, 2014 e 2015, emesse prima del 2019; la cartella del 2019 da 35.464,66 € è la TARSU 2010-2012 della SAPNA; quella del 2022 da 199,16 € sono multe). Nessuna ingiunzione del Comune. Non è una prova: il Comune può riscuotere senza passare dall'Agenzia Riscossione. **Dove guardare**: il 29/04/2025 l'ufficio TARI ha risposto per PEC alla «Richiesta posizione codice contribuente 1917342»; in archivio c'è solo la busta, non il contenuto. Va cercata nella casella PEC e caricata su Drive.
- Attenzione: nella pagina Tributi le righe TARI 2016 e 2017 dicono «Pagato» perché il pagato è più alto di questo residuo. Non vuol dire che il residuo sia stato pagato.

## Verbali: 29 senza pagamento trovato (19/11/2026, promemoria DB, migrazione 0442)
- Uno dei 30 era pagato (B25121382028, 34,90 €, 15/05/2025): ora è riconosciuto.
- Per i 29 non c'è quietanza, ricevuta o bonifico con il numero del verbale. 10 sono su targhe personali.
- Un bollettino di 37,00 € del 10/03/2021 potrebbe essere uno dei 6 verbali 2020 di GA304TA: non scelto, tutti uguali.
- **Domanda: i verbali 2020-2022 (GA304TA, GA308TA, FR788JG, GE911SC Cellole) sono stati pagati in altro modo (bollettino a mano, autista)?** Senza prova resta «nessun pagamento trovato», non «non pagato».

## Fatture da collegare alla banca: 57 aperte (19/11/2026, promemoria DB, migrazione 0443)
- Chiuse 6: ARVAL (somma di 2 fatture) e 4 con differenza di centesimi.
- **Domanda 1: i fornitori «misto» con contanti in fattura (Kimbo, Siro, Sud Ingrosso, Top Spina, Rondinella, Cilatte, ME.PA, Big Food) sono pagati in cassa?**
- **Domanda 2: come sono stati pagati Vandemoortele (9 fatture), Scaramuzza, Saima, Ciervo FPR 8/26, Marotta, Divise & Divise, Monals (2.900 su 5.800), Gelinova (2.000 su 2.864,32)?** Nessun movimento in banca con quei nomi o importi.
- Differenze piccole su fatture pagate in parte: Europa 23 (4,92 e 23,94), Siro 14,09, Big Food 16,88, Scaramuzza 122,12 e 25,38, Vandemoortele 58,71, Leroy Merlin 42,75, Rondinella 58,00.

## Auto e conducenti: chi guidava le auto? (19/11/2026, promemoria DB, migrazione 0446)
- Nei documenti c'è solo l'intestatario del verbale, non il conducente.
- **Domanda: per GG782PN (13 verbali), GW980EP (12), GE911SC (10), GA304TA (8), GG262JA (5) e le altre, chi guidava e da quando a quando?** Si scrive nella pagina, con la fonte.

## Leasys HB411GV: secondo controllo (19/11/2026, promemoria DB, migrazione 0448)
- Il residuo di 89,10 € non è della HB411GV (fattura tutta Stelvio GG782PN).
- 12,20 € dell'addebito del 02/11 collegati alla fattura del 28/09; 1.119,48 € = un canone di mese non identificato.
- **Domande: (1) invio la bozza a Leasys/Fides (cc avvocato Limone)? (2) i canoni di luglio-novembre (3 da pagare, 3.358,44 €) sono dovuti, o l'avvocato ha trattato altro?**

Aggiornamento del 19/11/2026 (sera) al promemoria «Leasys HB411GV: secondo controllo», domanda 1: il titolare ha detto di lasciare la bozza così. La bozza a Fides (cc avvocato Limone) resta nelle bozze di Gmail, non inviata. Resta aperta la domanda 2 (canoni di luglio-novembre dovuti?).

## 81 - Da scaricare dal Cassetto fiscale: i 4 F24 della TARI 2015 (19/11/2026)
- Non sono in archivio e non sono nella posta. Il gestionale non può entrare nel Cassetto fiscale: servono SPID o CIE del titolare.
- **Come fare**: Agenzia delle Entrate › area riservata › Cassetto fiscale › Versamenti › Modello F24; anni 2015 e 2016; aprire il dettaglio e salvare il PDF di questi versamenti: circa 03/11/2015 = 581,00 €; circa 05/01/2016 = 578,00 €; circa 08/03/2016 = 578,00 €; circa 20/04/2016 = 578,00 € (le date sono quelle della contabilità: il pagamento può essere di qualche giorno prima).
- Poi caricare i 4 PDF su Drive in «00 DA LEGGERE»: il gestionale li legge da solo.
- Non è urgente: per il Comune il 2015 è in regola.

## HACCP: nessun punto di controllo inserito (19/11/2026, promemoria DB, migrazione 0450)
- 14 registri, 0 punti, 0 registrazioni.
- **Domanda: quali frigoriferi, congelatori e attrezzature vanno controllati, e con quale fonte per le soglie di temperatura?** Anche: vuoi che aggiunga il reparto alle produzioni?

## Dati noleggi dal vecchio gestionale: cosa ho importato e cosa no (19/11/2026, promemoria DB, migrazione 0452)
- Importato il verificato; non importato il canone 594,11 della GW980EP (le fatture dicono 682,17).
- **Domande: (1) FS135MG: il contratto è finito il 10/10/2019 o il 31/01/2020? (2) GX037HJ: cosa dicono le lettere di risoluzione del 17/09 e 24/11/2025, visto che i canoni sono pagati? (3) HB411GV: i canoni di luglio, agosto e settembre sono stati pagati in altro modo?**

## Verbali: altri 68 numeri nei documenti, senza il verbale (20/11/2026, promemoria DB, migrazione 0454)
- La pagina mostrava 66 verbali; altri 68 risultano da ricevute e avvisi, senza il documento del verbale.
- **Domanda: i verbali con importo ridotto (18,20 €, 26 €) sono tutti chiusi, o ce ne sono di non pagati? (20 non hanno nessun pagamento)** Inoltre i 3 canoni HB411GV di luglio-settembre segnati «pagati» dal file senza prova in banca.

## Altri verbali: 18 senza pagamento, cosa sono (20/11/2026, promemoria DB, migrazione 0457)
- **Domande: (1) i 6 verbali dell'azienda (578,80 € entro 60 giorni) sono stati pagati in altro modo? (2) per S792724 (Minturno) sono stati comunicati i dati del conducente? (3) i solleciti di Antonietta e l'auto FC540LS sono personali? (4) ASIA ha risposto alle contestazioni?**

## 86 - Cartelle: 0,14 € rimasti e una cartella del 2026 ancora aperta (20/11/2026)
1. **Ritenute di dicembre 2019 (5.963,56 €)**: nel 770/2020 risultano versate il 16/01/2020, ma l'F24 non è mai stato pagato (in archivio c'è solo il modello). Sono finite nella cartella 071 2024 00571434 49 (9.378,64 €, notificata il 01/04/2024), rateizzata il 05/12/2024 in 18 rate e, secondo il portale della riscossione al 18/10/2026, pagata per intero. **Resta un residuo di 0,14 € di interessi di mora: conviene pagarlo dal portale per chiudere la cartella.**
2. **Cartella 071 2026 00472218 30 ancora aperta**: carico 32.036,19 €, sgravio 25.556,10 €, pagato zero, **residuo 6.528,86 €** al 16/10/2026, non rateizzata. Da guardare: che cosa c'è dentro e se va pagata o rateizzata.
   - **Approfondimento del 20/11/2026 sulla cartella 071 2026 00472218 30.** È il controllo del 770/2023 (anno 2022): comunicazione n. 48672872313 del 09/06/2025, cartella notificata per PEC il 16/04/2026 per 32.036,19 €. All'inizio l'Agenzia non riconosceva nessun versamento del 2022. Il 17/04/2026 il titolare ha mandato gli F24 pagati al consulente del lavoro; l'Agenzia ha poi sgravato 25.556,10 €. **Restano 6.528,86 € al 16/10/2026** (6.480,09 di carico, 42,89 di mora, 5,88 di notifica; la mora cresce). Non è rateizzata; i 60 giorni sono scaduti il 15/06/2026.
     - **A) 4.583,42 €: due crediti usati in compensazione che l'Agenzia non riconosce.** 2.586,00 € più sanzione 775,80 e interessi 329,87: in archivio coincidono con il credito 1631 dell'anno 2021 (rimborsi da 730) usato in tre F24 del 2022. 624,67 € più sanzione 187,40 e interessi 79,68: coincidono con il credito 1701 usato nel 2022 (1.012,59) meno i 387,92 riconosciuti.
     - **B) 1.896,67 €: sanzioni ridotte e interessi sui versamenti del 2022 fatti in ritardo.**
     - **Da chiedere al consulente**: i due crediti erano spettanti e sono nel 770? Se sì, serve un'altra istanza di sgravio per i 4.583,42 €. Il resto va pagato o rateizzato per fermare gli interessi.

Aggiornamento del 20/11/2026 al promemoria «Altri verbali: 18 senza pagamento»: **chiuso il punto 3**: i solleciti di Antonietta e l'auto FC540LS sono personali (decisione del titolare). **Punto 4 (ASIA)**: il titolare dice che la risposta c'è, sul Drive o in posta: non l'ho trovata; **in attesa della cartella con i verbali inseriti dopo**. Restano aperti i punti 1 (6 verbali dell'azienda, 578,80 €) e 2 (dati del conducente di Minturno S792724).


## Bonifici dal conto SumUp: prova fatta, serve il tuo sì e 4 risposte (20/11/2026)
- Aperto, da riproporre il 27/11/2026. Domande: (1) cosa comprende il pagamento a Pocci di 4.062,76 € (+1.071,00 sul dovuto)? (2) i 3 bonifici da 1.500 € ai soci con causale «Rimborso finanziamento infruttifero» vanno tra i finanziamenti dei soci? e quello di Valerio del 01/09 senza causale? (3) quali altre fatture Vandemoortele paga il bonifico di 995,95 € (differenza 455,68)? (4) dove registro i 4 pagamenti legali (Comune di Napoli 625,00, MM 2.328,26, Sudmetro 2.659,37, Generali 3.208,25)? Dettaglio nel database (`promemoria_titolare`).


## INPS: 148,00 € forse pagati due volte (promemoria 89, 20/11/2026)
- Aperto, da riproporre il 21/11/2026. La dilazione INPS del 02/12/2020 (febbraio e agosto 2020, 6.050,00 € in 8 rate) è stata revocata il 27/12/2021 perché l'ottava rata non era pagata; la rata è stata pagata il giorno dopo. L'INPS ha emesso l'avviso di addebito 371 2022 00002766 08 000 (909,06 €), poi sgravato di 764,89 €; il resto, 144,48 €, è stato pagato con PagoPA il 20/10/2022. Avviso chiuso.
- **Da chiedere al consulente del lavoro**: il 03/02/2022 è stato pagato anche un F24 con RC01 «2/2020 – 8/2020» di 148,00 € (protocollo 22020334081456186/000001), che non compare tra gli sgravi. Nel Cassetto previdenziale risulta a credito?
- **Secondo punto**: dilazione INPS del 10/09/2025 (contributi di luglio 2025). Il piano dice una rata da 1.472,00 e tre da 1.477,00 (5.903,00 €); sono state pagate quattro rate da 1.472,00 (5.888,00 €): **15,00 € in meno**. Da chiedere al consulente se l'INPS li ha chiesti o li chiederà.

## Bonifici SumUp (20/11/2026): scritti; restano 4 punti
- Chiuso il promemoria della prova (migrazione 0475). Aperto «Bonifici SumUp: restano 4 punti da chiarire»: (1) Vincenzo 26/10 e bonifici del 01/11 (Vincenzo e Valerio): rimborso o stipendio? Il 26/10 è contato due volte; (2) Iazzetta 11/09 «paga ottobre» con importo di agosto; (3) cedolino di fine rapporto di Pocci; (4) Vandemoortele 455,68 € = 396,97 + 58,71, da confermare.


## INPS: due avvisi di addebito vecchi ancora «sospesi», 9.047,19 € (promemoria 91, 20/11/2026)
- Aperto, da riproporre il 21/11/2026. Sul portale della riscossione al 16/10/2026: **avviso 371 2011 20001963 21** (notificato il 06/07/2011, contributi di ottobre 2010 e di un altro mese del 2010: carico 3.280,99, pagato zero, residuo con mora e oneri 4.110,12 €) e **avviso 371 2012 00047648 48** (notificato il 28/05/2012, contributi di ottobre-dicembre 2011: carico 5.427,46, pagato 1.259,11, residuo con mora e oneri 4.937,07 €). Tutti e due sospesi: oggi non c'è niente da pagare, nessuna procedura attiva.
- Il 28/06/2023 è stata presentata per tutti e due la dichiarazione di sospensione legale (modello SL1) per prescrizione. In archivio e in posta non c'è la risposta.
- **Da chiedere al consulente del lavoro o al commercialista**: l'INPS ha risposto? Se non ha risposto entro 220 giorni la legge prevede l'annullamento: va chiesto il discarico dei due avvisi.

## Bonifici SumUp: chiusi i 4 punti (20/11/2026, migrazione 0477)
- Risposte del titolare applicate. Aperto solo «Pocci: manca il cedolino di fine rapporto»: il titolare deve mettere il cedolino finale (e il TFR) in «00 DA LEGGERE».

## Pocci: cedolino trovato, restano 1.071,00 € (20/11/2026, migrazione 0479)
- Il cedolino di agosto (cessato 31/08/2026, netto 1.769,76 €) c'è già. Il bonifico del 06/11 (4.062,76 €) supera di 1.071,00 € i cedolini; sul cedolino il TFR non è pagato. Domanda: sono il TFR liquidato? Serve il prospetto dello studio Ferrantini.

## Pocci 1.071,00 €: tralasciato (20/11/2026, migrazione 0481)
- Il titolare: «Possono essere anche soldi arretrati. Tralasciamo». Promemoria chiuso, nessuna scrittura.

## Saldi dipendenti (20/11/2026, migrazioni 0483 e 0484)
- Aperto «Saldi dipendenti: controllo del 20/11/2026»: Antonietta non pagata (debito 19.721 € dal 2024); residui vecchi di pagato-in-più per 10 dipendenti (pagamenti 2023-2025).


## INPS settembre 2026: delega di 6.647,39 € non risulta pagata (promemoria 95, 20/11/2026)
- Aperto, da riproporre il 21/11/2026. Delega con scadenza 16/10/2026: INPS DM10 settembre 2026 4.588,00 € e CXX 2.101,80 €, più ritenute e addizionali, meno crediti.
- Nessuna quietanza in archivio. Nessun addebito in banca fino all'11/11/2026.
- Se non è stata pagata va sentito il commercialista per la scadenza. Se è stata pagata va caricata la quietanza.

## Salari: tutto lo storico e cedolini agganciati (20/11/2026, migrazioni 0486-0488)
- Cambio regola del titolare eseguito. Da guardare nella scheda «Cedolini e bonifici»: i cedolini «pagati in parte» e «senza pagamento» (2018-2025) e i bonifici senza cedolino.

## Salari: cedolini senza pagamento (20/11/2026, migrazione 0492)
- Liuzza 2025 (9.932 €), Valerio e Vincenzo ago-ott 2026 e Antonietta: NON pagati (risposte del titolare). Da guardare: i «pagati in parte» e i bonifici senza cedolino nella scheda «Cedolini e bonifici».

## Stipendi: bonifici mancanti 2023-2024 (20/11/2026, migrazione 0493)
- Gennaio 2024: 2 bonifici su 11 cedolini; estratti 5627 e BNL 3192 finiscono a dicembre 2023. Il titolare non sa da quale conto: servono gli estratti 2024 o sapere di contanti/assegni.

## Promemoria 89 e 94 aggiornati (20/11/2026, migrazione 0494)
- 89: PagoPA 144,48 del 20/10/2022 non trovata (serve la ricevuta); dilazione 14/02/2020 +20,16. 94: risposte del titolare (Antonietta, Liuzza, soci ago-ott 2026 non pagati) e cifre di Valerio e Vincenzo.

## Promemoria 89: PagoPA 144,48 trovata (20/11/2026, migrazione 0495)
- Ricevuta AdER del 20/10/2022 nel database: pagamento provato; non risulta l'addebito sui nostri conti.

## Fornitori: 24 fatture «misto da decidere» (20/11/2026, migrazione 0499)
- 12.267 € senza collegamento: per ogni fornitore assegno, contanti, bonifico o ancora da pagare? Kimbo: «non lo so».
- Cilatte 506 (1.384,72 €): CHIUSA il 20/11/2026, collegata all'assegno 0208770013 del 18/11 (lista movimenti BPM).
- Siro 2/3293 (672,00 €), 2/3362 (610,00 €) e Kimbo 0070037401 (751,38 €): CHIUSE il 20/11/2026, erano bonifici SumUp (4, 11 e 12/11). Restano 17 fatture «miste»: vedi il promemoria 98.

## Fornitori «misto da decidere»: Kimbo risolto in parte (20/11/2026, migrazione 0501)
- 2 fatture Kimbo compensate da note di credito (pallet); restano 22 fatture, tra cui la Kimbo 0070037401 (11/11) senza nota di credito.

## Carte personali (20/11/2026, migrazione 0515)
- Cromo ET2070 (424,56 €): pagata con la carta di Valerio; rimborso REGISTRATO il 20/11/2026 con data 19/04/2026 (primo giorno con disponibilità di cassa dopo il pagamento del 20/03, con il saldo iniziale di 3.500 €). Chiuso.
- Da controllare nell'app da parte di Valerio (email del 20/11/2026): Distillerie Camel 7454/9 (nota di credito da 180 €), F.lli Fiorentino 1/4023 (918,06 €, non nell'app).

## Ritenute e posta (20/11/2026, migrazione 0518)
- Ritenute d'acconto 1040: agosto 2026 = 520,00 € (il modello F24 dice 310,00 €, nessun versamento, scadenza 16/09); ottobre 2026 = 210,00 € (Ferrantini FPR 122/26, da versare entro il 16/11, nessun modello né versamento). Il commercialista le ha versate? Servono le quietanze F24 1040 di agosto e ottobre.
- Posta: mittente «f.ferrantini@» (n. 12) incompleto e attivo; correggerlo in «f.ferrantini@email.it»?

## F24 addebitati il 18/11/2026 (migrazione 0519)
- La lista movimenti BPM del 20/11 mostra 4 F24 usciti il 18/11 (valuta 16/11): 6.614,46; 46,97; 8.656,69; 68,83 € (15.386,95 €). Nessuna quietanza in archivio, nessun modello con scadenza 16/11. Scaricare le quietanze dal Cassetto fiscale (SPID/CIE) o chiederle al commercialista: dicono se sono le ritenute 1040 di ottobre, l'INPS di ottobre o il ravvedimento di settembre (promemoria 95 e ritenute).

## Corrispettivi mancanti nel 2026 (20/11/2026, migrazioni 0522 e 0523)
- Risposte del titolare: **26/01–06/03/2026 locale chiuso**, **15–22/08 chiuso**: non sono errori.
- Controllo del Drive: 252 file «Corrispettivi 2026-…», dal 02/01 al 05/11, tutti letti. **Non ci sono file** per i 16 giorni singoli (08/03, 03/04, 05/04, 23/05, 08/09, 10/09, 14/09, 17/09, 22/09, 11/10, 13/10, 16/10, 20/10, 26/10, 28/10, 01/11) né dal 06/11 al 19/11. **16 giorni singoli CHIUSI dal titolare (20/11/2026, `0524`)**: chiusura cassa non inviata, il corrispettivo del giorno dopo comprende anche quel giorno (venduto del giorno dopo 1,5-2,5 volte la media del mese in 14 casi su 16): nessun incasso manca. Resta da caricare solo dal 06/11 al 19/11.

## Script Drive in errore 403: posta e PDF PayPal fermi (21/11/2026) — promemoria 0549
Il programma Google (Apps Script) del promemoria 64 funzionava fino a ieri; dal pomeriggio del 20/11 risponde «403». La posta non salva più gli allegati (378 messaggi rimasti) e il PDF mensile PayPal non si carica su Drive. Cosa fare, 3 minuti, con ceraldicontabilita@gmail.com: script.google.com › il progetto › «Distribuisci › Gestisci distribuzioni» › matita › «Esegui come: Me», «Chi ha accesso: Chiunque» › Distribuisci. Se l'indirizzo `/exec` cambia, mandarlo a Claude.

## Audit vecchio contro nuovo: 3 domande (21/11/2026)
- Escludi dalla coda: il movimento escluso resta visibile in una lista a parte, oppure sparisce dalla coda? (`docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md`, 2.11)
- Fatture estere incerte: vuoi il candidato più probabile già scelto con un solo tasto «Conferma», oppure la lista di tutti i candidati senza preferenza? (2.13)
- Conti: intendevi le schede dei conti correnti (banca) o il piano dei conti? (2.23)
- 57: posta a parole chiave (21/11/2026): costruita; resta una domanda: il testo delle mail resta nel database del gestionale (visibile solo agli utenti ammessi)? Va bene, oppure salviamo solo oggetto e mittente?
- 53 (aggiornato 21/11/2026): B&B servizio al tavolo = 1,50 € per camera, altrimenti colazione al banco (risposta del titolare). Da chiarire: chi paga (credito dell'hotel o ospite al banco), per ogni colazione o per camera al giorno, e chi sceglie tavolo/banco (albergatore, per camera).
- 53 (chiuso 21/11/2026): B&B servizio al tavolo: 1,50 € a persona, pagato dall'albergatore dal credito, scelto alla creazione dei QR (al banco senza supplemento). Costruito (`0571`).
- 57 (chiuso 21/11/2026): posta a parole chiave: il titolare ha deciso che il testo delle mail resta nel database (visibile solo agli utenti ammessi).

- 58 (21/11/2026): bonifico di 5.800,00 € del 16/11/2026 in uscita «a favore di Ceraldi Vincenzo», senza causale. Nell'anagrafica ci sono tre persone con il cognome Ceraldi: quale? E che cos'è (acconto, stipendio, rimborso, movimento da socio)? Si associa in Fascicolo paghe › «Bonifici da chiarire».
- 107-111 (21/11/2026, dal vecchio gestionale, `0580`): serve il libro giornale in partita doppia o basta il bilancio dello studio? Ferie e ROL solo dal cedolino o anche calcolati? Serve il responsabile dei turni? QR ospite B&B: somma dei prezzi banco o importo del menu, e asporto entro le 14:00 del giorno prima? Pacchetto mensile per il commercialista (nel vecchio mai inviato)?
- 107-111 aggiornato (21/11/2026): chiusi ferie/ROL (solo dal cedolino, fatto `0583`), responsabile turni (non serve), pacchetto commercialista (sì, da costruire: serve concordare il contenuto). Aperti: libro giornale (benefici spiegati, attende la scelta) e termine dell'asporto B&B (14:00 del giorno prima: spiegato, attende la risposta).
- 107-111 chiusi tutti tranne il libro giornale (21/11/2026): asporto B&B entro le 14:00 = sì (fatto `0587`), QR ospite = importo del menu, pacchetto commercialista = contenuto indicato dal titolare (fatto `0586`).

- 112 (22/11/2026, **chiuso**): copie di cortesia cestinate il 14/11. Controllo sul testo: 37 dei 41 PDF hanno già la fattura nel gestionale (la frase «le 41 fatture non sono nel gestionale» era sbagliata). 4 non trovate (2 Kimbo 2022, 1 del 2020, Fattura24 11/11/2025). **Ripristino impossibile**: i PDF cestinati il 14/11 non esistono più in Drive (né nel cestino né altrove); la frase «recuperabili fino al 14/12/2026» era sbagliata. Per Kimbo restano gli XML e i PDF originali in altre cartelle di Drive; per Fattura24 l'e-mail con il link e la nota di credito 88-2025-FE-NC del 13/11/2025 sono in Gmail.
- 112 (chiuso 22/11/2026): il titolare ha detto «sì, ripristina i 4 PDF»: non è possibile, i file cestinati il 14/11 non esistono più in Drive. Kimbo e Fattura24 hanno altre fonti (vedi `docs/HANDOFF.md`).

- 113 (22/11/2026, **aperto**): rateizzo 396164. Le 72 rate sono nel gestionale (Cartelle e avvisi › Rateizzi) ma nessuna è collegata a un pagamento: nessun importo uguale in banca, F24 o ricevute; gli estratti prima di ottobre 2020 sono incompleti. Servono: la mail con il documento completo (la ricerca «396164» nella posta collegata non trova nulla), come sono state pagate le rate (bollettino RAV, sportello, F24) con le ricevute, e quali copie su Drive tenere (8 PDF della stessa lettera, 3 script di prova, una ventina di fogli Excel). Piani non ancora caricati: 304739, 313922, 325328, 812706 (formato diverso) e 904285 (due lettere con importi diversi).
- 113 aggiornato (22/11/2026, `0619`): controllo nel database dei 31 link Drive del rateizzo 396164: solo 3 file sono collegati al gestionale (la scansione «rateizzo cartella VERBALE.pdf» e le due lettere [742b03] e [6087ab]); gli altri non sono letti da nessuna tabella e toglierli non rompe nulla. Non cestinato niente: attende il «sì» del titolare. Restano aperti i punti 1 (mail con il documento completo) e 2 (come sono state pagate le rate).
- 113 (22/11/2026, dopo il «cestina quelli non collegati»): cestinate 5 copie su Drive, controllate byte per byte (stessa impronta sha256 di file già collegati): 3 della lettera [742b03] (1FX46…, 1woQ5…, 1b6ui…), 1 della lettera [6087ab] (1l_cl…), 1 della scansione (1gBBT…). **Non** cestinati i fogli Excel «protocollo / CENSIMENTO_PROTOCOLLO / LINK CORRETTI» (modificati dal titolare il 21 e 22/11: sono suoi file di lavoro) né gli script `.py` (fanno parte di «Codice vecchio»). Controllo di tutto Drive col gestionale: 52.056 file nell'inventario, 42.694 collegati, 9.362 non collegati (368 usati da altre tabelle; 8.994 non usati: Codice vecchio 4.255, Dipendenti_Parte_01_di_04 3.088, ImpresaSemplice 1.563, Vecchio Drive - ancora da leggere 88); 10.625 documenti hanno più copie su Drive (15.365 copie in più, stessa impronta). Nessun cestino di massa senza una scelta per gruppo del titolare.
- 114 (22/11/2026, **aperto**, `0624`): 7 ex dipendenti 2011-2020 (Tramontano Giuseppe, Cicco Antonio, Gallo Alberto, Vitiello Jessica, Aurigemma Vincenzo, Dell'Aquila Mariagrazia, Del Deo Ivan) compaiono negli stipendi ma non in `dipendenti`: creo la scheda «cessato» con il solo nome? Finché non risponde restano senza `dipendente_id` (25 righe nel partitario, 23 nei cedolini storici, 22 nella prima nota Excel, 2 nei riferimenti dei pagamenti). Risposto: «RABUKKKANA» = «RABUKKANA», stessa persona (collegata).
- 114 **chiuso** (22/11/2026, `0625`-`0626`): «sì crea le schede cessato». Create 7 schede «cessato» (Aurigemma, Cicco, Del Deo, Dell'Aquila, Gallo, Tramontano, Vitiello) con il codice fiscale trovato nei documenti (prime sei lettere coerenti col nome, uno solo per persona); `dipendente_id` compilato in tutte le righe; nomi tagliati portati al nome intero. Restano 2 righe «SENZA NOME» nella prima nota Excel (nessuna persona).
- 115 (22/11/2026, **aperto**, `0628`): Legione Carabinieri Campania: servono codice fiscale o codice univoco per metterla in anagrafica (2 fatture emesse senza partita IVA né codice fiscale nei dati: FPA 1/22 e FPA 1/24).

- **117 (23/11/2026) Natura dei pagamenti ai dipendenti**: 954 su 1.291 bonifici hanno la natura ricavata dall'abbinamento al cedolino, non da un documento. Scelta: (a) tenerla ma scriverla «ricavata, da confermare» ovunque; (b) mostrare «da confermare» per tutti quelli senza documento. Vedi `docs/MIGLIORAMENTI_23_11_2026.md`.
- **118 (23/11/2026) Russo Carmine**: 607 € in più nel bonifico dell'8/8/2025 («luglio 2025 e 14esima», 1.684 € contro cedolino 1.077 €; la 14ª è già dentro il cedolino), tre bonifici con natura da confermare (1.000 € del 05/09/2025, 1.000 € del 02/04/2026, 292 € del 08/04/2026), cedolino di novembre 2025 mancante. Saldo oggi: pagato in più 1.098,83 €.
- **117 chiuso (23/11/2026)** e **118 ridotto**: il titolare ha detto che i bonifici vanno sulla posizione della persona e non devono essere uguali al cedolino; la natura non serve al saldo. Per Russo Carmine resta solo il cedolino di novembre 2025 mancante (nessun pagamento in quel mese).
- **119 (23/11/2026) 14ª di luglio 2025 e soci**: (1) la 14ª di luglio 2025 fu pagata a parte (5 bonifici dell'8/8/2025 «luglio e 14esima»); il cedolino separato di quei 5 (e degli altri) non è nel gestionale: va caricato? (2) Ceraldi Vincenzo nel 2026 ha pagato 42.730 € contro dovuto 10.513 € e Ceraldi Antonietta dovuto 11.525 € senza pagamenti: per i soci i pagamenti sono stipendio o prestito (regola del vecchio gestionale): vuoi indicare quali sono prestiti?
- **118 chiuso (23/11/2026)**: novembre 2025 di Russo Carmine è «non in forza» (contratto a termine finito il 10/10/2025, nuova assunzione dal 13/12/2025; dimissioni volontarie dal 01/11/2026, inviate il 15/10/2026): la risposta era già nei documenti letti (`rapporto_eventi`).
- **Estratti BNL 3192 da chiedere alla banca** (titolare, 23/11/2026, promemoria 41, migrazione `0672`): mancano 04/2018-09/2019 e 04/2020-06/2021 (e dal 2024); non si trovano né sul Drive né nella posta. Vanno chiesti alla banca; la contabilità parte intanto con i dati che ci sono. Quando arrivano: PDF su Drive e collegamento in `documenti_posizioni`.

## Verbali: verifica del recupero in busta

La coda corrente è «Controlli e consulente → Domande per il titolare». Cerca l’argomento «Trattenuta verbale», apri il fascicolo per vedere assegnazione e prova di pagamento e indica se proporre il recupero. Ogni verbale ha una sola domanda. Il riscontro documentale nel cedolino chiude il promemoria corrispondente.
