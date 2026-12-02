create or replace function public.originali_storage_avvia()
returns bigint
language plpgsql
set search_path = ''
as $$
declare
  richiesti integer;
begin
  -- I caricamenti diretti candidano l'oggetto. La funzione Edge verifica i byte.
  if mod(extract(second from now())::integer, 30) < 10 then
    with candidati as (
      select distinct on (d.id) d.id, s.name
      from storage.objects s
      join public.documenti d on d.sha256 = split_part(split_part(s.name, '/', 2), '.', 1)
      join public.documenti_originali_storage q on q.documento_id=d.id
      where s.bucket_id='archivio-originali' and q.stato in ('attesa','da_verificare')
        and s.name ~ '^(altri|fatture|corrispettivi)/[0-9a-f]{64}\.[a-z0-9]{2,5}$'
        and s.metadata->>'size'=d.dimensione::text
        and q.percorso is distinct from s.name
      order by d.id, s.name
    )
    update public.documenti_originali_storage q
       set percorso=c.name, stato='attesa', riprova_il=now() - interval '1 day', motivo=null
      from candidati c where q.documento_id=c.id and q.stato in ('attesa','da_verificare');
  end if;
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
