# Verifiche da fare prima del riordino del Drive (storico, 13/11/2026)

**Storico:** il riordino è stato eseguito (vedi `REGISTRO_RIORDINO.md`); questa lista resta per memoria.

Lista per la chat che esegue il riordino. Tutto in sola lettura finché non è chiuso il punto 1 e il punto 2. Nessuno spostamento, rinomina o cancellazione senza il sì del titolare.

Stato di partenza: 13/11/2026. La consegna precedente era basata sulla copia sincronizzata sul PC; questa lista va verificata direttamente su Drive.

## 1. Chi ha creato le cartelle (prioritario)

La consegna dice che il sistema non crea cartelle. I controlli dicono il contrario.

Verificare nel codice e nei log quali processi creano cartelle su Drive, con quali nomi e con quale account:
- `supabase/functions/drive-ordina/index.ts` (l'unica funzione del repository che crea cartelle);
- nel vecchio codice `GestionaleCloud`: `app/services/drive_cartella_unica.py`, `drive_protocollo.py`, `drive_pulizia.py`, `drive_oauth.py`, `drive_zip_import.py`, `drive_declaration_upload.py`.

Osservato su Drive:
- `ImpresaSemplice` creata l'11/11/2026 alle 05:53 dall'account del titolare;
- `F24` creata il 11/11 alle 07:38 dal service account del gestionale;
- `File personali` creata il 12/11 alle 06:30 dal service account;
- `Dichiarazioni` creata l'11/11 alle 11:28 dal service account;
- `Documenti` e `Personale` create dall'account del titolare l'11/11 alle 07:12 e alle 10:10;
- `Fisco_Contabilita_export_2026-11-13` creata il 13/11 alle 15:21: origine da verificare.

Risultato atteso: un elenco di processi, con per ciascuno il nome delle cartelle che crea e se riusa quelle esistenti. Senza questo il riordino si rompe di nuovo.

## 2. Fatture emesse

Il database conta 68 fatture emesse (2021: 3, 2022: 12, 2023: 11, 2024: 10, 2025: 19, 2026: 13). Su Drive:
- `ImpresaSemplice/Fatture emesse`: 19 file XML nel 2025 (corrispondono al database), 0 negli altri anni;
- `ImpresaSemplice/…/Anno 2023/Fatture emesse`: 4 file, di cui 3 con nomi presenti nel database.

Verificare:
- quanti file XML ci sono davvero in ciascuna cartella «Fatture emesse» e in ciascun anno;
- per ogni file del database, il nome `file_origine` esiste su Drive? Se no, da quale zip è arrivato;
- la cartella «Fatture emesse» dentro «Anno 2023» è un duplicato di quella dentro `ImpresaSemplice`?

Decisione da chiedere al titolare: le fatture emesse 2021–2024 e 2026 vanno caricate su Drive o restano solo nel database?

## 3. Cedolini

Il database ha 646 cedolini per il 2022–2026, come dice la consegna. Per anno: 2022: 2, 2023: 153, 2024: 157, 2025: 197, 2026: 137.

Il file di riferimento (`cedolini_canonici`, 1.378 record) ha 181 cedolini per il 2022 e cedolini anche per 2011–2021 (per esempio 2018: 123, 2019: 135, 2020: 165, 2021: 146). La struttura proposta li elenca solo dal 2022.

Verificare:
- quanti PDF per anno ci sono davvero in `Personale/Cedolini`, e dove si trovano quelli dal 2011 al 2021;
- perché il 2022 nel database ha solo 2 cedolini, quando il file di riferimento ne ha 181.

## 4. Conteggi del Drive

La consegna è basata sulla copia sincronizzata sul PC. Ricontrollare su Drive:
- numero di file totale, escluso il codice (`GestionaleCloud-main`) e i `desktop.ini`;
- numero di cartelle vuote, per area;
- numero di file in `Copie da eliminare` (la consegna dice circa 26.000).

Per ogni cartella doppia (`F24` in più copie, `Personale - certificazioni uniche`, `File metadato`), verificare se le copie hanno gli stessi file (stesso nome e stessa dimensione) o contenuti diversi.

## 5. Documenti, F24 e Dichiarazioni

- `Documenti/Dichiarazioni fiscali` (595 file): aprire a campione e verificare il contenuto, non solo il nome.
- I 4 zip `Dipendenti_Parte_0X_di_04.zip`: verificare cosa contengono senza estrarli nel repository.
- `F24` e `Documenti/F24`: verificare se contengono gli stessi F24.

## 6. Altri Drive

Non ancora letti: `tracciabilitalotti@gmail.com`, `vincenzoceraldi@gmail.com`, «VECCHIA COPIA - DA CANCELLARE». Vanno letti in sola lettura, solo per la lista dei file.

## 7. Prerequisiti prima di qualunque spostamento

1. Il punto 1 è chiuso (chi crea le cartelle e con quali nomi).
2. La tabella delle destinazioni nel sistema è pronta, letta da tutti i lettori.
3. La migrazione dei percorsi nel database è pronta (per esempio `spostato_in`).
4. Il titolare ha deciso per le fatture emesse e per i cedolini 2011–2021.
5. Ogni area si esegue con anteprima e con il sì del titolare.

## Esiti delle verifiche (13/11/2026)

### 1. Chi crea le cartelle: trovato il meccanismo
- La tabella `cartelle_drive` del database associa ogni percorso (per esempio `F24/2019`) all'ID della cartella su Drive.
- `supabase/functions/drive-ordina/index.ts` (funzione `cartella`): se il percorso non è in tabella, cerca una cartella con quel nome sotto il genitore; se non la trova, la **crea** e dà il permesso di modifica al titolare.
- Il controllo cerca solo sotto il genitore indicato. Una cartella con lo stesso nome in un altro punto del Drive non viene riusata: da qui le doppie (per esempio `F24` in radice e `Documenti/F24`).
- Le cartelle dell'11/11/2026 sono coerenti con la prima esecuzione di questo meccanismo, non con un'azione manuale. La consegna, quindi, sbaglia quando dice che il sistema non crea cartelle.
- Nella tabella compaiono più volte gli stessi nomi di foglia (per esempio «2019» 9 volte): ogni anno esiste in più rami.

### 2. Fatture emesse
- Database: 68 fatture (2021: 3, 2022: 12, 2023: 11, 2024: 10, 2025: 19, 2026: 13).
- Drive, cartella `Fatture emesse` (ImpresaSemplice): 19 XML nel 2025, nessuno negli altri anni.
- Drive, `Anno 2023/Fatture emesse`: 4 XML, di cui 3 hanno nomi presenti nel database.
- Nomi nel database per 2022, 2024 e 2026: non presenti su Drive. Da zip, non da Drive.
- Da decidere: caricare le fatture emesse degli altri anni su Drive, o lasciarle nel database.

### 3. Cedolini
- Database: 2022: 2, 2023: 153, 2024: 157, 2025: 197, 2026: 137. Totale 646.
- File di riferimento: 181 cedolini per il 2022, cedolini anche dal 2011 al 2021.
- Non ancora contato su Drive quanti PDF ci sono in `Personale/Cedolini/2022` (ID della cartella nella tabella: `1SERQGZyhI-WpPkuTgYG5SfDZNu4YtH3L`).

### Non ancora fatto
- Conteggi di file e cartelle su Drive (punto 4).
- Verifica dei documenti di `Dichiarazioni fiscali` e dei zip `Dipendenti` (punto 5).
- Altri Drive (punto 6).

### 3. Cedolini (aggiornamento)
- Il sistema ha registrato su Drive, in `Personale/Cedolini`: 2022: 2, 2023: 153, 2024: 157, 2025: 197, 2026: 137.
- In `Copie da eliminare/Cedolini precedenti al 2023` ci sono **3.571 PDF**: sono cedolini pre-2023 classificati come copie da eliminare. Il file di riferimento contiene cedolini dal 2011 al 2022 (181 nel solo 2022). Questa cartella **non va cancellata** prima di averne verificato il contenuto: potrebbero essere cedolini unici, non copie.
- Anche `Copie da eliminare/Stesso documento, file diverso` (1.215 PDF) e `Copie identiche` (822 PDF) contengono cedolini: vanno verificati prima della cancellazione.

### 4. Conteggi (dal database, cioè da quanto il sistema ha letto da Drive)
- PDF: `Copie da eliminare` 19.821 · `Documenti` 7.030 · non ancora spostati 1.688 · `F24` 1.091 · `Personale` 646 · `Estratti conto` 48 · `Dichiarazioni` 40 · `File personali` 40 · `Conservati da classificare` 10.
- XML: `Fatture ricevute` 6.760 · `Copie da eliminare` 5.734 · `Corrispettivi` 1.309 · `Conservati da classificare` 131 · `Fatture emesse` 23.
- Totale copie da eliminare: 19.821 PDF + 5.734 XML = 25.555, coerente con la stima di circa 26.000.
- Questi numeri sono quelli letti dal sistema, non un conteggio diretto su Drive: vanno confermati con un controllo su Drive prima di usarli come dato definitivo.

### 5. Dichiarazioni e zip
- Nel database `Dichiarazioni` ha 40 PDF (770). `Documenti/Dichiarazioni fiscali` (595) non è verificato nel contenuto.
- Gli zip `Dipendenti_Parte_0X_di_04` non sono stati aperti, come previsto.
