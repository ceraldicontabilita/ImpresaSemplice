# Passaggio di consegne (unico)

Aggiornato il **16/11/2026**. È l'unico passaggio di consegne del progetto: sostituisce i vecchi file `HANDOFF_2026-11-13`, `HANDOFF_2026-11-15`, `HANDOFF_2026-11-16`, `HANDOFF_2026-11-16_STIPENDI` e `PASSAGGIO_DI_CONSEGNE.md` (restano nella cronologia di Git). Non contiene password né chiavi.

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
| `categorie_correzioni`, `drive_da_spostare` (vista), `drive_posizione_prima_20261115` | 288 correzioni di categoria del 15/11; coda degli spostamenti; posizione dei file prima dello spostamento |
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
- Ultima nel deposito: `0243` (prossimo numero libero: **`0244`**; si controlla con `ls supabase/migrations`).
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

- **Riordino del Drive**: eseguito per tutte le aree (vedi `docs/REGISTRO_RIORDINO.md`). Restano 680 PDF da classificare e le categorie grandi da controllare.
- **Vecchio Drive**: inventario completo, 92 file portati in `90 Da classificare/Dal vecchio gestionale`; `.p7m` letti (9 fatture nuove); 95 `.eml` e 119 fogli e csv letti e classificati.
- **Stipendi**: 1.937 righe in `partitario_stipendi`; 989 buste in `cedolini_storici_drive` (2011-2022, lette sui PDF); 51 PDF «senza testo» letti come immagine; libro unico 2022 (168 buste, 12 dipendenti) e paghe di Vespa 2017-2025 controllati; 242 CU lette, 104 spostate in «CERTIFICAZIONE UNICHE» (i file «(1)» non sono doppioni: sono i quadri con gli importi).
- **F24**: delega di agosto 2022 registrata e pagata in ritardo a pezzi (`0239`); regole e funzioni del ravvedimento (`0241`-`0243`): `f24_controlla_delega`, `f24_ravvedimento_atteso`, `f24_ravvedimento_calcola(importo, scadenza, pagamento, termine)`. Prove: agosto 2022 dà 15,11 € di sanzione e 1,52 € di interessi (uguali al pagato). Numeri: `f24_deleghe` 1, `f24_deleghe_righe` 8, `f24_deleghe_pagamenti` 3, `f24_deleghe_ravvedimenti` 9, `f24_deleghe_confronti` 3, `f24_ravvedimento_fasce` 15. Le percentuali dal 01/09/2024 vengono da siti di settore: controllarle sul testo dell'art. 13 D.Lgs. 472/1997 prima di usarle su un caso reale.
- **Promemoria aperti**: 35.
- **Pull request**: #1-#8 chiuse o unite. Rami vecchi cancellati dal titolare; resta da cancellare a mano `claude/charming-lamport-1qvvu3` e `claude/google-drive-file-ok8v6k`.

## 5. Cose aperte per il titolare e la commercialista

- Lunedì 16/11/2026: scadenze del giorno (avvisi 9750 addizionali, 9751 ritenute 1001 di settembre, 9752 INPS di settembre, più DM10 e ritenute di ottobre); far applicare la migrazione `0164` (promemoria 25); le domande aperte, a partire dal promemoria 26 (riordino cartelle). Dettagli in `docs/PROMEMORIA_APERTI.md`.
- Quando la commercialista risponde: aggiornare il documento condiviso, `docs/ELENCO_PER_COMMERCIALISTA.md` e le tabelle (per esempio `ritenute_770_quietanze` per il 2014).

## 6. Da fare, in ordine

