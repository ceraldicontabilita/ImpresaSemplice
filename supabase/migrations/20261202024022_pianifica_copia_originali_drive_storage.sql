-- Lavoro temporaneo dello storico, separato dai lettori correnti.
create function public.originali_storage_avvia()
returns bigint
language plpgsql
set search_path = ''
as $$
declare
  richiesti integer;
begin
  if (select count(*) from public.documenti_originali_storage
      where stato = 'prenotato' and preso_il >= now() - interval '5 minutes') >= 96 then
    return null;
  end if;
  select count(*) into richiesti from (
    select 1 from public.documenti_originali_storage
    where (stato = 'attesa' and riprova_il <= now())
       or (stato = 'prenotato' and preso_il < now() - interval '5 minutes')
    limit 48
  ) c;
  if richiesti > 0 then
    return public.avvia_funzione('archivia-originali-drive', jsonb_build_object('limite', richiesti));
  end if;
  if not exists (select 1 from public.documenti_originali_storage where stato in ('attesa', 'prenotato')) then
    perform cron.alter_job(jobid, active := false)
    from cron.job where jobname = 'originali-drive-verso-storage' and active;
  end if;
  return null;
end
$$;

revoke execute on function public.originali_storage_avvia() from public, anon, authenticated;
grant execute on function public.originali_storage_avvia() to service_role;

select cron.schedule('originali-drive-verso-storage', '10 seconds', 'select public.originali_storage_avvia()');
