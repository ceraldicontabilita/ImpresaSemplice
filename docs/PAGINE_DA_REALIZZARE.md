# Pagine da realizzare nel nuovo gestionale

Data: 21/11/2026. Fonti: le schede segnaposto del menu (`public/index.html`, campo `vuota`), l'elenco aperto di `docs/PAGINE_DA_COSTRUIRE.md` (voci `[ ]`) e le 113 voci «che manca o è parziale» di `docs/logiche_vecchio/00_INDICE_E_MANCANZE.md` (sezione 4, con la mappa della sezione 3).

Questo file **sostituisce come elenco di lavoro** la parte `[ ]` di `PAGINE_DA_COSTRUIRE.md`: quel file è fermo al 13/11/2026 (molte voci `[ ]` oggi esistono già, per esempio Fatture emesse, Righe acquisti, Fornitori, tutte le pagine HR). La tabella «Riconciliazione» in fondo dice, voce per voce, cosa è già nel nuovo e cosa resta. `PAGINE_DA_COSTRUIRE.md` non è stato modificato: va solo spuntato secondo la tabella.

## Totale

- **113** voci dalla sezione 4 di `00_INDICE_E_MANCANZE.md` (9 gruppi);
- **6** pagine in più, trovate nell'elenco `PAGINE_DA_COSTRUIRE.md` e non coperte dalla sezione 4 (gruppo X);
- **2** schede segnaposto del menu (gruppo S).
- **Totale: 121 pagine o funzioni da realizzare.** Non sono contate le voci del vecchio mai usate o ritirate (sezione 4.10 di `00_INDICE_E_MANCANZE.md`): sono in fondo, con la decisione che serve.

Stato del confronto col vecchio gestionale: per tutte le voci è **«da confrontare»**. La sezione «Nel nuovo» di `00_INDICE_E_MANCANZE.md` è fatta dal codice, non da prove d'uso, e per Lotti è quasi sempre «non verificato». Prima di costruire una voce va controllato cosa c'è già nella scheda indicata nell'ultima colonna.

Dimensione: **piccola** = una funzione o una scheda; **media** = una pagina nuova con dati già presenti; **grande** = più pagine o dati nuovi da leggere. Priorità: **alta** = prime 15 dell'ordine di costruzione (sezione 7 di `00_INDICE_E_MANCANZE.md`) e voci con obbligo di legge o rischio di numeri sbagliati; **media** = lavoro quotidiano; **bassa** = comodità, decisioni da prendere o dati vecchi mai usati.

## Indice per gruppo

| Gruppo | Voci | Alta | Media | Bassa | Dimensione grande |
|---|---:|---:|---:|---:|---:|
| 4.1 Banca e riconciliazione | 15 | 5 | 10 | 0 | 2 |
| 4.2 Fatture, corrispettivi, Prima Nota, cassa | 17 | 7 | 6 | 4 | 2 |
| 4.3 Fisco, F24, tributi, IVA, scadenze | 13 | 5 | 5 | 3 | 4 |
| 4.4 Lotti, HACCP, Menu | 18 | 4 | 10 | 4 | 4 |
| 4.5 Personale | 17 | 2 | 8 | 7 | 5 |
| 4.6 Documenti, posta, notifiche, sistema | 10 | 2 | 2 | 6 | 0 |
| 4.7 Noleggio e verbali | 8 | 0 | 3 | 5 | 0 |
| 4.8 B&B | 9 | 0 | 3 | 6 | 0 |
| 4.9 Contabilità, bilancio, previsioni (serve una decisione) | 6 | 0 | 0 | 6 | 2 |
| X Pagine in più dall'elenco PAGINE_DA_COSTRUIRE | 6 | 0 | 3 | 3 | 0 |
| S Schede segnaposto del menu | 2 | 0 | 0 | 2 | 1 |
| **Totale** | **121** | **25** | **50** | **46** | **20** |

## Prima di costruire: pagine esistenti da riparare

Il controllo del 21/11/2026 (`docs/CONTROLLO_PAGINE_21_11_2026.md`) ha trovato pagine già costruite che non si aprono per un permesso mancante nel database. Si riparano prima delle voci nuove perché alcune voci qui sotto (4.5.4, 4.6.9, 4.8.9) ci poggiano sopra. Sono: Utenti e accessi, B&B Impostazioni, B&B Offerte, B&B Pagine dell'ospite, e le schede interne Permessi e Saldi del Foglio presenze, Bonifici da chiarire del Fascicolo paghe, Impostazioni della posta.

## 4.1 Banca e riconciliazione (15 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.1.1 | **Abbinamento a punteggio fattura-movimento** | Abbina un movimento di banca a una fattura con punti (fornitore, numero, scadenza) e tre prove. Oggi si abbina solo per importo e con un solo candidato: restano 357-360 movimenti 2026 da chiarire. | `logiche_vecchio/` 03 §1.3 B-C | grande | alta | da confrontare | Da collegare (`#/s3/collegare`) |
| 4.1.2 | **Coda «Scegli fattura» con motivi** | Mostra i casi dubbi (soggetto diverso, pagamento prima della fattura, più fatture in causale, 2-4 bonifici su una fattura) e fa scegliere al titolare. Evita abbinamenti sbagliati. | `logiche_vecchio/` 03 §1.3 C-D | media | alta | da confrontare | Da collegare |
| 4.1.3 | **Stipendi: abbinamento automatico bonifico-busta** | Abbina il bonifico alla busta con IBAN, poi codice fiscale, nome e cognome; periodo dalla causale; acconti e saldi. La parola «stipendio» non basta mai (regola del 20/11/2026). | `logiche_vecchio/` 03 §1.6 | media | alta | da confrontare | Riconciliazione: stipendi |
| 4.1.4 | **Coerenza POS: correzione della fase 1 e fase 2** | Corregge il giorno chiuso col giorno dopo (oggi il POS del giorno prima non si somma e risulta sempre «coerente»). Poi accrediti Numia, calendario con festivi, SumUp, avviso «XML mancante» a 7 giorni. | `logiche_vecchio/` 04 §1; 04 §7.1 | media/grande | alta | da confrontare | Coerenza POS |
| 4.1.5 | **PagoPA: ricevuta-movimento-verbale-cartella** | Collega la ricevuta PagoPA al movimento di banca e al verbale o alla cartella (codice + importo + uscita, candidato unico, importo ordinario o ridotto). | `logiche_vecchio/` 04 §3 | media | alta | da confrontare | PagoPA |
| 4.1.6 | **Le 10 nature con documento collegabile** | Per ogni movimento propone il documento che lo spiega (versamento, giroconto, rata mutuo, assegni, rate AdE, tassa auto, utenze, incasso fattura emessa, carta, prelievo). Solo se la causale è letta nel documento. | `logiche_vecchio/` 04 §2 e §4 | media | media | da confrontare | Da collegare / Riconciliazione banca |
| 4.1.7 | **Coda delle eccezioni con controlli** | Coda dei movimenti da chiarire con versione ottimistica (409), storico, «Escludi dalla coda» con motivo, «Analizza anomalie». | `logiche_vecchio/` 03 §1.3 F-H; 04 §2 | media | media | da confrontare | Riconciliazione banca |
| 4.1.8 | **Assegni: vincolo di citazione e proposte** | Nei livelli 2-4 l'assegno deve citare la fattura; intento di pagamento con punteggio; rata MP02; proposte per importo ambiguo e per somma esatta. | `logiche_vecchio/` 03 §3; 03 §5.4 | media | media | da confrontare | Assegni / Registro assegni |
| 4.1.9 | **PayPal: stato per transazione e biunivocità** | Ogni transazione PayPal ha uno stato; soglia 70; gambe in valuta; collegamento manuale a un addebito che non cita PayPal; «Riprocessa anno». | `logiche_vecchio/` 03 §4 | media | media | da confrontare | PayPal |
| 4.1.10 | **Archivio bonifici: associazione con punteggio** | Associa il bonifico a stipendio, fattura o verbale con punteggio e netto-ritenuta; ripartisce su più cedolini; distinte da non associare. | `logiche_vecchio/` 03 §2 | media | media | da confrontare | Bonifici |
| 4.1.11 | **Incassi e giroconti** | Fatture emesse con acconto e saldo; giroconti con la gamba sull'altro conto entro 3 giorni; nota di credito-rimborso; accredito POS Numia a candidato unico. | `logiche_vecchio/` 03 §1.3 C | media | media | da confrontare | Riconciliazione banca |
| 4.1.12 | **Regole banca imparate, più sicure** | Rifiuta i pattern generici, estrae il pattern da solo, regola per fornitore, applica solo ai movimenti senza categoria. Il pattern oggi è una regex: rischio con testi come `A.` o `(`. | `logiche_vecchio/` 04 §4 | piccola | media | da confrontare | Regole banca |
| 4.1.13 | **Commissione documentata nella quadratura** | Chiude la commissione solo quando c'è il documento. Non copiare la regola larga del vecchio (0,75-3,00 € chiusi senza documento: 1.340 movimenti). | `logiche_vecchio/` 03 §1.3 C1 e G | piccola | media | da confrontare | Riconciliazione banca |
| 4.1.14 | **Riepilogo unico della riconciliazione** | Una pagina con quattro numeri: banca, stipendi, documenti, F24. | `logiche_vecchio/` 03 §1.1 | piccola | media | da confrontare | Riconciliazione banca |
| 4.1.15 | **Saldo banca dall'estratto ufficiale** | Saldo dall'estratto con quadratura dei saldi, trasferimenti interni esclusi, riporto cassa, saldo SumUp e altri conti. | `logiche_vecchio/` 01 §8 | media | media | da confrontare | Finanziaria / Conti |

