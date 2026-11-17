# Passaggio di consegne (unico)

Aggiornato il **17/11/2026**. È l'unico passaggio di consegne del progetto: sostituisce i vecchi file `HANDOFF_2026-11-13`, `HANDOFF_2026-11-15`, `HANDOFF_2026-11-16`, `HANDOFF_2026-11-16_STIPENDI` e `PASSAGGIO_DI_CONSEGNE.md` (restano nella cronologia di Git). Non contiene password né chiavi.

Serve a continuare il lavoro in una chat nuova **senza ricominciare da capo**: tutto quello che è stato fatto è già nel database, su Drive e in `docs/`.

## 0. Come iniziare

1. Leggere questo file, per intero.
2. Leggere `docs/PROMEMORIA_APERTI.md` (domande per il titolare e scadenze) e le ultime sezioni di `docs/REGISTRO_RIORDINO.md` (in fondo, 16/11/2026).
3. Leggere le regole di `docs/AGENT_RULES.md` (lungo: almeno le sezioni su documenti, F24, professionisti, compensazioni, banca e pagamenti).
4. Verificare lo stato con le query della sezione 7 e riprendere dalla sezione 6.
5. Per altri file: `docs/INDICE.md` dice quali sono in uso e quali storici.

Frase da scrivere all'inizio della nuova chat:
«Leggi CLAUDE.md e docs/HANDOFF.md, verifica lo stato con le query della sezione 7 e riprendi dalla sezione 6. Rispondi in italiano.»

## 1. Il titolare e come lavorare

- Ceraldi Group srl, P.IVA 04523831214, bar e laboratorio a Napoli. Titolare: Vincenzo Ceraldi.
- Il titolare segue dal telefono, spesso alla guida. **Rispondere sempre in italiano**, frasi brevi e semplici, senza gergo tecnico.
- Lavorare in autonomia. Quando serve una sua decisione o una conferma: segnarla in `promemoria_titolare` (stato «aperto», `da_riproporre_il`) e in `docs/PROMEMORIA_APERTI.md`, dirla alla fine del messaggio e continuare con il resto.
- A fine lavoro: aggiornare `docs/REGISTRO_RIORDINO.md`, commit e push. Per questo file: aggiornarlo (non crearne uno nuovo con la data) e cambiare la data in cima.

## 2. Dove sta ogni cosa

- **Repository**: `ceraldicontabilita/ImpresaSemplice`, ramo `main` (protetto: niente cancellazioni né force push; i push normali funzionano). Se la sessione ha un ramo assegnato, si lavora lì e si apre una pull request verso `main`. **Da un ramo non si cancella**: il titolare cancella i rami a mano su GitHub.
- **Database**: Supabase, progetto `qswbzkfyphpzivjogthe`. Il vecchio progetto GestionaleCloud (`lohczjdiawjryuopncwc`) è sola lettura.
- **Sito**: `public/index.html` (pagina unica) su Render (impresasemplice.online).
- **Drive**: cartella «ImpresaSemplice» dell'account ceraldicontabilita. Cartelle 01 Fatture … 08 Laboratorio, 90 Da classificare, 95 File personali, 99 Copie da eliminare. La mappa categoria → cartella è in `mappa_documenti` e nella vista `drive_da_spostare`; le cartelle sono elencate in `cartelle_drive` (per esempio «04 Tributi e contributi/F24/Modelli/<anno>», «…/F24/Quietanze/<anno>», «04 Tributi e contributi/Avvisi bonari e AdE»). In `dipendenti` ci sono «Cedolini paga storici», «CERTIFICAZIONE UNICHE» (id `1qmDj6-jQPzbs8y5AlD-M-VZ0wVoq8c7h`) e «DA LEGGERE A MANO (PDF senza testo)» (vuota, id `1AO0zFLsUq_tL2EW0I2OmAR6JdVho50v4`).
- **Ambiente cloud «ImpresaSemplice»**: lo script di avvio installa `qpdf` e `pdftotext` (poppler-utils) e le dipendenze se esistono `package.json` o `requirements.txt`. Rete limitata a un elenco di siti (Supabase, Render, Google, PayPal, SumUp, Anthropic).
- **Ambiente sul PC «ImpresaSemplice_ZIP»**: cartella `Documenti\ImpresaSemplice_ZIP`, per gli zip pesanti.
- **Connettori necessari**: Supabase, Google Drive, Claude Docs, GitHub (Gmail e Google Sheets per le ricerche sui bonifici e sui fogli).
- **Documento condiviso con la commercialista** (Claude Docs): https://claude.ai/artifact/5dt2spYeieTKVqEcYKuhMA. Unica scheda, nodo `b86fafde-7151`, id dei blocchi con sessione `mhsnah89zcv` (es. `mhsnah89zcv.11032` = lista della sezione N). Sezioni A-N, punti 1-49 (il 27 è stato tolto, i numeri degli altri restano). Revisione 6 al 15/11/2026. Le modifiche vanno scritte direttamente (non come suggerimenti), come chiesto dal titolare. Copia in `docs/ELENCO_PER_COMMERCIALISTA.md`.
- **Variabili e segreti**: nell'ambiente cloud non ci sono variabili né chiavi salvate. `credentials.json` di Google (OAuth, sola lettura Drive) sta solo sul PC del titolare, per gli script di `docs/SCRIPT_DA_ESEGUIRE.md`. Non scrivere mai password o chiavi nei file.

