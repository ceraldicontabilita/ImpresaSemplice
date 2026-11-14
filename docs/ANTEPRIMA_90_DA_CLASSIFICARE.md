# Anteprima: area 90 Da classificare (14/11/2026)

Stato: **applicata il 14/11/2026** (vedi `REGISTRO_RIORDINO.md`, «Area 90 Da classificare»). Solo conteggi, nessun dato personale.

## 1. Cosa c'è oggi in `Conservati da classificare`
Cartella `1gYlU1XqxAzxmHlzIB0-AM3OCsupGWXWU` (creata l'11/11, 05:58), con quattro sottocartelle:

| Sottocartella | Id | Contenuto noto al database |
|---|---|---|
| `Estratti che non quadrano` | `1QTOssPbXRW57iKC3D07H-LRTd4dUNl10` | 10 PDF (estratti conto non riconosciuti) |
| `XML` | `15RhDLoLPX-hUU1CZ2YsKNJNKgGMqhVGX` | 131 file XML (non fatture: es. sconti merce e arrotondamenti) |
| `PDF` | `1qY9uk4dZEAzpsTuAOdW1GFTjCBqCV_ZJ` | 0 registrati |
| `Corrispettivi non letti` | `1jpygitAAP5TySSc7XPL3FzMGHR8vP5Hv` | 0 registrati |

La ricerca per cartella genitore restituisce vuoto per due di queste (difetto già noto): il conteggio vale quello del database, non è verificato file per file su Drive.

## 2. Destinazione: già esiste
`90 Da classificare` (id `16AjnFfg2feOPje9EjWZYHlncoxHfEP9-`, creata il 13/11 sera), **vuota**, senza sottocartelle. Non è registrata in `cartelle_drive`.

## 3. Cosa NON è area 90 (verificato)
Il database segna ancora 2.411 documenti col tipo «da classificare», ma quasi tutti hanno già una destinazione o stanno altrove:
- 1.538 PDF non ancora spostati: **stanno nel vecchio Drive** (`DA ELABORARE` 568, `ARRETRATO` 406, `ELABORATE` 206, `ERRORI` 149 e altre cartelle minori). Appartengono a «Vecchio Drive - ancora da leggere», non all'area 90.
- 77 documenti «Da verificare» sono cedolini precedenti al 2023: vanno in `Cedolini paga storici` (già gestiti).
- Il resto (copie identiche, scansioni senza testo, banca, tributi) è già stato spostato nelle rispettive aree.
- 26+ fatture estere: residuo dell'area 01.

## 4. Proposta (serve il sì del titolare)
1. Spostare le 4 sottocartelle dentro `90 Da classificare`, intere, con lo stesso nome (nessuna omonima da rinominare: la destinazione è vuota).
2. Lasciare `Conservati da classificare` vuota, rinominata «Conservati da classificare (vuota, vecchia)». Nessuna cancellazione.
3. Registrare le cartelle in `cartelle_drive`, aggiornare `drive_file.spostato_in` (131 XML) e `drive_pdf.spostato_in` (10 PDF).
4. I 1.538 PDF del vecchio Drive si trattano nella sua area, con una sua anteprima.
