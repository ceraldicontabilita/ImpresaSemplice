# Logiche del vecchio gestionale: Riconciliazione B

Ricostruzione dal codice del vecchio gestionale (`/home/user/gestionalecloud`) e dai dati del vecchio database. Data: 21/11/2026.

Sigle delle fonti: **[codice]** = letto nel codice; **[dati]** = visto nel vecchio database; **[non verificato]** = dedotto o non provato.

Dove stanno i dati del vecchio [dati]: nel progetto Supabase `lohczjdiawjryuopncwc`, schema privato `gestionale`, tabella `documents`. Ogni riga ha `collection` (il nome della raccolta) e `data` (jsonb col documento). Le «collezioni» citate sotto (`corrispettivi`, `estratto_conto_movimenti`, `chiusure_pos_manuali`...) sono valori di `collection`. Le tabelle `public` del vecchio database sono solo del B&B e del menu.

## Indice

1. Coerenza POS (`/riconciliazione/coerenza-pos`)
2. Movimenti banca / «Eccezioni da riconciliare» (`/riconciliazione/movimenti-banca`)
3. Riconciliazione PagoPA (`/riconciliazione/pagopa`)
4. Regole banca (`/riconciliazione/regole-banca`)
5. Distinta bonifici (`/distinta-bonifici`)
6. Pagamenti confermati dal titolare (`/pagamenti-confermati`)
7. Dove l'audit del nuovo (`docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md`) è sbagliato o incompleto

---

## 1. Coerenza POS

File: `frontend/src/pages/CoerenzaPOSCorrispettivi.jsx` (1.675 righe); backend `app/routers/pos_corrispettivi_check.py` (2.391 righe); `app/services/scritture_contabili.py`, `conti_pos.py`, `pos_evidence.py`, `ricostruzione_pos_estratto_conto.py`, `app/utils/pos_accredito.py`, `app/routers/sumup.py`.

### Scopo

Tre confronti distinti, mai mescolati [codice]:

- **Fase 1 (fiscale)**: elettronico dichiarato nell'XML del registratore (RT) contro il POS reale dei terminali (Numia + SumUp).
- **Fase 2 (banca BPM)**: POS Numia reale contro gli accrediti Numia in estratto conto BPM.
- **SumUp**: venduto SumUp contro i payout sulla carta Mastercard SumUp (non passa da BPM).

Regola fissa del titolare (07/08/2026): il POS si ricostruisce **solo da terminali reali**. L'XML non entra mai nel totale POS. Il confronto con se stesso (XML contro XML) è vietato [codice, commento in `verifica_coerenza...`].

L'anno minimo è 2026: prima la pagina dice «archivio» e non carica niente (`ANNO_INIZIO_CONTROLLO_POS = 2026`) [codice].

### Dati letti/scritti

Letti [codice]:

| Raccolta | Uso |
|---|---|
| `corrispettivi` | XML del registratore: `pagato_elettronico` (o `pagato_pos` nei vecchi), `pagato_contanti`, `totale`, `stato`, `totale_manuale`, `totale_xml`. Escluse righe con `entity_status = deleted` e `status` in deleted/archived/archiviata |
| `chiusure_pos_manuali` | POS reale per giorno e circuito (`gestore` numia/sumup), con `fonte_dato`, `stato_dato`, `valori_per_fonte` |
| `prima_nota_banca` (source `chiusura_pos_mobile`, `corrispettivo_pos`) | vecchio flusso: chiusure senza circuito = Numia |
| `estratto_conto_movimenti` | accrediti Numia/Nexi in banca |
| `sumup_payouts` | payout SumUp (`netto`, `commissione`, `giorni`, `stato_riconciliazione`, `tipo_record`) |
| `prima_nota_banca` (source `trasferimento_pos`, `fonte_credito = xml`) | crediti POS aperti dal solo XML |
| `pos_chiusure_audit` | storico delle modifiche alle chiusure |

Endpoint usati dalla pagina [codice]: `GET /api/pos-corrispettivi/verifica-coerenza`, `/riepilogo-mensile`, `/controllo-due-fasi`, `/api/sumup/riepilogo`; scritture: `PUT /chiusura-giornaliera`, `POST /chiusure-giornaliere/batch`, `POST /api/corrispettivi/manuale`.

Altri endpoint del router, non usati dalla pagina: `POST /riconcilia-pos-giorno`, `GET /anomalie-gravi`, `POST /chiusure-giornaliere/ricostruisci-numia`, `GET /chiusura-giornaliera/audit`, `GET /alert-oggi` [codice].

### Logica passo per passo

**A. Come si costruisce il «POS reale» di un giorno** (`_carica_pos_per_circuito`) [codice]

1. Legge tutte le righe di `chiusure_pos_manuali`. Il circuito è `gestore` normalizzato (`nexi` e vuoto = `numia`).
2. Le righe con `source = inserimento_manuale_terminale` (scritte a mano nella pagina) sono **override**: per quel giorno e circuito vincono sul resto. Le altre righe dello stesso circuito e giorno si **sommano**.
3. Aggiunge le vecchie chiusure in `prima_nota_banca` (source `chiusura_pos_mobile`/`corrispettivo_pos`) come Numia, ma solo se per quel giorno e circuito non c'è già un dato.
4. Uno zero esplicito (0,00) è un dato valido. L'assenza è «in attesa», mai zero.

**B. Ripieghi Numia** (Numia non ha API, nessuno digita la chiusura) [codice]

1. Se per un giorno manca la chiusura Numia ma ci sono accrediti Numia in banca con «DEL gg/mm/aa», il POS Numia di quel giorno è il **totale degli accrediti** (fonte `estratto_conto_numia`). Vale per la fase 1, ma **non** per la fase 2 (sarebbe un confronto con se stesso): lo stato è `senza_chiusura_terminale`.
2. `_segna_numia_non_usato`: se un giorno ha SumUp, non ha Numia, non ha accrediti, e l'estratto BPM copre sia da 7 giorni prima al giorno, sia da 7 a 21 giorni dopo, allora Numia = 0,00 con fonte `numia_non_usato_estratto`. Se c'è un buco nell'estratto il giorno resta «in attesa».
3. Lavoro automatico `_pos_numia` (controllo giornaliero delle 07:00): scrive la chiusura Numia mancante di ogni giorno con accrediti, solo per i giorni di vendita fino all'ultima data dell'estratto meno 7 giorni (`MARGINE_ACCREDITI_POS_GIORNI = 7`), per l'anno corrente. Fonte `estratto_conto` (priorità 2). Salta i giorni che hanno già una chiusura; salta i giorni con totale ≤ 0. Idempotente [codice].

**C. Quali movimenti bancari sono «accrediti Numia»** (`pos_evidence.py`) [codice]

Un movimento conta se: importo > 0, nella descrizione c'è NUMIA o NEXI, c'è «DEL gg/mm/aa», c'è una di queste causali: `INC.POS CARTE CREDIT`, `INCAS. TRAMITE P.O.S`, oppure `NUMIA|NEXI - AMEX|INTER|BNCMT|PGBNT`, e **non** c'è nessuna di: `REMUNERAZIONE DCC`, `COMMISSION`, `FATTURA NUMIA`, `SPESA CON CARTA`.

- Il giorno di vendita è la data nella descrizione (`DEL 02/04/26` = 2026-04-02), non la data contabile.
- Si leggono i movimenti con data contabile fino a 7 giorni dopo la fine del periodo; si tengono solo quelli con giorno di vendita dentro il periodo.
- **Deduplica** degli estratti sovrapposti: chiave = (data contabile, giorno vendita, centesimi, causale ripulita, rapporto). Per ogni chiave si tiene la riga con rapporto presente, descrizione più lunga, `updated_at` più recente. Nessuna riga si cancella; si conta quante copie sono state unificate. Il banner «Fonti bancarie duplicate unificate» mostra il conteggio [codice].

**D. Fase 0: stato del corrispettivo** (`_stato_corrispettivo_giorno`) [codice]

- Più XML nello stesso giorno (più RT o sostituzione matricola) si **sommano** (`pagato_elettronico`, `totale_xml`).
- Stato: `definitivo_xml` se c'è un XML (criterio `e_chiusura_xml`: stato definitivo_xml, o `data_import_xml`, o `totale_xml` presente, o `source` di tipo chiusura XML, o `content_hash` con file `.xml`).
- `provvisorio` (inserito a mano la sera) diventa `manca_xml` se il giorno è **più vecchio di 7 giorni** (soglia = oggi − 7). Ricalcolato a ogni lettura.
- Senza stato esplicito: `definitivo_xml` se ha XML; `manca_xml`/`provvisorio` se la sorgente è manuale; altrimenti `sconosciuto`.

**E. Fase 1: XML contro POS** [codice]

1. `_giornate_senza_xml(giorni, corr, pos, giorni_massimi=2)`. Si scorrono i giorni in ordine. Un giorno con POS > 0 e nessun corrispettivo va in una lista «in attesa». Un giorno con elettronico XML > 0 «chiude» i giorni in attesa che distano **al massimo 2 giorni** prima: quei giorni sono `chiusa_col_giorno_dopo` e il loro POS viene sommato al POS del giorno di chiusura. Poi la lista in attesa si svuota. Un corrispettivo senza elettronico (solo contanti) svuota la lista senza coprire nessuno. Ragione: l'RT a volte chiude due giorni insieme (progressivi consecutivi).
2. `_termini_confronto_serale`, ordine esatto:
   1. giorno coperto da una chiusura successiva → `chiusa_col_giorno_dopo`, nessun confronto;
   2. nessun corrispettivo e POS > 0 → `in_attesa_xml`;
   3. stato provvisorio o manca_xml e POS presente → `in_attesa_xml`;
   4. XML elettronico > 0, oppure POS presente → `confronto`, con POS = POS del giorno + POS dei giorni uniti;
   5. altrimenti `no_dati`.
3. **Formula**: `diff_serale = round(XML_elettronico − POS_reale, 2)`. L'XML copre il POS se `diff ≥ −tolleranza`. Il confronto è **asimmetrico**: XML sopra il POS = coerente (gli scontrini coprono i pagamenti carta); XML sotto il POS oltre tolleranza = errore.
4. **Tolleranza**: parametro `tolleranza_euro`, default **0,50 €**; il lavoro delle 07:00 passa 0,5.
5. Se XML < POS oltre tolleranza: stato `differenza_in_piu_da_registrare` e allarme `registrare_di_piu` con testo «il {data} hai battuto al registratore €X in MENO di pagamento elettronico rispetto al POS reale. Devi registrare €X in PIÙ come elettronico per compensare». Si contano `fase1_diff_piu` e `importo_tot_da_compensare_piu`.
6. Riepilogo in cima: **saldo XML − POS** = somma di `diff_serale` solo dei giorni con `pos_manuale_presente` e stato serale diverso da `no_dati`, `in_attesa_xml`, `chiusa_col_giorno_dopo` (funzione `calcolaSaldoXmlPos`, nel frontend). Direzione: `piu` se saldo > 0,01; `meno` se < −0,01; altrimenti `uguale`.

