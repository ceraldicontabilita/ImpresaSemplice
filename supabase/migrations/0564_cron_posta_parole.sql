-- 0564: lavoro pianificato della posta a parole chiave (funzione posta-parole), ogni 5 minuti, sfalsato di 2 minuti rispetto a posta-leggi.
-- Si ferma con cron.alter_job((select jobid from cron.job where jobname = 'posta-parole'), active := false), non si cancella.
select cron.schedule('posta-parole', '2-59/5 * * * *', $$select public.avvia_funzione('posta-parole')$$);
