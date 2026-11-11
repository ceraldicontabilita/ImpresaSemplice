-- Più lettori insieme senza prendere lo stesso file: ognuno «prenota» i suoi (preso_il) con SKIP LOCKED.
-- Una prenotazione più vecchia di 3 minuti (lettore caduto) torna libera.
alter table public.drive_pdf add column preso_il timestamptz;
create index drive_pdf_coda_idx on public.drive_pdf (tentativi, dimensione, drive_id) where stato = 'da_leggere';

create function public.prendi_pdf(p_limite integer default 1)
returns table (drive_id text, nome text, md5 text, parent_id text, tentativi integer, motivo text)
language sql security definer set search_path = ''
as $$
  update public.drive_pdf f set preso_il = now()
  where f.drive_id in (
    select q.drive_id from public.drive_pdf q
    where q.stato = 'da_leggere' and (q.preso_il is null or q.preso_il < now() - interval '3 minutes')
    order by q.tentativi, q.dimensione nulls last, q.drive_id
    limit p_limite for update skip locked)
  returning f.drive_id, f.nome, f.md5, f.parent_id, f.tentativi, f.motivo;
$$;
revoke execute on function public.prendi_pdf(integer) from public, anon, authenticated;
grant execute on function public.prendi_pdf(integer) to service_role;

-- Tre lettori ogni 10 secondi.
select cron.alter_job((select jobid from cron.job where jobname = 'giro-estratti'),
  command := $$select public.avvia_estratti('leggi', 1) from generate_series(1, 3) where exists (select 1 from public.drive_pdf where stato = 'da_leggere')$$);
