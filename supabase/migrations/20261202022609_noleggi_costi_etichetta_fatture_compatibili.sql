-- Corregge il carattere Unicode nell'esito delle fatture compatibili.
set local search_path = pg_catalog;
do $$
declare
  definizione text := pg_get_viewdef('public.noleggi_costi_verificati'::regclass);
  testo_da_correggere text := 'pi' || chr(65533) || ' fatture compatibili';
begin
  if strpos(definizione, testo_da_correggere) > 0 then
    execute 'create or replace view public.noleggi_costi_verificati with (security_invoker = true) as '
      || replace(definizione, testo_da_correggere, 'pi' || chr(249) || ' fatture compatibili');
  end if;
end $$;
