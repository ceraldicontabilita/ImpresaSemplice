-- 0574: lavoro pianificato «unilav-leggi» ogni 10 minuti (minuto 4): legge dal contenuto le nuove ricevute UNILAV (documenti_testo) e le registra in unilav_letti;
-- la vista anagrafica_collaboratori aggiorna da sola il contratto del dipendente. Si ferma con cron.alter_job((select jobid from cron.job where jobname = 'unilav-leggi'), active := false).
-- Le comunicazioni già vecchie di più di 14 giorni sono segnate «viste» (solo le nuove mostrano l'etichetta «UNILAV nuova»).
select cron.schedule('unilav-leggi', '4-59/10 * * * *', $$select public.unilav_leggi_nuovi()$$);
update public.unilav_letti set visto_il = now() where visto_il is null and (data_invio is null or data_invio < current_date - 14);
