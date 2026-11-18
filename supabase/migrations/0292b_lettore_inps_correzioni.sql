-- 0292b: correzioni del lettore delle comunicazioni INPS (inps_comunicazione_leggi): protocollo «INPS_<cifre>» e elenco chiuso dei tipi «INPS-CPC Lista …».
-- Applicata sul database il 17/11/2026 da un'altra sessione; salvata qui il 18/11/2026 dal testo registrato in supabase_migrations.schema_migrations.
-- Nota: il file 0292 del deposito contiene già queste correzioni (la funzione è uguale a quella sul database): questo passo resta per avere gli stessi
-- passi registrati sul database e si può rieseguire senza effetti (le sostituzioni non trovano più il vecchio testo).
do $$
declare d text;
begin
  d := pg_get_functiondef('public.inps_comunicazione_leggi(text)'::regprocedure);
  d := replace(d, 'Protocollo Numero (\S+)', 'Protocollo Numero (INPS_[0-9]+)');
  d := replace(d, '^INPS-CPC Lista (.*?) (Progressivo|Anno|Codice|Aliquota|Denominazione|Tipo)', '^INPS-CPC Lista (Inadempienze|F24|Aliquote Contributive|Commitenti|Fondi Interprofessionali|Info Camere)');
  execute d;
end $$;
