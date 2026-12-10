-- Indicizzazione automatica degli originali già in Storage (10/12/2026).
-- Un documento caricato in Storage da un import diretto (es. le 65 fatture XML e i 19
-- corrispettivi del 09/12) non entrava nell'indice: i suoi byte non venivano mai verificati.
-- Ogni 10 minuti questo giro mette in coda, nel flusso esistente, i documenti che hanno il file
-- in Storage (percorso canonico, stessa impronta nel nome e stessa dimensione) ma nessuna riga
-- nell'indice. La verifica dei byte resta alla funzione archivia-originali-drive.
-- Non tocca i documenti senza file in Storage: il recupero da Drive resta una scelta esplicita.
create or replace function public.originali_storage_indicizza_nuovi()
returns integer
language plpgsql
set search_path = ''
as $$
declare
  n integer;
begin
  with candidati as (
    select distinct on (d.id) d.id, d.tipo, o.name
    from public.documenti d
    join storage.objects o
      on o.bucket_id = 'archivio-originali'
     and o.name ~ '^(altri|fatture|corrispettivi)/[0-9a-f]{64}\.[a-z0-9]{2,5}$'
     and split_part(split_part(o.name, '/', 2), '.', 1) = d.sha256
     and o.metadata->>'size' = d.dimensione::text
    where not exists (select 1 from public.documenti_originali_storage q where q.documento_id = d.id)
      and not exists (select 1 from public.documenti_originali_storage q where q.percorso = o.name)
    order by d.id, o.name
  )
  insert into public.documenti_originali_storage (documento_id, stato, priorita, percorso, riprova_il, motivo)
  select id, 'attesa', case when tipo = 'estratto_conto' then 0 else 1 end, name, now() - interval '1 day',
         'in coda: file già in Storage, byte da verificare'
  from candidati
  on conflict do nothing;
  get diagnostics n = row_count;
  if n > 0 then
    perform cron.alter_job(jobid, active := true)
    from cron.job where jobname = 'originali-drive-verso-storage' and not active;
  end if;
  return n;
end
$$;
revoke all on function public.originali_storage_indicizza_nuovi() from public, anon, authenticated;

select cron.schedule('originali-indicizza-nuovi', '*/10 * * * *', 'select public.originali_storage_indicizza_nuovi()');
