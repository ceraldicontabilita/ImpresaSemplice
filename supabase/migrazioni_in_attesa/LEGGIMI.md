# Migrazioni in attesa

Questi file NON sono ancora applicati al database. Sono i listini del catalogo bar (luglio 2026) dei fornitori Emilio Cristiani (resto), Enoteca Dante, Eureka, Europa 23, F.lli Fiorentino, Rondinella, Saima, Siro, Sud Ingrosso e Top Spina. Dati indicativi, da confermare.
Per applicarli: eseguire i file in ordine (0257, 0258, 0259) con `apply_migration`, poi spostarli in `supabase/migrations/`. Sono idempotenti (non duplicano le righe).
Dopo l'applicazione: verificare i totali per fornitore con la query di controllo (numero di righe e somma dei prezzi) contro `controllo_listini` della sezione 4 di `docs/HANDOFF.md`.
