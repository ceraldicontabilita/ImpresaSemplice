# ImpresaSemplice

Gestionale Ceraldi Group per contabilità, personale, Menu, Lotti e B&B. [Apri il gestionale](https://impresasemplice.onrender.com/).

- [Documentazione operativa](AGENTS.md)
- [Regole del progetto](docs/AGENT_RULES.md)
- [Archivio e acquisizione documenti](docs/AGENT_RULES.md#percorso-dei-documenti)
- [Sorgenti e build](docs/PROGETTO.md#codice-del-sito-tappa-1-della-riprogettazione-23112026)

Il sito gira su Render. Supabase gestisce accessi, dati e archivio degli originali caricati dal gestionale. Le migrazioni sono in `supabase/migrations/` e le Edge Functions in `supabase/functions/`.
