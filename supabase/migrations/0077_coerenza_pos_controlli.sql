-- Giorni di Coerenza POS già controllati dal titolare (con la nota: per esempio «scontrino cartaceo guardato»).
-- La vista coerenza_pos_giornaliera dice quali giorni sono «da verificare»; qui il titolare segna quelli controllati.
-- Nessuna cancellazione: si segna e si riapre con il campo «controllato».

create table if not exists public.coerenza_pos_controlli (
  data           date        primary key,
  controllato    boolean     not null default true,
  nota           text,
  controllato_il timestamptz not null default now()
);

alter table public.coerenza_pos_controlli enable row level security;
create policy lettura_ammessi on public.coerenza_pos_controlli
  for select to authenticated using (public.ammesso());
create policy inserimento_ammessi on public.coerenza_pos_controlli
  for insert to authenticated with check (public.ammesso());
create policy modifica_ammessi on public.coerenza_pos_controlli
  for update to authenticated using (public.ammesso()) with check (public.ammesso());
revoke all on public.coerenza_pos_controlli from anon;
grant select, insert, update on public.coerenza_pos_controlli to authenticated;
