# Vecchio gestionale (GestionaleCloud): cosa importare nel nuovo

Analisi di sola lettura del codice estratto dallo zip `GestionaleCloud-01-codice` (revisione `a821ffb`), fatta il 13/11/2026. Nulla è stato eseguito.

Principi che valgono per tutte le decisioni (da `AGENT_RULES.md` del vecchio repository):
- nessuna cancellazione della storia: un dato eliminato resta eliminato; si usano annullamenti e quarantena;
- il dato mancante non è zero;
- l'IA propone, non scrive fatti contabili;
- un documento si riconosce dal contenuto, mai dal nome del file;
- il saldo della banca lo decide solo l'estratto ufficiale quadrato; la contabilità parte dal 01/01/2026, il pregresso è archivio;
- importi in centesimi (Decimal), mai virgola mobile.

Legenda: **IMPORTA** = regola pura da portare così com'è · **ADATTA** = da portare con modifiche · **NON** = da non portare.
Le decisioni del titolare citate nel codice (06/11, 07/11, 10/11, 11/11, 28/10, 02/10, 10/07/2026) sono **da confermare** prima di usarle.

---

## 1. Noleggio e verbali

| Logica | Decisione | Motivo |
|---|---|---|
| Valore dei verbali in centesimi; verbale pagato senza prova = «da verificare» | IMPORTA | base di tutto |
| Driver alla data/ora dell'evento, dallo storico; periodo non coperto = «da assegnare»; mai il driver di oggi | IMPORTA | evita attribuzioni sbagliate |
| Storico assegnazioni con date valide (fine non prima dell'inizio) | IMPORTA | vincolo di database |
| Contratto cessato: nessun avviso di fattura mancante | IMPORTA | |
| Ripartizione dei centesimi senza perderne (100 su tre = 34, 33, 33) | IMPORTA | |
| Mese del cedolino = mese successivo alla data di pagamento; senza data non usare il mese corrente | IMPORTA | |
| Classificazione delle righe di fattura (verbale, riparazioni, bollo, pedaggio, costi extra, canone) | ADATTA | tabella con test; alcune parole sono troppo corte (`ipt`, `mora`) |
| Scadenza del pagamento ridotto: 5 giorni dalla notifica PEC, spostata se domenica o festivo | ADATTA | festività in tabella; ricorso (+30/+60) da confermare |
| Importo atteso che passa da ridotto a ordinario dopo 5 giorni (decisione 02/10/2026) | ADATTA | tenere ridotto e ordinario in due campi separati: il vecchio codice li sovrascrive |
| Candidati di pagamento del verbale (uscita a ente, importo, 60 giorni) | ADATTA | solo segnalazione; finestra non datata |
| Collegamento fattura-veicolo: uno per fattura, revocabile senza sovrascrivere | ADATTA | |
| Controllo canoni dopo 35 giorni senza fattura | ADATTA | eliminare il riferimento fisso a una targa presente nel codice |
| Estrazione dei numeri di verbale e dei campi etichettati dai PDF | ADATTA | test su casi reali |
| Creazione del verbale dalla PEC | ADATTA | senza targa o conducente inventati |
| Tabella di stati unica per i verbali, con migrazione dai valori vecchi | ADATTA | |
| Scelta automatica del veicolo senza prova (primo non toccato, per data) | NON | l'auto non si sceglie senza prova; solo il caso certo |
| Codice cliente usato come numero di contratto | NON | sbaglia l'identità del veicolo |
| Ricerca del pagamento nell'estratto: finestra di 120 giorni, confronti in virgola mobile | NON così | riscrivere in centesimi |
| Ripiego sul primo importo del PDF; importi scritti dall'IA | NON | l'IA propone, non scrive |
| Coda dei verbali sospesi in memoria; regex larghe sulle email | NON | stato volatile |

## 2. Personale: trattenute, cedolini, presenze

| Logica | Decisione | Motivo |
|---|---|---|
| Trattenuta solo con quietanza o ricevuta PagoPA, con importo certo | IMPORTA | |
| Storia dei rapporti da UNILAV e recessi (assunzione, proroga, cessazione) | IMPORTA | |
| Riconoscimento degli eventi UNILAV e recessi; casi dubbi rifiutati | IMPORTA | |
| Una revoca colpisce solo il recesso dello stesso rapporto e decorrenza | IMPORTA | |
| Codici di presenza e ore (`4,40` in minuti, codici su griglia) | IMPORTA | |
| Classificazione della prova di pagamento (disponibile, estratto, manuale, ricevuta mancante) | IMPORTA | |
| Giorno da turno o contratto (festivo, riposo, assenza come conflitto) | ADATTA | un solo calcolo del tipo ore |
| Macchina a stati della trattenuta (proposta → confermata → comunicata → in attesa cedolino → recuperata) | ADATTA | riscrivere in Postgres con aggiornamenti condizionati e storico in tabella |
| Stato «eseguito» del bonifico | ADATTA | default da rivedere |
| Identità del bonifico (codice fiscale, nome, beneficiario, IBAN) | ADATTA | anagrafica come dato in ingresso |
| Causali escluse (TFR, fattura, prestito, dividendi) | ADATTA | elenco soci in configurazione, non nel codice |
| Verifica del 1040 (ritenute) | ADATTA | percentuali degli interessi da confermare col commercialista |
| «In forza» con la data di oggi come parametro | ADATTA | |
| Parola chiave nel testo del cedolino che chiude tutte le trattenute | NON | falso positivo: sostituire con voce esplicita con importo e numero di verbale |
| Secondo classificatore dei bonifici | NON | duplica il primo |

## 3. Banca e riconciliazione

| Logica | Decisione | Motivo |
|---|---|---|
| Lettura di numero assegno e codice avviso dalla causale | IMPORTA | |
| Prova più forte per la fattura in banca: importo al centesimo, fornitore e numero nella causale | IMPORTA | gate contro gli scambi tra fatture di pari importo |
| Combinazioni di 2–4 fatture aperte con somma esatta in centesimi, con limiti espliciti | IMPORTA | è il motore da tenere |
| Chiave di riconoscimento dei movimenti (data, verso, centesimi, descrizione, conto, occorrenza) | IMPORTA | fa convergere i doppioni tra esportazioni |
| Riconoscimento di versamenti di contanti: coppia cassa/banca entro 3 giorni, storno escluso | IMPORTA | |
| Ricevuta PagoPA ↔ PayPal per ID transazione | IMPORTA | |
| Saldo della banca solo da estratto ufficiale quadrato | IMPORTA | regola del titolare |
| Controllo che una conferma non cambi il totale | IMPORTA | |
| Accredito POS: marchio e data nella causale, commissioni escluse | IMPORTA | |
| Pagamento precedente alla fattura = solo proposta, nessuna scrittura | IMPORTA | |
| Assegno: abbinamento automatico senza numero leggibile | ADATTA | deve confermare il titolare |
| Finestre di date (62, 400, 120 giorni) | ADATTA | non sono nella regola: da confermare |
| Candidato del bonifico ai dipendenti | ADATTA | i punteggi ordinano soltanto; importo al centesimo |
| Riconoscimento per causale dei movimenti | ADATTA | scartare pattern senza parole distintive |
| Controllo POS: RT uguale POS al centesimo, nei due sensi | ADATTA | |
| Punteggio globale che decide gli abbinamenti | NON | il filtro vero è la prova sopra |
| Tie-break per data più vicina | NON | la data da sola non basta: resta «da verificare» |
| Zero inventato per i giorni senza chiusura Numia | NON | viola il dato mancante |
| Costante fissa per un giorno specifico (10/07/2026) | NON | dato fisso nel codice |
| Riconciliazione a ±0,01 o per solo importo | NON | |
| Funzioni che cancellano pagamenti, movimenti, moduli di assegno, e assegni su più fatture senza controllo della somma | NON | vietato; il modello da seguire è il blocco 409 dell'estratto |
| Confronto dei nomi dei fornitori per sottostringa | NON | usare token esatti |

## 4. Fatture, documenti, fisco

| Logica | Decisione | Motivo |
|---|---|---|
| Tipo di documento dal contenuto; motore unico | IMPORTA | |
| Chiave di duplicato fattura: stesso contenuto = presente, diverso = collisione | IMPORTA | numero, fornitore e data non bastano |
| Stesso contenuto fiscale = stesso F24; copia in quarantena | ADATTA | dichiarare la copertura: il vecchio codice tronca a 5000 righe |
| F24 sostitutivo prevale; F24 non quadrato rifiutato | IMPORTA | quarantena, non cancellazione |
| Legame ravvedimento ↔ F24 originale | ADATTA | senza tetto sulla differenza: usare il limite della scadenza |
| Scadenze F24 (16 del mese dopo), tassi e percentuali | ADATTA | tabella versionata con validità |
| Verdetto dell'avviso: totale parziale se ci sono righe da verificare | ADATTA | unificare i due percorsi |
| Candidati banca ↔ F24: certo se importo esatto e unico, parziale solo come candidato | ADATTA | nessuna tolleranza |
| Termine dei 30/60/90 giorni dell'avviso bonario con sospensione estiva | ADATTA | ramo poco chiaro: riscrivere e testare |
| Fattura già nei corrispettivi: sì, no, da confermare | IMPORTA | da confermare (06/11/2026) |
| Periodo IVA di competenza (regola del 15) | ADATTA | senza data SDI usa la data del documento e segnala |
| Importi IVA in centesimi; importo illeggibile = vuoto, mai zero | ADATTA | |
| Documenti fiscali intestati a persona: esclusi dal registro della società, nel dubbio non esclusi | IMPORTA | da confermare (10/11/2026) |
| Sconto merce con IVA a carico, solo se i riepiloghi quadrano | IMPORTA | |
| IRES e IRAP: tabella versionata, Decimal | ADATTA | aliquote da confermare col commercialista |
| Duplicati Drive con stesso MD5 e dimensione | DA CONFERMARE | in conflitto con la regola «duplicato certo solo SHA-256» |
| Categoria dal nome, cartella, oggetto o mittente del documento | NON | viola la regola: il nome non classifica |
| Categoria di costo dal nome del fornitore; fornitore ignoto = B6 | NON | dato inventato |

## 5. Contabilità e prospetti

| Logica | Decisione | Motivo |
|---|---|---|
| Saldo di cassa e banca: riporto + entrate − uscite; riporto ignoto = «non disponibile» | IMPORTA | il dato mancante non è zero |
| Bilancio di verifica dal solo registro definitivo; segnala differenze di almeno 0,01 € | ADATTA | in Decimal |
| Conto economico: una sola data di competenza; ricavo = imponibile, mai il lordo | IMPORTA | |
| Fatture e corrispettivi non registrati oltre 60 giorni | ADATTA | riferimento normativo da confermare |
| Chiusura dell'esercizio come ciclo: verifiche a blocchi, chiusura di ricavi e costi, conferma digitata, nessun secondo giro | IMPORTA | conto 03.03.01 e data da confermare |
| Apertura dell'esercizio con saldo banca da prima nota | ADATTA | contrasta con la regola dell'estratto ufficiale: correggere |
| Ammortamento dei cespiti: valore per coefficiente, dimezzamento al primo anno, mai oltre il residuo | ADATTA | coefficienti da verificare: il codice ne ha due versioni che non coincidono |
| Copia dell'ammortamento mensile nel modulo cespiti | NON | seconda versione della formula, già divergente |
| Stato delle rate dei mutui: prova più forte che torna entro 5 € | ADATTA | tolleranza da confermare |
| Avvisi dei mutui a 2 e 1 giorno | IMPORTA | già decisi |
| Controllo di quadratura del mutuo (capitale + interessi + spese = totale) | IMPORTA | |
| Parser testuale dei PDF dei mutui | NON | dipende dal layout |
| Classificazione dei costi: regola dell'utente, poi descrizione; fallback a «da classificare» | ADATTA | non il fallback «acquisto merci» |
| Ritenuta sui dividendi (26%) e scadenza F24 1035 | ADATTA | da confermare (06/11/2026) |
| Risconti e ratei: ripartizione per giorni | ADATTA | politica da confermare |
| TFR: letto dai cedolini, non ricalcolato | ADATTA | |
| Soglie di confronto col commercialista | ADATTA | da confermare |
| Principio «non presumere» nella simulazione dell'utile | IMPORTA | |
| Previsione degli acquisti (giorni lavorativi e di calendario mescolati) | NON | |
| Ripartizione dei costi di supporto sui settori con stima | NON | solo quote inserite a mano |
| Motore delle imposte semplificato (numero dipendenti stimato) | NON | serve il commercialista |
| Benchmark dei KPI senza fonte | NON | |
| Confronto dell'anno per sottostringa | NON | |

## 6. HACCP e lotti

| Logica | Decisione | Motivo |
|---|---|---|
| Conversione tra unità (confezioni, kg, g, litri, ml, pezzi); famiglie diverse = nessun risultato | IMPORTA | |
| Limite massimo producibile = disponibile / dose per pezzo; dato mancante = vuoto | IMPORTA | |
| Allergeni della ricetta, con stato «da confermare» | IMPORTA | |
| Soglie delle temperature; casella vuota diversa da zero registrato | IMPORTA | soglie predefinite da confermare |
| FIFO per lo scarico: fattura più vecchia, poi scadenza; in SQL come ordinamento | IMPORTA | |
| Rilevazione allergeni per parola intera | ADATTA | «risotto» non è «riso»; mappa dei 14 allergeni da verificare |
| Ammissione degli ingredienti: ordine di decisione | ADATTA | parole chiave da rivedere |
| Scadenza dei prodotti | ADATTA | il codice usa 3 giorni di ripiego e non ha tetto di 90 giorni: correggere prima |
| Finestra degli acquisti recenti (1 o 3 mesi) | ADATTA | da confermare (04/11/2026) |
| Macchina a fasi dei prelievi | NON | legata al backend Python: si riprende solo la regola «una scrittura per fase» |

## 7. Menu e B&B

| Logica | Decisione | Motivo |
|---|---|---|
| Combinazioni entro l'importo, un prodotto per gruppo | ADATTA | da confermare |
| Consegna dell'asporto con pezzi mancanti | ADATTA | da confermare |
| QR asporto: scade alle **12:00** (correzione del titolare) | ADATTA | verificare la regola nel codice, che dice 20:00 |
| Annullo fino a un'ora prima del ritiro | ADATTA | da confermare |
| Credito libero dei B&B (saldo meno impegnato) | NON ora | decisione da confermare, scopo non chiaro |
| Frontend B&B e funzioni `bb-*` | NON | nessuna logica da portare |

## 8. Dati personali

Il codice e `AGENT_RULES.md` contengono nomi, importi, codici fiscali e riferimenti reali di collaboratori e soci. Non vanno copiati in test, esempi o dati di prova: si useranno dati sintetici.
