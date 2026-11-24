-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114074339): applicata ma non salvata nel repository quando fu eseguita.
do $$ declare v text; begin
v := pg_get_viewdef('drive_da_spostare'::regclass);
v := replace(v, '''File personali/', '''95 File personali/');
v := replace(v, '''Copie da eliminare/', '''99 Copie da eliminare/');
execute 'create or replace view drive_da_spostare as ' || v;
end $$;