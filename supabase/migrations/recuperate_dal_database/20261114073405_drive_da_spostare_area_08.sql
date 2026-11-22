-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114073405): applicata ma non salvata nel repository quando fu eseguita.
do $$ declare v text; begin
v := pg_get_viewdef('drive_da_spostare'::regclass);
v := replace(v, 'ELSE ((''Documenti/''::text || d.categoria)', 'WHEN ''HACCP - temperature''::text THEN ''08 Laboratorio/HACCP temperature''::text WHEN ''Lotti - schede tecniche''::text THEN ''08 Laboratorio/Schede tecniche Lotti''::text ELSE ((''Documenti/''::text || d.categoria)');
execute 'create or replace view drive_da_spostare as ' || v;
end $$;