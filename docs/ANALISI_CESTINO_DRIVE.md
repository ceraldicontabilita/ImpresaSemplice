# Analisi del cestino di Drive (14/11/2026)

Stato: **sola lettura, nulla ripristinato né cancellato**. Nessun nome, importo o dato personale in questo file.
Non ho svuotato il cestino e non ho uno strumento per farlo: va svuotato dal titolare, **dopo** aver ripristinato quanto segue.

## 1. Come è fatto il cestino
Letto per pagine (ordine per data di modifica), non ancora fino in fondo: oltre 8.000 voci distinte lette. Il cestino contiene decine di migliaia di elementi.

| Gruppo | Quantità vista | Verdetto |
|---|---|---|
| Copie con descrizione «copia identica (stesso MD5) di un altro file della coda» (PDF, 1 novembre) | oltre 3.000 | Eliminabili: il contenuto esiste già altrove. |
| Cartelle vuote del vecchio schema (28 ottobre in poi, e le cartelle vuote dell'11–13/11) | oltre 2.000 | Eliminabili. |
| Originali del 21–22 ottobre, senza descrizione: XML delle fatture, p7m, PDF `cedolino-<hash>` | oltre 2.500 | **Probabilmente già nel sistema, non verificato per intero** (vedi sotto). |
| «metadatiFattura», «daticert», copie PDF di fatture XML (descrizione del gestionale: «non è un documento contabile») | oltre 50 | Eliminabili. |
| Estratti «arretrato fermo» con anno minimo | 62 | Da verificare. |
| Miei: 41 copie di cortesia di fatture italiane, cestinate oggi su indicazione del titolare | 41 | Recuperabili per 30 giorni. |

## 2. Verifiche a campione
- **PDF `cedolino-<hash>.pdf`**: 112 su 112 hanno l'impronta SHA-256 (il nome del file) in `documenti`. Il contenuto è già nel gestionale.
- **XML delle fatture** (nome «FATTURA ACQUISTO - … DATA … N. …»): 49 su 52 (94%) hanno una fattura con la stessa data e lo stesso numero in `fatture`. I 3 non trovati vanno guardati a mano (numerazione diversa o fatture mancanti).
- I file del 21–22 ottobre **non hanno lo stesso id** dei file inventariati (0 su 160): sono i file originali prima del riordino, non quelli oggi in Drive. Il controllo fatto è sul contenuto (impronta, data e numero), non sull'id.

## 3. Da ripristinare prima di svuotare il cestino
Dal cestino di Drive con «Ripristina» (non ho uno strumento per farlo).

1. **Estratti conto «IBAN NON LETTO», 10 PDF** (cartella `1QTOssPbXRW57iKC3D07H-LRTd4dUNl10`, «Estratti che non quadrano»). Il database li dà come conservati in `Conservati da classificare/Estratti che non quadrano` (9 PDF, 1 senza percorso), ma la cartella è nel cestino. Contengono estratti BNL di gennaio–marzo 2020, documenti di sintesi del 2024 e una proposta di modifica contrattuale del 2025. **Perdita reale, non ancora avvenuta.**
2. **Pacchetto paghe**: `Dipendenti_Parte_01_di_04.zip` … `04_di_04.zip` (4 file, circa 270 MB) con le cartelle `Dipendenti_Parte_02/03/04_di_04` e `Cedolini_2023_2026_divisi.zip` (21 MB, con la sua cartella). Risponde alla domanda aperta del handoff: **le parti 2, 3 e 4 esistono e sono nel cestino** (cestinate il 13/11 alle 17:54).
3. `PASSAGGIO_DI_CONSEGNE.md` (18 KB, 11/11) e i file `F24_controllo_*_sportello.csv` (2015–2022, 8+ file) e `F24_controllo_2018.csv`, `F24_non_stampabili_2017/2018.csv`.
4. `CERALDI CPB CON ADEGUAMENTO.pdf` (concordato preventivo biennale; non è in `drive_pdf`).
5. 41 PDF «2017_LIPE_…_TESTUALE» (liquidazioni periodiche IVA 2017, cartella `1Nlg8q17meVR6LpAomOmw5c_Di7TULJR-`; 7 visti, da contare tutti) e `Irap 2022.pdf`. Non risultano in `drive_pdf`.
6. 1 XML registrato in `Conservati da classificare/XML` ma presente nel cestino.

## 4. Causa probabile
Le sessioni precedenti hanno cestinato cartelle ritenute vuote perché la ricerca per genitore restituiva zero risultati (stesso difetto già visto con `Dichiarazioni`). Per questo cartelle con file dentro sono finite nel cestino. Prima di svuotarlo, il controllo per id va fatto su tutte le cartelle cestinate l'11–13/11.

## 5. Raccomandazione
Non svuotare il cestino finché i punti 1–6 non sono ripristinati. Dopo il ripristino, il resto (copie identiche, cartelle vuote, metadati) si può eliminare definitivamente. Resta da finire la lettura del cestino (pagine del 21 ottobre) e da verificare i 3 XML su 52 non trovati.

## 6. Censimento (14/11/2026, parziale: 55.868 file letti, la coda non è finita)
Letti **55.868 file distinti** (circa 15 GB) più alcune migliaia di cartelle vuote. La lettura si è fermata perché il cestino prosegue a ritroso nel tempo con migliaia di file per mese (anche solo novembre–dicembre 2025 e settembre 2026 superano 1.000 file ciascuno): finirla con questo strumento richiederebbe centinaia di pagine.

| Gruppo | File | Verdetto |
|---|---|---|
| «Copia identica (stesso MD5)» (descrizione del gestionale) | 19.868 | Eliminabili: duplicati di un file già in coda. |
| Senza descrizione: originali dell'archivio (XML, PDF, p7m, testi, immagini), per lo più del 14–22 ottobre | 35.869 | Probabilmente già nel sistema (campione: 112/112 cedolini per impronta, 49/52 fatture per data e numero). **Non verificati per intero.** |
| Estratti «arretrato fermo» | 62 | Da verificare. |
| Metadati e copie PDF di fatture XML | 38 | Eliminabili. |
| Altre descrizioni del gestionale | 31 | Da verificare. |

Per tipo: PDF 38.786, XML 8.238, testo 5.071, Word/Excel 1.299, JSON 714, p7m 514, e-mail (.eml) 303, CSV 240, immagini 94, file di codice (Python/JavaScript, parte del vecchio codice) oltre 130.

**Conclusione sul censimento:** il cestino non va svuotato ora. Contiene una parte che non so classificare file per file (circa 36.000 originali senza descrizione) e una coda ancora non letta. Prima servono i ripristini del paragrafo 3 e una verifica per impronta del resto.
