# Censimento del vecchio Drive (14/11/2026)

Stato: **sola lettura**, nessun file spostato. Nessun nome di persona, codice fiscale o importo in questo file.

## 1. Cosa si intende per «vecchio Drive»
`GESTIONALE/DATI SOCIETA CERALDI` (id `1H3rgUJ5mnQBQ0bPp81vnmTEVKGAihxuO`). Sta **fuori** da ImpresaSemplice, nella radice del Drive, dentro `GESTIONALE`. La struttura proposta lo vuole in `Vecchio Drive - ancora da leggere` (id `1dK0IWwaVMFDRLJMG28iIM3weSa8aUucL`, anch'essa nella radice del Drive). `GestionaleCloud-main` è il codice, non fa parte di questo censimento.

## 2. File direttamente nelle cartelle principali (confronto per id con il database)
Il database conosce 44.372 id (PDF, XML e posizioni dei documenti).

| Cartella | File su Drive | Già nel database | Non nel database |
|---|---|---|---|
| `DA ELABORARE` | 640 | 637 PDF | 3 e-mail (.eml) |
| `ARRETRATO` | 509 | 467 PDF | 32 .eml, 9 .p7m, 1 .txt |
| `ELABORATE` | 402 | 228 PDF | 8 PDF, 133 .p7m, 31 .eml, 2 .zip |
| `ERRORI` | 183 | 159 PDF | 4 .eml, 20 .p7m |
| `DA VERIFICARE` | circa 25 | 0 | circa 25 .eml (ricevute PEC) |
| `FILE DA ELIMINARE` | 92 | 3 PDF | 89 .p7m |
| **Totale** | **circa 1.850** | **1.494** | **circa 357** |

I file «non nel database» sono quasi tutti di tipo che il gestionale non inventaria (e-mail, fatture firmate .p7m, archivi). Gli 8 PDF di `ELABORATE` sono nuovi: vanno letti dal gestionale.

## 3. Sottocartelle
- Le cartelle `DA ELABORARE`, `ARRETRATO`, `ELABORATE`, `ERRORI` contengono sottocartelle per tipo (AdE, estratti conto, quietanze, modelli F24, fatture XML, corrispettivi XML, cartelle esattoriali, bonifici, cedolini monopagina, sgravi, PagoPA, e altre) e decine di sottocartelle intestate a singoli dipendenti, più alcune cartelle `APP`. L'elenco è paginato e **non l'ho letto per intero**.
- Il database conosce già i file di quasi tutte: per esempio `Cedolini monopagina` 2.358 PDF (0 non spostati), `Quietanze` 1.389 (21 non spostati), `Bonifici e contabili bancarie` 1.879 (27 non spostati).
- `10_CEDOLINI_PAGA_2018-2026` e `11_RICEVUTE_BONIFICI_DIPENDENTI`: ciascuna con una sottocartella per dipendente. Dati personali: non vanno aperti per nome.
- `DOPPIONI`, `FILE PERSONALI`, `SALARI DA DICEMBRE 2022`: la ricerca per cartella restituisce zero file. Il difetto della ricerca per cartella genitore è noto, quindi **non vale come «vuote»**.

## 3 bis. Censimento ricorsivo (14/11/2026, seconda passata)
Lettura delle sottocartelle una per una, solo conteggi, nessun nome.

| Albero | Cartelle | File letti | Note |
|---|---|---|---|
| `DATI SOCIETA CERALDI` (vecchio Drive) | 681 | circa 460 nelle sottocartelle, in 13 cartelle | 365 `.p7m`, 83 PDF (tutti già nel database), 4 `.xlsx`, 3 `.xlsm`, 1 `.json` |
| `GestionaleCloud-main` (codice del vecchio gestionale) | 86 | oltre 1.300 letti, lettura **non finita** | quasi tutti Python (circa 930), poi JavaScript e JSX, SQL, CSS, Markdown; circa 17 MB |

- **Il vecchio Drive è quasi svuotato.** Delle 681 cartelle solo 13 hanno ancora file nelle sottocartelle: le centinaia di cartelle-anno dei bonifici, dei cedolini e dei dipendenti sono vuote o contengono solo file già spostati dal gestionale.
- **File che il database non conosce:** `.p7m` (365 nelle sottocartelle più 251 nelle cartelle principali), e-mail (circa 95), 7 fogli Excel, 8 PDF nuovi, 2 `.zip`, 1 `.txt`, 1 `.json`.
- **Codice:** non sono documenti contabili. Va in `Lavoro sul gestionale/Codice vecchio`. Cinque letture sono rimaste a metà (pagine da 200 file): serve una passata con il token di pagina o uno script con l'API di Drive.
- **Limite dello strumento:** il connettore risponde con errore interno alle richieste grandi e restituisce al massimo poche centinaia di file per volta. Per un inventario completo e ripetibile (impronta dei file compresa) conviene uno script sul computer con l'API di Drive.

## 4. Cosa resta da fare
1. Leggere le sottocartelle una per una e confrontare gli id con il database (mancano ancora le sottocartelle e le tre cartelle senza risultati).
2. Anteprima di spostamento: il vecchio Drive va in `Vecchio Drive - ancora da leggere`; i file nuovi (circa 357 e quelli delle sottocartelle) si indicano per tipo.
3. Decidere cosa fare dei 251 `.p7m` e dei circa 95 `.eml`: non sono PDF né XML; il gestionale non li legge. Opzioni: tenerli in `Vecchio Drive`, oppure area `07 Società/PEC e comunicazioni` per le e-mail PEC.
4. Il punto 3 e lo spostamento richiedono il sì del titolare.
