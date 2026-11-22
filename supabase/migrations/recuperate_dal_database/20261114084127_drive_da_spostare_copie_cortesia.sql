-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114084127): applicata ma non salvata nel repository quando fu eseguita.
do $$ declare v text; begin
v := pg_get_viewdef('drive_da_spostare'::regclass);
v := replace(v, 'ELSE ((''Documenti/''::text || d.categoria)', 'WHEN ''Fatture - copie di cortesia senza XML''::text THEN ''01 Fatture/Copie di cortesia senza XML''::text ELSE ((''Documenti/''::text || d.categoria)');
execute 'create or replace view drive_da_spostare as ' || v;
end $$;