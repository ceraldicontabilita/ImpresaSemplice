-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114064650): applicata ma non salvata nel repository quando fu eseguita.
DO $$
DECLARE v text; v2 text; marker text := 'ELSE ((''Documenti/''::text || d.categoria)';
BEGIN
  v := pg_get_viewdef('public.drive_da_spostare'::regclass);
  IF position(marker in v) = 0 THEN RAISE EXCEPTION 'marker non trovato'; END IF;
  v2 := replace(v, marker,
    'WHEN ''Fornitori - estratti conto''::text THEN ''06 Fornitori/Estratti conto''::text ' ||
    'WHEN ''Fornitori - solleciti e interessi''::text THEN ''06 Fornitori/Solleciti e interessi''::text ' ||
    'WHEN ''Acquisti online - ricevute''::text THEN ''06 Fornitori/Acquisti online''::text ' || marker);
  EXECUTE 'CREATE OR REPLACE VIEW public.drive_da_spostare AS ' || v2;
END $$;