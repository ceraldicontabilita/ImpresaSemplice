do $$
declare
  lettore record;
begin
  if not exists (
    select 1 from public.impostazioni
    where chiave = 'posta_destinazione_storage' and valore = 'si'
  ) then
    raise exception 'La destinazione Storage per la posta non è attiva';
  end if;

  if not exists (select 1 from cron.job where jobname = 'posta-storage-ingressi' and active) then
    raise exception 'Il lettore degli allegati in Storage non è attivo';
  end if;

  if exists (select 1 from public.drive_file where stato = 'da_leggere')
     or exists (select 1 from public.drive_pdf where stato = 'da_leggere') then
    raise exception 'Ci sono ancora file da leggere nelle code Drive';
  end if;

  for lettore in
    select jobid from cron.job
    where jobname in ('drive-fatture-nuovi', 'giro-fatture', 'giro-estratti') and active
  loop
    perform cron.alter_job(lettore.jobid, active := false);
  end loop;
end
$$;