**F. Fase 2: accrediti Numia in banca** [codice]

Per ogni giorno con POS Numia > 0:

1. Giorno di accredito atteso = calendario unico (`app/utils/pos_accredito.py`): lun-gio +1 giorno; venerdì → lunedì; sabato e domenica → lunedì (o martedì se la variabile `POS_ACCREDITO_WEEKEND` = «martedi»); se cade su un festivo slitta al primo lavorativo. Festivi: Capodanno, Epifania, 25/4, 1/5, 2/6, 15/8, 1/11, 8/12, 25/12, 26/12, Pasqua, Pasquetta.
2. Accredito = somma degli accrediti con quel giorno di vendita (tutti i circuiti Numia: bancomat, carte, Amex arrivano separati).
3. Stato, in questo ordine:
   - fonte Numia = `estratto_conto_numia` → `senza_chiusura_terminale` (nessuna diff, fuori dal saldo);
   - data attesa > oggi → `in_attesa` (accredito 0, diff 0);
   - accredito = 0 → `mancante`, diff = −POS;
   - altrimenti `diff = accredito − POS`; `ok` se |diff| ≤ 0,5; `differenza` se diff < 0; `extra` se diff > 0.
4. Il badge «Riconciliato banca» compare solo se stato `ok`, ci sono ≥1 movimenti e l'origine è `estratto_conto_movimenti`.
5. Statistiche: `fase2_ok/mancante/diff/extra/attesa`; `importo_tot_mancante_banca` somma il POS dei mancanti; il **saldo finale** (`fase2_saldo_finale`) somma le diff di ok, mancante, differenza, extra (non in_attesa, non senza_chiusura). Colonna «Saldo BPM − Numia» = saldo progressivo sul giorno.
6. `% quadrature POS-Banca` = ok / (ok + mancante + diff + extra) × 100, un decimale (calcolato nel frontend).

**G. SumUp** [codice]

Stato per giorno: `no_pos_sumup` se SumUp assente; `nessun_incasso` se |importo| ≤ 0,005; `riconciliato` se il payout copre il giorno ed è chiuso (`stato_riconciliazione` in `riconciliato`, `rettifica_confermata`); `payout_da_verificare` se c'è un payout non chiuso; altrimenti `in_attesa_payout`. Un payout può coprire più giorni: il netto **non si ripartisce**, si mostra il totale del gruppo. Le rettifiche (`tipo_record = rettifica`, rimborsi o chargeback) si mostrano a parte in positivo e non entrano nel «pagato».

**H. Crediti POS da XML** (decisione del titolare 02/10/2026) [codice]

