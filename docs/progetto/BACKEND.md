# Schema del back-end

[Regole comuni](../AGENT_RULES.md) · [Indice dei documenti del progetto](README.md)

Lo schema vero è nel database: si legge da lì (`information_schema`) e dalle migrazioni. Qui c'è solo la mappa dei domini. Le relazioni ammesse sono nell'[albero delle relazioni](../ALBERO_RELAZIONI.md).

| Dominio | Tabelle principali |
| --- | --- |
| ERP, fatture | `fatture`, `fatture_estere`, `fatture_estere_autofatture`, `soggetti`, `corrispettivi` |
| ERP, banca e cassa | `movimenti_banca`, `estratti`, `prima_nota`, `banca_collegamenti` |
| Fisco | `f24_unici`, `f24_movimenti`, `tributi_fascicolo`, `riscossione_rate` |
| HR | `cedolini`, `partitario_stipendi` |
| Lotti | `articoli_fornitore`, `nomi_nostri`, `lotti_fornitori`, `lotti`, `ricette`, `produzioni`, `haccp_registrazioni` |
| Piattaforma | documenti e originali, `promemoria_titolare`, `cron.job` |

## Regole di schema
- Ogni fatto ha una sola fonte e un solo writer; gli altri domini leggono o collegano un ID.
- Gli ID nuovi nascono dal database, mai da `max(id)+1`.
- RLS su ogni tabella; i permessi si controllano sul server.
- Le viste e le funzioni di lettura (`cose_da_guardare()`, `da_caricare()`) leggono e non scrivono.
- Per aggiungere una tabella o un legame si segue [l'unico modo descritto nell'albero](../ALBERO_RELAZIONI.md).
