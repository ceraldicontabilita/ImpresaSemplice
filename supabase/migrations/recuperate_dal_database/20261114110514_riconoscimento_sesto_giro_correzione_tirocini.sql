-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114110514): applicata ma non salvata nel repository quando fu eseguita.
do $mig$
declare
  d text := pg_get_functiondef('public.classifica_testo(text,text)'::regprocedure);
  vecchio text := $v$'tirocinio extracurriculare|tirocinante|Da\.Dif\. Consulting' then 'Tirocini'$v$;
  nuovo text := $n$'tirocinio extracurriculare|tirocinante|Da\.Dif\. Consulting' and regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') !~ 'Cedente/prestatore' then 'Tirocini'$n$;
begin
  if position(vecchio in d) = 0 then raise exception 'regola tirocini non trovata'; end if;
  execute replace(d, vecchio, nuovo);
end $mig$;