## 4.2 Fatture, corrispettivi, Prima Nota, cassa (17 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.2.1 | **Pagamento fattura a mano con prova** | Pulsanti cassa con data, banca con candidati, assegno; cambio metodo; spostamento cassa-banca con motivo; segnale di prova a livelli. | `logiche_vecchio/` 05 §3.2-3.5, §10 | media | alta | da confrontare | Fatture / Da pagare |
| 4.2.2 | **Metodo di pagamento del fornitore con validità e storico** | «Applica dal», lista dei fornitori senza metodo ordinata per fatture bloccate. Il metodo si legge solo dall'anagrafica (regola del 06/11/2026). | `logiche_vecchio/` 05 §8.2 | piccola | alta | da confrontare | Fornitori |
| 4.2.3 | **Quadratura dei corrispettivi** | Contanti = lordo meno POS con annulli; differenza «da verificare» sopra 50 €; quattro stati; dettaglio per aliquota; giorni senza RT; Prima Nota generata. | `logiche_vecchio/` 05 §4 | media | alta | da confrontare | Corrispettivi / Cassa |
| 4.2.4 | **Chiusura POS serale e versamento in banca** | Registra il credito verso il gestore (Nexi, Numia, SumUp) e il versamento come coppia cassa+banca collegata. | `logiche_vecchio/` 05 §2; 01 §5 | media | alta | da confrontare | Inserisci / Cassa |
| 4.2.5 | **Controllo mensile completo** | Contanti XML contro cassa, versamenti, fasi POS, esiti, vista giornaliera. | `logiche_vecchio/` 01 §5 | media | media | da confrontare | Controllo mensile |
| 4.2.6 | **Prima Nota: Provvisori** | Schede «Da decidere» e «In attesa della banca», conferma cassa o banca, modifica con motivo e storico, blocco delle parole bancarie in cassa. | `logiche_vecchio/` 05 §9.4, §9.6 | grande | alta | da confrontare | Prima nota |
| 4.2.7 | **Prima Nota: righe fuori saldo e schede** | Righe escluse dal saldo ma visibili (crediti POS, attese), SumUp con quadratura sull'estratto, Soci, Riepilogo e Fiscale, riporto cassa a catena. | `logiche_vecchio/` 05 §9.1-9.2, §9.7 | media | alta | da confrontare | Prima nota |
| 4.2.8 | **Verifica e pulizia Prima Nota** | Corrispettivi contro cassa, doppioni per prova originaria (con ripristino), risincronizzazione, metodi discordanti. Una fattura pagata con più assegni o rate non è un doppione. | `logiche_vecchio/` 05 §10 | media | media | da confrontare | Verifica prima nota |
| 4.2.9 | **Fatture emesse: «già nei corrispettivi?»** | Proposta e conferma, aggancio al corrispettivo del giorno, vendita autonoma, incassi, impatto su ricavi e IVA a debito. | `logiche_vecchio/` 05 §6 | media | media | da confrontare | Fatture emesse |
| 4.2.10 | **Cruscotto con selettore mese e anno** | Fatturato, costi, margine, cassa e banca da estratto, SumUp, IVA del mese, scadenze, grafico a 12 mesi. È la vista da telefono del titolare. | `logiche_vecchio/` 05 §1 | media | alta | da confrontare | Dashboard |
| 4.2.11 | **Righe acquisti: classificazione e regole** | Filtri, natura IVA, proposta/conferma/correzione, propagazione alla stessa descrizione dello stesso fornitore, collegamento a Lotti. | `logiche_vecchio/` 05 §7 | media | media | da confrontare | Righe acquisti |
| 4.2.12 | **Centri di costo con deducibilità e detraibilità** | 44 centri, parole chiave per fornitore, decisione «sicura» con margine, AI solo oltre soglia 0,6. Nel vecchio 222 fatture su 2.748 senza classificazione. | `logiche_vecchio/` 06 §8; 01 §12 | media/grande | bassa | da confrontare | Righe acquisti |
| 4.2.13 | **Controlli sulla fattura XML** | Totali coerenti, sconto merce, arrotondamento, omaggi, filtri e statistiche, esportazione PDF/Excel. | `logiche_vecchio/` 05 §3.5, §3.A.3 | piccola/media | bassa | da confrontare | Fatture |
| 4.2.14 | **Fatture estere: conferma e correzione dei campi letti** | Affidabilità per fornitore, scelta del pagamento PayPal tra i candidati. | `logiche_vecchio/` 05 §5 | piccola | bassa | da confrontare | Fatture estere |
| 4.2.15 | **Fornitori: statistiche e duplicati** | Fatturato per anno, pagate e non pagate, profili fiscali, duplicati e unione, regole SDD, ricerca per partita IVA e IBAN. | `logiche_vecchio/` 05 §8 | media | media | da confrontare | Fornitori |
| 4.2.16 | **Inserimento rapido completo** | Apporto soci (cassa o banca), acconto con nome dall'anagrafica, ultimi 5 inserimenti, fatture senza metodo con pulsante. | `logiche_vecchio/` 05 §2 | piccola | media | da confrontare | Inserisci |
| 4.2.17 | **Previsioni acquisti per prodotto** | Statistiche, trend, frequenza, quantità e costo per N settimane (vecchio: 5.075 righe, 882 prodotti). I dati sono già nelle righe acquisti. | `logiche_vecchio/` 02 §2 | media | bassa | da confrontare | Righe acquisti / Costi acquistati |

