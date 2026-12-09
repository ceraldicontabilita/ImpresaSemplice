# TRD: con quali pezzi è montato

[Regole comuni](../AGENT_RULES.md) · [Indice dei documenti del progetto](README.md)

Chi sceglie i pezzi: i pezzi tecnici li sceglie Claude; il titolare decide le regole del dominio. Una scelta tecnica non cambia una regola.

| Pezzo | Cosa è | Dove sta |
| --- | --- | --- |
| Sito | HTML e JavaScript statici, un solo blocco costruito da `src/` in `public/` | `src/js`, `src/css`, `strumenti/costruisci_sito.js`; pubblicato su Render |
| Database | Postgres su Supabase con RLS; i permessi si controllano sempre sul server (`ammesso()`) | `supabase/migrations` |
| Funzioni | Edge Functions per posta, estratti, fatture, cedolini, PayPal, SumUp | `supabase/functions` |
| Pianificazione | `pg_cron`: letture della posta e dei connettori, controlli notturni | tabella `cron.job` |
| Originali | Bucket privato `archivio-originali` in Supabase Storage | [percorso dei documenti](../PERCORSO_DOCUMENTI.md) |
| Connettori | Gmail, PayPal, SumUp, Nexi, estratti BPM | Edge Functions e cron |

## Regole tecniche
- Il sito non si modifica in `public/`: si cambia `src/` e si ricostruisce ([build](../../src/LEGGIMI.md)).
- Ogni modifica passa da una pull request e da `bash strumenti/controlla.sh`.
- Lo schema cambia solo con una migrazione versionata. Una migrazione non applicata non si descrive come esistente.
- Un solo motore per funzione e un solo writer per dato ([domini](../AGENT_RULES.md)).
- Le letture automatiche sono idempotenti: rileggere non duplica.
- Gli originali si aprono solo dalle copie verificate in Storage.
