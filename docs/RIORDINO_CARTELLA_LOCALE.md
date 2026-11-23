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
- Cartelle nuove da registrare in `cartelle_drive` quando avranno l'id di Drive: `00 DA LEGGERE/Scansioni senza testo`, `90 Da classificare/Fogli e documenti`, `90 Da classificare/Pagine web salvate`, `Lavoro sul gestionale/Programmi`, `Lavoro sul gestionale/Codice vecchio/File sparsi`.
