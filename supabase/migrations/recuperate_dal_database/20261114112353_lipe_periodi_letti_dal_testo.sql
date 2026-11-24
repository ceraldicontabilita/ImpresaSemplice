-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114112353): applicata ma non salvata nel repository quando fu eseguita.
create or replace function lipe_importo(sez text, etichetta text) returns numeric
language plpgsql immutable set search_path = '' as $$
declare seg text; m text[];
begin
  seg := (regexp_match(sez, etichetta || '(.*?)(?=VP\d|\(\*\)|CODICE FISCALE|$)'))[1];
  if seg is null then return null; end if;
  m := regexp_match(seg, '(\d{1,3}(?:\.\d{3})*)\s*,?\s*(\d)\s+(\d)');
  if m is null then return null; end if;
  return (replace(m[1],'.','') || '.' || m[2] || m[3])::numeric;
end $$;

create table if not exists lipe_periodi (
  anno int not null,
  mese int not null,
  modulo_n int,
  vp2_operazioni_attive numeric(14,2),
  vp3_operazioni_passive numeric(14,2),
  vp4_iva_esigibile numeric(14,2),
  vp5_iva_detratta numeric(14,2),
  vp6_iva_dovuta_o_credito numeric(14,2),
  vp14_iva_da_versare_o_credito numeric(14,2),
  segno text,
  documenti uuid[] not null,
  versioni int not null default 1,
  discordanti boolean not null default false,
  lettura text not null default 'letto dal testo della LIPE (cifre spaziate): da confrontare, non registrato come dato fiscale',
  creato_il timestamptz not null default now(),
  primary key (anno, mese)
);
comment on table lipe_periodi is 'Righi VP della comunicazione liquidazioni periodiche IVA letti dal testo dei PDF conservati. Sola lettura per confronto con le quietanze.';
alter table lipe_periodi enable row level security;

with doc as (
  select d.id, regexp_replace(x.testo,'\s+',' ','g') n
  from documenti d join documenti_testo x on x.documento_id = d.id
  where regexp_replace(left(x.testo,2500),'\s+',' ','g') ~* 'COMUNICAZIONE LIQUIDAZIONI PERIODICHE IVA'
), anno as (
  select id, n, nullif(regexp_replace(coalesce((regexp_match(n,'Anno di imposta ((?:\d ?){4})'))[1],''),'\s','','g'),'')::int a from doc
), sez as (
  select id, a, s, ord from anno, regexp_split_to_table(n, 'CODICE FISCALE 0 4 5 2 3 8 3 1 2 1 4 QUADRO VP') with ordinality as t(s, ord) where ord > 1 and a is not null
), campi as (
  select id, a, ord,
    nullif(regexp_replace(coalesce((regexp_match(s,'VP1 ((?:\d ?){1,2})\s*LIQUIDAZIONE'))[1],''),'\s','','g'),'')::int mese,
    nullif(regexp_replace(coalesce((regexp_match(s,'Mod\. N\. ((?:\d ?){1,2})'))[1],''),'\s','','g'),'')::int modulo,
    lipe_importo(s,'VP2 Totale operazioni attive \(al netto dell.IVA\)') vp2,
    lipe_importo(s,'VP3 Totale operazioni passive \(al netto dell.IVA\)') vp3,
    lipe_importo(s,'VP4 IVA esigibile') vp4,
    lipe_importo(s,'VP5 IVA detratta') vp5,
    lipe_importo(s,'VP6 IVA dovuta , o a credito') vp6,
    lipe_importo(s,'VP14 IVA da versare') vp14a,
    lipe_importo(s,'VP14 IVA da versare o a credito') vp14b
  from sez
)
insert into lipe_periodi(anno, mese, modulo_n, vp2_operazioni_attive, vp3_operazioni_passive, vp4_iva_esigibile, vp5_iva_detratta, vp6_iva_dovuta_o_credito, vp14_iva_da_versare_o_credito, segno, documenti, versioni, discordanti)
select a, mese, min(modulo), (array_agg(vp2 order by id))[1], (array_agg(vp3 order by id))[1], (array_agg(vp4 order by id))[1], (array_agg(vp5 order by id))[1], (array_agg(vp6 order by id))[1],
  (array_agg(coalesce(vp14a, vp14b) order by id))[1],
  case when (array_agg(vp4 order by id))[1] >= (array_agg(vp5 order by id))[1] then 'a debito' else 'a credito' end,
  array_agg(distinct id), count(distinct id), count(distinct coalesce(vp14a, vp14b, vp6)) > 1
from campi where mese between 1 and 12 group by a, mese
on conflict (anno, mese) do nothing;