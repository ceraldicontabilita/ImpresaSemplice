-- Svuota la coda temporanea usando i limiti di concorrenza del lettore.
do $$
begin
  perform cron.alter_job(jobid, schedule := '3 seconds')
    from cron.job where jobname = 'originali-drive-verso-storage';
end
$$;
