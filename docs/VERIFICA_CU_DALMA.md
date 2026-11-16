# Verifica Certificazioni Uniche contro i cedolini: D'Alma Vincenzo (16/11/2026)

Metodo: la CU dice quanto è stato dichiarato all'INPS e al fisco per l'anno. Si sommano i cedolini che abbiamo (imponibile previdenziale e contributi trattenuti) e si confronta con la CU. Se i totali tornano, abbiamo tutti i cedolini.

| Anno di reddito | CU: imponibile INPS | Cedolini: imponibile | CU: contributi lavoratore | Cedolini: contributi | Esito |
|---|---|---|---|---|---|
| 2020 (CU 2021) | 1.258,00 | 1.258,00 | 117,51 | 117,51 | Tornano al centesimo (5 buste: set, ott, nov, dic, tredicesima) |
| 2021 (CU 2022) | 9.024,00 | 9.024,00 | 842,83 | 842,83 | Tornano al centesimo (13 buste) |
| 2022 (CU 2023) | 14.972,00 | 14.980,00 | 1.402,87 | 1.397,40 | Differenza piccola: +8 € di imponibile, −5,47 € di contributi |

Altri dati delle CU (reddito, ritenute IRPEF, TFR): 2020 reddito 1.125,62, TFR 88,86; 2021 reddito 8.174,77, ritenute 392,81, TFR 751,51; 2022 reddito 13.721,51, ritenute 1.276,00, TFR 1.152,46.

## Cosa è emerso
- 2020 e 2021: nessun cedolino mancante. I netti dell'Excel (colonna «Busta») coincidono con i netti dei LUL mese per mese.
- 2022: marzo-ottobre sono nel formato vecchio. Mancava la **quattordicesima 2022** (netto 723 €, imponibile 1.036 €): non era tra i netti letti (`lul_vecchi_netti`), ma è nell'Excel (giugno 2022: 1.780 € = 1.057 + 723). Con la quattordicesima i totali tornano alla CU.
- Marzo-agosto 2022: nei PDF c'erano altre buste con il codice fiscale di D'Alma nel testo, ma sono di **Vespa Vincenzo** (stesso PDF con più dipendenti: nome «VESPA VINCENZO» sulla busta e netti uguali ai bonifici di Vespa). D'Alma ha una sola busta al mese. Errore mio, corretto il 16/11/2026.
- Gennaio 2022: due fogli (netti 133 € e 662 €). La CU torna con quello da 133 €. Anche il foglio da 662 € (anticipazioni CIG) non è nella CU.
- Dicembre 2022: la busta ha 1.300 € di acconto trattenuto, per questo l'Excel dà 3.098 € (852 + 946 + 1.300).
- Attenzione per le prossime verifiche: molti PDF contengono le buste di più dipendenti. Contare solo le buste con il nome e il codice fiscale del dipendente nella stessa pagina.