1. Verificare lo stato con le query della sezione 7.
2. **PDF da classificare** (circa 680): lotti da 50, leggendo il testo; ogni lotto registrato in `categorie_correzioni` e nel registro, poi spostamento con `avvia_ordina`.
3. **Categorie grandi rimaste** («Dichiarazioni fiscali», «PEC e comunicazioni», «Verbali e sanzioni» che contiene anche atti legali, «Riscossione e cartelle» per le schede ADER senza intestatario chiaro): raggruppare per intestazione, leggere i gruppi isolati.
4. **F24 passati dal titolare**: per ognuno seguire la skill `f24-controlli` (leggere il PDF, registrare tributi, associare la quietanza, controllare il ravvedimento, confrontare con 770, avvisi e buste paga). Quelli senza quietanza: cercare prima tra cartelle esattoriali, avvisi bonari, rateizzazioni e compensazioni; poi spostare il PDF nelle cartelle Drive dedicate. Il PDF della delega di agosto 2022 non è ancora in «Modelli/2022».
5. **Stipendi**:
   - risposte del titolare alle domande «bonifici degli stipendi» di `docs/PROMEMORIA_APERTI.md` (promemoria 31-36): paghe di dicembre 2022 degli altri dipendenti e differenze grandi (Antonietta, Liuzza, Iazzetta, Vincenzo); le domande sui bonifici dell'8/8/2023 e del 5/6/2025 sono già risolte (`0219`);
   - cedolini mancanti: Valerio e Vincenzo gennaio-aprile 2026, Valerio gennaio 2024 (cercarli su Drive e in Gmail, leggerli sul PDF, aggiungerli); netti vuoti di Valerio agosto 2022 e Dias settembre 2022; differenze Capezzuto maggio 2022 e Moscato luglio 2022;
   - ottobre 2026: quando arrivano i cedolini definitivi, sostituire i netti provvisori (LUL di controllo del 04/11/2026);
   - stampe di controllo: circa 97 mesi del partitario sono ancora collegati a una stampa di controllo; dove esiste il definitivo con un netto diverso va usato quello (corretti Antonietta 12/2025 e Valerio 05/2025);
   - conciliazioni: cercare i verbali firmati e i saldi di Valerio (8.000 €) e Vespa (6.000 €);
   - estratti conto mancanti: secondo conto BPM (03406-000000005627) dal 2024; BNL dal 2024 (da chiarire: il vecchio passaggio del 12/11 la dava chiusa da oltre 3 anni, vedi sezione 8);
   - leggere le scelte salvate negli artefatti «Bonifici…» e applicarle (sezione 2, «Strumenti»);
   - contanti: non sono nel partitario (verbali interni di De Simone, Iacovelli; transazione Liuzza): decidere con il titolare se registrarli.
6. **Da leggere ancora**: 5 fogli troppo pesanti (con uno script sul PC), `.docx`, `.txt`, `.doc`, `.xls`, `.csv`, `.zip`, `.xlsm` e 368 immagini del ricettario. Poi la revisione di tutte le classificazioni.
7. **Script Drive sul PC** (`docs/SCRIPT_DA_ESEGUIRE.md`): si danno al titolare uno alla volta.

## 7. Query per verificare lo stato all'inizio della nuova chat

```sql
-- coda spostamenti su Drive (atteso 0)
select count(*) from drive_da_spostare;
-- PDF ancora da classificare (atteso circa 680)
select count(*) from documenti where esito_lettura = 'conservato' and categoria is null and tipo = 'da_classificare';
-- correzioni di categoria del 15/11 (atteso 288)
select count(distinct documento_id) from categorie_correzioni;
-- controllo 770 (atteso: 29 non trovate in tutto, 21 del 2014; 2016 e 2020-2023 zero)
select anno_imposta, count(*) filter (where esito = 'non trovato') from ritenute_770_quietanze where valido group by 1 order by 1;
-- promemoria aperti (atteso circa 35)
select count(*) from promemoria_titolare where stato = 'aperto';
-- F24: regole caricate (atteso 15 fasce e 1 delega)
select (select count(*) from f24_ravvedimento_fasce) fasce, (select count(*) from f24_deleghe) deleghe;
-- stipendi: righe del partitario e bonifici senza riferimento (atteso 0 senza riferimento)
select count(*) filter (where tipo = 'cedolino') cedolini, count(*) filter (where tipo = 'acconto') bonifici from partitario_stipendi;
select count(*) from partitario_stipendi p where p.tipo = 'acconto' and not exists (select 1 from pagamenti_riferimenti r where r.partitario_id = p.id);
-- conciliazioni (atteso: 7 verbali, 9 bonifici collegati)
select (select count(*) from conciliazioni_sindacali) verbali, (select count(*) from conciliazioni_pagamenti) bonifici;
-- distinte «beneficiari vari» ancora senza dipendente dal 2023 (atteso: 0)
select m.id, m.data_contabile, m.importo from movimenti_banca m
where m.data_contabile >= '2023-01-01' and m.importo < -1 and m.descrizione ilike '%BENEFICIARI VARI%'
  and not exists (select 1 from pagamenti_riferimenti r where r.movimento_id = m.id);
-- pagamenti da confermare con il titolare dal 2023 (atteso: 0; quelli dello storico 2018-2022 sono da confermare per costruzione)
select dipendente, data, importo, riferimento from pagamenti_riferimenti where certezza = 'da confermare' and data >= '2023-01-01';
```

