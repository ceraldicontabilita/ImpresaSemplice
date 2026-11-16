# ImpresaSemplice: istruzioni per ogni nuova chat

**Rispondi sempre in italiano**, con frasi brevi e semplici: il titolare legge dal telefono.

Il lavoro non riparte da capo: tutto quello che è stato fatto è salvato nel database, su Drive e nei file `docs/`. Prima di qualsiasi azione:
1. apri `docs/INDICE.md`: dice quali file sono in uso e quali sono storici;
2. leggi il file `docs/HANDOFF_*.md` più recente (oggi `docs/HANDOFF_2026-11-16.md` per gli stipendi; `docs/HANDOFF_2026-11-15.md` resta valido per documenti, tributi e regole generali) e segui la sua sezione 1 per gli altri file da leggere;
3. verifica lo stato con le query indicate nel passaggio di consegne;
4. riprendi dalle cose da fare indicate lì, senza rifare le analisi già fatte.

Regole che non si cambiano:
- mai `drop`, `delete`, `truncate`, `revoke` sul database (la conferma non arriva sul telefono e il connettore si blocca);
- ogni modifica al database va salvata anche in `supabase/migrations/`;
- le domande per il titolare vanno in `promemoria_titolare` e in `docs/PROMEMORIA_APERTI.md`;
- a fine lavoro aggiorna `docs/REGISTRO_RIORDINO.md`, fai commit e push su `main` (se la sessione ha un ramo assegnato, lavora su quello e apri una pull request; i rami si cancellano a mano su GitHub) e,  se la chat è lunga, scrivi un nuovo `docs/HANDOFF_<data>.md`.
