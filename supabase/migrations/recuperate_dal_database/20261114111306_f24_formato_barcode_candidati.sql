-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114111306): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists f24_barcode_righe (
  documento_id uuid not null,
  riga int not null,
  data_versamento date,
  sezione text not null,
  codice text not null,
  mese int,
  anno int,
  debito numeric(14,2) not null default 0,
  credito numeric(14,2) not null default 0,
  lettura text not null default 'letto dal testo del modello F24 con codice a barre B…: candidato, non quietanza',
  creato_il timestamptz not null default now(),
  primary key (documento_id, riga)
);
comment on table f24_barcode_righe is 'Righe lette dal testo dei modelli F24 in formato «B…» che il lettore del gestionale conserva ma non interpreta. Sono MODELLI, non quietanze: non provano il pagamento. Servono solo come candidati per i periodi «non trovati in archivio».';
alter table f24_barcode_righe enable row level security;

with doc as (
  select d.id, regexp_replace(x.testo,'\s+',' ','g') n
  from documenti d join documenti_testo x on x.documento_id = d.id
  where d.categoria = 'F24'
    and d.id not in (select documento_id from f24 where documento_id is not null)
    and d.id not in (select documento_id from f24_modelli where documento_id is not null)
    and regexp_replace(x.testo,'\s+',' ','g') ~ '^ ?B\d{16} '
    and regexp_replace(x.testo,'\s+',' ','g') ~ '04523831214|0 4 5 2 3 8 3 1 2 1 4'
), intest as (
  select id, n,
    substring(n from '^ ?B\d{10}(\d{2})')::int dd,
    substring(n from '^ ?B\d{10}\d{2}(\d{2})')::int mm,
    substring(n from '^ ?B\d{10}\d{4}(\d{2})')::int yy
  from doc
), intest2 as (
  select id, n, case when mm between 1 and 12 and dd between 1 and 31 then make_date(2000+yy, mm, least(dd, 28)) end data_vers_approx,
         case when mm between 1 and 12 and dd between 1 and 31 and yy between 5 and 40 then (2000+yy)::text || '-' || lpad(mm::text,2,'0') || '-' || lpad(dd::text,2,'0') end data_txt
  from intest
), righe as (
  select i.id, i.data_txt, 'ERARIO' sez, m[1] codice, m[2] mmx, m[3] anno, m[4] deb, m[5] cred, ord
  from intest2 i, regexp_matches(i.n, 'ERARIO (\d{4}) (\d{4}) (\d{4}) ([\d.]+,\d{2}) ([\d.]+,\d{2})', 'g') with ordinality as t(m, ord)
  union all
  select i.id, i.data_txt, 'REGIONI', m[2], m[3], m[4], m[5], m[6], 100+ord
  from intest2 i, regexp_matches(i.n, 'REGIONI (\d{2}) (\d{4}) (\d{4}) (\d{4}) ([\d.]+,\d{2}) ([\d.]+,\d{2})', 'g') with ordinality as t(m, ord)
  union all
  select i.id, i.data_txt, 'TRIB.LOCALI', m[2], m[3], m[4], m[5], m[6], 200+ord
  from intest2 i, regexp_matches(i.n, 'IMU/TRIB\.LOCALI (\w+) (\d{4}) [-| 0,]+? ?(\d{4}) (\d{4}) (\d+,\d{2}) (\d+,\d{2})', 'g') with ordinality as t(m, ord)
)
insert into f24_barcode_righe(documento_id, riga, data_versamento, sezione, codice, mese, anno, debito, credito)
select id, ord::int, case when data_txt ~ '^\d{4}-\d{2}-\d{2}$' and data_txt::date is not null then data_txt::date end, sez, codice,
  nullif(right(mmx,2),'00')::int, anno::int,
  replace(replace(deb,'.',''),',','.')::numeric, replace(replace(cred,'.',''),',','.')::numeric
from righe
on conflict do nothing;