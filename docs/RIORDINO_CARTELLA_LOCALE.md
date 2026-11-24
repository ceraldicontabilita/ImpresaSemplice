# Riordino della cartella del PC «Nuova cartella» (22/11/2026)

Stato: **in uso**. Richiesta del titolare: censire i file della cartella del PC (`C:\Users\ceral\Downloads\Nuova cartella`, sincronizzata con Google Drive), spostare i doppioni **per contenuto** (mai per nome) e classificare ogni file per tipologia secondo l'albero del gestionale, perché il gestionale sappia in quale cartella trova quali file. Il titolare ha approvato il piano («Sì, sposta tutto»).

## Risultato
- File censiti: **194.420** (48 GB). Contenuti diversi: **53.953**.
- Copie identiche (stessa impronta sha256): **137.035** in `99 Copie da eliminare/Copie identiche/<percorso di prima>`. Non cancellate: le cancella solo il titolare.
- Spostamenti eseguiti: **162.676**, 0 errori. 13 file erano spariti dalla cartella prima dello spostamento (cartella «Copie identiche (1)», tolti dalla sincronizzazione di Drive): per i 9 che erano originali è stata rimessa al loro posto una copia identica.
- Controllo finale: 191.904 percorsi presenti; mancano solo 1.999 `desktop.ini` (file di Windows, non toccati).
- **Da leggere**: 5.897 file non letti (foto, video, file senza testo) restano dove erano (`da_leggere.tsv`).
- Restano le cartelle vecchie (per esempio `01_F24_QUIETANZE`, `SSD`, `Ceraldi Group`) con dentro solo file «da leggere» o `desktop.ini`; non sono state cancellate (serve il permesso di cancellare).

## Come è stata decisa la cartella (solo dal contenuto)
1. **Impronta uguale a un documento del gestionale** (`documenti.sha256`): cartella di `censimento_contenuto` (31.709 contenuti). Scansioni senza testo → `00 DA LEGGERE/Scansioni senza testo`; «Duplicato scartato» → `99 Copie da eliminare/Stesso documento, file diverso`.
2. **File sconosciuti con testo** (PDF, email, .p7m): estratti conto (conto dal testo: BPM 5462/5627, BNL 2380/3192), cedolini e libro unico, F24 (quietanza o modello), 770, bonifici, fatture PDF, bollette, cartelle, verbali; poi `classifica_testo` + `cartella_di_categoria`. Senza «Ceraldi Group» ma intestato a Vincenzo, Valerio o Michele Ceraldi → `95 File personali/<nome>`.
3. **Fatture XML** (anche dentro .p7m): emesse se il cedente è P.IVA 04523831214, estere se il cedente non è IT, altrimenti ricevute; anno dalla data del documento. Corrispettivi XML → `02 Corrispettivi/<anno>`; ricevute SdI e metadati → `99 Copie da eliminare/File metadato`.
4. **Word, Excel, testi, pagine web**: letti ma senza regole sicure → `90 Da classificare/Fogli e documenti` o `Pagine web salvate` (tranne gli elenchi DM10).
5. **Progetti software** (cartelle con `package.json`, `.git`, `render.yaml`…) e file di programma → `Lavoro sul gestionale/Codice vecchio/<percorso>`; archivi compressi → `Archivi zip`; installatori → `Programmi`.
6. `desktop.ini` e collegamenti Google (.gsheet, .gdoc) non toccati.
7. Il file che resta è quello già nella cartella giusta, poi quello in una cartella ufficiale, poi il percorso più corto. Nomi uguali nella stessa cartella: si aggiunge `[prime 6 lettere dell'impronta]`.

