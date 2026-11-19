# Lettura delle stampe «BILANCIO 4 SEZIONI» con le colonne del PDF (19/11/2026)

Perché: nelle stampe 2017, 2019 e 2021 il testo semplice (`documenti_testo`) mescola le due colonne (attività/passività, costi/ricavi) e le righe dei partitari, e `bilancio4_leggi()` non quadra. Con le colonne del PDF (`pdftotext -layout`) il lato di ogni conto è certo.

Passi usati:
1. scarica il PDF da Drive (strumento Drive del connettore) e fai `pdftotext -layout file.pdf file.txt`;
2. `leggi_layout.py file.txt` (stampe 2017 e 2021: colonne Conto/Part./Descrizione) oppure `leggi_2019.py file.txt` (stampa 2019, altro software, importi senza punti): stampano le somme dei conti principali per lato e i totali scritti nel documento: devono coincidere;
3. carica le righe con la funzione `bilanci-importa` (header `x-chiave` = `impostazioni.chiave_caricamento`, da impostare per il tempo del caricamento e poi riportare a vuota): corpo `{ "documento": "<uuid>", "righe": [{riga, lato, sezione, codice, livello, descrizione, nr, rt, fi}] }`. La funzione del database `bilancio4_importa` rifiuta tutto se la somma dei conti principali non coincide con i totali stampati nel documento (stesso controllo di `bilancio4_leggi`).

I partitari (clienti e fornitori con il loro numero nelle stampe 2021) non vengono salvati: la pagina Bilancio mostra solo i conti.
