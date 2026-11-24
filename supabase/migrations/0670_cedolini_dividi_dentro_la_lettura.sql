-- 0670 (23/11/2026, titolare: «questa funzione deve essere impostata per le letture future… i PDF già divisi sono sul Drive; durante la lettura del Drive, se ne trovi qualcuno, lo dividi»):
-- 1) `leggi_cedolini()`: quando un PDF contiene più dipendenti (esito «più dipendenti nello stesso PDF: da dividere») lo divide SUBITO, nella stessa lettura, chiamando la funzione del server `cedolini-dividi` con quel documento.
-- 2) Il lavoro pianificato `cedolini-dividi` (id 64) è SPENTO: non si dividono più in blocco i PDF vecchi.
-- Perché: il primo giro del 23/11/2026 ha diviso 2 PDF vecchi in 18 parti e le 18 sono state scartate tutte come «stesso cedolino già presente da un altro file»: i cedolini singoli erano già nel database e su Drive.
-- I 45 PDF vecchi che restano in `cedolini_da_dividere` non si toccano.
do $$
declare f text;
begin
  f := pg_get_functiondef('public.leggi_cedolini()'::regprocedure);
  f := replace(f, 'where id = d;', E'where id = d;\n      -- PDF con più dipendenti: si divide subito, nella stessa lettura (non più con un lavoro a parte)\n      if esito like ''più dipendenti%'' then perform public.avvia_funzione(''cedolini-dividi'', jsonb_build_object(''documento_id'', d)); end if;');
  if f !~ 'cedolini-dividi' then raise exception 'funzione non modificata'; end if;
  execute f;
end $$;
select cron.alter_job(64, active := false);
