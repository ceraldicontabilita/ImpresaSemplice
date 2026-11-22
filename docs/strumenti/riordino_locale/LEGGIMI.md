# Script del riordino della cartella locale (22/11/2026)

Sul PC (shell del dispositivo, a giri di 100 secondi, riprendono da dove erano):
- `inventario` (elenco file con dimensione e data), `impronte` (sha256 di ogni file), `testi` (testo dei file che il gestionale non conosce): vedi `docs/RIORDINO_CARTELLA_LOCALE.md`.
- `sposta` e `verifica`: eseguono `_INDICE_CENSIMENTO/piano.tsv` (rename, mai copia o cancellazione) e controllano che ogni file sia arrivato.

Nel contenitore:
- `piano.py`: decide la cartella di ogni file dal contenuto (impronta → `censimento_contenuto`; testo → regole sul testo, `classifica_testo`, `cartella_di_categoria` eseguite su un Postgres locale con le stesse funzioni del database). Il nome del file non è mai usato.
