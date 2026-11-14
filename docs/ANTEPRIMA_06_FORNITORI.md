# Anteprima: area 06 Fornitori (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «Area 06 Fornitori"). Solo conteggi.

## 1. Cosa c'è da spostare (da `Documenti`)
| Cartella oggi | PDF | Destinazione |
|---|---|---|
| Fornitori - estratti conto | 100 | `06 Fornitori/Estratti conto` |
| Fornitori - solleciti e interessi | 14 | `06 Fornitori/Solleciti e interessi` |
| Acquisti online - ricevute | 23 | `06 Fornitori/Acquisti online` |
| **Totale** | **137** | |

Le cartelle sono del gestionale (account di servizio) e sono già registrate in `cartelle_drive`. Il database conta 109 documenti nella categoria «Fornitori - estratti conto» contro 100 PDF con percorso registrato: la differenza (9) non è ancora spiegata e va guardata al momento dello spostamento. Altri tipi di file nelle stesse cartelle non sono contati.

## 2. Cartelle di destinazione: già esistono (verificato, per non ripetere il duplicato dell'area 05)
`06 Fornitori` (id `1Pm9cQgibbzpzdULDqaTJp9K1KuHQvc3T`, creata il 13/11 sera) con le tre sottocartelle `Estratti conto`, `Solleciti e interessi`, `Acquisti online`, **tutte vuote**. Non sono registrate in `cartelle_drive`.
Due cartelle omonime vuote in `Documenti` («Fornitori - solleciti e interessi» e «Acquisti online - ricevute», seconde copie create dal gestionale il 12/11) non vanno toccate.

## 3. Fuori area 06
- Le cartelle «fornitori», «fornitori pagati» e «Bonifici Fornitori» in altre parti del Drive appartengono al vecchio Drive o ai bonifici (area 03): non si toccano qui.
- `Copie da eliminare/Estratti PayPal doppi` (3 PDF): restano.
- Estratti PayPal non doppi (categoria «PayPal - estratti», 24 documenti): destinazione non definita nella struttura; da decidere.

## 4. Proposta (serve il sì del titolare), stesso metodo dell'area 05
1. Spostare le 3 cartelle piene dentro `06 Fornitori`, intere (non i file uno a uno), con il nome di destinazione.
2. Rinominare le 3 sottocartelle vuote già presenti «<nome> (vuota, duplicata)». Nessuna cancellazione.
3. Registrare le cartelle in `cartelle_drive`, aggiornare `drive_pdf.spostato_in` e la vista `drive_da_spostare` per queste tre categorie.
