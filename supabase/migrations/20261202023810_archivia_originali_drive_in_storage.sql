insert into public.albero_tabelle (tabella, ramo, ruolo, nota)
values ('documenti_originali_storage', 'Documenti e Drive', 'legame', 'Coda e percorso del file verificato in Storage')
on conflict do nothing;

insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione)
values ('documenti_originali_storage', 'documento_id', 'documenti', 'id', 'chiave esterna')
on conflict do nothing;

-- Coda privata per la migrazione degli originali già censiti.
-- Gli ID Drive restano come provenienza. La coda non ripete gli import dei documenti.
create table public.documenti_originali_storage (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  stato text not null default 'attesa'
    check (stato in ('attesa', 'prenotato', 'verificato', 'da_verificare')),
  priorita smallint not null,
  percorso text unique,
  drive_id_verificato text,
  tentativi integer not null default 0,
  preso_il timestamptz,
  riprova_il timestamptz not null default now(),
  verificato_il timestamptz,
  motivo text,
  check (stato <> 'verificato' or (percorso is not null and verificato_il is not null))
);

alter table public.documenti_originali_storage enable row level security;
grant select, insert, update on public.documenti_originali_storage to service_role;
create index documenti_originali_storage_lavoro
  on public.documenti_originali_storage (priorita, riprova_il, documento_id)
  where stato in ('attesa', 'prenotato');

-- Il limite del bucket deve comprendere il maggiore originale censito (24.597.925 byte).
update storage.buckets set file_size_limit = greatest(coalesce(file_size_limit, 0), 25000000)
where id = 'archivio-originali' and not public;

create function public.originali_storage_prepara()
returns integer
language sql
set search_path = ''
as $$
  with inseriti as (
    insert into public.documenti_originali_storage (documento_id, priorita)
    select d.id,
           case
             when d.tipo = 'estratto_conto' then 0
             when d.tipo in ('fattura_xml', 'corrispettivo_xml') then 1
             when d.tipo in ('f24', 'cedolino', 'cedolino_pregresso', 'dichiarazione_770') then 2
             else 3
           end
    from public.documenti d
    where exists (
      select 1 from public.documenti_posizioni p
      where p.documento_id = d.id and nullif(btrim(p.drive_id), '') is not null
    ) and not exists (
      select 1 from public.documenti_originali_storage o where o.documento_id = d.id
    )
    on conflict (documento_id) do nothing
    returning 1
  ) select count(*)::integer from inseriti;
$$;

create function public.originali_storage_prendi(p_limite integer)
returns table (documento_id uuid, nome_file text, mime text, tipo text,
               dimensione bigint, sha256 text, drive_ids text[], preso_il timestamptz, tentativi integer)
language sql
set search_path = ''
as $$
  with candidati as (
    select o.documento_id from public.documenti_originali_storage o
    where (o.stato = 'attesa' and o.riprova_il <= now())
       or (o.stato = 'prenotato' and o.preso_il < now() - interval '5 minutes')
    order by o.priorita, o.riprova_il, o.documento_id
    limit least(greatest(coalesce(p_limite, 1), 1), 48)
    for update skip locked
  ), prenotati as (
    update public.documenti_originali_storage o
    set stato = 'prenotato', preso_il = clock_timestamp(), tentativi = o.tentativi + 1
    from candidati c
    where o.documento_id = c.documento_id
    returning o.documento_id, o.preso_il, o.tentativi
  )
  select d.id, d.nome_file, d.mime, d.tipo, d.dimensione::bigint, d.sha256,
         array(select p.drive_id from public.documenti_posizioni p
               where p.documento_id = d.id and nullif(btrim(p.drive_id), '') is not null
               order by p.visto_il desc nulls last, p.drive_id),
         o.preso_il, o.tentativi
  from prenotati o join public.documenti d on d.id = o.documento_id;
$$;

revoke execute on function public.originali_storage_prepara() from public, anon, authenticated;
revoke execute on function public.originali_storage_prendi(integer) from public, anon, authenticated;
grant execute on function public.originali_storage_prepara() to service_role;
grant execute on function public.originali_storage_prendi(integer) to service_role;
