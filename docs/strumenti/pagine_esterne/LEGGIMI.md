# Prove delle pagine fuori dal gestionale (24/11/2026)

Pagine: `portale.html` (collaboratori), `banco.html`, `albergatore.html`, `magazzino.html`, `ospite.html`, `carta.html`. Non hanno il login Google: entrano con PIN o con un codice.

- `online.js`: apre le pagine pubblicate (https://impresasemplice.onrender.com) a 390, 768 e 1280 px: errori JavaScript, risposte di rete, scorrimento laterale, testi rotti. La carta (`carta.html`) e il buono dell'ospite usano il database vero.
- `portale.js`, `banco.js`, `albergatore.js`: dopo il PIN, con risposte finte della funzione del server (stesse forme dei dati veri), aprono tutte le schede e provano a 390, 768 e 1280 px. Server locale su `public/`, porta 8790: `python3 -m http.server 8790` poi `node portale.js`.
- Si guarda sempre anche uno screenshot a 390 px: un testo spezzato lettera per lettera non lo trova nessun controllo automatico.
- I PIN veri non si usano mai: la funzione del server è finta nelle prove.
