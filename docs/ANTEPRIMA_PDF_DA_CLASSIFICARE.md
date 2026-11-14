# Anteprima: i PDF «da classificare» (14/11/2026)

Stato: **applicata il 14/11/2026 ai soli gruppi chiari** (vedi `REGISTRO_RIORDINO.md`, «Quarto giro di riconoscimento»). Solo conteggi e intestazioni generiche, nessun nome di persona o importo.

## 1. Quanti sono, davvero
Il database ha 3.010 PDF non ancora spostati. Di questi:
- 1.281 «Scansioni senza testo», 157 copie di cortesia, 33 fatture estere (già sistemate), 27 estratti e F24 pregressi doppi: hanno già una destinazione (in `99 Copie da eliminare` o `01 Fatture`) e li sposta il gestionale dalla vista `drive_da_spostare`.
- **1.512 senza categoria**: sono quelli da classificare. In dettaglio: 1.401 «testo letto ma tipo da riconoscere», 61 «non è un estratto BPM o BNL», 31 F24 non letti (tributi non quadrano o data non letta), 11 cedolini con più dipendenti nello stesso PDF, 8 estratti già presenti da altri file.
- Di questi 1.512, **1.400 stanno fisicamente nel Vecchio Drive** (`DA ELABORARE`, `ARRETRATO`, `ELABORATE`, `ERRORI` e relative sottocartelle); gli altri 112 non li ho ancora localizzati.

## 2. Cosa ho provato
Raggruppati i 1.401 per l'inizio del testo (come per i «giri di riconoscimento» già confermati): **non c'è un gruppo dominante**. I 45 gruppi più grandi coprono meno di 400 PDF; il più grande ne ha 34. La coda è lunga e molto varia.

Una prima divisione per parole chiave (indicativa, **non va usata per archiviare**):
Camera di Commercio e PEC ~337, fatture e ricevute ~311, Agenzia Entrate e riscossione ~175, INPS e INAIL ~164, contratti e polizze ~114, banca ~104, utenze ~52, F24 ~39, personale ~14, altro ~193, senza testo 4. Le parole chiave si sovrappongono (per esempio «PEC» compare in molti testi che non sono PEC).

## 3. Gruppi chiari (proposta di «quarto giro» di riconoscimento)
Intestazioni riconoscibili con certezza, circa 250 PDF in tutto:

| Gruppo | Circa | Destinazione proposta |
|---|---|---|
| Registri dei corrispettivi | 15 | `07 Società/Contabilità/Registri` |
| Bollette e ricevute di utenze (intestazioni «N° cliente», «rif. bolletta», acqua, luce) | 45 | `07 Società/Utenze` |
| Sanzioni e contenzioso (Giudice di Pace, Tribunale, Commissione tributaria, Polizia municipale, ricevuta servizi del Comune) | 25 | `04 Tributi e contributi/Verbali e sanzioni` |
| «Richiesta di assistenza» e comunicazioni AdE | 6 | `04 Tributi e contributi/Avvisi bonari e AdE` |
| Modelli di pagamento con codice a barre «B…» | 10 | `04 Tributi e contributi/F24/Modelli` |
| Rate «N. rata … scadenza rata» e dilazioni | 6 | `04 Tributi e contributi/INPS/Dilazioni` (da verificare) |
| Schede tecniche prodotto | 5 | `08 Laboratorio/Schede tecniche Lotti` |
| Contratti individuali di lavoro | 7 | `05 Personale/Contratti` |
| Polizze e agenzia assicurativa | 7 | `07 Società/Auto e noleggio` (da verificare) |
| Offerte e listini dei fornitori (alimentari e attrezzature) | circa 40 | `06 Fornitori/Solleciti e interessi` o area nuova «Offerte e listini» |
| RAI, SIAE, Regione Campania | 15 | `07 Società/Utenze` o `PEC e comunicazioni` |
| Lettere del commercialista | 4 | `07 Società/PEC e comunicazioni` |

Ogni riga ha bisogno del tuo «ok» alla tabella, come per i giri precedenti. Per i gruppi «da verificare» servono 3 o 4 esempi letti da te.

## 4. Il resto (circa 1.250 PDF)
Non ha un modello ripetibile. Propongo di **non archiviarlo per parole chiave** (rischio di PDF nel posto sbagliato) e di:
1. lasciarlo nel `Vecchio Drive - ancora da leggere` (dove già sta);
2. leggerlo in più giri, per gruppo, man mano che aggiungiamo regole confermate;
3. per quello senza gruppo, decidere se serve davvero ordinarlo (molti sono lettere e documenti d'archivio senza effetto contabile).

## 5. Proposta (serve il sì del titolare)
1. Applicare il quarto giro ai gruppi chiari della tabella (nuova versione di `classifica_testo`, solo per i documenti già letti; i file si spostano poi con la vista `drive_da_spostare`).
2. Lasciare gli altri nel Vecchio Drive e non spostarli.
3. Localizzare i 112 PDF che non stanno nel Vecchio Drive.
