-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114121807): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists f24_copie (
  f24_id uuid primary key references f24(id),
  principale_id uuid not null references f24(id),
  motivo text not null,
  affidabilita text not null check (affidabilita in ('alta','media')),
  creato_il timestamptz default now()
);
with sig as (
  select f.id, f.data_versamento dv, f.totale_debito td, f.totale_credito tc, f.protocollo, f.fonte,
    (select string_agg(coalesce(r.sezione,'')||'|'||coalesce(r.codice,'')||'|'||coalesce(r.anno::text,'')||'|'||coalesce(r.mese::text,'')||'|'||r.debito||'|'||r.credito, ';' order by coalesce(r.sezione,''),coalesce(r.codice,''),coalesce(r.anno,0),coalesce(r.mese,0),r.debito,r.credito) from f24_righe r where r.f24_id=f.id) righe,
    (f.fonte ilike 'quietanza%') is_q,
    (f.protocollo ilike 'SPORTELLO%') is_pseudo
  from f24 f),
g as (select *, count(*) over w n, count(*) filter (where is_q) over w n_q,
  first_value(id) over (partition by dv,td,tc,righe order by is_q desc, is_pseudo asc, id) principale
  from sig window w as (partition by dv,td,tc,righe))
insert into f24_copie(f24_id, principale_id, motivo, affidabilita)
select id, principale,
  case
    when is_q and protocollo = (select protocollo from sig s2 where s2.id=g.principale) then 'stessa quietanza presente due volte'
    when n_q=1 and not is_q then 'copia (sportello o modello) della stessa operazione con quietanza'
    when n_q=0 and is_pseudo then 'copia con protocollo ricostruito della stessa operazione'
  end,
  case
    when is_q then 'alta'
    when n_q=0 and is_pseudo then 'alta'
    else 'media'
  end
from g
where n>1 and id<>principale
  and ( (is_q and protocollo = (select protocollo from sig s2 where s2.id=g.principale))
     or (n_q=1 and not is_q)
     or (n_q=0 and is_pseudo and exists (select 1 from sig s3 where s3.dv=g.dv and s3.td=g.td and s3.tc=g.tc and s3.righe=g.righe and not s3.is_pseudo)) )
on conflict (f24_id) do nothing;
create or replace view f24_unici as select f.* from f24 f where not exists (select 1 from f24_copie c where c.f24_id=f.id);
create or replace view f24_righe_uniche as select r.* from f24_righe r where not exists (select 1 from f24_copie c where c.f24_id=r.f24_id);