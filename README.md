# ImpresaSemplice

Nuovo gestionale, indipendente da GestionaleCloud.

- **Database**: progetto Supabase «ImpresaSemplice» (Francoforte). Tabelle vere con vincoli:
  documenti (un originale una volta sola, SHA-256), soggetti (partita IVA), fatture, righe, IVA, scadenze.
- **Dati**: solo dagli originali di Drive (XML/PDF). Niente copiato dal vecchio database.
- **Lettura di Drive**: funzione Supabase `drive-fatture` (sola lettura), chiamata dal database a intervalli.
  Il lettore degli XML è la funzione SQL `public.carica_fattura_xml`: tutto o niente per ogni file.
- **Pagine**: `public/index.html`, sito statico su Render. Accesso con email e password (Supabase Auth);
  legge solo chi è in `public.utenti_ammessi`. Nessuna chiave segreta nelle pagine.

Le migrazioni SQL e il codice della funzione `drive-fatture` oggi stanno nel progetto Supabase
(cronologia delle migrazioni e funzioni): vanno ancora copiati in questo deposito.
