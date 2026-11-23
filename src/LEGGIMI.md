# Codice del sito (tappa 1 della riprogettazione, 23/11/2026)

Il sito non si modifica più in `public/index.html` (solo per l'HTML delle pagine). Il codice sta qui:

- `src/js/NN-nome.js`: un file per sezione (la prima riga è il commento `// ── Nome ──`). L'ordine dei numeri conta: i file sono incollati uno dopo l'altro dentro un solo blocco `(() => { … })()`, con le stesse variabili condivise di prima.
- `src/css/stile.css`: lo stile.

Dopo ogni modifica:

```bash
node strumenti/costruisci_sito.js            # scrive public/app.js, public/stile.css e il numero di versione in public/index.html
node strumenti/costruisci_sito.js --controlla  # esce con errore se public/ non corrisponde a src/
```

Si committano insieme `src/` e i file costruiti in `public/` (app.js, stile.css, index.html). Non si modificano a mano `public/app.js` e `public/stile.css`.
Per aggiungere un file: usare il numero giusto nell'ordine (es. `45b-nome.js` va dopo `45-…`). I nomi si ordinano come testo.
