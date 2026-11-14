# Anteprima: i PDF «non localizzati» (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «PDF non localizzati: 44 file orfani»). Solo conteggi, nessun nome di persona o importo.

## 1. Cosa sono
Dopo il quarto giro restano 1.380 PDF senza categoria. Di questi **98 non stanno nelle cartelle del Vecchio Drive che avevo letto** (erano 112 prima del quarto giro). Controllati uno per uno i genitori registrati nel database e, per un campione, i file su Drive:

| Gruppo | PDF | Dove sono davvero |
|---|---|---|
| **File orfani**: la cartella che li conteneva non esiste più; su Drive hanno **nessun genitore** (si raggiungono solo per id) | 44 | in nessuna cartella |
| Dentro le sottocartelle `APP` del Vecchio Drive (per esempio «credito imposta», «Ricevute Agenzia delle Entrate», «Duplicati», «controllo formale anno imposta 2021», «Fringe benefit 2023», «Estratti Conto») | circa 43 | già nel Vecchio Drive, nell'albero che non ho ancora letto per intero |
| Direttamente in `DA ELABORARE` e `FILE DA ELIMINARE` | circa 11 | già nel Vecchio Drive |

## 2. I 44 file orfani
- 33 PDF con nome «…_ANIAA.ccf» (tipo da riconoscere);
- 7 comunicazioni BNL («BNL_…», non sono estratti conto), più 1 modello F24 IMU non letto;
- 3 estratti (PayPal e BNL) «già presenti da altri file»: sono copie identiche di file che nel database risultano già letti.

Sono salvi (non sono nel cestino), ma **non stanno in nessuna cartella**: se un giorno si svuota il Drive per genitore o si ripulisce per cartella, rischiano di perdersi senza che nessuno se ne accorga.

## 3. Proposta (serve il sì del titolare)
1. Spostare i 44 orfani in `90 Da classificare/PDF` (cartella esistente, id `1qY9uk4dZEAzpsTuAOdW1GFTjCBqCV_ZJ`). Uno per uno: 44 spostamenti. Nessuna cancellazione.
2. I circa 54 nel Vecchio Drive restano dove sono; si trattano con il resto dei 1.487 PDF «da classificare».
3. Registro: aggiorno `drive_pdf.spostato_in` per i 44.
4. Se vuoi, i 3 «già presenti da altri file» vanno invece in `99 Copie da eliminare/Copie identiche`: dimmelo prima di spostare.