## 4.3 Fisco, F24, tributi, IVA, scadenze (13 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.3.1 | **Generatore delle scadenze ordinarie dell'anno** | IVA, LIPE, IRES/IRAP, ritenute, 770, CU, IMU, INPS, bilancio, CCIAA; spostamento da weekend e festivi; stato quietanza o confermata a mano. Oggi il calendario nasce solo dai documenti. | `logiche_vecchio/` 01 §6; 02 §3 | grande | alta | da confrontare | Calendario e scadenze |
| 4.3.2 | **Calendario: filtri e promemoria a mano** | Anno e mese, «da verificare», «chiuse», dovuto/pagato/residuo, nuova scadenza, urgenza entro 3 giorni, rate AdeR, notifiche. | `logiche_vecchio/` 02 §3 | media | alta | da confrontare | Calendario e scadenze |
| 4.3.3 | **Scheda F24 e riscontro con la banca a livelli** | Livelli CERTO/PROBABILE/PARZIALE, finestra 2 giorni lavorativi, soglia 5 €, conferma del titolare con motivo, allarmi (quietanza senza addebito, addebito senza quietanza, tributo versato due volte). | `logiche_vecchio/` 02 §9; 03 §1.5 | grande | alta | da confrontare | F24 |
| 4.3.4 | **Tabella di analisi F24** | Scadenza naturale (16 del mese dopo), giorni di ritardo, ravvedimenti, importi discordanti, doppi pagamenti DM10-RC01. | `logiche_vecchio/` 03 §1.5 | media | alta | da confrontare | F24 |
| 4.3.5 | **IVA calcolata dalle fatture per competenza** | Regole A-D, stato di detrazione per fattura, confronto con LIPE a tre colonne, ravvedimento IVA, blocco doppia detrazione. Serve come controllo sulla LIPE. | `logiche_vecchio/` 02 §4 | grande | media | da confrontare | IVA |
| 4.3.6 | **Piano tributi: griglia degli attesi** | Voci attese per anno, stato per mese, esiti PUNTUALE/RAVVEDUTO, fasce di sanzione, giorni di ritardo, catena DM10 → RC01. | `logiche_vecchio/` 02 §7-8 | grande | media | da confrontare | Tributi |
| 4.3.7 | **Ritenute: stato per ritenuta** | Puntuale, ravveduta, in ritardo; candidati quietanza da confermare; ricalcolo con anteprima. | `logiche_vecchio/` 02 §13 | media | media | da confrontare | Ritenute |
| 4.3.8 | **Cartelle: attesa «da pagare» e fascicolo a catena** | Chiusa solo dalla ricevuta con stesso IUV e importo; 60 giorni dalla notifica (data da PEC, mai inventata); catena dovuto-quietanza-avviso-cartella-piano. | `logiche_vecchio/` 02 §15 | media | alta | da confrontare | Avvisi e cartelle |
| 4.3.9 | **Piani AdeR e pagamenti rateali dichiarati** | Quadratura con `requires_review`, rata pagata solo con prova, pagamenti dichiarati con conferma esplicita (vecchio: 8 piani, 210 rate). | `logiche_vecchio/` 02 §15 | media | media | da confrontare | Avvisi e cartelle / INPS |
| 4.3.10 | **Carico manuale di dichiarazioni e F24** | Carica dalla pagina, risolve le versioni (integrativa più recente), catalogo codici ricercabile, dossier PDF/ZIP. | `logiche_vecchio/` 02 §6 | media | bassa | da confrontare | F24 / 770 |
| 4.3.11 | **Verifica di coerenza fiscale** | IVA mensile, F24 60xx, LIPE, F24 pagati contro banca, con tolleranze e semaforo. | `logiche_vecchio/` 06 §9 | media | media | da confrontare | Controlli e consulente |
| 4.3.12 | **Mutui: stati a più prove** | Tolleranza 5 €, dichiarazione del titolare, avvisi 2 giorni e 1 giorno prima. La base è buona. | `logiche_vecchio/` 01 §11 | piccola | bassa | da confrontare | Mutui e finanziamenti |
| 4.3.13 | **Incrocio IRAP 3800 e IVA annuale 6099** | Confronta dichiarazione e versato, soglia 1 €. | `logiche_vecchio/` 02 §10 | piccola | bassa | da confrontare | IVA / Tributi |

## 4.4 Lotti, HACCP, Menu (18 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.4.1 | **Caselle HACCP aperte ogni mattina** | Frigo e congelatori «da rilevare» alle 07:00, giorni non rilevati degli ultimi 45, dichiarazione continuativa, cadenze e interruttore per strumento. Obbligo per un locale. | `logiche_vecchio/` 09 §0.3, §8.1-8.2 | media | alta | da confrontare | HACCP |
| 4.4.2 | **Griglia temperature mensile** | Apparecchio per giorno, riga «come ieri», stati speciali, attendibilità. | `logiche_vecchio/` 09 §8.2 | media | alta | da confrontare | HACCP |
| 4.4.3 | **Supervisore con circa 20 allarmi** | Temperature non registrate dopo le 07:30, lotti scaduti, lotti in scadenza a 2 giorni, fornitori fermi da 16 giorni, libretti sanitari entro 30 giorni, silenziamento. | `logiche_vecchio/` 09 §2.2 | media | alta | da confrontare | Home reparti / Da fare |
| 4.4.4 | **Scadenze del prodotto finito** | Tabella per prodotto, uova cotte, lunga conservazione, scadenza a mano, congelamento, correzione con storico. Il tetto di 90 giorni oggi accorcia i 180 del vecchio. | `logiche_vecchio/` 09 §1.1 | media | alta | da confrontare | Produzione / Etichette |
| 4.4.5 | **Scheda Produci completa** | Impronta del piano, ingredienti mancanti con «ultimo acquisto», massimo producibile, sotto-ricette, produzione a fasi, correzione scarico, costo reale dal lotto. | `logiche_vecchio/` 09 §3.2, §3.5 | grande | media | da confrontare | Produzione |
| 4.4.6 | **Ricette: editor completo** | Creazione, clonazione, distinta base, varianti, prezzo da margine con anteprima, stampa, cestino. | `logiche_vecchio/` 09 §7.1-7.3 | grande | media | da confrontare | Ricette |
| 4.4.7 | **Azioni su lotto e «Lotti da usare oggi»** | Sposta, congela, recupera, sblocca richiamo; pagina con i compiti del giorno. | `logiche_vecchio/` 09 §4.2-4.3 | media | media | da confrontare | Lotti e archivio |
| 4.4.8 | **Richiami e registro ASL** | Richiami eseguiti con blocco e chiusura, scheda stampabile, registro lotti mensile, annuale e CSV. | `logiche_vecchio/` 09 §4.4 | media | media | da confrontare | Lotti e archivio |
| 4.4.9 | **Riordino automatico** | Soglia più consumo reale a 28 giorni, copertura 7 giorni, calendario fornitore, bozze per fornitore. | `logiche_vecchio/` 09 §6.2 | media | media | da confrontare | Scorte minime / Ordini |
| 4.4.10 | **Riconciliazione fattura-ordine e ricezione merce** | L'ordine si chiude con la fattura, contestazioni, ricezione collegata a ordine e lotto, reclamo automatico. | `logiche_vecchio/` 09 §6.3, §6.8 | media | media | da confrontare | Ordini |
| 4.4.11 | **Magazzino bar** | 631 prodotti con stock in pezzi o colli, richieste dei reparti, rettifica inventario, scorta critica a 3 livelli, «Merce ferma». | `logiche_vecchio/` 09 §5.2-5.3 | grande | media | da confrontare | Magazzino / Lavagna |
| 4.4.12 | **Produzione del giorno, consigliata, impasti, gelati** | Lista per reparto in un colpo, suggerimento dai consumi, calcolatore lievito, semilavorati. Dati nel vecchio scarsi (17 produzioni). | `logiche_vecchio/` 09 §3.3-3.7 | media/grande | bassa | da confrontare | Produzione |
| 4.4.13 | **HACCP: sanificazione, olio, manuale** | Piano per area (prodotto, diluizione, tempo), olio con esito automatico (polarità e temperatura), manuale generato dai dati, PDF mensile. | `logiche_vecchio/` 09 §8.3-8.6 | media | media | da confrontare | HACCP |
| 4.4.14 | **Etichette, banco, sprechi** | Sull'etichetta fattura, data e quantità per ingrediente; allergeni da banco in batch; rientro invenduto sul lotto; report sprechi con costo. | `logiche_vecchio/` 09 §4.5-4.6 | piccola | bassa | da confrontare | Etichette / Smaltimenti |
| 4.4.15 | **Menu cliente** | Filtro allergeni con la regola «informazioni insufficienti», orari di servizio, canali sala e delivery, aggiunte e rimozioni, esaurito. | `logiche_vecchio/` 09 §10, §14 | media | media | da confrontare | Carta e QR / carta.html |
| 4.4.16 | **Menu admin** | Immagini con associazione automatica, editor allergeni con proposte e tracce, «Da completare», esclusioni allergeni, backup. | `logiche_vecchio/` 09 §11-12 | media | media | da confrontare | Prodotti / Vetrina Menu |
| 4.4.17 | **Ruoli e PIN per reparto** | Operatore, caporeparto, responsabile HACCP; home tablet con tre avvisi. Oggi c'è una persona sola ammessa. | `logiche_vecchio/` 09 §0.2, §2.1, §8.7 | media | bassa | da confrontare | Home reparti |
| 4.4.18 | **Verifica dati, Collaudi, copie di sicurezza** | Pagine di controllo e prove su dati d'esempio. | `logiche_vecchio/` 09 §9 | piccola | bassa | da confrontare | Sistema |

