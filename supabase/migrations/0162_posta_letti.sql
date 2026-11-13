-- Posta: messaggi già letti dal lettore posta-leggi (solo funzione di servizio, nessuna lettura dall'interfaccia).
create table if not exists public.posta_letti (
  message_id text primary key,
  mittente text,
  allegati integer not null default 0,
  letto_il timestamptz not null default now()
);
alter table public.posta_letti enable row level security;