## Riclassificazione del 23/11/2026 (titolare: «rileggi tutta la classificazione»)
Errore trovato dal titolare: un estratto del conto personale Banco BPM 5459 era finito in `03 Banca e pagamenti/Estratti conto`. Causa: per i file letti dal testo si decideva il tipo ma non **di chi è** né **quale conto**; e un nome di persona nel testo bastava per dire «personale» (90 estratti della società erano finiti tra i file personali).
Regole nuove (`docs/strumenti/riordino_locale/ricl.py`):
- titolare provato solo da **conto** (IBAN, «Del conto 01788/…», riga INDEX, riferimento BNL, «sul conto corrente n.»), **codice fiscale del contribuente** (F24) o blocco **«Intestato a / Intestatario / Azienda»**; un nome in testa da solo = «probabile»: non si sposta (salvo dentro la cartella della stessa persona);
- conti: BPM 5462 e 5627, BNL 2380 e 3192 = società; **BPM 5459 = Ceraldi Vincenzo**; persone da `f24_intestatari_personali`;
- file personali con le stesse cartelle della società: `95 File personali/<persona>/03 Banca e pagamenti/Estratti conto/Banco BPM 5459`, `…/04 Tributi e contributi/F24/…`;
- cedolini sempre in `05 Personale`; estratti delle carte in `03 Banca e pagamenti/Carte di credito`.
Esito: 2.804 file riletti, 1.831 già giusti, **494 spostati** (con il sì del titolare), **479 incerti** rimasti dove erano. Elenchi in `censimento_locale/riclassifica/` (RESOCONTO.md, da_spostare.csv, incerti.csv) e sul PC in `_INDICE_CENSIMENTO/riclassifica_23-11-2026.tsv` (per tornare indietro).
`00 DA LEGGERE` (allegati della posta arrivati dopo il censimento): 1.043 spostati dal contenuto (`dl_classifica.py`): 600 firme delle buste PEC (`smime.p7s`) e 223 dati di certificazione (`daticert.xml`) in `07 Società/PEC e comunicazioni/Buste PEC (firme e certificazioni)`, 215 email in `07 Società/PEC e comunicazioni`, il resto nella sua cartella; 203 restano (immagini, documenti senza tipo letto).

## Dove sta l'indice
Nella cartella stessa, `_INDICE_CENSIMENTO/`:
- `INDICE_CARTELLE.md` e `cartelle.tsv`: ogni cartella con numero di file e tipologie;
- `indice_file.tsv`: un file per contenuto (impronta, percorso, tipologia, fonte, copie, percorso di prima);
- `copie_identiche.tsv`, `da_leggere.tsv`, `piano.tsv` (per tornare indietro: da `percorso_nuovo` a `percorso_attuale`);
- `lavoro/`: file di lavoro (impronte, testi letti, mappa del gestionale). Si possono cestinare quando il titolare lo dice.
Fonte registrata in `fonti_dati` (chiave `cartella_locale_riordinata`, migrazione `0631`). Copia dell'indice anche nei file del progetto (`censimento_locale/indice/`).

## Da fare
- Leggere come immagine (OCR) i 5.897 file «da leggere» e i 1.666 PDF in `00 DA LEGGERE/Scansioni senza testo`.
- [FATTO 23/11/2026, sì del titolare] tolte 9.102 cartelle rimaste completamente vuote (solo `rmdir`, che non toglie mai file); 781 restano perché contengono ancora file da leggere o `desktop.ini`. In radice 120 voci invece di 305.
- [FATTO 23/11/2026] secondo giro sulle cartelle senza dati (es. `Ceraldi Group/BILANCI/mastrini 2016`, già vuote prima del riordino o con dentro solo sottocartelle vuote e file di Windows): tolte altre 1.192 cartelle e 41 file di sistema (35 `desktop.ini`, 6 `.DS_Store`); nessun file con dati toccato; restano vuote solo le cartelle ufficiali di `cartelle_drive`. In radice 81 voci. Script: `scr/vuote3.py` sul PC (a giri da 90 s, ripartibile; salta `99 Copie da eliminare`).
- [FATTO 23/11/2026] `00 DA LEGGERE` è la cartella dove la lettura della posta (`posta-parole`) salva gli allegati: dopo il censimento ne sono arrivati 1.718; 479 erano uguali per impronta a file già nella cartella (es. buste paga luglio 2022 dello studio Panarella, già in `05 Personale/Prospetti paghe`) e sono stati spostati in `99 Copie da eliminare/Copie identiche/00 DA LEGGERE/` (scritti in `copie_identiche.tsv`). Restano 1.239 contenuti nuovi, da leggere dal gestionale. Causa: `posta-parole` confrontava l'impronta solo con gli altri allegati, non con `documenti.sha256`; corretto il 23/11/2026 (versione 5): se il contenuto è già nel gestionale con una posizione su Drive non lo riscarica.
- Cartelle nuove da registrare in `cartelle_drive` quando avranno l'id di Drive: `00 DA LEGGERE/Scansioni senza testo`, `90 Da classificare/Fogli e documenti`, `90 Da classificare/Pagine web salvate`, `Lavoro sul gestionale/Programmi`, `Lavoro sul gestionale/Codice vecchio/File sparsi`.
