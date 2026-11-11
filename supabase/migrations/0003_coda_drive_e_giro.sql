create extension if not exists pg_net;
create extension if not exists pg_cron;

-- Elenco dei file visti su Drive e stato della lettura (una riga per file Drive).
create table public.drive_file (
  drive_id text primary key,
  nome text not null,
  mime text,
  md5 text,
  dimensione bigint,
  parent_id text,
  stato text not null default 'da_leggere' check (stato in ('da_leggere','fatto','errore')),
  esito text,
  motivo text,
  tentativi integer not null default 0,
  visto_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now()
);
create index drive_file_stato_idx on public.drive_file(stato, drive_id);
create index drive_file_md5_idx on public.drive_file(md5);
create index documenti_posizioni_md5_idx on public.documenti_posizioni(md5);
alter table public.drive_file enable row level security;

-- Chiave interna con cui il database chiama il lettore di Drive (mai mostrata).
insert into public.impostazioni(chiave, valore)
values ('chiave_giro', encode(sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text, 'UTF8')), 'hex'));

create function public.avvia_giro(p_azione text, p_limite integer default 20) returns bigint
language plpgsql security definer set search_path = ''
as $$
declare v_chiave text; v_id bigint;
begin
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-fatture',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('azione', p_azione, 'limite', p_limite),
    timeout_milliseconds := 120000
  ) into v_id;
  return v_id;
end $$;
revoke execute on function public.avvia_giro(text, integer) from public, anon, authenticated;

-- Giro di lettura: ogni 30 secondi, finche' c'e' coda.
-- select cron.schedule('giro-fatture', '30 seconds',
--   $$select public.avvia_giro('leggi', 60) where exists (select 1 from public.drive_file where stato = 'da_leggere')$$);
