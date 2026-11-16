-- Cedolini singoli dei mesi senza LUL (gennaio 2023, luglio 2024, settembre-dicembre 2024).
-- Non certificati da LUL: il netto è quello del cedolino singolo. Recuperi e acconti da verificare.
create table if not exists public.cedolini_non_certificati (
  id bigserial primary key,
  cedolino_id uuid not null unique,
  codice_fiscale text,
  nominativo text not null,
  anno int not null,
  mese int not null,
  netto numeric(12,2),
  nota text,
  creato_il timestamptz not null default now()
);

alter table public.cedolini_non_certificati enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'cedolini_non_certificati' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.cedolini_non_certificati for select using ((select ammesso()));
  end if;
end $$;

insert into public.cedolini_non_certificati (cedolino_id, codice_fiscale, nominativo, anno, mese, netto, nota)
select c.id, c.codice_fiscale, c.nominativo, c.anno, c.mese, c.netto, 'cedolino singolo: LUL del mese non trovato in posta né su Drive finora; recuperi e acconti da verificare'
from public.cedolini c
where (c.anno = 2023 and c.mese = 1) or (c.anno = 2024 and c.mese in (7, 9, 10, 11, 12))
on conflict (cedolino_id) do nothing;
