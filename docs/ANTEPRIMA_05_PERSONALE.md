# Anteprima: area 05 Personale (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «Area 05 Personale»), con in più lo spostamento dei 3.571 cedolini precedenti al 2023 in `05 Personale/Cedolini paga storici`, su indicazione del titolare. Solo conteggi, nessun nome, codice fiscale o importo.

## 1. Cosa è già fatto
- Cedolini: 648 PDF in `05 Personale/Cedolini/Formato 1|2/<anno>` (vedi `REGISTRO_RIORDINO.md`). Dal 2022 i formati realmente usati sono **due**: libro unico «Zucchetti» (dicembre 2022) e «Zucchetti SpA» (2023–2026). `Formato 3` (con le sue cartelle anno) è vuoto e inutilizzato.

## 2. Problema trovato: due cartelle «05 Personale» nella radice
- Una creata ieri sera (13/11, 16:13) con le 8 sottocartelle previste, **tutte vuote** (Cedolini, Presenze, Prospetti paghe, Contratti, Certificazioni uniche, Comunicazioni obbligatorie, TFR, Dichiarazioni dei dipendenti). Non è registrata in `cartelle_drive`.
- Una creata oggi da me (id `1xzuplizKk0IWlT3ysGOtvXewKUcx-Y_q`) per i cedolini, senza controllare l'esistenza della prima. **Errore mio.** Contiene i 648 PDF in `Cedolini/Formato 1|2/<anno>`.

## 3. Cosa c'è da spostare (da `Documenti/Personale - …`)
| Cartella oggi | PDF | Destinazione |
|---|---|---|
| Personale - presenze | 605 | `05 Personale/Presenze` |
| Personale - certificazioni uniche | 187 | `05 Personale/Certificazioni uniche` |
| Personale - prospetti paghe | 133 | `05 Personale/Prospetti paghe` |
| Personale - comunicazioni obbligatorie | 94 | `05 Personale/Comunicazioni obbligatorie` |
| Personale - contratti | 69 | `05 Personale/Contratti` |
| Personale - dichiarazioni dei dipendenti | 5 | `05 Personale/Dichiarazioni dei dipendenti` |
| Personale - TFR | 3 | `05 Personale/TFR` |
| **Totale** | **1.096** | |

Esistono 8 cartelle duplicate con gli stessi nomi in `Documenti` (certificazioni uniche ×5, prospetti paghe ×2, TFR ×1, in più rispetto a quella piena): **sono tutte vuote**, create dal gestionale il 12/11.

Il conteggio conta solo i PDF inventariati; altri tipi di file nelle stesse cartelle non sono coperti.

## 4. Non fanno parte dell'area 05
- `Copie da eliminare/Cedolini precedenti al 2023` (3.571 PDF): cedolini storici fino a novembre 2022, fuori dalla contabilità; restano dove sono.
- `File personali/Michele Ceraldi` (16 PDF): area 95.
- Pacchetto paghe `Dipendenti_Parte_01_di_04` (con file Excel di dati personali): `Lavoro sul gestionale/Archivi zip`.

## 5. Proposta (serve il sì del titolare)
1. **Unire le due «05 Personale»**: la prima diventa quella ufficiale; sposto sotto la sua `Cedolini` le tre cartelle `Formato 1|2|3` (con i PDF dentro); la mia `05 Personale` e la mia `Cedolini` restano vuote e vengono rinominate «(vuota, duplicata)».
2. **Spostare le 7 cartelle piene** di `Documenti/Personale - …` dentro `05 Personale`, rinominandole (per esempio «Presenze»); le sottocartelle vuote già presenti con lo stesso nome si rinominano «(vuota, duplicata)». Si spostano le cartelle intere, non i 1.096 file uno a uno.
3. Registrare le cartelle in `cartelle_drive` e aggiornare `drive_pdf.spostato_in`.
4. `Formato 3`: rinominare «Formato 3 (non usato)». Nessuna cancellazione: le cartelle vuote le toglie il titolare.
