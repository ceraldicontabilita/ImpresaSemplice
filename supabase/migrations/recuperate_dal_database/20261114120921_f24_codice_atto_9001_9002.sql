-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114120921): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists f24_codice_atto (
  f24_id uuid primary key references f24(id),
  documento_id uuid,
  codice_atto text not null,
  data_versamento date,
  fonte text,
  imposta_9001 numeric,
  sanzioni_9002 numeric,
  anni_riferimento int[],
  da_associare boolean not null default true,
  nota text,
  creato_il timestamptz default now()
);
insert into f24_codice_atto(f24_id, documento_id, codice_atto, data_versamento, fonte, imposta_9001, sanzioni_9002, anni_riferimento, da_associare, nota)
select f.id, f.documento_id, q.atto, f.data_versamento, f.fonte,
  (select sum(r.debito) from f24_righe r where r.f24_id=f.id and r.codice='9001'),
  (select sum(r.debito) from f24_righe r where r.f24_id=f.id and r.codice='9002'),
  (select array_agg(distinct r.anno) from f24_righe r where r.f24_id=f.id and r.codice in ('9001','9002')),
  f.data_versamento >= '2015-01-01',
  case when f.data_versamento < '2015-01-01' then 'prima del 2015: solo memorizzato come tributo pagato' end
from f24 f
join documenti_testo x on x.documento_id=f.documento_id
cross join lateral (select replace(coalesce((regexp_match(regexp_replace(x.testo,'\s+',' ','g'),'codice atto , , ((?:\d ){10}\d) TOTALE'))[1], (regexp_match(regexp_replace(x.testo,'\s+',' ','g'),'TRIBUTI LOCALI ((?:\d ){10}\d) tributo'))[1]),' ','') atto) q
where q.atto is not null and length(q.atto)=11
  and exists (select 1 from f24_righe r where r.f24_id=f.id and r.codice in ('9001','9002'))
on conflict (f24_id) do nothing;