## 8. Regole e fatti dai vecchi passaggi, non ancora in `AGENT_RULES.md`

Ricavati il 16/11/2026 dal confronto dei file `PASSAGGIO_DI_CONSEGNE.md` (12/11) e `HANDOFF_2026-11-13.md` con `AGENT_RULES.md` e con i passaggi più recenti, prima di cancellarli. Sono validi salvo dove scritto. **Da portare in `AGENT_RULES.md`** quando il titolare dà il via. Le voci segnate «da verificare» vanno controllate prima di usarle.

### Metodo e rapporto con il titolare
- Anteprima prima di scrivere in produzione; un solo filo di lavoro. «Fatto» = pagina aperta in produzione, azione eseguita, dato giusto dopo il refresh. Prima di un lavoro lungo dire quanto costa. Se non si può consegnare una correzione funzionante, dirlo e fermarsi.
- Verificare sui dati prima di affermare. Non chiedere al titolare ciò che sta nei documenti e non fargli ripetere regole già scritte. Dare un giudizio sincero sulle idee e sui video che porta e implementare quelli utili.
- Non chiedere di cambiare il PIN né di revocare il token Telegram; la verifica MFA è tolta e non si riprospone; su Render c'è un solo workspace. **Contrasto da chiarire**: il passaggio del 13/11 e un punto del 12/11 dicevano «PIN condiviso in chat da cambiare» e «chiavi .env da rigenerare». Nel dubbio non riproporlo e non scrivere mai il PIN.
- Le proposte di pagine si mostrano come artefatti visivi (schermate), altrimenti il titolare non le capisce.
- Interfaccia: importi a mano con tastierino numerico; a una mano (toccare i valori proposti invece di digitare); un solo modello grafico per ERP, Lotti, Menu, HR, B&B; Salva/Indietro sempre in vista; caratteri non piccoli; niente chiaro su chiaro; testate compatte. (`AGENT_RULES.md` dice che nei campi semplici si salva senza bottone: va armonizzato.)
- Nessun dato di esempio nel database. Copiare struttura e ragionamento del vecchio gestionale, ma sul database pulito: dal vecchio non si copiano dati. Unica deroga del 13/11: le anagrafiche dei dipendenti come dato statico, i successivi da Drive (non vale per i PIN). Vedi `docs/VECCHIO_GESTIONALE_IMPORTAZIONI.md`.
- Decisioni del 13/11: la chiusura serale del banco si fa anche dai tablet, con la scelta «invenduto»; gli operatori usano anche le pagine di produzione dal tablet con PIN personale.

### Contabilità e banca
- Doppi pagamenti (fattura, cedolino, F24, verbale pagati due volte): segnalarli e ricordare di chiedere il rimborso; se il rimborso si trova, chiudere la segnalazione e confermare lo storno.
- Terminologia: «dilazione» = rateizzazione debiti INPS; «rateizzazione» = rate delle cartelle dell'Agenzia delle Entrate-Riscossione; si dice «cedolino», non «busta paga»; «prestito» = anticipo della società a un dipendente, non finanziamento soci.
- Corrispettivi: stesso numero progressivo di chiusura = duplicato; numero diverso = si inseriscono tutti, anche nello stesso giorno.
- Tutte le fatture e tutti i corrispettivi devono entrare, anche del 2024 e prima, come dati storici (statistiche e confronti, non cassa, banca o pagato/non pagato). Le italiane arrivano da PEC/XML, dalla posta solo le estere.
- F24 e verbali dal 2015; dal Cassetto fiscale servono le quietanze dal 2015, un documento per mese/anno/codice tributo; 770 dal 2015; F24 con chiave unica = protocollo telematico. **Da verificare**: i 770 già letti partono dal 2014.
- Assegni: aggancio automatico solo con importo uguale al centesimo, un solo candidato, massimo 150 giorni prima; anche fatture 2025; sempre «da confermare»; veto se il rapporto del titolare indica un'altra fattura (migrazioni `0113`-`0115`). Il giro `assegni-esatti` è spento dal 14/11.
- Le fatture dichiarate nel rapporto «Fatture ricevute 2026» del titolare contano come pagate (`pagata_dichiarata`) (migrazioni `0083`-`0090`).
- BNL: il passaggio del 12/11 la dava chiusa da oltre 3 anni (non attendere conti, carte o estratti). Da chiarire con il titolare: carte Nexi 7620 (dopo il 31/01/2026) e 9998 (dopo il 30/09/2026), estratto SumUp Business gennaio-luglio 2026.

