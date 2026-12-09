# Piano di implementazione: l'ordine in cui si costruisce

[Regole comuni](../AGENT_RULES.md) · [Indice dei documenti del progetto](README.md)

Vale per ogni nuova pagina o funzione. Piccoli passi, ognuno da collaudare. Lo stato dei lavori aperti sta solo in [HANDOFF.md](../HANDOFF.md): questo file non contiene cronaca.

1. **Scheda prima del codice.** Si scrive la scheda della pagina in `docs/pagine/schede.json` (scopo, chi, dati letti e scritti, scaletta operativa) e si lancia `node strumenti/genera_schede_pagine.js`.
2. **Tabelle.** Migrazione in `supabase/migrations`, con RLS e legami nell'albero delle relazioni. Si prova su dati veri.
3. **Lettura.** Funzione o vista di sola lettura. Si prova su dati veri, non su una lista vuota.
4. **Schermata.** Si costruisce in `src/js` con il design system esistente e si controlla a 390 px e alle altre larghezze.
5. **Scrittura.** Solo con il writer canonico, conferma esplicita per importi, cancellazioni, invii e pubblicazioni.
6. **Controlli.** `node strumenti/costruisci_sito.js`, `bash strumenti/controlla.sh`, verifica dei dati toccati.
7. **Pull request.** Commit di `src/` e `public/` insieme; documentazione aggiornata; poi unione a `main`.