## 4.5 Personale (17 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.5.1 | **Foglio presenze con ore** | Ore ordinarie e straordinarie in minuti, voci multiple, tipo feriale/domenicale/festivo, blocco «X» fuori rapporto, protocollo INPS, fonte e storico. | `logiche_vecchio/` 08 §5, §21 | grande | media | da confrontare | Foglio presenze |
| 4.5.2 | **Orario contrattuale a 7 giorni e «Compila dal contratto»** | Senza questo il foglio non si compila da solo; consolidamento dai turni. | `logiche_vecchio/` 08 §4-5, §21 | media/grande | media | da confrontare | Foglio presenze |
| 4.5.3 | **Riepilogo per il commercialista e invio** | Tabella per persona, PDF, email con allegati e note dei verbali, CSV, stampa. | `logiche_vecchio/` 08 §5, §21 | media | media | da confrontare | Foglio presenze |
| 4.5.4 | **Saldi ferie, ROL, permessi, ex festività** | Letti dall'ultimo cedolino (regola «un dato si legge dal documento»). Domanda aperta al titolare (08 §22, punto 1). Nota: la tabella dei saldi oggi non si apre (vedi controllo pagine). | `logiche_vecchio/` 08 §6, §21 | piccola/media | alta | da confrontare | Ferie e permessi |
| 4.5.5 | **Avvisi di scadenza del personale** | Contratto a termine entro 30 giorni, fine prova entro 7; dimissioni → UNILAV entro 5 giorni con lista di 6 punti; revoca entro 7 giorni. | `logiche_vecchio/` 08 §3, §19 | media | alta | da confrontare | Pannello di controllo HR |
| 4.5.6 | **Turni: configurazione e generatore** | Rotazione, bar a settimane alterne, chiusura pomeridiana, 11 ore di riposo, preferenze dal portale, sostituzione d'emergenza. Le regole come dati, non come nomi nel codice. | `logiche_vecchio/` 08 §7 | grande | media | da confrontare | Turni |
| 4.5.7 | **Timbrature con sede e GPS** | Blocco fuori sede, margine GPS, ordine entrata-uscita, validazione, scrittura nelle presenze, atteso contro effettivo. La tabella `sedi` è vuota. | `logiche_vecchio/` 08 §8 | media | media | da confrontare | Timbrature |
| 4.5.8 | **Certificati di malattia dalla posta** | Protocollo e prognosi; giorni «M» nelle presenze; la diagnosi non si legge mai; comunicazione INPS «periodi non coperti». | `logiche_vecchio/` 08 §19.7 | media | media | da confrontare | Posta da leggere / Foglio presenze |
| 4.5.9 | **Anagrafica completa e cessazione** | Motivo e riferimento, iter di cessazione, campi della scheda, deduplica con unione, esportazione per anno. | `logiche_vecchio/` 08 §4 | media | media | da confrontare | Anagrafica |
| 4.5.10 | **Contratti: CCNL e iter bozza-firmato** | Tabella CCNL con livelli e paga, accessori automatici, iter bozza → firmato, aggiornamento anagrafica. | `logiche_vecchio/` 08 §11 | grande | bassa | da confrontare | Assunzione e contratti |
| 4.5.11 | **TFR: simulatore e liquidazione** | Simulatore a periodi, liquidazione finale con 13ª/14ª/ferie, acconti con riconciliazione, ritenuta 23%, limite 70% sugli anticipi. | `logiche_vecchio/` 08 §12 | grande | bassa | da confrontare | TFR |
| 4.5.12 | **Portale: richieste e contestazioni** | Acconto, anticipo, cambio turno, reclamo; presa visione e contestazione buste (PEC), regolamento, notifiche, tracciamento accessi. | `logiche_vecchio/` 08 §18 | media | media | da confrontare | Portale collaboratori / portale.html |
| 4.5.13 | **Scheda busta paga** | Confronto fra versioni, stampa di controllo come busta provvisoria con anteprima e motivo, netto a quattro stati. | `logiche_vecchio/` 02 §14 | media | bassa | da confrontare | Paghe (netti) |
| 4.5.14 | **Missioni: rimborso approvato** | Partita aperta verso il dipendente, notifica. | `logiche_vecchio/` 08 §9 | piccola | bassa | da confrontare | Missioni |
| 4.5.15 | **13ª e 14ª: busta autonoma** | Busta autonoma, pagato, saldo, sposta e riporta. | `logiche_vecchio/` 08 §13 | piccola | bassa | da confrontare | 13ª e 14ª |
| 4.5.16 | **Ferie: effetti collaterali** | Indisponibilità per i turni, rifiuto automatico alla cessazione, notifica della risposta. | `logiche_vecchio/` 08 §6 | piccola | bassa | da confrontare | Ferie e permessi |
| 4.5.17 | **Accessi: ruolo responsabile turni e blocco per IP** | Ruolo ristretto «responsabile turni», blocco per IP (oggi 10 errori bloccano tutti), registro accessi. | `logiche_vecchio/` 08 §2 | piccola | bassa | da confrontare | Utenti e accessi |

