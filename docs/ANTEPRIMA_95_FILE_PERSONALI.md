# Anteprima: area 95 File personali e rinomina 99 (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «Area 95 File personali e 99 Copie da eliminare»). Solo conteggi: nessun nome di persona, codice fiscale o importo.

## 1. Cosa c'è oggi in `File personali`
Cartella `13hUtfxMnQvrcP9xwDBH2bDNsOuCMdaEq` (radice, creata dal gestionale il 12/11), già al suo posto nella radice, con tre sottocartelle:

| Sottocartella | PDF registrati |
|---|---|
| `F24 modelli` (anni 2019, 2020, 2021, 2023, 2025) | 16 |
| `F24 quietanze` (anni 2021, 2022) | 8 |
| sottocartella intestata a un familiare | 16 |
| **Totale** | **40** |

Sono F24 intestati a persone fisiche (non all'impresa) e documenti personali di un familiare. Tutte le cartelle sono registrate in `cartelle_drive`. Il conteggio copre solo i PDF inventariati.

## 2. Nessuna cartella di destinazione da unire
`95 File personali` **non esiste** ancora (verificato). Basta rinominare `File personali`: il contenuto, gli id e i percorsi interni restano com'erano. Non si sposta nessun file.

## 3. Rinomina collegata: `Copie da eliminare` → `99 Copie da eliminare`
Cartella `1D5JFET24u0d4K71pjFAR0NTTOqBj5LgH` (radice). È prevista dalla struttura proposta. Solo il nome cambia; la cancellazione resta del titolare.

## 4. Impatto sul database e sul sistema
- Righe da aggiornare: 40 PDF e 9 cartelle in `File personali`; 16.248 PDF, 5.734 file XML e 11 cartelle in `Copie da eliminare`.
- `cartelle_drive`, `drive_pdf.spostato_in`, `drive_file.spostato_in`: sostituire il prefisso `File personali/` con `95 File personali/` e `Copie da eliminare/` con `99 Copie da eliminare/`.
- Vista `drive_da_spostare`: stessa sostituzione nei percorsi di destinazione, così i nuovi file vanno nelle cartelle rinominate.
- Le migrazioni già applicate e il passaggio di consegne citano i vecchi nomi: restano storia e non si toccano.

## 5. Non fanno parte dell'area 95
- Documenti d'identità in foto (38 file, nel cestino di Drive): vanno **ripristinati dal titolare**, poi messi qui; li vedo solo se il titolare li ripristina.
- Altre cartelle personali nel vecchio Drive (`FILE PERSONALI`): area «Vecchio Drive».

## 6. Proposta (serve il sì del titolare)
1. Rinominare `File personali` in `95 File personali` e `Copie da eliminare` in `99 Copie da eliminare`.
2. Aggiornare i percorsi nel database e nella vista come al paragrafo 4.
3. Registro e anteprima aggiornati. Nessuna cancellazione, nessun file spostato.
