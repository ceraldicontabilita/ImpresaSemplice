# ImpresaSemplice — istruzioni per ogni nuova chat

Prima di qualsiasi azione leggi, in quest'ordine:
1. `docs/HANDOFF_2026-11-15.md` (o il file `docs/HANDOFF_*.md` più recente): stato del lavoro, regole pratiche, cose da fare.
2. `docs/AGENT_RULES.md`: regole del progetto.
3. Le ultime sezioni di `docs/REGISTRO_RIORDINO.md`: cosa è stato fatto e perché.

Regole che non si cambiano: rispondere in italiano semplice (il titolare legge dal telefono); niente `drop`/`delete`/`truncate`/`revoke` sul database senza il sì del titolare; ogni modifica al database salvata in `supabase/migrations/`; a fine lavoro aggiornare il registro e, se la chat è lunga, scrivere un nuovo `docs/HANDOFF_<data>.md`.