## 4.6 Documenti, posta, notifiche, sistema (10 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.6.1 | **Notifiche sul telefono (Telegram o email)** | Tre modi per 11 gruppi di avvisi, mutui 2 giorni e 1 giorno prima, un solo avviso per ciclo fallito, riepilogo del mattino. Oggi gli avvisi stanno solo a schermo e il titolare legge dal telefono. | `logiche_vecchio/` 07 §9 | media | alta | da confrontare | Alert / Collegamenti |
| 4.6.2 | **Registro della posta per messaggio** | Esito (entrata, scartata, da decidere) con motivo, esito per allegato, link alla pagina di destinazione, avvisi di posta non raggiungibile, PEC di cartella (data di notifica = inizio dei 60 giorni). | `logiche_vecchio/` 07 §4 | media | alta | da confrontare | Posta in arrivo / Posta da leggere |
| 4.6.3 | **Importa: stati per file** | Importato, Doppione, Escluso, Errore con motivo; «Riprova»; import interrotti; ARRETRATO per anno precedente (letto dal contenuto); barriera «documento personale» in ogni canale. | `logiche_vecchio/` 07 §1 | media | media | da confrontare | Importa |
| 4.6.4 | **Elaborazioni con prova** | Lancia e ripeti con prova a secco, stallo a 30 minuti, un lavoro per volta; 19 verifiche di invarianti con storico; 6 riparazioni con prova. Rollback e reset NO. | `logiche_vecchio/` 07 §10-11 | media | media | da confrontare | Controlli e consulente / Sistema |
| 4.6.5 | **Ciclo del mattino con riprove** | Riprove alle 08, 09, 10 con un solo avviso, ripresa dopo riavvio, esiti per fase in una vista. Oggi sono cron separati. | `logiche_vecchio/` 07 §14 | media | bassa | da confrontare | Sistema |
| 4.6.6 | **Atti amministrativi: aree e prove attese** | Aree, anno, famiglia esclusa dalla contabilità, «da verificare», prove attese. | `logiche_vecchio/` 07 §3 | piccola/media | bassa | da confrontare | Atti amministrativi |
| 4.6.7 | **Mittenti attendibili dalla pagina** | Aggiungi e spegni, confronto per dominio, predefiniti non cancellabili. | `logiche_vecchio/` 07 §8 | piccola | bassa | da confrontare | Mittenti email attendibili |
| 4.6.8 | **Impostazioni F24 email** | Credenziali Gmail con prova di connessione, «Scansiona ora», stato. | `logiche_vecchio/` 07 §5 | piccola | bassa | da confrontare | Collegamenti |
| 4.6.9 | **Utenti e login: ruoli e blocco** | Ruolo operatore e sola lettura; blocco a 5 tentativi, MFA, sessione scorrevole (da verificare cosa offre Supabase Auth). | `logiche_vecchio/` 07 §12-13 | media | bassa | da confrontare | Utenti e accessi |
| 4.6.10 | **Protocollo: ponte per impronta SHA-256** | Collega lo stesso file in 7 archivi; rimozione tracciata con motivo. | `logiche_vecchio/` 06 §14 | piccola | bassa | da confrontare | Scheda protocollo |