### Documenti e Drive
- Le illustrazioni del ricettario sono escluse dal giro «Copie da eliminare» (`impostazioni.drive_immagini_escludi`, migrazione `0135`): non rompere questa esclusione.
- Prima che il titolare svuoti «Copie da eliminare», tenere una copia per ogni gruppo identico (3.213 gruppi di PDF e 93 di XML hanno tutte le copie lì). Non risolto.
- Copie identiche byte per byte → «Copie da eliminare» senza chiedere. F24 senza protocollo ma con intestazione di scarico, data, ABI e CAB = quietanza, in `F24/Quietanze/<anno>` senza chiedere.
- `drive_pdf.parent_id` e `documenti_posizioni.percorso` non seguono gli spostamenti: fa fede `drive_pdf.spostato_in`. La ricerca Drive per cartella può mostrare per qualche minuto file già spostati. La vecchia cartella «Dichiarazioni» (vuota) non è cestinabile dal connettore: non ritentare.
- `.claude/settings.json` consente Drive update/create; se le conferme compaiono ancora, il titolare imposta la modalità Auto. Non insistere file per file.
- **Da riverificare se ancora aperte** (dal 13/11, non risultano in `PROMEMORIA_APERTI.md`): fatture emesse (68 nel database, 43 non trovate su Drive, 2 solo come `.p7m`, 4 forse doppie in «Anno 2023»); pacchetto paghe `Dipendenti_Parte_01_di_04` (ci sono altre parti?); Menu: tenere o togliere «Da collegare».

### Lotti, magazzino, ricette, menu, ordini
- Ricette: impasto base e altre ricette base (crema, bagna/punch); modificando una base si ritrova ovunque; le varianti mostrano gli ingredienti della base e contengono solo gli extra per singolo pezzo; i pezzi si calcolano (peso impasto ÷ peso pezzo); la bagna è un lotto del mattino con rateo assorbito e punch rimasto; ingredienti da fattura XML o carico manuale (anche senza fattura, con scontrino).
- Tracciabilità: sull'etichetta solo il consumo registrato allo scarico della produzione. Il FIFO di oggi non prova cosa si è usato in una produzione passata: mai ricostruire storici col FIFO. Proposta di dizionario scritta «(catalogo, da verificare)». Dato mancante = vuoto.
- Magazzino: bottiglie e merce del bar scendono con la Lavagna; merce del laboratorio dalla produzione; inventario generale 2026 con giacenza contata, durata, scorta minima, collegato al carrello (`0133`).
- Tre azioni distinte per ogni articolo: Preleva (scarico), Ordina (carrello, giacenza invariata), Butta (smaltimento con motivo e valore perso, annullo con storno). Vendite al banco: scarto = mandati − venduti.
- Tablet magazzino: PIN personale in hash, mostrato una sola volta, sessione di 3 minuti, blocco dopo 10 errori in 15 minuti; funzione `magazzino-tablet`, pagina `public/magazzino.html`.
- Produzione: registrazione idempotente, lotto `P+AAMMGG-NNN`, storno per annullare; scadenza = durata più breve (massimo 90 giorni) o «da definire» (`0116`-`0119`).
- Righe di fattura senza unità: decimali = KG; intero con misura nella descrizione («ML500», «G800», «5L») = confezioni di quella misura; intero senza misura resta senza unità. Acqua senza nome nostro = rubinetto (non si scarica); con un nome nostro si scarica come ogni prodotto (`0120`-`0121`).
- Anagrafica fornitori unica `fornitori_anagrafica`: fonte per Fatture, Banca/Pagamenti e Lotti; una fattura nuova crea o aggancia la scheda (`fornitore_assicura`); stato merce da `escluso_magazzino` (vero = non merce, falso = merce, vuoto = da decidere); salvataggio con `fornitore_salva`; la vecchia `anagrafica_fornitori` non si legge più (`0124`-`0125`).
- Ricettario importato: solo aggiunte; il nome normalizzato è una proposta (`nome_proposto`), non un collegamento; le ricette «elimina» sono nascoste, non cancellate; le associazioni fornitore → nome nostro del Ricettario non sono state applicate (alcune errate); backup in `ricettario_backup` (`0126`-`0127`).
- Ordini: catalogo e prezzi dalle fatture, carrello per fornitore, invio WhatsApp/email/telefono, comparatore per kg/litro/pezzo. L'app Ordini del titolare non ha backup, quindi non c'è nulla da importare. Email automatica via SMTP con segreti nel Vault; l'ordine si registra solo se l'email parte. Vedi `docs/ORDINI_DA_COSTRUIRE.md`.
- Menu importato dal vecchio sito: prodotti senza prezzo restano nascosti; la carta pubblica mostra solo prodotti con prezzo e visibilità «sempre»; i prezzi tavolo attuali sono confermati (13/11). Da confermare ancora: allergeni, PIN dei dipendenti, dichiarazione IRAP nel fascicolo.
- Etichetta: testo fisso «Prodotto da: Ceraldi Group SRL» con indirizzo e telefono, nome azienda scritto «Ceraldi». Non c'è l'indirizzo IP della stampante: da un browser serve un ponte locale (decisione aperta).
- B&B (**da verificare**): la regola in vigore dal 12/11 non è nel repository. Aperto: fattura o scontrino della ricarica, in attesa del commercialista (buono multiuso o monouso?). Da fare: QR asporto, pagina del buono, notifiche, riga di Prima Nota Cassa per i contanti.

