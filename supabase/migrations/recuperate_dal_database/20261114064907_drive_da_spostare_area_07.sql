-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114064907): applicata ma non salvata nel repository quando fu eseguita.
DO $$
DECLARE v text; v2 text; marker text := 'ELSE ((''Documenti/''::text || d.categoria)';
BEGIN
  v := pg_get_viewdef('public.drive_da_spostare'::regclass);
  IF position(marker in v) = 0 THEN RAISE EXCEPTION 'marker non trovato'; END IF;
  v2 := replace(v, marker,
    'WHEN ''Camera di Commercio''::text THEN ''07 Società/Camera di Commercio''::text ' ||
    'WHEN ''PEC e comunicazioni''::text THEN ''07 Società/PEC e comunicazioni''::text ' ||
    'WHEN ''Utenze''::text THEN ''07 Società/Utenze''::text ' ||
    'WHEN ''Auto e noleggio''::text THEN ''07 Società/Auto e noleggio''::text ' ||
    'WHEN ''Contabilità - registri''::text THEN ''07 Società/Contabilità/Registri''::text ' ||
    'WHEN ''Contabilità - schede contabili''::text THEN ''07 Società/Contabilità/Schede contabili''::text ' || marker);
  EXECUTE 'CREATE OR REPLACE VIEW public.drive_da_spostare AS ' || v2;
END $$;