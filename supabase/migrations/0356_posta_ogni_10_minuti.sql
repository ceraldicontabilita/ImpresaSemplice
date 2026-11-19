-- 0356: la posta ora legge tre messaggi per volta (posta-leggi versione 5, dopo l'errore 546 «limite di risorse» su un messaggio grande):
-- il cron riparte ogni 10 minuti finché ci sono messaggi nuovi. Nessuna parola di cancellazione.
do $$
begin
  perform cron.alter_job((select jobid from cron.job where jobname = 'posta-leggi'), schedule := '*/10 * * * *');
end $$;