### Segreti, funzioni e sito
- Segreti: nel Vault di Supabase `ANTHROPIC_API_KEY`, `EMAIL_SMTP_USER`, `EMAIL_SMTP_PASS`, letti con `segreto(nome)` (`0138`); le chiavi PayPal, SumUp e Drive stanno negli Edge Function Secrets, messe dal titolare. Se il sistema nega la creazione di un segreto, non aggirarlo.
- Chiamata manuale delle funzioni: `public.avvia_funzione(nome, corpo)` e `avvia_ordina(azione, limite)` con la chiave `chiave_giro` di `impostazioni`. Id Drive di «00 DA LEGGERE»: `1txK2Iwzk3M5ViYXKs6IrV8LVPWjaApzb` (anche in `impostazioni`). Servizio Render `srv-dbptip15efls73913umg`.
- Trucchi SQL: provare un lettore nuovo «a secco» con funzioni in `pg_temp` dentro `execute_sql` sui documenti veri, poi la migrazione; per un test con rollback usare `do $t$ … raise exception 'RISULTATO …'`; viste pesanti con CTE `materialized`; in PL/pgSQL usare `array_append(…, 'testo'::text)`, non `||`; cron allo stesso minuto vanno in stallo (sfalsarli); un controllo non deve chiamare funzioni che scrivono; prima di una migrazione controllare che non ricrei policy o viste esistenti. Il vecchio suggerimento «drop view + create view» è superato dal divieto di `drop`.
- Sito `public/index.html` (pagina unica, funzioni in un solo ambito: controllare i nomi doppi). Per una scheda nuova serve la voce in `SEZIONI` con `pannello`, un `<div id="p-…">`, il nome nell'elenco di `scheda()` e il caricatore in `caricatori`. Le pagine leggono viste e non scrivono dati fiscali. Prova con Playwright e finto `window.supabase` a 390 e 840 px.
- Caricamento fatture XML/ZIP: riquadro «Carica fatture XML» in Acquisti e vendite › Fatture (funzione `fatture-carica`). Su Drive non ci sono XML dopo l'08/10/2026.

### Superato (non portare avanti)
- L'elenco dei giri `pg_cron`: tutti i 33 sono spenti dal 14/11.
- «Niente pull request, solo `main`»: superato (ramo assegnato → pull request, `main` protetto).
- «Cedolini prima del 2023 in Copie da eliminare»: superato dalla lettura dei cedolini storici 2011-2022.
- Il «sì per ogni spostamento su Drive» del 13/11: superato dagli spostamenti in massa del 15/11.
- Conteggi del 12 e 13 novembre, elenco delle migrazioni `0028`-`0153` e «da fare» di quei giorni: cronaca, non portare.