## 4.7 Noleggio e verbali (8 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.7.1 | **Anagrafica veicolo modificabile** | Marca, modello, stato contratto, canone previsto, fringe benefit, auto «pool», ricerca OpenAPI. | `logiche_vecchio/` 06 §1 | media | bassa | da confrontare | Fascicoli noleggio |
| 4.7.2 | **Categorie di spesa su tutte le fatture dei noleggiatori** | Canoni, bollo, pedaggio, riparazioni, extra, verbali; costi per veicolo; PDF. Nel vecchio un noleggiatore fuori elenco non era mai letto. | `logiche_vecchio/` 06 §1, §3 | media | bassa | da confrontare | Costi dei noleggi |
| 4.7.3 | **Controllo canoni a 35 giorni** | Avvisi `NOL_*` per tutti i veicoli (oggi c'è un controllo su una sola targa). Contratto cessato = mai avviso. | `logiche_vecchio/` 06 §1 | piccola | media | da confrontare | Fascicoli noleggio |
| 4.7.4 | **Collegamento verbale-fattura del noleggiatore** | Scansione delle righe, anteprima e conferma, quarantena duplicati, collega-conducente massivo. | `logiche_vecchio/` 06 §2 | media | bassa | da confrontare | Verbali dei noleggi |
| 4.7.5 | **Trattenuta in busta** | Proposta → confermata → comunicata al consulente → recuperata in busta. Nel vecchio 23 trattenute, tutte ancora «proposta». | `logiche_vecchio/` 06 §7.4 | media | media | da confrontare | Verbali dei noleggi |
| 4.7.6 | **Promemoria e termini dei verbali** | 5/3/4 giorni, ricorso 30/60 giorni, importo che passa all'ordinario dopo 5 giorni con allarme. Nel vecchio 176 notifiche mai spedite. | `logiche_vecchio/` 06 §7.5 | media | media | da confrontare | Verbali dei noleggi |
| 4.7.7 | **Posizione auto e driver in partita doppia** | Spartizione dei pagamenti cumulativi, pagamenti dichiarati non verificati. | `logiche_vecchio/` 06 §5 | media | bassa | da confrontare | Auto e conducenti |
| 4.7.8 | **Correzioni con audit e fascicoli** | Correzione importo e trasgressore, PDF su un verbale, fascicolo con prova di identità, SHA-256, dichiarazioni dei creditori, revoca. | `logiche_vecchio/` 06 §4, §6 | piccola/media | bassa | da confrontare | Fascicoli noleggio |

## 4.8 B&B (9 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.8.1 | **Albergatore: movimenti, QR per camera, stampa, «consumato»** | Elenco completo dei movimenti, annullo di gruppo, stampa delle schede. | `logiche_vecchio/` 10 §5, §8 | media | media | da confrontare | albergatore.html |
| 4.8.2 | **Albergatore: profilo e recupero PIN** | Benvenuto, immagine, dati fattura, cambio PIN, codice di recupero e «chiedi aiuto». | `logiche_vecchio/` 10 §3, §11 | media | media | da confrontare | albergatore.html |
| 4.8.3 | **Fatture delle ricariche** | Ricariche da fatturare. In attesa della commercialista (promemoria 54: buono multiuso o monouso). | `logiche_vecchio/` 10 §28 | media | bassa | da confrontare | Ricariche |
| 4.8.4 | **Avvisi degli ordini al bar** | Telegram o email (promemoria 52). Dipende dalle notifiche 4.6.1. | `logiche_vecchio/` 10 §25, §31 | piccola | bassa | da confrontare | Ordini del giorno |
| 4.8.5 | **Stati degli ordini asporto** | Lavorazione, «segna incassato», rimborso, legame con Lotti e con Acquaviva. | `logiche_vecchio/` 10 §25, §27 | media | media | da confrontare | Ordini del giorno |
| 4.8.6 | **Consegna in più e ripetizione sicura** | Consegnato e consumato, richiesta ripetuta con esito. | `logiche_vecchio/` 10 §17, §23 | piccola | bassa | da confrontare | Banco / banco.html |
| 4.8.7 | **Titolare: disattiva struttura e inviti** | Disattivazione, inviti recensione, stampa QR di accesso, messaggio di invito. | `logiche_vecchio/` 10 §26, §18 | piccola | bassa | da confrontare | Strutture |
| 4.8.8 | **Camere: servizio abituale banco o tavolo** | Creazione in serie. | `logiche_vecchio/` 10 §10 | piccola | bassa | da confrontare | Camere |
| 4.8.9 | **Impostazioni e proposte del B&B** | Dati del bar, messaggi, posizione, diagnostica; proposta automatica «ultima scelta». Nota: oggi la scheda Impostazioni non si apre (vedi controllo pagine). | `logiche_vecchio/` 10 §6, §30 | piccola | bassa | da confrontare | Impostazioni (B&B) |

## 4.9 Contabilità, bilancio, previsioni (serve una decisione) (6 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| 4.9.1 | **Libro giornale e verifica bilancio** | Motore di partita doppia con quadratura al centesimo, arrotondamento ±0,01, protocollo per anno, storni. Nel vecchio il giornale era fermo a 70 fatture su 2.748. | `logiche_vecchio/` 01 §0, §3-4 | grande | bassa | da confrontare | Bilancio (dai PDF dello studio) |
| 4.9.2 | **Bilancio vivo** | Stato patrimoniale e conto economico dai dati del gestionale, selettore mese, voci manuali, confronto annuale. Dipende da 4.9.1 e 4.9.3. | `logiche_vecchio/` 01 §2 | grande | bassa | da confrontare | Bilancio |
| 4.9.3 | **Cespiti e ammortamenti** | 20 cespiti da fatture, coefficienti, primo anno dimezzato, dismissione. | `logiche_vecchio/` 01 §7 | media | bassa | da confrontare | Righe acquisti |
| 4.9.4 | **Checklist di chiusura esercizio** | Mesi senza corrispettivi, TFR, cespiti senza ammortamento, movimenti banca non riconciliati. Portabile anche senza il giornale. | `logiche_vecchio/` 01 §9 | piccola/media | bassa | da confrontare | Controlli e consulente |
| 4.9.5 | **Piano dei conti CEE con saldi calcolati** | Alias dei conti operativi, fonti per conto, spostamento righe. Dipende da 4.9.1. | `logiche_vecchio/` 01 §1 | media | bassa | da confrontare | Piano dei conti |
| 4.9.6 | **Cassa a 13 settimane** | Da «Da pagare», scadenze e corrispettivi. | `logiche_vecchio/` 02 §1 | media | bassa | da confrontare | Da pagare / Finanziaria |

## X Pagine in più dall'elenco PAGINE_DA_COSTRUIRE (6 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| X.1 | **Schede tecniche dei prodotti** | Pagina per consultare e confermare le schede tecniche (ingredienti, allergeni, tracce, documento). La tabella `schede_tecniche` oggi ha 0 righe e la vista `schede_tecniche_mancanti` ne elenca 222 da fare. | `logiche_vecchio/` 09 §7.6; PAGINE_DA_COSTRUIRE sez. 2 | media | media | da confrontare | Libro allergeni / Ricette |
| X.2 | **Omaggi ricevuti** | Elenca la merce ricevuta gratis (sconto merce, omaggi in fattura) con il valore. Si legge dalle righe fattura, non dal titolo. | `logiche_vecchio/` 09 §6.6; PAGINE_DA_COSTRUIRE sez. 2 | piccola | bassa | da confrontare | Righe acquisti / Costi acquistati |
| X.3 | **Stampanti etichette** | Impostare le stampanti delle etichette (oggi si stampa dal browser). | `logiche_vecchio/` 09 §9; PAGINE_DA_COSTRUIRE sez. 2 | piccola | bassa | da confrontare | Etichette |
| X.4 | **Riepilogo colazioni e strutture (cruscotto B&B del titolare)** | Una vista sola con ricariche, QR da usare e consumati, asporto da ritirare, avvisi per struttura. | `logiche_vecchio/` 10 §20 | piccola/media | media | da confrontare | Strutture (B&B) |
| X.5 | **Prodotti ordinabili dall'hotel** | Catalogo dei prodotti che ogni hotel può ordinare in asporto, con prezzo e attivazione per struttura. | `logiche_vecchio/` 10 §27 | media | media | da confrontare | Offerte (B&B) / albergatore.html |
| X.6 | **Guida all'uso** | Pagina di aiuto breve per il titolare e per i reparti (dal vecchio «Guida» di Lotti). | `logiche_vecchio/` 09 §9; PAGINE_DA_COSTRUIRE sez. 2 | piccola | bassa | da confrontare | Sistema |

## S Schede segnaposto del menu (2 voci)

| N. | Nome proposto | Cosa deve fare | Vecchio gestionale (file e sezione) | Dimensione | Priorità | Confronto col vecchio | Base nel nuovo |
|---|---|---|---|---|---|---|---|
| S.1 | **Previsioni (scheda segnaposto, sezione Contabilità e prospetti)** | Budget, utile obiettivo, acquisti previsti e dati ISA. Nel vecchio gestionale erano a 0 righe (4.10): non si costruisce senza una decisione e senza documenti del consulente. Se si decide di sì, unire con 4.2.17 (previsioni acquisti) e 4.9.6 (cassa a 13 settimane). | `logiche_vecchio/` 01 §10; 02 §1, §2, §5 | grande | bassa | da confrontare | scheda `previsioni` (solo testo) |
| S.2 | **Vecchie voci fiscali (scheda segnaposto, sezione 7)** | Voci fiscali del vecchio gestionale da portare nella struttura nuova. Serve l'esportazione del vecchio gestionale: finché non c'è, non si mostra nulla. Probabilmente da chiudere: le pagine fiscali reali stanno già nella sezione 6. | `logiche_vecchio/` 02 (tutto) | piccola | bassa | da confrontare | scheda `vecchie-voci-fiscali` (solo testo) |

## Riconciliazione dell'elenco `PAGINE_DA_COSTRUIRE.md` (162 voci ancora `[ ]`)

Ogni voce `[ ]` del file è confrontata con il menu attuale (`public/index.html`) e con le pagine pubbliche. Esito: **già nel nuovo**: 88; **da realizzare**: 40; **non si porta**: 14; **da decidere**: 7; **titolo di gruppo**: 13. Le voci «già nel nuovo» vanno spuntate `[x]` nel file originale; quelle con un numero di voce (colonna «Voce») hanno ancora una parte da fare.

| Sez. | Voce dell'elenco | Esito | Dove nel nuovo / nota | Voce da realizzare |
|---|---|---|---|---|
| 1 | Accesso | non si porta | accesso unico con Supabase; ruoli in 4.6.9 | — |
| 1 | Login | non si porta | accesso unico con Supabase | — |
| 1 | Gestione riservata | non si porta | 0 dati nel vecchio; regola opposta (07 §13) | — |
| 1 | Dashboard | già nel nuovo | Dashboard | 4.2.10 |
| 1 | Dashboard | già nel nuovo | Dashboard | 4.2.10 |
| 1 | Inserimento rapido | già nel nuovo | Inserisci | 4.2.16 |
| 1 | Fatture | già nel nuovo | Fatture | 4.2.1, 4.2.13 |
| 1 | Fatture emesse | già nel nuovo | Fatture emesse | 4.2.9 |
| 1 | Righe acquisti | già nel nuovo | Righe acquisti | 4.2.11 |
| 1 | Fornitori | già nel nuovo | Fornitori | 4.2.2, 4.2.15 |
| 1 | Fornitori | già nel nuovo | Fornitori | 4.2.2, 4.2.15 |
| 1 | Prima-nota | già nel nuovo | Prima nota | 4.2.6, 4.2.7 |
| 1 | Pulizia Prima Nota | da realizzare | Verifica prima nota (esiste, più semplice) | 4.2.8 |
| 1 | Noleggio | titolo di gruppo | sezione Noleggi e veicoli | — |
| 1 | Flotta noleggio | già nel nuovo | Fascicoli noleggio | 4.7.1, 4.7.3 |
| 1 | Verbali noleggio | già nel nuovo | Verbali dei noleggi | 4.7.4-4.7.6 |
| 1 | Costi noleggio | già nel nuovo | Costi dei noleggi | 4.7.2 |
| 1 | Dettaglio verbale | già nel nuovo | Verbali dei noleggi (scheda di dettaglio parziale) | 4.7.8 |
| 1 | Posizione auto e driver | già nel nuovo | Auto e conducenti | 4.7.7 |
| 1 | Fascicoli noleggio | già nel nuovo | Fascicoli noleggio | 4.7.8 |
| 1 | Contabilita | titolo di gruppo | sezione Contabilità | — |
| 1 | Piano dei Conti | già nel nuovo | Piano dei conti | 4.9.5 |
| 1 | Bilancio | già nel nuovo | Bilancio | 4.9.2 |
| 1 | Verifica Bilancio | da realizzare | nessuna | 4.9.1 |
| 1 | Libro Giornale | da realizzare | nessuna | 4.9.1 |
| 1 | Controllo mensile | già nel nuovo | Controllo mensile | 4.2.5 |
| 1 | Calendario fiscale | già nel nuovo | Calendario e scadenze | 4.3.1, 4.3.2 |
| 1 | Cespiti | da realizzare | nessuna | 4.9.3 |
| 1 | Finanziaria | già nel nuovo | Finanziaria | 4.1.15 |
| 1 | Chiusura esercizio | da realizzare | nessuna | 4.9.4 |
| 1 | Budget | da decidere | segnaposto «Previsioni»: 0 dati nel vecchio | S.1 |
| 1 | Mutui | già nel nuovo | Mutui e finanziamenti | 4.3.12 |
| 1 | Contabilita avanzata | non si porta | mai scritta nel vecchio (0 su 2.748 fatture) | 4.2.12 |
| 1 | Utile obiettivo | da decidere | 0 dati nel vecchio | S.1 |
| 1 | Previsioni acquisti | da realizzare | nessuna | 4.2.17 |
| 1 | Scadenze | già nel nuovo | Calendario e scadenze | 4.3.1 |
| 1 | Gestione IVA | già nel nuovo | IVA | 4.3.5 |
| 1 | Dati ISA | da decidere | 0 dati nel vecchio | S.1 |
| 1 | Situazione fiscale | già nel nuovo | pagine fiscali separate (F24, 770, IVA, INPS, Ritenute, Tributi, Avvisi) | 4.3.10 |
| 1 | Piano tributi | da realizzare | nessuna | 4.3.6 |
| 1 | Revisione dell’utile | da decidere | 0 bilanci XBRL nel vecchio | — |
| 1 | Strumenti | titolo di gruppo | gruppo Strumenti | — |
| 1 | Learning Machine | da realizzare | nessuna (il nuovo ha regole dal contenuto) | 4.2.12 |
| 1 | Verifica coerenza | già nel nuovo | Controlli e consulente | 4.3.11 |
| 1 | Commercialista | da decidere | 0 invii nel vecchio | — |
| 1 | Pianificazione | non si porta | 0 eventi nel vecchio | — |
| 1 | Agenti AI | non si porta | decide il titolare, non l'AI | — |
| 1 | Mappa gestionale | non si porta | c'è `docs/INDICE.md` | — |
| 1 | Personale | titolo di gruppo | sezione Collaboratori | — |
| 1 | Ritenute | già nel nuovo | Ritenute | 4.3.7 |
| 1 | Riconciliazione | titolo di gruppo | gruppo Riconciliazione | — |
| 1 | Riconciliazione dashboard | da realizzare | Riconciliazione banca | 4.1.14 |
| 1 | Riconciliazione F24 | da realizzare | F24 | 4.3.3, 4.3.4 |
| 1 | Riconciliazione stipendi | già nel nuovo | Riconciliazione: stipendi | 4.1.3 |
| 1 | Riconciliazione documenti | già nel nuovo | Riconciliazione: documenti | — |
| 1 | Archivio bonifici | già nel nuovo | Bonifici | 4.1.10 |
| 1 | Riconciliazione PagoPA | già nel nuovo | PagoPA | 4.1.5 |
| 1 | Regole banca | già nel nuovo | Regole banca | 4.1.12 |
| 1 | Distinta bonifici | non si porta | decisione del titolare 21/11/2026 (la voce di menu «Distinta bonifici» apre Bonifici) | — |
| 1 | Documenti | titolo di gruppo | gruppo Documenti | — |
| 1 | Import documenti | già nel nuovo | Importa | 4.6.3 |
| 1 | Archivio documenti | già nel nuovo | Archivio | — |
| 1 | Atti amministrativi | già nel nuovo | Atti amministrativi | 4.6.6 |
| 1 | Posta in arrivo | già nel nuovo | Posta in arrivo, Posta da leggere | 4.6.2 |
| 1 | Integrazioni | titolo di gruppo | gruppo Integrazioni | — |
| 1 | Impostazioni F24 email | da realizzare | Collegamenti | 4.6.8 |
| 1 | Impostazioni AI | da decidere | da decidere (07 §6) | — |
| 1 | Integrazione OpenAPI | da decidere | esiste la funzione `bilanci-importa`, nessuna pagina | — |
| 1 | Mittenti Email attendibili | già nel nuovo | Mittenti email attendibili | 4.6.7 |
| 1 | Notifiche Telegram | da realizzare | Alert / Collegamenti | 4.6.1 |
| 1 | Admin | titolo di gruppo | gruppo Admin | — |
| 1 | Admin sistema | già nel nuovo | Controlli e consulente, Sistema | 4.6.4 |
| 1 | Elaborazioni amministrative | da realizzare | Controlli e consulente | 4.6.4 |
| 1 | Elaborazioni legacy | non si porta | legacy (07 §11) | — |
| 1 | Utenti | già nel nuovo | Utenti e accessi (oggi guasta) | 4.6.9 |
| 1 | Protocollo | già nel nuovo | Scheda protocollo | 4.6.10 |
| 1 | Scheda protocollo | già nel nuovo | Scheda protocollo | 4.6.10 |
| 1 | Fisco | titolo di gruppo | sezione Fisco | — |
| 2 | Apertura e controlli | titolo di gruppo | gruppo HACCP | — |
| 2 | Oggi | già nel nuovo | Da fare / Home reparti | 4.4.3 |
| 2 | Temperature positive | già nel nuovo | HACCP | 4.4.1, 4.4.2 |
| 2 | Temperature negative | già nel nuovo | HACCP | 4.4.1, 4.4.2 |
| 2 | Ricezione merce | già nel nuovo | Ordini / Magazzino | 4.4.10 |
| 2 | Sanificazione | già nel nuovo | HACCP | 4.4.13 |
| 2 | Temperature cottura | già nel nuovo | HACCP | 4.4.13 |
| 2 | Olio frittura | già nel nuovo | HACCP | 4.4.13 |
| 2 | Anomalie | già nel nuovo | HACCP (anomalie) | — |
| 2 | Disinfestazione | già nel nuovo | HACCP | 4.4.13 |
| 2 | Controlli HACCP del reparto | già nel nuovo | Home reparti (solo lettura) | 4.4.17 |
| 2 | Tutti i reparti | già nel nuovo | Home reparti | 4.4.17 |
| 2 | Gelati e semilavorati | da realizzare | Produzione | 4.4.12 |
| 2 | Produzione consigliata | da realizzare | Produzione | 4.4.12 |
| 2 | Lotti da usare oggi | da realizzare | Lotti e archivio | 4.4.7 |
| 2 | Calcolatore impasti | da realizzare | Produzione | 4.4.12 |
| 2 | Pasticceria | da realizzare | Home reparti (tablet reparto) | 4.4.12 |
| 2 | Colazione | da realizzare | Home reparti | 4.4.12 |
| 2 | Rosticceria | da realizzare | Home reparti | 4.4.12 |
| 2 | Bar | da realizzare | Home reparti | 4.4.11 |
| 2 | Magazzino e acquisti | titolo di gruppo | gruppo Magazzino e acquisti | — |
| 2 | Materie prime | da realizzare | Magazzino | 4.4.11 |
| 2 | Merce ferma e dosi | da realizzare | Magazzino | 4.4.11 |
| 2 | Confronto prezzi | già nel nuovo | Confronto prezzi | — |
| 2 | Fornitori | già nel nuovo | Fornitori e dizionario | — |
| 2 | Magazzino del reparto | già nel nuovo | magazzino.html | 4.4.11 |
| 2 | Ordini hotel | già nel nuovo | Ordini (B&B) | 4.8.5, X.5 |
| 2 | Tracciabilità e documenti | titolo di gruppo | gruppo Tracciabilità | — |
| 2 | Storico produzioni | da realizzare | Produzione | 4.4.5 |
| 2 | Mappa tracciabilità | da realizzare | Lotti e archivio | 4.4.8 |
| 2 | Manuale HACCP | da realizzare | HACCP | 4.4.13 |
| 2 | Schede tecniche | da realizzare | Libro allergeni | X.1 |
| 2 | Impostazioni e altre app | titolo di gruppo | gruppo Impostazioni | — |
| 2 | Tutte le impostazioni | già nel nuovo | Impostazioni HACCP | 4.4.17 |
| 2 | Frigoriferi e congelatori | da realizzare | HACCP | 4.4.1 |
| 2 | Attendibilità registri HACCP | da realizzare | HACCP | 4.4.2 |
| 2 | Omaggi ricevuti | da realizzare | Righe acquisti | X.2 |
| 2 | Soglie di riordino | già nel nuovo | Scorte minime (tabella vuota) | 4.4.9 |
| 2 | Cataloghi fornitori | già nel nuovo | Cataloghi fornitori | — |
| 2 | Verifica dati | da realizzare | Sistema | 4.4.18 |
| 2 | Collaudi | da realizzare | Sistema | 4.4.18 |
| 2 | Attività di accesso | da realizzare | Utenti e accessi | 4.5.17 |
| 2 | Stampanti | da realizzare | Etichette | X.3 |
| 2 | Copie di sicurezza | da realizzare | Sistema | 4.4.18 |
| 2 | Configurazione guidata | non si porta | non serve: il sistema è già configurato | — |
| 2 | Guida | da realizzare | Sistema | X.6 |
| 3 | Ingresso Personale | non si porta | non serve: l'accesso è unico | — |
| 3 | Portale del collaboratore | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Pannello di controllo | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Anagrafica | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Assunzione e contratti | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Documenti | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Presenze | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Turni | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Ferie e permessi | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Timbrature | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Missioni | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Archivio completo salari | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Archivio paghe | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Bonifici da associare | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Posizione collaboratore | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Fascicolo mensile | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Calcola F24 | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | 13ª e 14ª | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | TFR | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Bonifici effettuati | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Diagnostica | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 3 | Impostazioni del personale | già nel nuovo | HR (catalogo HR di PAGINE_DA_COSTRUIRE: «fatta») | vedi gruppo 4.5 |
| 4 | Informativa privacy | già nel nuovo | privacy.html | — |
| 4 | Informativa cookie | già nel nuovo | cookie.html | — |
| 4 | Accesso amministratore | non si porta | accesso unico | — |
| 4 | Pannello amministratore | già nel nuovo | sezione Menu digitale (s18) | 4.4.16 |
| 5 | Home | non si porta | pagina d'ingresso del vecchio: non si porta (10 §1) | — |
| 5 | Area riservata del bar | già nel nuovo | Banco / banco.html | 4.8.6 |
| 5 | Area del bar | già nel nuovo | sezione B&B titolare (s19) | X.4 |
| 5 | Riepilogo colazioni e strutture | da realizzare | Strutture | X.4 |
| 5 | Produzione colazioni | già nel nuovo | Ordini del giorno | 4.8.5 |
| 5 | Prenotazioni colazioni per soggiorno | non si porta | soggiorni vecchi spenti dal 07/11/2026 | — |
| 5 | Prodotti ordinabili dall’hotel | da realizzare | Offerte / albergatore.html | X.5 |
| 5 | Fatture delle ricariche | da realizzare | Ricariche | 4.8.3 |
| 5 | Impostazioni | già nel nuovo | Impostazioni (B&B) (oggi guasta) | 4.8.9 |
| 5 | Camere | già nel nuovo | Camere | 4.8.8 |
| 5 | Profilo | da realizzare | albergatore.html | 4.8.2 |
| 5 | Altri indirizzi del B&B: ospite #/ospite/&lt;id&gt;, asporto | già nel nuovo | ospite.html, albergatore.html, recensioni | 4.8.2, 4.8.7 |

Sezione 1 = Gestionale (ERP), 2 = Lotti, 3 = Personale (HR), 4 = Menu, 5 = B&B.

## Voci del vecchio mai usate o ritirate: non da costruire senza una decisione

Dalla sezione 4.10 di `00_INDICE_E_MANCANZE.md`. Sono fuori dal totale. Per ciascuna serve un sì o un no del titolare (da portare in `promemoria_titolare` se si vuole costruire).

- Budget, utile obiettivo, scenari previsionali: 0 righe (01 §10; 02 §1). Legata al segnaposto «Previsioni» (S.1).
- Dati ISA e consumi luce: 0 righe; funzionava solo il consiglio di fascia F1/F2/F3 (02 §5).
- Revisione utile e bilanci XBRL: 0 (02 §11). Liquidazioni IVA confermate: 0 (02 §4).
- Chiusura e apertura esercizio: mai eseguite (01 §9); la checklist è la voce 4.9.4.
- Contabilità avanzata IRES/IRAP: categorizzazione mai scritta, numeri non affidabili (01 §12).
- Pagamenti confermati dal titolare: 0 voci (04 §6). Distinta bonifici: non serve (decisione 21/11/2026, 04 §5). Gestione riservata: 0 dati (07 §13).
- Pianificazione (agenda): 0 eventi. Mappa gestionale: solo testo. Protocollo personale: 0 righe. Commercialista (pacchetto mensile): 0 invii (06 §10-14).
- Agenti AI e Learning: leggono collezioni inesistenti; nel nuovo decide il titolare (06 §8, §12). Notifiche dei verbali: 176 mai spedite (06). Open Banking spento (07 §7). Impostazioni AI: da decidere (07 §6).
- Rollback e reset dati: non si portano, contro la regola «mai delete» (07 §10).
- HR: stima cedolino non collegata, pagine legacy `/api/attendance`, `/api/shifts`, `/api/turni` mai usate (08 §20). Menu: ordini, sale, magazzino del Menu a 0 righe (09 §13).
- B&B: nessun dato vero; soggiorni vecchi e pacchetti da 4 € spenti dal 07/11/2026; navi e scioperi, guida di Napoli, colazioni standard e senza glutine, notifiche operative, inviti WhatsApp: non si portano (10 §0, §31).

## Domande da portare al titolare (prima di costruire)

- Serve il libro giornale in partita doppia o basta il bilancio dello studio? (gruppo 4.9)
- Ferie e ROL solo dal cedolino o anche calcolati (26 giorni, 72 ore, 32 ore)? (08 §22; voce 4.5.4)
- Il responsabile turni serve? Quali regole di rotazione valgono oggi? (08 §22; voce 4.5.6)
- Addebito QR OSPITE: somma dei prezzi banco o importo del menu? Termine asporto alle 14:00? (10 §32; gruppo 4.8)
- Il pacchetto mensile per il commercialista interessa, visto che nel vecchio non è mai stato inviato? (06 §10)
- Vuoi che le Previsioni e le Vecchie voci fiscali (segnaposto S.1 e S.2) restino nel menu o vengano tolte?

## Ordine di costruzione proposto

Resta quello della sezione 7 di `00_INDICE_E_MANCANZE.md`, con un passo 0 davanti: **riparare le sette pagine con permessi mancanti** (vedi «Prima di costruire»). Poi: 4.6.1 notifiche; 4.1.4 correzione Coerenza POS; 4.2.3-4.2.4 corrispettivi e POS serale; 4.1.1-4.1.2 abbinamento a punteggio; 4.2.1-4.2.2 pagamento a mano e metodo fornitore; 4.3.1-4.3.2 scadenze; 4.3.3-4.3.4 F24; 4.1.3 stipendi; 4.4.1-4.4.2 HACCP; 4.4.3-4.4.4 supervisore e scadenze; 4.5.4-4.5.5 ferie e avvisi; 4.2.6-4.2.7 Prima Nota; 4.1.5 e 4.3.8 PagoPA e cartelle; 4.6.2 registro posta; 4.2.10 cruscotto.

