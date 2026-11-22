-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114123939): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists f24_ricevute_link (
  ricevuta_documento_id uuid primary key references documenti(id),
  tipo_ricevuta text not null,
  protocollo text not null,
  f24_id uuid references f24(id),
  f24_principale_id uuid references f24(id),
  quietanza_documento_id uuid,
  nota text,
  creato_il timestamptz default now()
);
insert into f24_ricevute_link(ricevuta_documento_id, tipo_ricevuta, protocollo, f24_id, f24_principale_id, quietanza_documento_id, nota)
select r.id,
  case when r.n like 'Esito versamento unificato%' then 'esito addebito banca' when r.n like 'Versamento unificato%' then 'presentazione (protocollo attribuito)' else 'altra ricevuta' end,
  r.prot,
  f.id,
  coalesce(c.principale_id, f.id),
  (select q.documento_id from f24 q where q.id=coalesce(c.principale_id,f.id)),
  case when f.id is null then 'nessun F24 con questo protocollo nel database' end
from (select d.id, regexp_replace(left(t.testo,600),'\s+',' ','g') n, coalesce((regexp_match(regexp_replace(left(t.testo,600),'\s+',' ','g'),'protocollo (\d{17})'))[1], (regexp_match(regexp_replace(left(t.testo,600),'\s+',' ','g'),'(\d{17})'))[1]) prot from documenti d join documenti_testo t on t.documento_id=d.id where d.categoria='F24 - ricevute Entratel') r
left join f24 f on f.protocollo like r.prot||'/%'
left join f24_copie c on c.f24_id=f.id
where r.prot is not null
on conflict (ricevuta_documento_id) do nothing;