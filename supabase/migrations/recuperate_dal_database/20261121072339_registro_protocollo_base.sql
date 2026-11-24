-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261121072339): applicata ma non salvata nel repository quando fu eseguita.
-- App "Registro Protocollo": tabelle isolate con prefisso reg_. Nessun criterio di accesso: le legge solo la funzione registro-api (service role).
create table if not exists public.reg_config (
  chiave text primary key,
  valore text not null
);
create table if not exists public.reg_pagamenti (
  id uuid primary key default gen_random_uuid(),
  item_id text not null default '',
  pratica text not null default '',
  categoria text not null default '',
  data date,
  importo numeric(12,2) not null,
  metodo text not null default '',
  nota text not null default '',
  link text not null default '',
  ricevuta_path text,
  ricevuta_nome text,
  attesa boolean not null default false,
  creato_il timestamptz not null default now()
);
create table if not exists public.reg_tentativi (
  id bigserial primary key,
  quando timestamptz not null default now()
);
alter table public.reg_config enable row level security;
alter table public.reg_pagamenti enable row level security;
alter table public.reg_tentativi enable row level security;
comment on table public.reg_pagamenti is 'Pagamenti inseriti dall''app Registro Protocollo (GitHub Pages). Accesso solo tramite la funzione registro-api con codice.';
insert into storage.buckets (id, name, public) values ('registro','registro',false) on conflict (id) do nothing;