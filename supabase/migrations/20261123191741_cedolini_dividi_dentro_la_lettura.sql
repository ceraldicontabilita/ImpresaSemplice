do $$
declare f text;
begin
  f := pg_get_functiondef('public.leggi_cedolini()'::regprocedure);
  f := replace(f, 'where id = d;', E'where id = d;\n      -- PDF con più dipendenti: si divide subito, nella stessa lettura (non più con un lavoro a parte)\n      if esito like ''più dipendenti%'' then perform public.avvia_funzione(''cedolini-dividi'', jsonb_build_object(''documento_id'', d)); end if;');
  if f !~ 'cedolini-dividi' then raise exception 'funzione non modificata'; end if;
  execute f;
end $$;
select cron.alter_job(64, active := false);
