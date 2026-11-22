-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114090630): applicata ma non salvata nel repository quando fu eseguita.
-- Dopo il riordino le cartelle si chiamano «99 Copie da eliminare» e «01 Fatture/Estere»: le due funzioni che
-- rimettono «da spostare» i file già spostati controllavano ancora i vecchi nomi e li riaprivano ogni 5 minuti.
do $$
declare v text;
begin
  v := pg_get_functiondef('public.riconosci_cortesia()'::regprocedure);
  if position('not like ''Copie da eliminare/%''' in v) = 0 then raise exception 'riconosci_cortesia: marcatore non trovato'; end if;
  v := replace(v, 'not like ''Copie da eliminare/%''', 'not like ''99 Copie da eliminare/%''');
  execute v;

  v := pg_get_functiondef('public.leggi_fatture_estere(integer)'::regprocedure);
  if position('not like ''Documenti/Fatture estere%''' in v) = 0 then raise exception 'leggi_fatture_estere: marcatore non trovato'; end if;
  v := replace(v, 'not like ''Documenti/Fatture estere%''', 'not like ''01 Fatture/Estere%''');
  v := replace(v, 'not like ''Copie da eliminare/%''', 'not like ''99 Copie da eliminare/%''');
  execute v;
end $$;