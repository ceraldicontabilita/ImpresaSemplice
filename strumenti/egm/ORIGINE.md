# Elephant-Goldfish Model (EGM): copia nel gestionale

- Origine: https://github.com/google/elephant-goldfish-model, commit `70406c4d22cc7ea8299637c2c5b44625c48b3f08` (versione plugin 0.1.1), licenza Apache-2.0 (vedi `LICENSE`).
- Copiata il 20/11/2026 su richiesta del titolare («lo voglio tenere nel gestionale»). Non è modificata: sono stati lasciati fuori solo il sito (`site/`), i test e i file di guida non necessari.
- Cosa fa: con «Elephant» (chi conosce il progetto) si scrive la specifica del lavoro prima del codice; con i revisori «Goldfish» (senza la conversazione precedente) si controlla la specifica. Comandi: `/egm:egm-draft`, `/egm:egm-review`, `/egm:egm-review-loop`, `/egm:egm-drift-report`, `/egm:egm-bootstrap`, `/egm:egm-lite`, `/egm:egm-brainstorm`, `/egm:egm-resolve`.
- Come usarla senza installarla: avviare Claude Code con `claude --plugin-dir strumenti/egm`. Per attivarla in modo fisso in tutte le sessioni serve il consenso del titolare a modificare `.claude/settings.json` (non fatto: l'installazione automatica è stata bloccata dal controllo di sicurezza).
- Per aggiornarla: rifare la copia da GitHub e cambiare il commit qui sopra.
