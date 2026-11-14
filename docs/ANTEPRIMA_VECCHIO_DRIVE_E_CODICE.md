# Anteprima: Vecchio Drive e codice del gestionale (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «Vecchio Drive e codice del gestionale»). Solo conteggi, nessun nome o dato personale.
Base: `CENSIMENTO_VECCHIO_DRIVE.md`.

## 1. Cosa si sposta
| Cartella oggi | Dove sta oggi | Destinazione |
|---|---|---|
| Le 11 sottocartelle di `DATI SOCIETA CERALDI` (`DA ELABORARE`, `ARRETRATO`, `ELABORATE`, `ERRORI`, `DA VERIFICARE`, `FILE DA ELIMINARE`, `DOPPIONI`, `FILE PERSONALI`, `10_CEDOLINI_PAGA_2018-2026`, `11_RICEVUTE_BONIFICI_DIPENDENTI`, `SALARI DA DICEMBRE 2022`) | `GESTIONALE/DATI SOCIETA CERALDI` (radice del Drive) | `Vecchio Drive - ancora da leggere` (id `1dK0IWwaVMFDRLJMG28iIM3weSa8aUucL`, radice del Drive) |
| `GestionaleCloud-main/GestionaleCloud-main` (il codice; la cartella esterna contiene solo questa) | radice di ImpresaSemplice | `Lavoro sul gestionale/Codice vecchio` (id `18wf3chvx2k4pkReu4ctq3_WN0cVvmyzU`) |
| `Dipendenti_Parte_01_di_04` (archivio paghe con file di dati personali) | radice di ImpresaSemplice | `Lavoro sul gestionale/Archivi zip` (id `1rKCFDF3CQOWjc03QertDKXGkSfD0Ae8o`) |

I file `.p7m`, le e-mail PEC, i fogli Excel e gli altri file non inventariati **non si spostano uno a uno**: restano dentro le loro cartelle, che si spostano intere.

## 2. Destinazioni: già esistono (verificato)
`Vecchio Drive - ancora da leggere` risulta vuota. `Lavoro sul gestionale` contiene `Archivi zip`, `Codice vecchio` e `Consegne e passaggi` (le sue sottocartelle risultano vuote). Nessuna omonima da rinominare.

## 3. Dopo lo spostamento
- `DATI SOCIETA CERALDI` resta vuota e viene rinominata «DATI SOCIETA CERALDI (vuota, vecchia)». Lo stesso per la cartella esterna `GestionaleCloud-main`. Nessuna cancellazione.
- `cartelle_drive`: registrate le cartelle con i nuovi percorsi. I PDF del vecchio Drive restano da leggere dal gestionale, quindi `drive_pdf.spostato_in` non cambia per loro.
- Il gestionale e i cron `drive-fatture-nuovi` e `inventario-pdf` leggono ancora le vecchie cartelle per id: lo spostamento non cambia gli id. Prima di applicare controllo comunque se qualche funzione del gestionale salva i percorsi per nome.

## 4. Fuori da questa anteprima (ancora in radice di ImpresaSemplice)
`00 DA LEGGERE` (424 PDF noti al database), `Documenti` (cartelle residue), `Fisco_Contabilita_export_2026-11-13`, `Personale` (vecchia, 11/11), `F24` (vecchia, 11/11), `05 Personale (vuota, duplicata)`, `Conservati da classificare (vuota, vecchia)`. Ognuna ha bisogno di una sua anteprima.

## 5. Proposta (serve il sì del titolare)
1. Spostare le 11 sottocartelle di `DATI SOCIETA CERALDI` dentro `Vecchio Drive - ancora da leggere`, intere, con lo stesso nome.
2. Spostare il codice e l'archivio paghe come nella tabella.
3. Rinominare le due cartelle esterne vuote «(vuota, vecchia)». Nessuna cancellazione.
4. Registro e `cartelle_drive` aggiornati.