Se un giorno ha XML ma nessuna chiusura terminale, il motore contabile apre un credito verso il gestore in Prima nota banca (`source = trasferimento_pos`, `fonte_credito = xml`, conto 15.07 «Crediti verso gestori»). Stati: `riconciliato` (chiuso dall'accredito al centesimo), `senza_chiusura_terminale` (aperto), `differenza_con_chiusura_terminale` (il terminale dice un altro totale). Quando arriva la chiusura del terminale: se somma = elettronico XML al centesimo, il credito XML si archivia (`sostituito_da`); altrimenti resta e si scrive la differenza. La pagina mostra banner con conteggio e totale degli aperti.

**I. Riepilogo mensile** (`/riepilogo-mensile`) [codice]

Per mese: elettronico XML (somma `pagato_elettronico`), POS Numia, POS SumUp, `pos_terminale` = Numia + SumUp, accreditato BPM, SumUp pagato (payout non rettifica per data di pagamento), rettifiche, commissioni SumUp, contanti, corrispettivi. Fase 1: solo giorni `confronto`. Fase 2: solo giorni Numia **con chiusura terminale** (esclusi quelli letti dall'accredito); se nessun giorno è verificabile la differenza è `null`, non zero. **Stato del mese**: `vuoto` se non ci sono dati; `ok` se `differenza_xml_pos ≥ −0,5` e banca |diff| ≤ 0,5; `warning` se `≥ −5` e banca ≤ 5; altrimenti `error`. Esito UI: chiuso / verificare / intervento.

**J. Riepilogo settimanale** [codice]

Raggruppa per settimana ISO del giorno di **incasso**. Stato: `in_attesa` se ci sono giorni Numia in attesa o SumUp in attesa payout; `mancante` se ci sono giorni mancanti; `differenza` se |accredito − Numia| > tolleranza; `senza_chiusura_terminale` se ci sono giorni letti dall'accredito; altrimenti `ok`. La diff settimanale = accredito − POS Numia (SumUp escluso).

**K. Vecchie viste** [codice]

`/verifica-coerenza` (tab «Giornaliero» e «Anomalie»): legge solo il Numia contro i movimenti banca, con tolleranza `max(2% × POS, 5 €)`; stati `attende_pos_reale`, `in_transito` (accredito atteso nel futuro), `mancante`, `extra`, `differenza`. Mostra solo gli ultimi 60 giorni e al massimo 100 anomalie. È segnato come sostituito dalla logica a due fasi, mantenuto per compatibilità.

**L. Allarmi** (`/alert-oggi`, fase «pos» del controllo giornaliero) [codice]

Ultimi 30 giorni. Genera: compensazioni da fare al registratore; accrediti Numia mancanti o diversi (e scrive l'alert `RIC_POS_NON_QUADRATO` in modo idempotente); XML mancante (`manca_xml`).

**M. Riconciliazione di un giorno** (`/riconcilia-pos-giorno`, non nella pagina) [codice]

Somma gli accrediti del giorno di vendita; se `|accrediti − elettronico| < 0,005` imposta sul corrispettivo `pos_riconciliato`, `pos_data_accredito`, `pos_importo_accredito`; altrimenti stato `DA_VERIFICARE_RT_POS` e **non** riconcilia. La tolleranza 2%/5 € fu tolta dopo il collaudo del 28/10/2026 (38,62 € di scarto passavano).

### Azioni dell'utente

| Controllo | Che cosa fa |
|---|---|
| Filtro «Dettaglio giorni del mese» | Filtra solo la tabella dei giorni (non i riepiloghi in alto); mette `?mese=` nell'indirizzo |
| Tab «Controllo 2 Fasi», «Giornaliero», «Mensile», «Anomalie (n)» | Cambiano vista |
| «Aggiorna» | Ricarica le 4 chiamate |
| StatCard «Saldo da verificare» o «XML mancanti» o «Accrediti mancanti» | Passa a «Solo problemi» e scorre alla tabella |
| «+ Inserisci chiusura serale» | `POST /api/corrispettivi/manuale`: data (non futura), totale > 0, POS reale opzionale (tra 0 e il totale), note. Crea o aggiorna un corrispettivo `provvisorio` (`source = manuale_serale`, `totale_manuale`). Rifiuta con 409 se esiste già un `definitivo_xml`. L'XML poi sostituisce il provvisorio |
| «Importa totali POS» | Testo `AAAA-MM-GG;importo` (una riga per giorno, max 400, date non duplicate, importo ≥ 0). `POST /chiusure-giornaliere/batch` con fonte `excel` (estratto Numia, lordo + Amex = ciò che entra in banca) e gestore Numia. Corregge la chiusura già registrata e aggiorna la Prima nota. L'XML resta invariato |
| Campo «Numia scritto a mano» + «Salva» | `PUT /chiusura-giornaliera` (data, importo ≥ 0, gestore `numia`). Rifiuta gestore ignoto (422) e date future (422). Usa `registra_chiusura_pos_reale`: scrive la chiusura, l'uscita in Cassa e il credito atteso in Banca |
| «gruppo N gg» (riga) | Espande il dettaglio dei giorni del gruppo |
| Importo accreditato (cliccabile) | Espande i singoli movimenti BPM e il totale ricalcolato |
| «Giornaliero / Settimana per settimana», «Tutti / Solo problemi / Solo OK» | Filtro di vista. «Solo problemi» = stato serale non ok/no_dati/in_attesa_xml/chiusa_col_giorno_dopo, oppure accredito non ok/in_attesa/no_pos_manuale, oppure SumUp non ok, oppure credito XML aperto, oppure `manca_xml` |

**Regola delle fonti** (`registra_chiusura_pos_reale`, `valuta_evidenza`) [codice]: priorità manuale 1 < excel/estratto_conto 2 < terminale/api 3. Una nuova evidenza **non sovrascrive in silenzio**: se uguale entro 1 centesimo conferma (`confermato`); se diversa vince la più attendibile e lo stato diventa `differenza_da_verificare`, con tutti i valori in `valori_per_fonte`. Il manuale è `provvisorio_operativo`. Importo negativo rifiutato. Gestore senza conto di credito rifiutato. Ogni modifica scrive una riga in `pos_chiusure_audit` (azione created/updated, importo precedente e nuovo, delta, utente).

### Stati e valori

- Corrispettivo: `definitivo_xml`, `provvisorio`, `manca_xml`, `sconosciuto`.
- Fase 1: `ok`, `differenza_in_piu_da_registrare`, `in_attesa_xml`, `chiusa_col_giorno_dopo`, `no_dati`.
- Fase 2: `ok`, `in_attesa`, `mancante`, `differenza`, `extra`, `senza_chiusura_terminale`, `no_pos_manuale`.
- SumUp: `no_pos_sumup`, `nessun_incasso`, `riconciliato`, `payout_da_verificare`, `in_attesa_payout`.
- Fonti dato: `api`, `excel` (`import_storico_numia`), `estratto_conto`, `terminale`, `manuale` (`inserimento_manuale_terminale`).
- Etichette fonte in tabella: API SumUp, Estratto BPM, Non usato (estratto BPM), Estratto/Excel, Manuale.
- Colonna «POS totale» mostra «NUMIA + SUMUP» se entrambi presenti, «PARZIALE · circuito mancante» altrimenti.

### Automatismi

- Controllo giornaliero **07:00** (Europa/Roma) con fasi: `pos` (alert-oggi) e `pos_numia` (ricostruzione chiusure Numia) [codice].
- Sincronizzazione SumUp (`/api/sumup/sincronizza`): scarica le ultime 8 giornate, riallinea le chiusure SumUp con fonte `api`, scrive `pos_chiusure_audit` con utente «Sincronizzazione SumUp» [codice + dati: righe del 21/11/2026 alle 06:12 e 06:27].
- Cron delle 07:00 ripete alle ore di riprova [codice, `ORE_RIPROVA`].

### Casi limite e regole nascoste

1. Un circuito che non ha risposto non vale zero: «in attesa».
2. Un giorno Numia letto dall'accredito conta come venduto per la fase 1, ma non è verificabile contro la banca.
3. Il confronto banca è su Numia soltanto: SumUp paga sulla sua carta; confrontarlo con BPM dava differenze false (da agosto).
4. Il giorno di vendita viene dalla causale, non dalla data contabile: annulla lo sfasamento weekend/festivi.
5. Le copie degli estratti sovrapposti si contano una volta.
6. Una chiusura copre al massimo i 2 giorni precedenti; oltre il giorno resta in attesa.
7. «XML mancante» scatta a 7 giorni.
8. Il manuale non può sovrascrivere un XML definitivo (409).
9. Rimborsi o storni sullo stesso accredito (importo negativo) nella ricostruzione Numia riducono il totale del giorno.
10. Un giorno con chiusura negativa o zero non genera la chiusura ricostruita.

### Numeri reali [dati, 21/11/2026]

- `chiusure_pos_manuali`: 296 righe. Numia 194 (fonte `excel`, `import_storico_numia`, dal 02/01 al 04/09/2026, 340.625,85 €); SumUp 102 (fonte `api`, dal 03/08 al 21/11/2026, 191.077,37 €). Tutte `confermato`. Nessuna riga con fonte `manuale` o `estratto_conto`.
- `corrispettivi`: 584 righe, tutte `definitivo_xml`. 2026: 228 giorni, ultimo 05/10/2026, elettronico 449.586,97 €. 2025: 356 giorni, 572.599,69 €.
- Confronto fase 1 2026 (calcolato con SQL grezzo, senza le regole di unione dei giorni): 274 giorni, 218 con XML e POS, 183 con XML ≥ POS − 0,50, 35 con XML sotto il POS oltre 0,50, 149 con XML sopra di oltre 0,50, saldo XML − POS +26.175,75 €. [non verificato: non applica `chiusa_col_giorno_dopo`]
- Accrediti Numia/Nexi 2026 grezzi (prima della deduplica): 912 movimenti, 195 giorni di vendita, 343.214,55 €.
- `sumup_payouts`: 102 (101 payout `riconciliato`, netto 188.407,58 €, commissioni 1.523,58 €; 1 rettifica `rettifica_confermata`, −1,01 €).
- `pos_chiusure_audit`: 557 righe.

### Nel nuovo

**Parziale.** Esiste la vista `coerenza_pos_giornaliera` (migrazione `0076`) e la pagina (`public/index.html` righe 2315-2395) con elenco «Da controllare» e tabella mensile. Copre la fase 1.

Presente: confronto XML − POS; tolleranza 0,50 €; XML sopra il POS coerente; «pos senza XML» (in attesa); `chiusa_col_giorno_dopo` entro 2 giorni; «fonte bancaria mancante».

Manca [codice nuovo letto in `0076`]:

1. Il giorno chiuso col giorno dopo **non somma** il suo POS al giorno di chiusura: la vista usa solo `pos_totale` del giorno di chiusura, quindi il confronto del giorno doppio è falsato (l'XML di due giorni contro il POS di uno solo = «coerente» sempre).
2. Nessuna **fase 2**: non confronta gli accrediti Numia in banca (per giorno di vendita «DEL gg/mm/aa») con il POS Numia; niente stati mancante / differenza / extra / in attesa; niente calendario accrediti con festivi.
3. Nessun stato **«senza chiusura terminale»**: la distinzione tra POS reale e POS letto dall'accredito.
4. Nessuna parte **SumUp payout** (stato per giorno, rettifiche, commissioni).
5. Nessun **credito POS da XML** e nessuna sostituzione con la chiusura terminale.
6. Nessun **riepilogo settimanale** e nessun riepilogo mensile con stato ok/warning/error; la pagina mostra una tabella per un mese.
7. Nessun **inserimento** di chiusura serale, nessun import totali, nessun «Numia scritto a mano»; nessun audit delle modifiche; nessuna regola di priorità fra fonti.
8. Nessun avviso «XML mancante a 7 giorni».
9. Nessun conteggio dei duplicati bancari unificati.

---

## 2. Movimenti banca («Eccezioni da riconciliare»)

File: `frontend/src/pages/VerificaMovimentiBanca.jsx` (432 righe); backend `app/routers/prima_nota_module/operation_index.py` (759 righe), `app/services/categorizzazione_movimenti.py`.

### Scopo

Mostra i movimenti di estratto conto non ancora collegati a un documento. Il titolare ne indica la **natura** e, dove serve, il **dato esatto** (fattura, cedolino, F24, verbale...). La scelta è solo un'**indicazione**: non crea pagamenti, non segna fatture pagate, non crea scritture (`payment_status_changed: false`, `source_unchanged: true`) [codice].

### Dati letti/scritti

- Legge `estratto_conto_movimenti` (anno scelto, tipo ≠ `carta_credito`: le operazioni della carta Nexi si riconciliano con lo statement carta), le decisioni in `bank_operation_manual_index`, le fatture attive (per gli incassi di fatture emesse).
- Scrive `bank_operation_manual_index` (una decisione per movimento, id `bank-operation-index:{movimento}`) e `entity_relations` (relazione `manually_indexed_as`, stato `confirmed`, regola `manual_operation_index.v1`) [codice].

Endpoint: `GET /api/prima-nota/indice-operazioni`, `/{id}/candidati`, `/{id}/simili`, `PUT /{id}`.

### Logica passo per passo

**Elenco** [codice]

1. Filtri: `anno` (obbligatorio), `tipo` entrata/uscita, `stato`, `search` (regex sulla descrizione, max 120), `limit` (1-500; la pagina usa 200), `offset`. Ordinato per data decrescente.
2. Stato riga: `riconciliato_banca` se `riconciliato = true`; `collegato_indice` se esiste decisione con `target_id`; `classificato` se esiste decisione senza target; altrimenti `da_classificare`.
3. Il filtro stato lavora **sulla query, prima della paginazione**. La pagina parte con `da_classificare`.
4. Per ogni riga calcola `recognized` («Riconosciuto: …») col motore unico `categorizza_movimento_bancario` (vedi sezione 4) e `needs_document = not entra_in_prima_nota(categoria)`. Se la categoria non ha bisogno di documento (commissioni, bollo, interessi) la banca stessa è la prova.
5. **Incasso di fattura emessa** (titolare 10/11/2026): una entrata (o importo > 0) la cui causale cita una nostra fattura con serie FPR/FPA/FEP/AFA (estrattore `riferimenti_fattura_citati`) e non è un rimborso o storno è «Incasso fattura emessa» con `acconto` se la causale lo dice. La nota dice se si collega ora o quando arriva l'estratto ufficiale; se il motore degli incassi (`valuta_movimento`) non collegherebbe, la nota spiega cosa manca («La fattura citata non è nel gestionale: va caricata», «Da verificare: …»). Un incasso stornato si abbina a mano.

**Le 10 nature** (`CATEGORIES`) [codice]

| id | Etichetta | Richiede un dato | Raccolta di ricerca |
|---|---|---|---|
| `fornitore` | Fornitore (senza fattura) | sì | fornitori (ragione sociale, P.IVA, CF) |
| `fattura` | Fornitore / fattura | sì | fatture (fornitore, P.IVA, numero) |
| `cedolino` | Cedolino / collaboratore | sì | cedolini (nome, CF, periodo) |
| `f24` | F24 | sì | F24 (periodo, CF) |
| `noleggio` | Noleggio / veicolo | sì | veicoli (targa, marca, driver, contratto) |
| `verbale` | Verbale | sì | verbali noleggio (numero, targa, driver) |
| `corrispettivo_pos` | Corrispettivo / POS | sì | corrispettivi (data, numero, matricola) |
| `commissione_bancaria` | Commissione bancaria | no | |
| `trasferimento` | Trasferimento interno | no | |
| `altro` | Altro | no | |

**Candidati**: carica fino a 500 documenti ordinati per data del campo proprio della raccolta (decrescente), filtra con la ricerca (regex escapata, maiuscole ignorate, su campi + etichetta + dettagli), restituisce al massimo `limit` (50). Per le fatture proietta il metodo di pagamento dell'anagrafica fornitore come informazione («Metodo fornitore: …»), mai come prova. Il matching è `manual_only`: **nessun abbinamento per importo** [codice].

**Salvataggio** (`PUT`) [codice]

1. Categoria valida. Se richiede dato, serve `target_id` (400) e deve esistere (404).
2. **Versione ottimistica**: `expected_version` ≠ versione presente → 409 «La scelta è stata modificata: ricarica la riga».
3. Scrive/aggiorna la decisione (status `linked_index` se ha target, `classified` altrimenti; `version + 1`; la versione precedente va in `history`). Se la decisione precedente aveva un target diverso, **revoca** la vecchia relazione.
4. **«Applica ai simili»**: vale solo per le nature senza dato. Famiglia della causale = tipo prima di « - » oppure prima di « : », numeri e riferimenti rimossi, maiuscolo (es. «VERS. CONTANTI», «COMMISSIONI»). Simili = stesso anno, stesso verso, `riconciliato ≠ true`, senza decisione attiva, stessa famiglia. Prima si mostra il conteggio e 4 esempi (`/simili`); si applica solo con la spunta. Ogni simile riceve una decisione con `applied_from_movement_id`.

### Azioni dell'utente

- «Cerca nella causale», filtri tipo/stato, «Aggiorna», «Carica altre operazioni».
- «Classifica» o «Modifica»: modale in due passi («Che cos'è?», poi «A quale dato preciso va collegata?» o «Aggiungi una nota»). Per il fornitore c'è «Vedi le fatture» che elenca le fatture del fornitore e «Collega a questa fattura» (passa alla natura `fattura` con la fattura scelta).
- «Conferma scelta».
- Righe `riconciliato_banca`: «Nessuna azione richiesta».

### Stati e valori

`riconciliato_banca`, `collegato_indice`, `classificato`, `da_classificare`; decisione `linked_index`/`classified`/`revoked`.

### Casi limite

- Solo l'amministratore può cambiare le regole; la classificazione manuale è per ogni utente autenticato.
- Gli import storici senza campo `id` si trovano anche per `_id`.
- Una riga con più decisioni attive vale «collegata» se una ha il target.

### Numeri reali [dati]

- `bank_operation_manual_index`: **22** decisioni, tutte `altro`, `classified`, senza target, create il 10/11/2026 dall'admin: una scelta con nota «VERSAMENTO CONTANTI» applicata a 21 simili (`applied_from_movement_id`).
- `estratto_conto_movimenti`: 14.001 righe. 2026: con categoria e riconciliate ≈ 1.600; **senza categoria e non riconciliate**: 62 uscite + 2 entrate + 1 carta; con categoria ma non riconciliate: ≈ 320 (di cui 144+61 automatiche).
- Esempi di causali 2026 senza categoria e non riconciliate [dati]: bonifici a fornitori citati per nome, «VS.DISP. … BENEFICIARI VARI DISTINTA - ADD.TOT», «SDD CORE … AMERICAN EXPRESS PAYMENTS EUSL», «COMPETENZE SALDO FINALE A VOSTRO DEBITO».

### Nel nuovo

**Parziale** (dall'audit e dal codice nuovo): la pagina «Riconciliazione banca» e la vista `banca_movimenti_spiegati` danno una «spiegazione» per movimento, con meno nature riconosciute (mancano: versamento contanti, giroconto, rata mutuo, assegni, rate AdE, tassa auto, utenze, incasso fattura emessa, addebito carta, prelievo). Mancano: le 10 nature con **collegamento esatto** a fattura/cedolino/F24/noleggio/verbale/corrispettivo e il campo di ricerca candidati; versioni ottimistiche (409), `history`, `entity_relations`; «Vedi le fatture» del fornitore; il calcolo «Incasso fattura emessa» con esito canonico. «Applica ai simili» esiste ma con regola per testo, non per famiglia di causale.

---

## 3. Riconciliazione PagoPA

File: `frontend/src/pages/GestionePagoPA.jsx` (869 righe), `components/CartellePagamento.jsx`; backend `app/routers/pagopa.py`, `app/services/pagopa_receipts.py` (1.902 righe), `app/services/cartelle_pagamento.py` (670 righe), `fiscal_payment_reconciliation.py`.

### Scopo

Elenca le **ricevute di pagamento** PagoPA/CBILL/MAV/RAV/bollettino postale e le collega a: movimento bancario, verbale, cartella di pagamento, rata o piano fiscale, avviso. Ha anche la sezione «Cartelle di pagamento» (obblighi «da pagare») [codice].

### Dati letti/scritti

- `ricevute_pagopa` (collezione principale), `estratto_conto_movimenti` (campo `ricevuta_pagopa_id`), `verbali_noleggio`, `cartelle_pagamento`, `documents_inbox`, raccolte fiscali (`fiscal_*`), alert.
- Endpoint: `GET /api/pagopa/ricevute`, `/stats`, `/nature`, `/cartelle`; `PUT /ricevute/{id}/natura`, `/cartelle/{id}/notifica`; `POST /auto-associa`, `/ricevute/associa-manuale`, `/ricevute/upload`, `/cerca-movimenti-pagopa`.

### Logica passo per passo

**1. Lettura di una ricevuta** (`import_receipt`, `parse_receipt_pdf`, versione parser `payment-receipt-layout-v6`) [codice]

1. Rifiuta documenti fiscali personali esclusi.
2. Lettura PDF (testo o OCR). Riconosce: contabile BNL MAV (anche fascicoli con più pagine: una ricevuta per pagina), pagamento Banco BPM, bonifico eseguito, ricevuta Mooney, attestazione AdER, email pagoPA, PartenoPay. Distingue avviso, ricevuta ed esito negativo («pagamento non eseguito/rifiutato/annullato/esito negativo»).
3. Codice: identificativo bolletta/IUV (15-20 cifre, per etichetta o per forma `3` + 17 cifre, `[03]\d{16,17}`). Con 18 cifre che iniziano per 3 il codice avviso, l'IUV è senza la prima cifra.
4. Se manca codice o importo → non importa, chiede revisione.
5. Deduplica: per hash del PDF; poi per codice + data + importo al centesimo. L'id della ricevuta è un uuid5 di (azienda, codice, data, importo). Le copie diventano `duplicate_of` la canonica (`consolida_copie_ricevuta`), con motivo `stesso_iuv_data_quota_ente`; se le copie hanno `verbale_id`/`movimento_id`/`fiscal_payment_id`/`natura` in conflitto non si fondono.
6. Importi: `importo` = operazione, `fee_amount` = commissione, `bank_debit_total` = addebito banca (la banca può addebitare l'importo netto e la commissione a parte; si prova prima l'operazione poi l'addebito totale).

**2. Cerca il movimento bancario** (`find_bank_movement`) [codice]

- Per ogni codice forte (identificativo bolletta, transaction code, operation code, reference code, poste id, numero operazione) cerca in `descrizione_originale` e `descrizione` il codice (regex escapata), tra i movimenti con `ricevuta_pagopa_id` vuoto, max 20.
- Tiene solo le **uscite** (un rimborso con stesso codice e importo non deve agganciarsi) con importo uguale al centesimo.
- Collega solo se il candidato è **uno solo**. Una causale generica «CBILL» non basta.
- Se collega: ricevuta `movimento_id`, `associazione_automatica = true`, `banca_verificata = true`, stato `associata`; e sul movimento `ricevuta_pagopa_id`, `ricevuta_filename`.

**3. «Associa in automatico»** (`auto-associa`, e passo `cbill_pagopa` del controllo giornaliero) [codice]

Per le ricevute senza `movimento_id`, con `identificativo_bolletta` e non duplicate (max 1.000): cerca come sopra; se trova scrive `movimento_id`, `movimento_data`, `movimento_importo`, `associazione_automatica`; poi `riconcilia_ricevuta_fiscale` (rata/piano/cartelle AdER con prove forti) e, se `matched`, `fiscal_payment_id`, `fiscal_target_id`, `fiscal_target_type`, `cartelle_collegate`. Restituisce `associazioni_trovate`, `non_trovate`, `errori`.

**4. Associazione manuale** (`/ricevute/associa-manuale`) [codice]: il codice (identificativo o IUV) deve comparire nel testo del movimento (spazi tolti, 409 altrimenti); gli importi devono coincidere al centesimo (409); il movimento non deve essere già associato a un'altra ricevuta (409). Poi scrive i campi `associazione_manuale = true` e rilancia la riconciliazione fiscale. **Nota**: la pagina nuova di questa versione non espone un bottone per questo (il testo dice «cliccando su una ricevuta non associata» ma nella pagina non c'è) [codice].

**5. Collegamento al verbale** (`_associate_receipt_to_verbale`) [codice]

Cerca verbali per IUV (campi `iuv`, `codice_avviso` = `3`+IUV, `payment_modules.code`) o per numero verbale. Compatibile se l'importo coincide con `importo`, `importo_ordinario`, oppure `importo_ridotto` (il ridotto vale solo se la data pagamento ≤ scadenza del termine PEC provato); targa uguale se presente; esclude verbali in quarantena o con origine `RICEVUTA_PAGOPA`. Un solo candidato compatibile → applica il pagamento al verbale (`applica_pagamento_a_verbale`) e scrive `verbale_id`, `stato_verbale = agganciata`. Più candidati → «ambiguo», nulla. Nessun verbale → la ricevuta resta **senza verbale** (alert `RICEVUTA_PAGOPA_SENZA_VERBALE`) e si aggancia da sola quando il verbale arriva (`aggancia_ricevute_in_attesa`); **il verbale non si crea mai da una ricevuta** (titolare 02/10/2026).

**6. Cartelle di pagamento** [codice]

- La cartella è un fatto autorevole: crea subito l'attesa «da pagare» (`CARTELLA_DA_PAGARE`, proprietario `fiscale`).
- La chiude solo una ricevuta con lo **stesso IUV** (o numero cartella esplicito) e importo al centesimo uguale al totale. Con lo stesso IUV e importo diverso → `DA_VERIFICARE`. Il codice avviso AdER di 18 cifre = cifra + IUV; si confrontano le due forme.
- Più pagamenti documentati si sommano; gli interessi di mora contano solo se espliciti nella quietanza (`totale = versato − mora`).
- **Scadenza**: 60 giorni dalla data di **notifica**, che non è nel PDF: la dice il titolare (`PUT /cartelle/{id}/notifica`). Se cade di sabato/domenica passa al lunedì (nota: le festività non sono nel calcolo, anche se il testo dice «salvo festività») [codice].
- Ogni riga di ruolo ha numero verbale e targa: il verbale si aggancia solo se è uno e la targa coincide; altrimenti si mostrano i candidati.
- Stati: `ATTESO` (Da pagare), `DA_VERIFICARE`, `SODDISFATTO` (Pagata), `SUPERATO`.

**7. Natura del pagamento** [codice]: la ricevuta non dice cosa si è pagato; lo dice il titolare con la tendina «Che cosa hai pagato…»: `tributo`, `rata_rateizzazione`, `onere_pratica`, `sanzione_interessi`, `altro`. Per `onere_pratica` e `sanzione_interessi` la ricevuta vale «associata per natura» (decisione 06/10/2026: diritti, oneri e sanzioni non hanno una riga propria in banca). Lo stato di banca (`movimento_id`) resta separato. La scelta precedente va in `storico_natura`.

**8. Altri collegamenti** [codice]: avvisi già acquisiti per IUV e quota ente (`associa_avvisi_a_ricevuta`); PayPal (`collega_ricevuta_a_paypal`); riconciliazione fiscale (`reconcile_fiscal_payment` e `reconcile_direct_collection_receipt`).

**9. Statistiche** (`/stats`) [codice]: movimenti con CBILL/PAGOPA/«AGENZIA DELLE ENTRATE … R» (conteggio e con ricevuta); ricevute caricate (non duplicate); ricevute associate = con `movimento_id` **oppure** natura tra quelle associate; totale = somma |importo| dei movimenti CBILL o «AGENZIA DELLE ENTRATE … R». Nota: «Da associare» = caricate − associate, calcolato nel frontend.

### Azioni dell'utente

| Controllo | Effetto |
|---|---|
| «Aggiorna» | Ricarica stats e ricevute (limite 1.000) |
| «Associa in automatico» | `POST /auto-associa`; avviso «Associati N ricevute» |
| Ricerca (codice CBILL o beneficiario) | Filtro locale |
| «Tutti / Associati / Da Associare» | Filtro: associata = `movimento_id` oppure `associata_per_natura` |
| Tendina natura | `PUT /ricevute/{id}/natura` |
| Occhio | Apre il PDF originale |
| «Vedi movimento» | Va al movimento in Riconciliazione banca |
| Link verbale/cartella/avviso | Apre l'originale |
| Data di notifica della cartella | Calcola la scadenza a 60 giorni |
| «Mostra altre» | +200 righe |

La sezione «Tipologie Pagamenti CBILL» (INPS, AdE, AdER, TARI, COSAP, altri tributi) è **solo testo informativo**, non fa niente [codice].

Stati mostrati nella cella: «Versamento documentato» (sempre), poi «Associata · natura» / «Associata» / «Banca da verificare» (ha verbale, cartelle o avvisi collegati ma non la banca) / «Da Associare».

### Stati e valori

- `stato`: `associata`, `non_associata`. `stato_verbale`: `agganciata`, `senza_verbale`.
- `document_kind`: RICEVUTA_CBILL, RICEVUTA_PAGOPA, RICEVUTA_MAV, RICEVUTA_RAV, RICEVUTA_BOLLETTINO_POSTALE.
- Cartelle: ATTESO, DA_VERIFICARE, SODDISFATTO, SUPERATO.

### Casi limite

- Un importo con commissione: l'operazione 781,60 e l'addebito 784,45 si provano entrambi.
- Una ricevuta può avere un solo movimento; un movimento una sola ricevuta.
- Fascicolo BNL con più pagine: «valido» solo se le pagine sono tante quante le ricevute lette.
- L'originale è conservato anche per le copie.

### Numeri reali [dati]

- `ricevute_pagopa`: 114 righe. Non duplicate ≈ 99. Per tipo: CBILL 51 (38 non associate senza movimento = 25.993,40 €; 6 associate con movimento = 1.220,19 €; 5 non associate con movimento trovato = 2.067,22 €; 2 associate senza movimento), PagoPA 30 (26 associate senza movimento = 5.645,86 €, 4 non associate), bollettino postale 11 (tutte associate con movimento, 3.609,47 €), MAV 5 (3 non associate = 10.046,36 €), altro 1. Duplicati: 16.
- **Nessuna ricevuta ha una `natura` scelta.**
- `cartelle_pagamento`: 27. SODDISFATTO 12, DA_VERIFICARE 10 (46.619,93 € solo AdE Napoli 3), SUPERATO 4, ATTESO 1.
- Esempi di ricevute: attestazione AdER 31/08/2026 5,99 €; Mooney 19/09/2026 5,88 € con commissione 1,50 €.

### Nel nuovo

**Parziale (solo lettura).** `pagopa_documenti` e le funzioni `pagopa_leggi`/`pagopa_mese` (migrazione `0401`) leggono le ricevute dal testo dei PDF; la vista `pagopa_pagamenti_elenco` alimenta la pagina; `0541` usa `pagopa_documenti` per spiegare movimenti e verbali.

Manca:

1. Collegamento **ricevuta ↔ movimento bancario** (per codice + importo + uscita, candidato unico) e il bottone «Associa in automatico».
2. **Associazione manuale** con le tre verifiche (codice nel movimento, importo, unicità).
3. Collegamento al **verbale** con importi ordinario/ridotto, termine PEC, targa, alert «senza verbale» e aggancio tardivo.
4. **Cartelle di pagamento** come attesa da pagare con chiusura per IUV + importo, data di notifica e scadenza a 60 giorni.
5. **Natura** del pagamento e «associata per natura».
6. Rilevazione di **duplicati** per IUV + data + importo.
7. Riconciliazione fiscale con rate e piani.
8. Le statistiche (movimenti PagoPA senza ricevuta, ricevute associate).

---

## 4. Regole banca

File: `frontend/src/pages/RegoleRiconoscimentoBanca.jsx` (356 righe); backend `app/routers/bank/regole_riconoscimento.py` (215 righe), `app/services/regole_riconoscimento_banca.py` (281 righe), `app/services/categorizzazione_movimenti.py` (609 righe), `app/routers/bank/estratto_conto.py`.

### Scopo

Il titolare «insegna» a chi appartiene un movimento anche quando il motore lo riconoscerebbe solo con una parola generica. La regola si memorizza e vince sempre sul riconoscimento generico [codice].

### Dati letti/scritti

- Raccolta `regole_riconoscimento_banca` (campi: `id`, `pattern`, `entita_tipo` fornitore|categoria, `entita_id`, `entita_nome`, `categoria`, `creata_il`, `creata_da`).
- Legge `/api/estratto-conto-movimenti/movimenti?limit=300` (ordinati per data decrescente), `/api/suppliers?limit=500&attivo=true`, `/api/regole-riconoscimento-banca`.
- Scrive la regola e, sul movimento di origine: `categoria`, `categoria_auto = true`, `categoria_auto_motivo`, `regola_riconoscimento_id`, e se fornitore `fornitore_id` e `fornitore`.
- Tutte le chiamate richiedono **utente amministratore**.

### Logica passo per passo

**A. Creare una regola** (`POST /da-movimento/{movimento_id}`) [codice]

1. Legge la causale (`descrizione_originale` o `descrizione`).
2. **Estrae il pattern** (`estrai_pattern_da_causale`): maiuscolo, spazi singoli; toglie con un separatore interno: riferimenti `RIF. xxxx`, date `gg/mm/aa(aa)`, importi `1.234,56`, codici lunghi (`[A-Z]*\d{4,}[A-Z0-9]*`), trattini; spezza nei frammenti stabili e tiene il **frammento più lungo**. Se è lungo meno di 4 caratteri usa l'intera causale normalizzata.
3. Se il pattern non esiste → 400.
4. **Validazione**: il pattern non deve essere «troppo generico»: deve contenere almeno una parola di ≥ 4 lettere che **non** sia nell'elenco generico. Elenco generico (`_PAROLE_GENERICHE_BANCARIE`): COMMISSIONE/I, SPESA/SPESE, BONIFICO/I, BANCA e derivati, ESTERO/I, NAZIONALE/I, DISPOSIZIONE/I, ADDEBITO/I, ACCREDITO/I, PAGAMENTO/I, OPERAZIONE/I, VALUTA, CONTO, CORRENTE, TRASFERIMENTO/I, SEPA, SDD, RID, FAVORE, ORDINANTE, BENEFICIARIO/I, TITOLO, CAUSALE, VARIE, DIVERSI, GENERICO/A, RIF, DEL, DELLA, DELLO, DEGLI, DELLE, PER, CON, SUL, SULLA. Altrimenti 400 con il motivo.
5. `entita_tipo` deve essere `fornitore` o `categoria`; per fornitore serve `entita_id`; serve almeno `entita_id` o `entita_nome`.
6. Categoria: se non indicata e il tipo è fornitore → «Fatture».
7. **Idempotenza**: la chiave logica = (pattern, tipo, `entita_id`, categoria; per le categorie libere anche `entita_nome`). L'`id` è uuid5 della chiave. L'upsert usa `$setOnInsert`: doppio clic o due schede non creano doppioni; la risposta ha `gia_esistente: true`.
8. **Applicazione immediata solo al movimento di origine**: esegue il motore con la sola regola appena creata e aggiorna quel movimento.

**B. Come si applica una regola** [codice]

- `trova_regola_per_descrizione`: il pattern è una **sottostringa** della descrizione normalizzata (maiuscolo, spazi singoli). Se combaciano più regole vince il **pattern più lungo**.
- La regola si controlla **prima** delle parole chiave generiche: vince sempre.
- Si applica: (a) all'**import** dell'estratto conto (`_categoria_import_con_fallback`, prefetch una sola volta; se il CSV ha già la categoria, quella non si tocca); (b) al **reimport**; (c) al **backfill** `POST /api/estratto-conto-movimenti/backfill-categorie?anno=&dry_run=` o `POST /ricategorizza-batch` (tutti gli anni, in background, avanzamento in `sistema_stato`, chiave `backfill_categorie_banca`).

**C. Applicazione retroattiva** [codice]

Il backfill agisce **solo sui movimenti senza categoria** (categoria assente/null/vuota) **e senza `fornitore_id`** (un fornitore già assegnato da P.IVA/IBAN è più certo di un pattern). Quindi una regola nuova **non riscrive mai** una categoria già presente. Ordine del backfill:

1. Motore stipendi (`associa_bonifici_stipendi`: nome completo + importo esatto + periodo + candidato unico); saltato in `dry_run`.
2. Per ogni movimento ancora senza categoria: categoria dal **collegamento già fatto** (`categoria_dal_collegamento`: con `socio_id` → «Finanziamento soci»; uscita con fattura e senza dipendente → «Fatture»; con dipendente e senza fattura → «Stipendi») o dalla **natura dell'entrata** (`categoria_entrata`: causale con `TORTA/TORTE` e non rimborso → «Acconti clienti»; con `RIMBORS`, `RESTITUZION` o `AMAZON` e non torta → «Rimborso»).
3. Altrimenti il motore a regole (regole imparate, poi parole chiave).
4. Se resta senza categoria: `assegna_fornitori_da_fatture` (fornitore dalla fattura).
5. Scrive in blocco per categoria con `categoria_auto = true` e il motivo. I movimenti ambigui o non riconosciuti restano senza categoria (il report ne dà campioni).

**D. Eliminare** (`DELETE /{id}`) [codice]: cancella la regola (`delete_one`). I movimenti già categorizzati restano come sono; la regola smette solo di valere per i prossimi. Nessuna modifica retroattiva.

**E. «Cosa potrebbe essere?»** (`GET /proposte/{movimento_id}`, sola lettura) [codice]: restituisce il riconoscimento del motore (con regole), per un addebito Nexi il periodo spese e se è riscontrato, e fino a 8 **candidati con lo stesso importo al centesimo** tra verbali (`importo_verificato`/`importo`/`totale`), cartelle (`totale`), fatture non pagate (`total_amount`). Sono solo candidati: nessun collegamento; il collegamento si fa in «Classifica e collega».

### TUTTE le regole fisse del motore (`categorizza_movimento_bancario`) [codice]

Il testo si porta in maiuscolo. Ogni parola chiave si cerca **a parola intera** (`\b…\b`) per evitare falsi (IREN in IRENE, ACEA in PANACEA). Non si usa mai l'importo. Se la descrizione è vuota: «descrizione assente».

**Priorità**: 1) regola imparata (pattern più lungo); 2) parole chiave. Se **due o più categorie** combaciano → `ambiguo`, categoria vuota. Unica eccezione: «Commissioni bancarie» + «Pagamento PayPal» → vince Commissioni (la parola commissione vince sul circuito citato).

| Categoria | Parole chiave / pattern |
|---|---|
| **F24** | `F24`, `F 24`, `MOD.F24`, `MOD F24`, `DELEGA F24`, `I24 AGENZIA ENTRATE`, `PAGAMENTO F24`, `VERSAMENTO F24`. Il codice tributo, se c'è, è solo dettaglio: erario `[2-6]\d{3}` presente in `F24_ERARIO_CODES`; INPS `DM\d{2}` in `F24_INPS_CODES` |
| **Commissioni bancarie** | `COMMISSIONI`, `COMMISSIONE`, `COMM.SU`, `COMM.SDD`, `COMM.BON`, `SPESE E COMM`, `SPESE BANCARIE`, `SPESE TENUTA CONTO`, `CANONE CONTO`, `CANONE MENSILE C/C`, `CANONE TRIMESTRALE C/C`, `IMPOSTA DI BOLLO`, `IMPOSTA BOLLO`, `IMP.BOLLO`, `I.BOLLO`, `BOLLO C/C`, `INTERESSI PASSIVI`, `INT.PASSIVI`, `INTERESSI DEBITORI`, `INT.DEB`, `COMPETENZE TRIMESTRALI`, `COMPETENZE BANCARIE`, `COMM. BON`, `COMM.FISSA`, `RILASCIO CARNET`, `IMP. BOLLO`, `CANONE CARTA`; più la descrizione uguale a `COMPETENZE` da sola. Mai «BOLLO» da solo |
| **Utenze** | `ENEL`, `ENI GAS`, `ENI SPA`, `A2A`, `EDISON`, `SORGENIA`, `HERA SPA`, `ACEA`, `IREN`, `TELECOM ITALIA`, `TIM`, `TIM SPA`, `VODAFONE`, `WINDTRE`, `WIND TRE`, `FASTWEB`, `ACQUEDOTTO` (e in Prima nota `UTENZ*` generico) |
| **Fatture** | `SALDO FATTURA`, `SALDO FT`, `PAGAM.FATT`, `PAGAMENTO FATTURA`, `PAGAMENTO FORNITORE`, `ADD. FATT`, `ADD.FATT`, `ASSICURAZ`, `POLIZZA`, `PREMIO ASSICURATIVO`, `CANONE LOCAZIONE`, `AFFITTO`, `LOCAZIONE UFFICIO`, `LOCAZIONE NEGOZIO`, `AMAZON PAYMENTS EUROPE` (SDD acquisti Amazon). Mai il solo «BONIFICO» |
| **Corrispettivi POS** | `INC.POS CARTE CREDIT`, `INCAS. TRAMITE P.O.S`, `INCAS.TRAMITE P.O.S`, `INCASSO TRAMITE POS`; oppure `NUMIA-<lettere> DEL gg/mm/aa`; oppure `REMUNERAZIONE DCC` (se non già coperto dalle precedenti) |
| **Assegni** | `PRELIEVO ASSEGNO`, `VOSTRO ASSEGNO`, `ADDEBITO ASSEGNO` |
| **Rateizzazioni AdE** | `CBILL AGENZIA DELLE ENTRATE` (rate di cartelle e avvisi col circuito CBILL; non F24) |
| **Tassa automobilistica** | `CBILL REGIONE CAMPANIA` |
| **Addebito carta di credito** | `SPESA CON CARTA DI CREDITO NEXI`, `ADDEBITO NEXI` (saldo mensile della carta: giroconto verso la carta, non un costo; da riscontrare con l'estratto Nexi) |
| **Versamento Banca** | causale con `CONTANT` e (`VERSAMENTO` o `VERS.? CONTANT`); non se contiene `STORNO` |
| **Prelevamento Banca** | contiene `PRELIEVO`/`PRELEV` e uno tra `BANCOMAT`, `CONTANT`, `SPORTELLO`, ` ATM` |
| **Pagamento PayPal** | parola `PAYPAL` |
| **Rata mutuo** | `MUTUO N. ddd(d)(d) / dd/dd/.. RATA` (regex `\bMUTUO\s+N\.?\s*\d{3,5}[\s/]+[\d/]{5,}\s+RATA\b`) |
| **Giroconto** | `GIROCONTO`, `MASTERCARD SUMUP`, `BON. DA CERALDI GROUP` |

Esclusione: uno **storno di versamento** (causale con `STORNO` e `CONTANT` e versamento) non produce nessuna categoria da versamento: resta da verificare.

Categorie da **collegamento** (non da causale): Finanziamento soci, Fatture, Stipendi (vedi C.2). Categorie da **entrata**: Acconti clienti, Rimborso.

Alla categoria si aggiunge un motivo leggibile: «parola chiave 'X'», «causale bancaria», «regola imparata: pattern 'P' → fornitore N», «abbinamento già fatto…».

Alla lettura per le tabelle (Prima nota) la categoria della banca si traduce con `mappa_categoria_ec`: prefissi `Fornitori`, `Servizi`, `Assicurazione` → Fatture; `Utenze` → Utenze; `Operazioni Finanziarie` → Commissioni bancarie; `Tasse` → F24; `Risorse Umane` → Stipendi; `Ricavi` → Rimborso; `Altre passività`, `Altre spese`, `Intercompany in entrata` → Altro; esatte: «Ricavi - Deposito contanti» → Versamento Banca, «Altre passività - Leasing» → Fatture, «Ricavi - Rimborsi diversi» → Rimborso [codice].

### Azioni dell'utente

- Spunta «Solo senza categoria» (di default attiva). Senza spunta mostra anche i movimenti con `categoria_auto`.
- Per ogni riga (max 60 righe, tra gli ultimi 300 movimenti): «Cosa potrebbe essere?», scelta di un **fornitore** (elenco attivi, max 500) **oppure** una **categoria libera** (le due scelte si escludono), «Salva regola per i prossimi». Blocca il secondo clic subito.
- Messaggi: «Regola già salvata: applicata a questo movimento, nessun doppione creato» oppure «Regola salvata: applicata a questo movimento e ai prossimi simili».
- «Elimina» (conferma): non cambia i movimenti già categorizzati.
- Riepilogo (collassato): regole salvate; movimenti recenti senza categoria.

### Stati e valori

`entita_tipo`: fornitore, categoria. Movimento: `categoria`, `categoria_auto`, `categoria_auto_motivo`, `categoria_auto_at`, `regola_riconoscimento_id`, `categoria_codice_tributo`.

### Casi limite

1. «Il pattern è troppo generico» (400) se restano solo parole bancarie comuni.
2. Pattern = frammento stabile più lungo: due movimenti dello stesso fornitore con codici diversi → stesso pattern.
3. Un pattern corto può catturare altri movimenti (non c'è confine di parola nella regola imparata, a differenza delle parole fisse).
4. La pagina guarda solo gli ultimi 300 movimenti e ne mostra 60.
5. Solo admin.
6. Il backfill non tocca i movimenti già categorizzati dal CSV bancario.

### Numeri reali [dati]

- **Regole imparate salvate: 0.** La raccolta `regole_riconoscimento_banca` non esiste nel database; nessun movimento ha `regola_riconoscimento_id`.
- Movimenti con `categoria_auto = true`: la maggior parte per parola chiave: Corrispettivi POS «causale bancaria» 2.303; Commissioni (`SPESE E COMM` 1.102, `COMM.SDD` 607, `COMMISSIONI` 146, `COMM.BON` 139, `RILASCIO CARNET` 43, `IMP.BOLLO` 31, `COMM.FISSA` 28, `COMMISSIONE` 29); Stipendi per abbinamento 628; Versamento Banca 613; Assegni `VOSTRO ASSEGNO` 468; Giroconto 252; PayPal 175+77; F24 161; Fornitori - Generico (da `VOSTRO ASSEGNO`) 143; Rata mutuo 133; Utenze `ENEL` 67, `FASTWEB` 36; Rateizzazioni AdE 35; Addebito carta Nexi 53; Fatture 72+60.
- 2026 per categoria: Corrispettivi POS 740, Commissioni bancarie 345, Stipendi 131, Fatture 105, Assegni 88, **senza categoria 82**.
- Esempi di causali che le regole imparate dovrebbero chiudere [dati]: «SDD CORE … AMERICAN EXPRESS PAYMENTS EUSL» (centinaia di € in totale su molte righe piccole), «COMPETENZE SALDO FINALE A VOSTRO DEBITO», bonifici a fornitori citati per nome.

### Nel nuovo

**Parziale.** Esistono la tabella `banca_regole` (pattern, categoria, nota, `creata_il`, `annullata_il`) e le funzioni `banca_regola_anteprima`, `banca_regola_salva`, `banca_regola_annulla` (migrazione `0377`) e la vista `banca_movimenti_spiegati` (aggiornata da `0577`). Pagina: `#/s3/regole-banca` con «Regole fisse con conteggio», «Le tue regole», «Insegna» con anteprima obbligatoria e «Annulla» (la regola resta con la data). Il nuovo è **migliore** in: anteprima obbligatoria dei movimenti che la regola spiegherebbe; annullo senza cancellare; regola con effetto su tutti i movimenti (la vista è calcolata, non copia dati).

Manca:

1. **Rifiuto dei pattern troppo generici** (elenco `_PAROLE_GENERICHE_BANCARIE`): il nuovo accetta qualunque testo di 3-120 caratteri.
2. Nel nuovo il pattern è una **espressione regolare** (`~*`); nel vecchio una sottostringa. Rischio: un testo come `A.` o `(` crea falsi o errori; il nuovo controlla solo la sintassi.
3. **Estrazione automatica** del pattern dalla causale (togliere RIF, date, importi, codici lunghi) con scelta del frammento più lungo.
4. **Regola per fornitore** (`entita_tipo = fornitore`, con `fornitore_id` scritto sul movimento) e categoria predefinita «Fatture»; il nuovo ha solo categoria.
5. Più regole che combaciano: vince il pattern più lungo (nel nuovo [non verificato] va controllato).
6. Le **15 regole fisse** con parola intera e il blocco «due categorie = ambiguo»; versamento contanti (con esclusione dello storno), prelievo, giroconto, rata mutuo, assegni, rate AdE, tassa auto, utenze, incasso fattura emessa, addebito carta (vedi audit, riga «Etichetta Riconosciuto»).
7. Il **backfill** che scrive `categoria` sul movimento e rispetta fornitore già assegnato e collegamenti; la categoria dal collegamento (soci, fattura, dipendente) e dall'entrata (rimborso, acconto cliente).
8. «Cosa potrebbe essere?» con candidati per importo uguale al centesimo e addebito Nexi.

---

## 5. Distinta bonifici

File: `frontend/src/pages/DistintaBonifici.jsx` (226 righe); backend `app/routers/distinta_bonifici.py`, `app/services/distinta_bonifici.py` (277 righe).

### Scopo

Scegliere le fatture fornitore aperte e scaricare un file SEPA `pain.001.001.03` da caricare nell'home banking. **Il gestionale non paga**: nessuna fattura cambia stato; la prova del pagamento resta l'addebito sull'estratto conto, che i motori di riconciliazione trovano dai numeri di fattura in causale [codice].

Decisione del titolare 21/11/2026: la distinta SEPA **non serve** e non si costruisce nel nuovo (audit 2.12). Si documenta per completezza.

### Dati letti/scritti

- Legge `invoices` (attive, non pagate, residuo > 0), `fornitori` (IBAN). **Non scrive niente nel database.** IBAN ordinante e nome si ricordano solo nel browser (`localStorage`: `distinta.iban_ordinante`, `distinta.nome_ordinante`).
- Endpoint: `GET /api/distinta-bonifici/candidate`, `POST /anteprima`, `POST /xml`.

### Logica passo per passo

1. **Candidate**: fatture con filtro «attiva» e «non pagata» (`FILTRO_NON_PAGATE`). Scarta note di credito, annullate, pagate, residuo ≤ 0. Ordinate per data e numero decrescenti.
2. **Residuo da pagare**: `importo_residuo` se presente; altrimenti `totale_pagabile_al_fornitore` (ritenuta esclusa) − `importo_pagato`; mai negativo; arrotondamento al centesimo (`ROUND_HALF_UP`).
3. **IBAN** (`risolvi_iban`), nell'ordine: (a) anagrafica fornitore per P.IVA (con e senza prefisso IT); (b) XML della fattura (`pagamento.iban`, poi le rate `pagamento_rate[].iban`); (c) solo se manca, un'altra fattura dello stesso fornitore (la più recente). Si prende il primo trovato. Controllo **MOD 97** (cifra di controllo): se sbagliato, il fornitore è scartato con `iban_non_valido:{fonte}` e **non si corregge né si cerca oltre**. Cache per P.IVA.
4. **Anteprima** (`componi_bonifici`): per ogni fattura scelta scarta con motivo: `fattura_non_trovata`, `fattura_non_attiva`, `nota_di_credito`, `gia_pagata_o_annullata`, `residuo_zero`, `iban_mancante`, `iban_non_valido:…`. Raggruppa in **un bonifico per fornitore** (chiave P.IVA o IBAN); importo = somma dei residui; fatture ordinate per data e numero.
5. **Causale**: «Saldo fattura N» (una) o «Saldo fatture N1, N2…»; testo SEPA (niente accenti né simboli, `&` → `e`, spazi singoli); max 140 caratteri; se non entra scrive «Saldo fatture N1, N2 e altre K».
6. **File XML** (`xml_pain001`): controlla IBAN ordinante (MOD 97), nome obbligatorio (max 70), data esecuzione `AAAA-MM-GG`, almeno un bonifico. Un solo lotto `PmtInf` (`PmtMtd TRF`, `SvcLvl SEPA`, `ChrgBr SLEV`), `MsgId = DIST + data e ora`, `EndToEndId = MsgId-n`, `CtrlSum`, `NbOfTxs`; banca ordinante `NOTPROVIDED`. Nome file `distinta_bonifici_{data}.xml`. Header `X-Bonifici`, `X-Scartate`.

### Azioni dell'utente

- «Rileggi»; cerca per fornitore, numero, P.IVA; spunta di una fattura (disabilitata se senza IBAN) → anteprima automatica con totale e numero bonifici; campi IBAN ordinante (maiuscolo), nome ordinante, data esecuzione (predefinita: domani); «Scarica il file per la banca» (disabilitato senza bonifici); «Mostra altre» (+200).
- Etichette fonte IBAN: Anagrafica, XML fattura, Fattura precedente. Motivi scarto mostrati in rosso.
- Pastiglie: fatture aperte, senza IBAN, totale in distinta.

### Stati e valori

Nessuno stato scritto. Motivi di scarto come sopra.

### Casi limite

- Fatture di forniti con IBAN sbagliato: bloccate, da correggere in anagrafica.
- Il fornitore con più fatture produce **un solo bonifico**.
- La data di esecuzione non è validata contro i giorni lavorativi.

### Numeri reali [dati]

- `invoices`: 2.748; `stato_pagamento` aperto (`da_pagare` o `parziale`): 1.514; tutte con un IBAN leggibile nell'XML [non verificato: la query non distingue stringa vuota].
- `fornitori`: 264.

### Nel nuovo

**Mancante di proposito.** Decisione del titolare 21/11/2026: non serve. La voce «Distinta bonifici» del menu del nuovo rimanda a `bonifici` (pannello letto dai PDF della banca) e un testo spiega che la distinta per la banca non si crea; per pagare le fatture si apre «Da pagare». Non c'è un file SEPA.

---

## 6. Pagamenti confermati dal titolare

File: `frontend/src/pages/PagamentiConfermati.jsx` (177 righe); backend `app/routers/invoices/pagamenti_confermati.py` (70 righe), `app/services/pagamenti_confermati_titolare.py` (1.397 righe), `app/services/pagamenti_dichiarati_titolare.py` (1.087 righe).

### Che cosa significa «confermato dal titolare»

Il titolare ha detto in chat (dichiarazione del 10/11/2026), fattura per fattura, **come e quando ha pagato**. L'assistente prepara un elenco JSON già abbinato agli id delle fatture. La pagina non legge Excel: riceve solo il JSON. La dichiarazione del titolare **è** l'approvazione esplicita del metodo di pagamento (per esempio per `conferma_fattura_provvisoria` con `approva_metodo_fattura = true`) [codice].

Formato del file [codice]: `{ origine, righe: [ { fattura_id, numero, fornitore, stato (Pagata|Parziale|Da pagare), metodo, metodo_testo, data_pagamento, importo_pagato, riferimenti: { movimento_id, assegno_numero } } ] }`. Origine predefinita «dichiarazione del titolare 10/11/2026» (8-120 caratteri). Metodo normalizzato: contanti (`contanti`, `cassa`, `contante`), assegno (contiene «assegn»), sdd (`sdd`, `rid`, `addebito diretto`), carta (contiene «carta»), bonifico (`bonifico`, `banca`).

### Dove si salva

[codice]

- Registro: raccolta `pagamenti_confermati_titolare`, una voce per fattura e origine (`chiave = sha256(fattura_id|origine)[:32]`), con istantanea «prima», stato, fase, lotto, azione, impronte, modifiche, relazioni prodotte, storico.
- Contesto dei movimenti citati nel file: `pagamenti_confermati_titolare_contesti`.
- Sulla fattura: `pagamento_confermato_titolare` {origine, chiave, lotto_id, at, metodo, data_pagamento}, `origine_pagamento`, e per i bonifici senza movimento `pagamento_dichiarato_titolare`, `in_attesa_riscontro_banca`, `metodo_pagamento_dichiarato`, `data_pagamento_fonte = dichiarata`.
- Sulle righe di Prima nota create: `origine_pagamento`, `dichiarazione_titolare = true`, `pagamento_confermato_chiave`; le righe dichiarate senza movimento portano `dichiarato_titolare = true`, `motivo_provvisorio = dichiarata_dal_titolare_in_attesa_estratto_conto`.

### Logica passo per passo

**Anteprima** (`classifica`, solo lettura, admin) [codice]

Per ogni riga, nell'ordine:

1. Fattura assente o archiviata → **E**.
2. La stessa fattura in più righe del file → **E** (abbinamento non univoco).
3. Voce già `applicata` con quella chiave → **B**, azione `gia_applicata`.
4. Voce da recuperare (`in_corso`, `errore_da_ripristinare`, `annullo_in_corso`) → **A** con azione `da_confermare` («prima annullalo dal registro»).
5. Nota di credito → **B** (se il file non la dà come pagata o è già pagata/stornata) altrimenti **D**; nessuna scrittura.
6. Stato file «Da pagare»: se la fattura nel gestionale non è aperta o è pagata → **D**; altrimenti **B** («aperta in entrambi»).
7. Stato diverso da Pagata/Parziale → **E**.
8. Fattura **non aperta** (cioè già pagata con una prova contabile): se il metodo-famiglia del file (contanti/banca) è diverso da quello del gestionale, o la data è diversa e non c'è prova bancaria → **C** («si segnala, non si tocca»; un collegamento bancario provato vince sulla dichiarazione); altrimenti **B**.
9. Fattura **aperta** → **A**, con questi controlli (se falliscono l'azione è `da_confermare`):
   - residuo ≤ 0 → **B**;
   - fattura o fornitore esclusi da Cassa/Banca o cessati;
   - contanti con più rate XML;
   - contanti senza data documento (la data non si inventa);
   - contanti con acconto già confermato.

   Poi per metodo:
   - **Contanti** pagata → azione `cassa`: uscita di Cassa dell'intero residuo (`conferma_fattura_provvisoria`). Contanti **Parziale** → `cassa_parziale` con `importo_pagato` (> 0 e ≤ residuo): `registra_pagamento_fattura` in cassa, aggiorna la fattura (stato `parziale`/`pagata`, importi, residuo), riduce la partita aperta; se salda lancia l'evento `FATTURA_PAGATA` (partita, avvisi, ritenuta/1040).
   - **Banca** (bonifico, SDD, carta, assegno) **Parziale** → non applicabile (nessun writer per una quota bancaria senza movimento).
   - **Banca** pagata: se il `movimento_id` è una **prova certa** → `collega_movimento` (`conferma_fattura_provvisoria` in banca con quel movimento) oppure, per assegno, `collega_assegno` (`collega_assegno_riconciliato_a_fatture`, livello `DICHIARAZIONE_TITOLARE`). Il movimento è «certo» se: indicato, non citato da più righe del file, presente nell'estratto, non già attribuito a un altro debito, ufficiale (non provvisorio), è un'uscita, e **importo uguale al residuo al centesimo**.
   - Movimento già attribuito altrove → `da_confermare`. Movimento citato da più righe → `da_confermare`.
   - Senza movimento certo → `dichiara_banca`: la fattura risulta **pagata per dichiarazione, «in attesa di riscontro banca»**, con una riga in Prima nota Banca marcata `dichiarato_titolare` e il conto di tesoreria dal metodo (BPM per banca/assegno; carta SumUp → conto Mastercard 19.01.05; PayPal e carta Nexi senza conto).
   - Metodo non indicato → `da_confermare`.

**Applica** (`applica`) [codice]

- Solo gruppo **A** con azione diversa da `da_confermare`/`nessuna`; massimo 200 righe per lotto (la pagina manda 100); un solo lotto alla volta (lock, altrimenti 409).
- Il contesto dell'intero file (quante righe citano ogni movimento) viaggia con ogni lotto.
- Per ogni fattura, sotto il **blocco di pagamento** (claim): 1) ricontrolla che sia ancora aperta con lo stesso residuo e acconto; 2) salva l'**istantanea** di fattura, righe Prima nota, movimento, assegno, partite, avvisi, rate, proposte assegno, relazioni; 3) scrive col writer; 4) annota fattura e righe nuove; 5) calcola l'impronta e le modifiche; stato `applicata`.
- Se qualcosa fallisce: **compensazione automatica** (riporta ai valori dell'istantanea, archivia le righe nuove); se fallisce anche questa: `errore_da_ripristinare`.
- Per i contanti archivia le attese bancarie (righe provvisorie, dichiarate o «in attesa») della stessa fattura; la data della riga di Cassa viene portata alla data dichiarata dal titolare.

**Annulla** (`annulla`, per lotto o fatture) [codice]: dal più recente al più vecchio; rifiuta (409) se dopo l'applicazione la fattura è cambiata (per esempio confermata con la banca vera): «confermata dopo con la banca o modificata dopo l'applicazione: annulla da Riconciliazione». Altrimenti ripristina i soli campi toccati, **archivia** (mai cancella) le righe nuove, revoca le relazioni prodotte, ricalcola la ritenuta. Riprendibile se interrotto. **Registro** (`GET /registro`): riepilogo per lotto e ultime 200 voci.

### Come pesa sulle altre pagine

[codice]

1. Una fattura `pagamento_dichiarato_titolare = true` e `in_attesa_riscontro_banca = true` conta come **pagata** per l'utente (`stato_pagamento` = `pagata`, nessun conflitto con residuo), ma per i motori bancari resta **da riscontrare**: `FILTRO_DA_RISCONTRARE` = non pagate **oppure** in attesa riscontro. Perciò il bonifico, la carta Nexi, PayPal o l'assegno che arriva dopo la **sostituisce**: la riga con prova assorbe quella dichiarata (`assorbi_righe_dichiarate`), mai due uscite; `in_attesa_riscontro_banca` torna `false`, `stato_finanziario = riconciliato`, la data diventa quella dell'addebito.
2. `FILTRO_NON_PAGATE` (usato da Distinta bonifici, Proposte «cosa potrebbe essere», elenchi «Da pagare», scadenziario) **esclude** le fatture dichiarate: spariscono dall'aperto.
3. La Cassa si riduce: la pagina mostra in anteprima «Uscite di cassa nuove: N per X €».
4. Per la ritenuta: `ricalcola_ritenute_fatture` usa la data dichiarata per fissare il periodo del modello 1040.
5. Il metodo dichiarato (`metodo_pagamento_dichiarato`) alimenta il metodo del fornitore (`metodo_fornitore_dal`: uno solo → quello; più d'uno → `misto`, cioè le fatture future vanno in provvisoria e decide il titolare).
6. La riga con `dichiarazione_titolare` e `origine_pagamento` identifica l'origine nei registri.
7. Un collegamento bancario provato **vince** sempre sulla dichiarazione (gruppo C).
8. `ritira_esiti_orfani`: un esito definitivo vale finché esiste la sua prova (fattura e riga di Prima nota); se sparisce lo ritira con storico.

### Azioni dell'utente

- Carica il file JSON → anteprima automatica.
- Pulsanti dei gruppi A-E: «A · Da spostare a pagata», «B · Già a posto», «C · Pagata in modo diverso (non si tocca)», «D · Da pagare per te, pagata nel gestionale», «E · Non trovata o non univoca». La tabella mostra: numero, fornitore, metodo, data, azione, prima, dopo, motivo (max 300 righe).
- Riquadri «Da spostare per metodo» (`metodo da_applicare/fatture`) e «Uscite di cassa nuove».
- «Applica (N fatture)»: a lotti di 100, poi ripete l'anteprima; mostra «Fatte x/y», conteggi, errori, id dei lotti «annullabili dal registro».
- **L'annullo e il registro non hanno una schermata**: si usano direttamente via API [codice: la pagina non li chiama].

### Stati e valori

- Gruppi A, B, C, D, E.
- Azioni: `cassa`, `cassa_parziale`, `collega_movimento`, `collega_assegno`, `dichiara_banca`, `da_confermare`, `gia_applicata`, `segnala`, `nessuna`.
- Voce del registro: `in_corso`, `applicata`, `errore`, `errore_da_ripristinare`, `annullo_in_corso`, `annullata`. Fasi: `istantanea`, `scrittura`, `scritta`, `errore`.

### Casi limite

1. Stesso movimento che paga più fatture: non è prova (collegamento multiplo da confermare).
2. Fattura con ritenuta: residuo = totale pagabile al fornitore (ritenuta esclusa).
3. Acconto già confermato + nuova dichiarazione piena: bloccata.
4. Movimento provvisorio (estratto non ufficiale): in attesa dell'estratto ufficiale.
5. Idempotente: il secondo giro non scrive niente.
6. Il tentativo interrotto blocca la stessa chiave finché non è annullato.

### Numeri reali [dati]

- Raccolte `pagamenti_confermati_titolare` e `pagamenti_confermati_titolare_contesti`: **non esistono**. Nessuna fattura ha `pagamento_confermato_titolare`, `pagamento_dichiarato_titolare`, `in_attesa_riscontro_banca` o `origine_pagamento`. **La funzione non è mai stata applicata** nel vecchio database.
- `invoices`: 2.748; `stato_pagamento = pagata` 819; aperte 1.514.
- Una funzione affine è in uso: `fatture_report_ae` (2.677 righe), il report «Fatture ricevute» con il metodo dichiarato dal titolare: `sospesa` 469, `Bonifico` 162, `SDD/RID` 100, `cassa` 60, `PayPal` 14, `Carta` 6, `bonifico` 6, `banca` 1, `misto` 1 [dati]. Sono i dati che il servizio `pagamenti_dichiarati_titolare.py` trasforma in Prima nota.

### Nel nuovo

**Mancante.** Nel nuovo non c'è nessuna funzione né pagina per registrare, classificare o annullare pagamenti dichiarati (audit 2.14). Esistono solo `pagamento_stipendio_conferma` e `ordine_pagamento`, per gli stipendi. Va costruito con la logica sopra: i gruppi A-E; il «movimento certo» (importo al centesimo, uscita, ufficiale, non attribuito altrove, non condiviso); la dichiarazione «in attesa di riscontro banca» assorbita dal bonifico vero; l'istantanea, la compensazione e l'annullo che archivia; l'idempotenza per fattura e origine.

---

## 7. Dove l'audit del nuovo (`docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md`) è sbagliato o incompleto

Controllo fatto sul codice del vecchio. Le righe dell'audit sono giuste nel descrivere le funzioni di alto livello; mancano i dettagli seguenti.

1. **Coerenza POS (audit 2.22 e righe 513-514)**: dice che il confronto «esiste solo nella pagina Coerenza POS», come se fosse completo. Il nuovo copre **solo la fase 1** e con un errore: il giorno chiuso col giorno dopo non somma il POS del giorno prima (vedi sez. 1, «Nel nuovo» punto 1). Mancano fase 2, SumUp payout, crediti da XML, settimane, mesi con stati, inserimento, audit.
2. **Pagamenti confermati (2.14)**: giusto che il nuovo non ce l'ha; incompleto il vecchio: nel database vecchio la funzione **non è mai stata applicata** (0 voci nel registro, 0 fatture con `pagamento_confermato_titolare`). Quindi il vecchio non offre dati da migrare; offre solo la logica. L'annullo e il registro non hanno schermata nel vecchio.
3. **Regole banca (2.5, 2.25)**: l'audit cita il rifiuto delle regole generiche; non cita: l'estrazione automatica del pattern; la regola per **fornitore** con categoria «Fatture»; l'applicazione **solo ai movimenti senza categoria** nel backfill (non riscrive); la precedenza «regola imparata > parole fisse»; l'esclusione dal backfill dei movimenti con `fornitore_id`. Nel nuovo il pattern è una **regex**: l'audit non lo segnala.
4. **Movimenti banca (2.2-2.4)**: manca la versione ottimistica (`expected_version`, 409), lo storico delle versioni, la revoca della relazione precedente, il calcolo «Incasso fattura emessa» con l'esito canonico dell'abbinamento.
5. **PagoPA (2.17, 2.26)**: l'audit dice che il vecchio «cerca i movimenti» con IUV + importo; manca: il solo candidato **uscita**; il confronto «importo operazione e poi addebito totale»; l'aggancio al **verbale** (ordinario/ridotto/termine PEC) e l'alert «senza verbale»; le **cartelle** (scadenza a 60 giorni dalla notifica, solo da una ricevuta con stesso IUV e importo; le due forme IUV 17 / codice avviso 18); la **natura** e il suo effetto «associata»; la deduplica; il fascicolo BNL multi-pagina. Non indica che nel vecchio **nessuna ricevuta ha natura** e che **38 CBILL (25.993,40 €) sono senza movimento**.
6. **Distinta bonifici (2.12)**: corretto che è esclusa. Resta utile il suo valore di **conferma incrociata**: la causale scritta «Saldo fatture N1, N2» è ciò che i motori di riconciliazione ritrovano. Nel nuovo, se mai si vorrà, la causale deve restare con i numeri interi.
7. **Dati**: l'audit descrive il vecchio «0 regole imparate» (giusto). Per i POS conviene aggiungere che nel vecchio **tutte le chiusure Numia 2026 arrivano dall'export storico (`excel`) e finiscono al 04/09/2026**, mentre SumUp arriva dall'API fino a oggi: quindi per settembre-novembre la fase 2 Numia del vecchio lavora sul ripiego «dall'accredito» ([dati]; la ricostruzione automatica delle 07:00 riempie dopo 7 giorni).

Cosa **non** ho verificato: pagina live (serve login); l'esecuzione reale dei motori sui dati (calcoli SQL grezzi, non gli endpoint); i campi IBAN delle anagrafiche fornitori; che il lavoro delle 07:00 sia davvero attivo oggi in produzione; i fogli di stile dei componenti `ds`.
