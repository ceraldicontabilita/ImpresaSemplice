-- Rapporti di lavoro: data di assunzione e di cessazione letta dai cedolini (ultimo cedolino di ciascun dipendente).
-- Un mese senza cedolino è "non dovuto" se il dipendente non era in forza (regola del titolare).
-- stato: 'letta' = data letta dal cedolino più recente e coerente con le buste; 'da verificare' = data incoerente con le buste successive.

create table if not exists public.rapporti_lavoro (
  id bigserial primary key,
  nominativo text not null unique,
  assunzione date,
  cessazione date,
  ultimo_cedolino text,
  stato text not null default 'letta' check (stato in ('letta', 'da verificare')),
  nota text,
  creato_il timestamptz not null default now()
);

alter table public.rapporti_lavoro enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'rapporti_lavoro' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.rapporti_lavoro for select using ((select ammesso()));
  end if;
end $$;

with r as (
  select c.nominativo, c.anno, c.mese,
    (regexp_match(regexp_replace(t.testo,'\s+',' ','g'), 'Nascita.{0,200}?(\d{2}-\d{2}-\d{4}) (\d{2}-\d{2}-\d{4})'))[2] ass,
    (regexp_match(regexp_replace(t.testo,'\s+',' ','g'), 'Nascita.{0,200}?(\d{2}-\d{2}-\d{4}) (\d{2}-\d{2}-\d{4}) (\d{2}-\d{2}-\d{4})'))[3] ces
  from public.cedolini c join public.documenti_testo t on t.documento_id = c.documento_id
  where c.nominativo is not null
),
ult as (select distinct on (nominativo) nominativo, anno, mese, ass, ces from r order by nominativo, anno desc, mese desc)
insert into public.rapporti_lavoro (nominativo, assunzione, cessazione, ultimo_cedolino, stato, nota)
select nominativo,
  to_date(ass,'DD-MM-YYYY'),
  to_date(ces,'DD-MM-YYYY'),
  lpad(mese::text,2,'0') || '/' || anno,
  case when ces is not null and (anno*100+mese) > (substring(ces from 7 for 4)::int*100 + substring(ces from 4 for 2)::int) then 'da verificare' else 'letta' end,
  case when ces is not null and (anno*100+mese) > (substring(ces from 7 for 4)::int*100 + substring(ces from 4 for 2)::int) then 'cedolini successivi alla cessazione letta: verificare' end
from ult
on conflict (nominativo) do nothing;