### Tabelle e viste principali

| Oggetto | A cosa serve |
|---|---|
| `documenti`, `documenti_testo`, `documenti_posizioni`, `drive_pdf`, `drive_file`, `cartelle_drive` | archivio dei file letti (categoria, testo, posizione su Drive) |
| `categorie_correzioni`, `drive_da_spostare` (vista), `drive_posizione_prima_20261115` | 1.684 correzioni di categoria (1.156 del 15/11, 324 del 16/11, 76 e 187 del 17/11); coda degli spostamenti; posizione dei file prima dello spostamento |
| `prima_nota`, `prima_nota_prove` | movimenti finanziari e loro prove |
| `movimenti_banca`, `movimenti_banca_mb`, `ricevute_bonifico_mb` | estratti conto e codici MB per collegare le ricevute di bonifico |
| `collegamenti` (viste `collegamenti_bidirezionali`, `documenti_collegati`) | collegamenti nei due sensi tra documenti, fatture, F24, movimenti, prima nota |
| `fatture`, `fatture_pdf_copie`, `preventivi_pagamenti`, `assicurazioni_pagamenti` | fatture XML, copie di cortesia, pagamenti ai professionisti e alle assicurazioni |
| `f24`, `f24_righe`, `f24_unici`, `f24_righe_uniche`, `f24_copie`, `f24_ricevute_link`, `f24_prova_cassetto` | F24 pagati (quietanze) senza doppioni, ricevute Entratel, copie dal Cassetto fiscale |
| `f24_deleghe`, `f24_deleghe_righe`, `f24_deleghe_pagamenti`, `f24_deleghe_ravvedimenti`, `f24_deleghe_confronti` | deleghe F24 «da pagare» passate dal titolare, con quietanze, ravvedimento e confronti |
| `f24_ravvedimento_fasce`, `f24_tassi_interessi`, `f24_regole_codici` (e `f24_regole_ravvedimento`, vecchia, non si usa più) | regole del ravvedimento e dei codici (migrazioni `0241`-`0243`) |
| `dichiarazioni_770`, `d770_quadri`, `d770_righi`, `ritenute_770_quietanze` (usare `valido = true`) | 770 letti e controllo codice+periodo contro le prove |
| `regole_compensazione`, `compensazioni_controllo`, `crediti_fascicoli`, `crediti_f24_fonti` | regole AdE sulle compensazioni e fascicoli dei crediti d'imposta |
| `ravvedimenti_proposti`, `avvisi` (scadenzario), `tributi_riepilogo` (vista) | ravvedimenti calcolati, scadenze, riepilogo tributi |
| `partitario_stipendi` | una riga per cedolino (`tipo = 'cedolino'`) e per bonifico (`tipo = 'acconto'`); `escluso = true` per ciò che non è stipendio (prestiti, utili, conciliazioni); `importo_firmato` per i netti negativi |
| `partitario_stipendi_saldo` (vista) | dare = netto dei cedolini, avere = bonifici non esclusi. **Non somma l'acconto trattenuto**: il «dovuto» del titolare si calcola aggiungendo la voce 000306 letta dal testo del cedolino |
| `pagamenti_riferimenti` | un riferimento per ogni bonifico: codice della banca (MB…), ricevuta, causale, avviso della banca, riga dell'elenco del titolare, `certezza` |
| `conciliazioni_sindacali`, `conciliazioni_pagamenti` | i 7 verbali CISAL del 06/12/2023 e i bonifici collegati |
| `cedolini`, `cedolini_storici_drive`, `voci_mese_certificate`, `cedolini_certificati`, `prima_nota_excel_mensile` | cedolini letti (storico 2011-2022 e 2023-2026), netti letti dai LUL con il segno «stampa provvisoria» |
| `periodi_lavoro`, `unilav_letti` | assunzioni, cessazioni, proroghe |
| `promemoria_titolare` | domande aperte per il titolare |

