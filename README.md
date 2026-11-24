# ImpresaSemplice

Nuovo gestionale, indipendente da GestionaleCloud.

- **Database**: progetto Supabase «ImpresaSemplice» (Francoforte). Tabelle vere con vincoli:
  documenti (un originale una volta sola, SHA-256), soggetti (partita IVA), fatture, righe, IVA, scadenze.
- **Dati**: solo dagli originali di Drive (XML/PDF). Niente copiato dal vecchio database.
- **Lettura di Drive**: funzione Supabase `drive-fatture` (sola lettura), chiamata dal database a intervalli.
  Il lettore degli XML è la funzione SQL `public.carica_fattura_xml`: tutto o niente per ogni file.
- **Pagine**: `public/index.html`, sito statico su Render. [Apri ImpresaSemplice](https://impresasemplice.onrender.com/). Accesso con email e password (Supabase Auth);
  legge solo chi è in `public.utenti_ammessi`. Nessuna chiave segreta nelle pagine.

Il codice del database sta in `supabase/migrations/`; le funzioni (lettori di Drive, posta, pagamenti, banco e albergatore) in
`supabase/functions/`, per esempio `drive-fatture`, `drive-p7m`, `drive-leggi-altri`. Gli strumenti per i cedolini sono in `strumenti/`.
L'elenco di tutti i documenti è in `docs/INDICE.md`. Fa fede quello che è applicato nel progetto Supabase:
ogni modifica va applicata lì e salvata qui nello stesso passo.

Regole di lavoro: dati solo dagli originali; il dato mancante resta vuoto, mai zero;
ogni area si chiude quando i totali coincidono con gli originali; una modifica per volta, con la prova.
