-- Rate di rateizzo precedenti al 02/10/2017 dichiarate pagate dal titolare (06/12/2026)
-- Per queste rate non esistono estratti conto (il database parte dal 02/10/2017) e non c'e' nessun documento.
-- Il titolare ha dichiarato che sono tutte pagate: 59 rate, 24.585,06 euro.
--   piano 313922: 26 rate (16.035,51), piano 325328: 24 rate (6.745,34), piano 396164 (INPS): 9 rate (1.804,21).
-- Si aggiunge una voce allo storico delle dichiarazioni manuali. Lo stato resta 'da_associare':
-- la dichiarazione NON e' una prova di pagamento (vedi 20261203062646_riscossione_esito_manuale.sql).
-- Applicato sul database il 06/12/2026 con execute_sql, non con questa migrazione: non e' registrato in
-- supabase_migrations.schema_migrations. Il file e' idempotente (salta le rate gia' dichiarate).
-- L'autore e' vuoto: la funzione riscossione_dichiara_rata richiede un utente collegato dall'app.

update public.riscossione_rate r
set dichiarazioni_pagamento = r.dichiarazioni_pagamento || jsonb_build_array(jsonb_build_object(
  'esito', 'pagata',
  'autore', null,
  'origine', 'dichiarato dal titolare',
  'nota', 'Rata precedente al 02/10/2017: estratto conto non disponibile. Pagamento dichiarato dal titolare il 06/12/2026, senza documento.',
  'registrato_il', clock_timestamp()
))
where r.stato = 'da_associare'
  and r.protocollo in ('313922', '325328', '396164')
  and r.scadenza < date '2017-10-02'
  and jsonb_array_length(r.dichiarazioni_pagamento) = 0;
