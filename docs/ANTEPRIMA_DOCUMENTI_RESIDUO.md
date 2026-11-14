# Anteprima: cartella `Documenti` (residuo) (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «Documenti (residuo)»; `Fatture estere` non è stata spostata: `01 Fatture/Estere` esisteva già). Solo conteggi, nessun dato personale.

## 1. Situazione
`Documenti` (id `1PT6c_Ps2lMQAoWptSgfyxA3JWFrnStMD`, radice di ImpresaSemplice, creata dal gestionale l'11/11) contiene oggi 24 sottocartelle. Il database conosce **un solo gruppo di PDF ancora lì**: 15 copie di cortesia senza XML. Tutti gli altri PDF sono già stati spostati nelle aree 01–08.

| Sottocartella di `Documenti` | Cosa c'è (verificato su Drive) | Proposta |
|---|---|---|
| `Fatture estere` (id `1y_u_YGHy9UeoQclJCcSrY9m70u-hFCRQ`) | 6 PDF sciolti (fatture di un fornitore di servizi cloud) e 4 sottocartelle anno (2019, 2023, 2025 ×2) | Spostarla intera in `01 Fatture` e chiamarla `Estere`. Nel database è già registrata come `01 Fatture/Estere`. |
| `Fatture - copie di cortesia senza XML` (id `1CoxKtOEH-mWkmWzymvCk1j-uLOWZnK7f`) | 15 PDF: le copie di cortesia che ho tenuto perché non sono chiaramente italiane | **Decisione del titolare** (punto 3) |
| 22 cartelle vuote del gestionale (F24, F24 - ricevute Entratel, INPS - comunicazioni ×2, POS ×2, Personale - certificazioni uniche ×5, Personale - prospetti paghe ×2, Personale - TFR, Verbali e sanzioni, Auto e noleggio, Acquisti online, Contabilità - registri, Lotti - schede tecniche, Fornitori - solleciti, ...) | Per quanto verificabile risultano vuote: i PDF che avevano sono già nelle aree. La ricerca per cartella non è affidabile al 100% | Restano dove sono |

## 2. Ancora da spostare: 32 PDF di fatture estere
`drive_da_spostare` ne elenca 32, destinazione `01 Fatture/Estere/<anno>`: 2019 (7), 2022 (1), 2023 (2), 2024 (5), 2025 (8), 2026 (9). Le cartelle di destinazione sono già registrate. Si spostano **file per file** (32 spostamenti) nella cartella dell'anno, poi si aggiorna `drive_pdf.spostato_in`.
Nota: per 3 di queste fatture il database dice «chiedere al commercialista» o «dati non letti»: si spostano lo stesso, la lettura contabile resta da fare.

## 3. Le 15 copie di cortesia senza XML
La regola del titolare era: eliminare le copie di cortesia di fatture italiane (fatto per 41), tenere le estere. Queste 15 sono rimaste perché il fornitore non risulta italiano o non è verificabile.
- **Proposta A (consigliata):** spostare la cartella in `01 Fatture` con il nome `Copie di cortesia senza XML`. Resta fuori dalla contabilità finché non si decide.
- **Proposta B:** spostarla in `99 Copie da eliminare`, per decisione finale del titolare.

## 4. Dopo lo spostamento
`Documenti` resta con le 22 cartelle vuote e viene rinominata «Documenti (vecchia, vuota)». Nessuna cancellazione. Registro e `cartelle_drive` aggiornati.

## 5. Proposta (serve il sì del titolare)
1. Spostare `Fatture estere` in `01 Fatture` e rinominarla `Estere`.
2. Spostare i 32 PDF nelle cartelle anno di `01 Fatture/Estere`.
3. Sulle 15 copie di cortesia: A o B.
4. Rinominare `Documenti` «(vecchia, vuota)».