### Migrazioni
- Ultima nel deposito: `0262` (**ci sono due file `0262`**: `0262_f24_tributi_locali_codice_giusto` di questa chat e `0262_nomi_nostri_nuovi_e_ricette` della chat Ricette/Listini, entrambi applicati; la chat Ricette/Listini ha pronta in attesa la `0264` in `supabase/migrazioni_in_attesa/`; le `0262` e successive di questa chat; la chat Ricette/Listini ha usato `0250`-`0261`: **prima di creare una migrazione guardare sempre `ls supabase/migrations` e prendere il numero dopo l'ultimo**). I numeri `0250`-`0261` sono della chat Ricette/Listini (17/11/2026); `0247`-`0249` e `0262` sono di questa chat. `0244` (16/11/2026): fascicolo dei tributi, vedi sezione 4. `0245` (17/11/2026): assegno di giugno 2024 collegato come «da confermare» e promemoria 45-46 sui bonifici senza estratto. `0246` (17/11/2026): 7 pagamenti dell'Excel trovati negli avvisi della banca in Gmail e segnati certi; promemoria 45 ridotto a 12. `0247` (17/11/2026): classificati gli ultimi 76 file senza categoria (Word, testo e XML del vecchio gestionale, non PDF); chiavi in chiaro tolte dal testo nel database; promemoria 47. `0248` (17/11/2026): controllo delle categorie grandi, 187 documenti cambiati di categoria (solo nel database), nuova categoria «Atti legali e contenzioso»; promemoria 48. `0249` (17/11/2026): dizionario dei codici tributo (tabella `codici_tributo`, funzione `descrizione_codice_tributo`). `0262` (17/11/2026): corretti i codici dei tributi locali (TARI e IMU) letti male dal lettore degli F24 allo sportello.
- `0164_protezione_tabelle_riordino.sql`: **non applicata** (contiene `revoke`; vedi promemoria 25).
- `0165`-`0168` collegamenti, categorie e cartelle, ricevute di bonifico, controllo 770: applicate.
- `0175`-`0181` vecchio Drive, `.p7m`, e-mail e fogli; `0207`-`0240` stipendi, cedolini, CU, F24 di agosto 2022, libro unico 2022; `0241`-`0243` regole F24 e ravvedimento: tutte applicate.

### Strumenti
- **Skill di progetto `f24-controlli`** (`.claude/skills/f24-controlli/SKILL.md`): procedura per ogni F24 passato dal titolare.
- **Strumenti cedolini** (`strumenti/ced_scan.py`, `ced_gruppi.py`, `ced_dividi.py`): la cartella dei PDF si passa come argomento o con la variabile `CED_DIR` (se manca, `./ced`); i file di lavoro restano nella cartella da cui si lancia lo script.
- **Riassociare un pagamento di stipendio** (migrazione `0221`): `select public.applica_riassegnazione(<id partitario>, '<DIPENDENTE IN MAIUSCOLO>' | '__nonstip__' | '__altro__' | '__chiedere__', '<nota>');`. Nome: cambia il dipendente; `__nonstip__`: esclude il pagamento; `__altro__` e `__chiedere__`: solo nota. Ogni applicazione è registrata in `riassegnazioni_pagamenti`. Le scelte del titolare stanno nei 4 artefatti «Bonifici…» (ArtifactData, collezione `scelte`, chiave = id del partitario): il 16/11/2026 c'era una sola nota (id 1674, bonus transattivo della conciliazione, non stipendio) e nessuna riassociazione.

## 3. Regole

Le regole stabili sono in **`docs/AGENT_RULES.md`**: non si copiano qui. Quelle da avere sempre presenti:

- **Mai `drop`, `delete`, `truncate`, `revoke` sul database** (la conferma non arriva sul telefono, scade dopo 230 secondi e il connettore non si può più usare per tutto il turno; vale anche per i commenti e i testi nelle query). Al posto di cancellare: `update`, `insert ... where not exists`, colonne `valido = false`.
- **Ogni modifica al database va salvata anche in `supabase/migrations/`.** Tabelle nuove sempre con `enable row level security` e policy `lettura_ammessi` (`using ((select public.ammesso()))`).
- **I titoli dei file non si leggono mai** per nome, mese, anno o importo: tutto si legge dentro il PDF, come testo o come immagine (scaricare il file e aprirlo con lo strumento di lettura). Nelle note del database non citare i titoli.
- **Categorie dei documenti**: decidere leggendo il testo (`documenti_testo`), mai dal nome del file. Funzione `firma_documento(testo)` per le intestazioni sicure. Una categoria nuova non crea una cartella nuova: se non è nella vista `drive_da_spostare` va in `90 Da classificare/PDF`. Documento senza la P.IVA 04523831214 e con il codice fiscale di una persona → file personali.
- **F24**: quelli con intestazione «Data … Utente: 04523831214 Soggetto: CERALDI GROUP» sono copie scaricate dal Cassetto fiscale, quindi documenti dell'Agenzia, anche se sul modello è stampato «copia per il soggetto che effettua il versamento». Per INPS e INAIL sanzione e interessi sono inclusi nell'importo versato (regola del titolare).
- **770**: leggere solo codice tributo e periodo, mai gli importi versati che il 770 dichiara; la prova viene dalla quietanza o da un documento dell'Agenzia. Ogni anno ha più invii che si completano: usarli tutti. Nell'F24 le addizionali 3802/3848 e i codici da 730 (1701, 4731, 3803) hanno l'anno d'imposta (un anno prima del 770); i crediti sono nella colonna crediti.
- **Professionisti**: il bonifico è il netto a pagare (dopo la ritenuta d'acconto). Preventivi e proforma si agganciano ai bonifici. Prima di parlare di doppio pagamento guardare la prima nota del titolare.
- **Forfettari**: fattura elettronica obbligatoria dal 01/07/2022 per chi supera 25.000 €, per tutti dal 01/01/2024. Prima, la copia di cortesia vale come prova del movimento finanziario.
- **Spostare i file su Drive**: le automazioni (cron) sono tutte spente di proposito. Si avvia a mano con `select public.avvia_ordina('sposta', 150)` e si ripete finché `select count(*) from drive_da_spostare` dà 0. Prima di spostare si salva la posizione attuale.
- **Dati dei dipendenti**: non riportare nomi, codici fiscali o importi nei messaggi oltre lo stretto necessario.
- **Il connettore Supabase**: una query con più istruzioni mostra solo l'ultimo risultato; le tabelle temporanee non restano tra una chiamata e l'altra; le query oltre 60 secondi vanno in timeout (spezzarle o creare una tabella di appoggio).
- **File caricati dal titolare**: aprirli in una cartella nuova e vuota, tenere gli script altrove, Python con `-I`.

### Regole degli stipendi (date dal titolare, da non cambiare)
- **Dovuto del mese = netto stampato sul cedolino + acconto trattenuto in busta** (voce 000306 «Recupero acconto»).
- Se c'è il cedolino definitivo si usa quello, non la stampa di controllo.
- Le liquidazioni di fine rapporto contano nel netto del mese di cessazione.
- Per Valerio e Vincenzo contano anche le paghe di dicembre 2022 (mensile e tredicesima); i bonifici partono da gennaio 2023.
- I bonifici con causale «conciliazione/transazione» si collegano al verbale di conciliazione e non sono stipendio; la differenza resta tra gli acconti.
- Ogni bonifico va associato singolarmente e deve avere un riferimento salvato.
- L'elenco «Bonifici Dipendenti» incollato il 16/11/2026 (464 righe, 2021-2025) è certo e corretto.
- Cedolino Zucchetti: il netto è il numero seguito da «€» dopo «NETTO DEL MESE». Nei mesi di cessazione la busta ha **due pagine** e il netto è sulla seconda. «STAMPA DI CONTROLLO» o «Elaborazione … di controllo» = provvisoria.
- Netto negativo riportato: la voce ZP9970 «Trattenuta netto negativo» del mese dopo lo recupera. Non sommare i negativi riportati.
- Bonifici «FAVORE BENEFICIARI VARI DISTINTA»: il nome non è né in estratto conto né nella ricevuta per ordinante. Si trova nell'avviso «Info Bonifico YouBusiness Web» in Gmail (mittente `no.reply.info.bonifico@tecmarketservizi.it`) o nella ricevuta per beneficiario con lo stesso codice MB. Se la distinta ha più bonifici l'avviso non dà i nomi: serve il titolare. In Gmail gli avvisi sono raggruppati in conversazioni: la ricerca mostra solo i 5 messaggi più vecchi, bisogna aprire la conversazione. Alcune descrizioni dell'estratto conto sono troncate: il beneficiario è sulla ricevuta con lo stesso codice.
- `partitario_stipendi.movimento_id` è unico: se un movimento contiene più bonifici, il movimento va sulla prima riga e nelle altre resta vuoto; il collegamento completo è in `pagamenti_riferimenti.movimento_id`.

## 4. Stato attuale (16/11/2026)

- **Riordino del Drive**: eseguito per tutte le aree (vedi `docs/REGISTRO_RIORDINO.md`). Non restano file da classificare: gli ultimi 76 (Word, testo e XML del vecchio gestionale, non PDF, presenti solo nel database e non su Drive) sono stati classificati il 17/11/2026 con la migrazione `0247`; il vecchio dato di 680 era superato e le categorie grandi da controllare.
- **Vecchio Drive**: inventario completo, 92 file portati in `90 Da classificare/Dal vecchio gestionale`; `.p7m` letti (9 fatture nuove); 95 `.eml` e 119 fogli e csv letti e classificati.
- **Stipendi**: 1.937 righe in `partitario_stipendi`; 989 buste in `cedolini_storici_drive` (2011-2022, lette sui PDF); 51 PDF «senza testo» letti come immagine; libro unico 2022 (168 buste, 12 dipendenti) e paghe di Vespa 2017-2025 controllati; 242 CU lette, 104 spostate in «CERTIFICAZIONE UNICHE» (i file «(1)» non sono doppioni: sono i quadri con gli importi).
- **F24**: delega di agosto 2022 registrata e pagata in ritardo a pezzi (`0239`); regole e funzioni del ravvedimento (`0241`-`0243`): `f24_controlla_delega`, `f24_ravvedimento_atteso`, `f24_ravvedimento_calcola(importo, scadenza, pagamento, termine)`. Prove: agosto 2022 dà 15,11 € di sanzione e 1,52 € di interessi (uguali al pagato). Numeri: `f24_deleghe` 1, `f24_deleghe_righe` 8, `f24_deleghe_pagamenti` 3, `f24_deleghe_ravvedimenti` 9, `f24_deleghe_confronti` 3, `f24_ravvedimento_fasce` 15. Le percentuali dal 01/09/2024 vengono da siti di settore: controllarle sul testo dell'art. 13 D.Lgs. 472/1997 prima di usarle su un caso reale.
- **Tributi 2026 e dichiarazione 770** (migrazione `0244`, pagina Fisco › Tributi): per un tributo la fonte originaria (770 / certificazione) non può esserci prima del termine di presentazione. Il termine del 770 dell'anno d'imposta X è il 31 ottobre dell'anno X+1, spostato al primo giorno utile (sabato, domenica, 1 novembre): 770/2026 (imposta 2025) = 02/11/2026. Finché il termine non è chiuso la fonte non è «mancante»: il primo controllo è agganciare l'F24 del commercialista alla quietanza (dovuto provvisorio contro pagato, ravvedimento); se è tutto corretto l'esito è «Corretto e pagato: dichiarazione non ancora dovuta» e la fonte si chiede solo dopo la chiusura dei termini. Funzioni `termine_dichiarazione_770(anno)` e `tributo_termine_fonte(sezione, codice, anno)`; la vista `tributi_fascicolo` ha le colonne nuove `fonte_termine` e `fonte_non_ancora_dovuta`. Vale solo per i codici con fonte 770/certificazione; IRAP, IRES e IVA restano come prima. Il 16/11/2026: 2026 = 18 corretti in attesa, 49 con fonte mancante (codici che la funzione `tributo_fonte_attesa` non collega al 770: DM10 9, addizionali comunali 3847/3848 16, 1075 7, CXX 5, RC01 3, COS 3 e 6 singoli; da decidere con la commercialista se 3847/3848 vanno trattati come 770), 3 senza quietanza, 2 senza riga di estratto, 3 pagamenti maggiori da controllare; 2025 = 121 con fonte mancante (termine chiuso il 02/11/2026: da chiedere al cassetto fiscale o alla commercialista).
- **Pagina Tributi** (regole del titolare, 16/11/2026): il fascicolo mostra se il pagamento è **ravveduto sì/no** con avviso se è in ritardo o maggiore del dovuto e non ravveduto; l'importo «Pagato con quietanza» è cliccabile e apre le quietanze (protocollo, data, importi, PDF su Drive). **Una quietanza con protocollo dell'Agenzia delle Entrate significa pagato.**
- **Costi, nutrizione e listini (17/11/2026, dal pacchetto «Lotti, ricette e prezzi» del vecchio gestionale; `docs/RICETTE_PREZZI_DA_COSTRUIRE.md`)**:
  - `0250`: viste `ricette_ingredienti_costo`, `ricette_costi`, `ricette_margini`. Costo = dose × ultimo prezzo di acquisto del «nome nostro» (`ordini_prezzi_ultimi`), compatibile per unità (g/kg ↔ €/kg, ml/l ↔ €/l, pz ↔ €/pz). Ciò che manca **non vale zero**: resta fuori e la ricetta è «parziale» (margine sovrastimato). Variante = costo della dose della base ÷ pezzi + extra; la bagna (g per pezzo) non è ancora conteggiata. Il margine = (prezzo banco − costo pezzo) ÷ prezzo banco e **non è l'utile netto**.
  - Stato reale il 17/11/2026: su 236 ricette visibili **nessuna** ha il costo completo; 433 ingredienti su 1.821 sono valorizzati; **1.198 non hanno un nome nostro** (è il vero ostacolo), 91 non hanno prezzo, 90 hanno unità incompatibile. Solo 10 ricette hanno un margine calcolabile (comunque parziale).
  - `0251`-`0252`: tabella `valori_nutrizionali` (74 ingredienti, valori USDA per 100 g, `da_confermare`, sinonimi in `alias`; tolti i sinonimi troppo larghi) e viste `ricette_ingredienti_nutrizione`, `ricette_nutrizione` (per 100 g e per pezzo, con `copertura_pct` del peso; solo ingredienti in g/kg con testo uguale a un nome o sinonimo). 232 ricette con pesi, 46 con copertura ≥ 90%, 26 al 100%.
  - `0253`-`0259`: tabelle `listini_fornitori` e `listini_righe` e vista `listini_elenco` (prezzi **indicativi, da confermare** con i listini originali, non sono prezzi pagati). Caricati tutti i 16 listini: Acquaviva/Vandemoortele 2026 (191 righe) e il catalogo bar di luglio 2026 di 15 fornitori (808 righe in tutto, con partita IVA dove nota; Di Vincenzo 261, Siro 177, Europa 23 128, Cristiani 53, Saima 48, Sud Ingrosso 45, Alfa 40, Fiorentino 28 ecc.). Controllo eseguito su tutti: conteggio e checksum per riga uguali al file originale (un errore di trascrizione trovato e corretto). Pagina «Listini fornitori» (Fatture e documenti › Listini fornitori, 17/11/2026): elenco con filtri per fornitore, categoria e testo, e modalità «Confronta i fornitori» (stesso codice del catalogo in più listini, differenza tra il più basso e il più alto; con unità d'ordine diverse il confronto è segnato non attendibile). Il prezzo Acquaviva è per pezzo o per kg (`0260`). Collegamento ai «nomi nostri» (`0261`, 17/11/2026): 25 righe di listino di 19 ingredienti sono **proposte** («da confermare») con un prezzo base per kg, l o pezzo (strutto, farine, lievito, miele, margarina, panna, olio extravergine, zucchero a velo, uova, pasta di mandorla, crema alla nocciola, cacao, pomodorini, pan carrè, Strega, ricotta zuccherata; grano cotto e funghi senza prezzo base). Esclusi di proposito i prodotti finiti con l'ingrediente nel nome (cornetti alla nocciola, succhi all'ananas, liquori al cacao o alla menta, tovaglioli). Dalla pagina Listini si può confermare, cambiare o togliere un collegamento (funzione `listino_collega`) e scrivere a mano il prezzo base. Il costo delle ricette usa la media dei prezzi di listino collegati **solo se manca il prezzo di fattura**, e lo segna «ok da listino» (6 ingredienti oggi). Il vero ostacolo resta: 1.198 ingredienti di ricetta senza nome nostro, e i nomi nostri sono solo 67.
  - Pagina Ricette: nel dettaglio compaiono «Costo e margine» (con avviso parziale e l'elenco di cosa manca) e «Valori nutrizionali per 100 g».
  - **Grafica**: preso dal vecchio gestionale il sistema salvia, crema e sabbia (colori `:root`, classi `.card`, `.inv`, `.tag`, `.msg`, bottoni, tab, tabelle), con il carattere Plus Jakarta Sans (licenza libera) caricato da `public/fonts/` e non da Google. Visto in un browser solo il caricamento della pagina a 390 px: da controllare sul telefono le schermate con elenchi e bottoni.

- **Nomi nostri e ricette (17/11/2026, `0262`)**: creati 31 nomi nostri nuovi (zucchero semolato, burro, sale fino, latte intero, tuorli, albumi, parmigiano, amido di mais, vaniglia, vanillina, gelatina in fogli, passata, pelati, mozzarella, semola, pangrattato, maionese, tonno, uvetta, pinoli, canditi, amarene, digestive, bucatini, olio di semi, aceto, cannella, cipolla, confettura di albicocche, salame napoletano) e agganciati 678 ingredienti di ricetta (senza nome nostro: da 1.198 a 520). Non agganciati: «farina» e «farina di grano tenero» (00 o 0? da chiedere), «estratto di vaniglia», «scorza di limone», acqua (rubinetto), preparazioni interne (crema pasticcera, glassa reale). Ora gli ingredienti «senza prezzo» sono 700: serve associare i prodotti in fattura ai nomi nostri. **Applicata il 17/11/2026 su conferma del titolare (`0268`)**: 151 prodotti in fattura associati a 22 nomi (gli altri della proposta di 194 erano già stati associati), con regole prudenti sull'inizio della descrizione. Effetto: ingredienti di ricetta valorizzati 491 → 978, «senza prezzo» 700 → 265; ricette con costo completo: 2 su 236. Sale a 165 le «unità incompatibili» (ricetta in grammi, prezzo a pezzo o viceversa, per esempio le uova): è il prossimo ostacolo. Nota: la proposta automatica della coda (`lotti_proposte`) sbaglia sui prodotti finiti (croissant «al burro» proposti come Burro): meglio le regole sull'inizio della descrizione. Il flusso prodotti in fattura → nome nostro → ricette → scarico FIFO → etichetta esiste (vista `magazzino_lotti`, `lotti_associa`, `produzione_registra`) ma non è mai stato usato: 0 produzioni, 0 movimenti; articoli da associare: 5.621 dei 104 fornitori di merce (gli altri 4.830 sono di 386 fornitori «Non è merce» e non vanno mai contati né mostrati; l'avevo contati per errore). Mancano: carico manuale da scontrino e, sull'etichetta, il nome del prodotto in fattura e la quantità consumata per ingrediente.
- **Pacchetto del vecchio gestionale** (17/11/2026, `docs/ESTRATTO_VECCHIO_GESTIONALE.md`): il titolare ha caricato lo zip «Estratto utile dal vecchio GestionaleCloud» (codice, non dati; si riusano logiche e regole, il codice non si incolla e non si esegue). Preso finora: dizionario dei codici tributo (`0249`), mostrato nella pagina Tributi (descrizione sotto il codice, «Che cosa è» nel dettaglio, ricerca per parola) e correzione dei codici dei tributi locali, 34 righe TARI e IMU, circa 47.100 € (`0262`). Provato e **non** risolto: la data del versamento di 36 F24 non letti, perché il vecchio lettore usava le posizioni sulla pagina e il nostro database ha solo il testo piatto. Il resto dei buchi è in quel file.
- **Fornitori esclusi (17/11/2026, `0267`)**: i fornitori «Non è merce» (386) non compaiono con i loro prodotti: la lista Fornitori scrive solo «Non è merce», la vista `lotti_fornitori_elenco` dà 0 da associare e nessun esempio, e `lotti_associa` rifiuta i prodotti di un fornitore non di merce.
- **Promemoria aperti**: 41 (49: prestito di 7.950,84 € di Valerio trattenuto in busta; 50: Valerio e Vincenzo senza busta paga da gennaio ad aprile 2026; 45 e 46 del 17/11/2026: 12 pagamenti dell'Excel senza estratto né avviso e l'assegno da 984,97 €; 47: chiavi in chiaro in due file del vecchio gestionale, da cambiare; 48: file personali, verbali intestati ad Antonietta e cartella per gli atti legali).
- **Pull request**: #1-#8 chiuse o unite. Rami vecchi cancellati dal titolare; resta da cancellare a mano `claude/charming-lamport-1qvvu3` e `claude/google-drive-file-ok8v6k`.

## 5. Cose aperte per il titolare e la commercialista

- Lunedì 16/11/2026: scadenze del giorno (avvisi 9750 addizionali, 9751 ritenute 1001 di settembre, 9752 INPS di settembre, più DM10 e ritenute di ottobre); far applicare la migrazione `0164` (promemoria 25); le domande aperte, a partire dal promemoria 26 (riordino cartelle). Dettagli in `docs/PROMEMORIA_APERTI.md`.
- Quando la commercialista risponde: aggiornare il documento condiviso, `docs/ELENCO_PER_COMMERCIALISTA.md` e le tabelle (per esempio `ritenute_770_quietanze` per il 2014).

## 6. Da fare, in ordine

0. **Ricette, costi e listini (17/11/2026)**: (a) dare il «nome nostro» agli ingredienti delle ricette (1.198 senza), poi i costi diventano completi; (b) (fatto: listini caricati e verificati); (c) confrontare listino e prezzo di fattura per gli ingredienti con nome nostro; creare nuovi nomi nostri per gli ingredienti più usati delle ricette (farina, burro, zucchero, latte, uova...) e collegarli a ricette e listini; (d) conteggiare la bagna (g per pezzo) nel costo; (e) conversioni di unità (g ↔ pz con il peso del pezzo) per i 90 ingredienti incompatibili; (f) controllare sul telefono la nuova grafica.

1. Verificare lo stato con le query della sezione 7.
2. ~~**PDF da classificare**~~ Fatto il 17/11/2026 (migrazione `0247`): 0 rimasti. Se compaiono nuovi file: lotti da 50, leggendo il testo; ogni lotto registrato in `categorie_correzioni` e nel registro, poi spostamento con `avvia_ordina`.
3. ~~**Categorie grandi rimaste**~~ Controllate il 17/11/2026 (migrazione `0248`): quasi tutto era giusto; cambiati 187 documenti su 1.548 (35 atti legali nella nuova categoria «Atti legali e contenzioso», 104 «File personali» per la regola del titolare, verbali, TARI, parcelle, edilizia, utenze, INPS, Camera di Commercio). **Solo il database**: i file su Drive non sono stati spostati, e la coda `drive_da_spostare` resta a 0 perché la vista non vede i file già spostati prima; per portarli nelle nuove cartelle serve un passaggio apposito, da fare dopo le risposte del titolare (promemoria 48: file personali sì/no, verbali di Antonietta, cartella per gli atti legali). Restano 13 documenti della riscossione senza partita IVA né codice fiscale, da leggere uno a uno, e il foglio di calcolo IRES con mora (anni 2003 e seguenti) tenuto tra le dichiarazioni.
4. **F24 passati dal titolare**: per ognuno seguire la skill `f24-controlli` (leggere il PDF, registrare tributi, associare la quietanza, controllare il ravvedimento, confrontare con 770, avvisi e buste paga). Quelli senza quietanza: cercare prima tra cartelle esattoriali, avvisi bonari, rateizzazioni e compensazioni; poi spostare il PDF nelle cartelle Drive dedicate. Il PDF della delega di agosto 2022 non è ancora in «Modelli/2022».
5. **Stipendi**:
   - risposte del titolare alle domande «bonifici degli stipendi» di `docs/PROMEMORIA_APERTI.md` (promemoria 31-36): paghe di dicembre 2022 degli altri dipendenti e differenze grandi (Antonietta, Liuzza, Iazzetta, Vincenzo); le domande sui bonifici dell'8/8/2023 e del 5/6/2025 sono già risolte (`0219`);
   - cedolini mancanti: ~~Valerio gennaio 2024~~ risolto il 17/11/2026 (busta di fine rapporto con netto zero vero: competenze = trattenute, prestito di 7.950,84 € recuperato in busta; verificato anche sulla stampa definitiva del 25/07/2024; `0265`, promemoria sul prestito); ~~Valerio e Vincenzo gennaio-aprile 2026~~ non sono buste da cercare: nelle email dello studio paghe di quei mesi non compaiono (le buste ricompaiono da maggio) ma ricevono bonifici: **domanda per il titolare** (`0266`, promemoria); restano i netti vuoti di Valerio agosto 2022 e Dias settembre 2022 e le differenze Capezzuto maggio 2022 e Moscato luglio 2022 (stanno nelle tabelle dello storico, non in `cedolini`: da guardare sui PDF 2022);
   - ottobre 2026: quando arrivano i cedolini definitivi, sostituire i netti provvisori (LUL di controllo del 04/11/2026);
   - stampe di controllo: circa 97 mesi del partitario sono ancora collegati a una stampa di controllo; dove esiste il definitivo con un netto diverso va usato quello (corretti Antonietta 12/2025 e Valerio 05/2025);
   - conciliazioni: cercare i verbali firmati e i saldi di Valerio (8.000 €) e Vespa (6.000 €);
   - estratti conto mancanti: secondo conto BPM (03406-000000005627) dal 2024; BNL dal 2024 (da chiarire: il vecchio passaggio del 12/11 la dava chiusa da oltre 3 anni, vedi sezione 8);
   - leggere le scelte salvate negli artefatti «Bonifici…» e applicarle (sezione 2, «Strumenti»): riletti il 17/11/2026, nessuna scelta nuova (solo la nota del 16/11, id 1674, già chiarita);
   - contanti: non sono nel partitario (verbali interni di De Simone, Iacovelli; transazione Liuzza): decidere con il titolare se registrarli.
6. **Da leggere ancora**: 5 fogli troppo pesanti (con uno script sul PC), `.docx`, `.txt`, `.doc`, `.xls`, `.csv`, `.zip`, `.xlsm` e 368 immagini del ricettario. Poi la revisione di tutte le classificazioni.
7. **Script Drive sul PC** (`docs/SCRIPT_DA_ESEGUIRE.md`): si danno al titolare uno alla volta.
8a. **Grafica del vecchio sito** (pacchetto `15_GRAFICA_E_IMPAGINAZIONE`, `GRAFICA.md`, ricaricabile dal titolare): fatta la cornice su tutto il sito (barra fissa 54 px, Menu a cassetto, Indietro, pillole, scheda del titolo) e le tabelle a colonne in Fatture, Fatture emesse, Corrispettivi, Righe acquisti, Posta (funzioni `tabellaGC` e `cifreGC` in `public/index.html`). **Da fare**: stesse tabelle nelle altre pagine della sezione 2 (Fatture estere, Fornitori, Listini, Archivio documenti, Atti amministrativi, Scheda protocollo), poi nelle altre sezioni; azioni dentro la riga con pulsanti da 44 px; tastierino numerico nei campi numerici; prova a 840 px e con i dati veri. Regole del titolare: pulsanti sempre in vista, caratteri non piccoli, niente colore chiaro su fondo chiaro, uno stile solo per ERP, Lotti, Menu, B&B, HR.
8. **Pacchetto del vecchio gestionale** (`docs/ESTRATTO_VECCHIO_GESTIONALE.md`): chiedere al titolare di ricaricare lo zip; poi, in ordine: (a) un lettore nuovo, per coordinate sul PDF, per gli F24 con data del versamento non letta e i modelli senza righe (script da lanciare qui o sul PC, non SQL); (b) ~~mostrare le descrizioni dei codici nella pagina Tributi~~ fatto il 17/11/2026; (c) agganciare le quietanze ai modelli del commercialista confrontando `quietanze_import.py` con `f24_controlla_delega`; (d) 78 periodi di ritenute 2014-2019 senza quietanza (`piano_tributi.py`); (e) UNICO 2005-2007 (`dichiarazioni_quadri.py`).

## 7. Query per verificare lo stato all'inizio della nuova chat

```sql
-- coda spostamenti su Drive (atteso 0)
select count(*) from drive_da_spostare;
-- file ancora da classificare (atteso 0 al 17/11/2026)
select count(*) from documenti where esito_lettura = 'conservato' and categoria is null and tipo = 'da_classificare';
-- correzioni di categoria (atteso 1.684 al 17/11/2026: 1.156 del 15/11, 324 del 16/11, 76 e 187 del 17/11)
select count(distinct documento_id) from categorie_correzioni;
-- controllo 770 (atteso: 29 non trovate in tutto, 21 del 2014; 2016 e 2020-2023 zero)
select anno_imposta, count(*) filter (where esito = 'non trovato') from ritenute_770_quietanze where valido group by 1 order by 1;
-- promemoria aperti (atteso 41 al 17/11/2026)
select count(*) from promemoria_titolare where stato = 'aperto';
-- F24: regole caricate (atteso 15 fasce e 1 delega)
select (select count(*) from f24_ravvedimento_fasce) fasce, (select count(*) from f24_deleghe) deleghe;
-- dizionario codici tributo (atteso 136 righe) e codici dei tributi locali sbagliati (atteso 0)
select (select count(*) from codici_tributo) codici, (select count(*) from f24_righe where sezione = 'TRIB.LOCALI' and codice !~ '^(\d{4}|[A-Z]{4})$') tributi_locali_strani;
-- stipendi: righe del partitario e bonifici senza riferimento (atteso 0 senza riferimento)
select count(*) filter (where tipo = 'cedolino') cedolini, count(*) filter (where tipo = 'acconto') bonifici from partitario_stipendi;
select count(*) from partitario_stipendi p where p.tipo = 'acconto' and not exists (select 1 from pagamenti_riferimenti r where r.partitario_id = p.id);
-- conciliazioni (atteso: 7 verbali, 9 bonifici collegati)
select (select count(*) from conciliazioni_sindacali) verbali, (select count(*) from conciliazioni_pagamenti) bonifici;
-- distinte «beneficiari vari» ancora senza dipendente dal 2023 (atteso: 0)
select m.id, m.data_contabile, m.importo from movimenti_banca m
where m.data_contabile >= '2023-01-01' and m.importo < -1 and m.descrizione ilike '%BENEFICIARI VARI%'
  and not exists (select 1 from pagamenti_riferimenti r where r.movimento_id = m.id);
-- pagamenti da confermare con il titolare dal 2023 (atteso 13 al 17/11/2026: 12 dell'Excel dei bonifici senza estratto né avviso e 1 assegno di 984,97 € probabile; altri 7 trovati il 17/11 negli avvisi della banca in Gmail e segnati certi, migrazione 0246; mancano gli estratti 2024-2025 del conto BPM 5627 e della BNL; promemoria 45-46; quelli dello storico 2018-2022 sono da confermare per costruzione)
select dipendente, data, importo, riferimento from pagamenti_riferimenti where certezza = 'da confermare' and data >= '2023-01-01';
```

## 8. Regole dai vecchi passaggi

Le regole ancora valide dei vecchi `PASSAGGIO_DI_CONSEGNE.md` e `HANDOFF_2026-11-13.md` sono state portate il 16/11/2026 in `docs/AGENT_RULES.md`, sezione 12 «Regole dai vecchi passaggi di consegne». Restano da chiarire con il titolare: PIN e chiavi (il 12/11 si diceva di non riproporli, il 13/11 di cambiarli) e lo stato del conto BNL (chiuso da oltre 3 anni o estratti mancanti dal 2024).
