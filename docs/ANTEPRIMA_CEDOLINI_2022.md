# Anteprima: cedolini 2022 in «Cedolini precedenti al 2023»

Stato: **anteprima, nessuna scrittura**. `cedolini_elenco` non è stato toccato. Solo conteggi: nessun nome, codice fiscale o importo in questo documento. Dati del 13/11/2026.

## 1. Da dove si legge

Non serve scaricare i PDF: il testo di tutti i 3.571 file della cartella è già nel database (`documenti_testo`, collegato da `documenti_posizioni.drive_id`). I file si trovano con `drive_pdf.spostato_in like 'Copie da eliminare/Cedolini precedenti al 2023%'`.

## 2. Due formati

| Formato | Come si riconosce | File | Stato della lettura |
|---|---|---|---|
| A (Zucchetti) | il testo comincia con «LIBRO UNICO DEL LAVORO» | 3.200 circa, anni 2011–2022 | periodo, codice fiscale e nominativo letti sempre; netto letto bene solo per 2021 e 2022 |
| B (altro) | tutto il resto | 357, di cui 270 con «2022» nel nome | **non ancora letto** |

Nel formato A, per gli anni 2011–2020 la riga del netto ha un'altra forma: il parser attuale non la legge (netto trovato in meno del 6% dei file).

## 3. Regola di quadratura (formato A)

netto = totale competenze − totale trattenute − arrotondamento precedente + arrotondamento attuale

I due arrotondamenti sono i primi due numeri sulla riga sotto «TOTALE NETTO». È questo che spiegava la differenza di 0,40 € vista nella sessione precedente: non era un errore.

Esito sui file con periodo 2022 letto dal testo (381 file): netto letto in 378; la regola quadra in 367 (354 con arrotondamenti, 13 senza); restano 14 da guardare a mano.

## 4. Cosa c'è davvero per il 2022

I file sono molti più dei cedolini: lo stesso cedolino compare in media 7 volte (file diversi, stesso contenuto).

Formato A, per mese (cedolino = codice fiscale + mese):

| Mese 2022 | Cedolini | File | Un solo netto, quadra | Più netti diversi | Già in `cedolini_elenco` |
|---|---|---|---|---|---|
| Gennaio | 12 | 83 | 2 | 10 | 0 |
| Febbraio | 12 | 71 | 11 | 1 | 0 |
| Ottobre | 1 | 2 | 1 | 0 | 0 |
| Novembre | 14 | 141 | 9 | 5 | 0 |
| Dicembre | 12 | 84 | 1 | 11 | 2 |

«Più netti diversi» vuol dire che per la stessa persona e lo stesso mese ci sono file con netti differenti. Può essere una correzione («Variante», 11 casi a novembre), oppure due documenti distinti con la stessa intestazione (a dicembre quasi certamente la tredicesima; a gennaio da capire). Vanno separati prima di qualsiasi inserimento.

Marzo–ottobre 2022: i file ci sono (270 nel formato B, con i mesi da marzo a ottobre nel nome), ma non sono ancora letti. Il «vuoto» di gennaio–novembre 2022 quindi non è un vuoto di documenti: è un vuoto di lettura.

## 5. Prossimi passi

1. Formato A 2022: distinguere mensile, tredicesima e varianti; poi elenco proposto (una riga per cedolino) da mostrare al titolare.
2. Formato B: studiare il testo (24 file su 79 «Busta paga» sono multipagina) e scrivere il secondo parser con la stessa verifica di quadratura.
3. Formato A 2011–2020: adattare la lettura del netto.
4. Confronto con il file di riferimento (181 cedolini per il 2022).
5. Solo dopo il sì del titolare: inserimento. `cedolini_elenco` è una vista: si scrive nella tabella `cedolini`.
