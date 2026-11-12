-- Registro dei CSV «MovimentiCC_OnLine» letti da Drive: ogni file resta con il suo esito (fatto, da_vedere, errore).
create table if not exists public.drive_csv_movimenti (
  drive_id  text primary key,
  nome      text not null,
  md5       text,
  stato     text not null check (stato in ('fatto','da_vedere','errore')),
  esito     text,
  dettaglio jsonb,
  letto_il  timestamptz not null default now()
);
alter table public.drive_csv_movimenti enable row level security;
create policy lettura_ammessi on public.drive_csv_movimenti for select to authenticated using (public.ammesso());
revoke all on public.drive_csv_movimenti from anon;
grant select on public.drive_csv_movimenti to authenticated;
select cron.schedule('movimenti-online-drive', '*/15 * * * *', $$select public.avvia_funzione('movimenti-online-drive')$$);
