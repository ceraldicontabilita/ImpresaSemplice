insert into public.albero_tabelle (tabella, ramo, ruolo, nota)
values ('posta_storage_inbox', 'Posta', 'dati', 'Coda degli originali acquisiti dalla posta in Supabase Storage')
on conflict do nothing;

insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione)
values ('posta_storage_inbox', 'documento_id', 'documenti', 'id', 'chiave esterna')
on conflict do nothing;

create table public.posta_storage_inbox (
  sha256 text primary key check (sha256 ~ '^[0-9a-f]{64}$'),
  percorso text not null unique check (percorso ~ '^altri/[0-9a-f]{64}\.[a-z0-9]{2,5}$'),
  nome_file text not null,
  mime text not null,
  dimensione integer not null check (dimensione between 1 and 20000000),
  provenienza text not null,
  documento_id uuid references public.documenti(id) on delete set null,
  stato text not null default 'attesa'
    check (stato in ('attesa','prenotato','registrato','conservato','da_verificare')),
  tentativi integer not null default 0,
  preso_il timestamptz,
  aggiornato_il timestamptz not null default now(),
  riprova_il timestamptz not null default now(),
  motivo text
);
alter table public.posta_storage_inbox enable row level security;
grant select,insert,update on public.posta_storage_inbox to service_role;
create index posta_storage_inbox_prenotazione on public.posta_storage_inbox (riprova_il, sha256)
  where stato in ('attesa','prenotato');

alter table public.posta_allegati add column percorso_storage text;

create function public.posta_storage_prendi(p_limite integer)
returns setof public.posta_storage_inbox
language sql
set search_path = ''
as $$
  with presi as (
    select sha256 from public.posta_storage_inbox
    where (stato = 'attesa' and riprova_il <= now())
       or (stato = 'prenotato' and preso_il < now() - interval '5 minutes')
    order by riprova_il, sha256 limit least(greatest(coalesce(p_limite,1),1),5)
    for update skip locked
  )
  update public.posta_storage_inbox i
  set stato='prenotato', preso_il=clock_timestamp(), tentativi=i.tentativi+1
  from presi p where p.sha256=i.sha256 returning i.*;
$$;
revoke execute on function public.posta_storage_prendi(integer) from public, anon, authenticated;
grant execute on function public.posta_storage_prendi(integer) to service_role;

create or replace function public.posta_valuta_allegati()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare n integer;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'solo il server'; end if;
  with letto as (
    select distinct on (a.id) a.id, c.tipo_contenuto
    from public.posta_allegati a
    left join public.documenti_posizioni p on p.drive_id = a.drive_id
    left join public.posta_storage_inbox i on i.sha256 = a.sha256 and i.percorso = a.percorso_storage
    join public.censimento_contenuto c on c.documento_id = coalesce(i.documento_id, p.documento_id)
    where a.giudizio = 'da_valutare' and c.tipo_contenuto is not null
    order by a.id, c.censito_il desc nulls last
  )
  update public.posta_allegati a set
    giudizio = case when l.tipo_contenuto ilike 'Duplicato scartato%' or l.tipo_contenuto = 'Copia di cortesia' then 'da_cestinare'
                    when l.tipo_contenuto ilike 'Da eliminare%' or l.tipo_contenuto ilike 'XML non letto' or l.tipo_contenuto ilike 'Non riconosciuto%' or l.tipo_contenuto ilike 'da_classificare%' then 'da_valutare'
                    else 'da_elaborare' end,
    motivo = case when l.tipo_contenuto ilike 'Da eliminare%' then 'senza testo: da guardare come immagine'
                  when l.tipo_contenuto ilike 'XML non letto' then 'XML non letto: da controllare'
                  when l.tipo_contenuto ilike 'Non riconosciuto%' or l.tipo_contenuto ilike 'da_classificare%' then 'contenuto letto ma tipo non riconosciuto: da guardare'
                  else 'contenuto letto: ' || l.tipo_contenuto end
  from letto l where a.id = l.id;
  get diagnostics n = row_count;
  return n;
end
$$;
