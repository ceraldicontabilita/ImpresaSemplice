-- Cedolini certificati: estratti dai LUL (libro unico) e dai cedolini stampati con timbro e autorizzazione INAIL.
-- Esclusi i documenti "stampa provvisoria". Una riga per dipendente, mese e documento di origine.
create table if not exists public.cedolini_certificati (
  id bigserial primary key,
  codice_fiscale text not null,
  nominativo text,
  anno int not null,
  mese int not null check (mese between 1 and 12),
  netto numeric(12,2),
  tipo_fonte text not null check (tipo_fonte in ('LUL', 'cedolino timbrato')),
  documento_fonte text not null,
  fonte_origine text not null check (fonte_origine in ('gmail', 'drive')),
  timbro_inail boolean,
  stampa_provvisoria boolean not null default false,
  nota text,
  creato_il timestamptz not null default now(),
  unique (codice_fiscale, anno, mese, documento_fonte)
);

alter table public.cedolini_certificati enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'cedolini_certificati' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.cedolini_certificati for select using ((select ammesso()));
  end if;
end $$;
