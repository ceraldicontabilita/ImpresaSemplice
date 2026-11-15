-- Inventario completo e ripetibile di una cartella di Drive (sola lettura): ogni file e cartella con percorso, tipo, impronta e dimensione.
-- Serve a confrontare il vecchio gestionale con ImpresaSemplice senza basarsi sulla ricerca per cartella del connettore.
create table if not exists public.drive_inventario_cartelle (
  drive_id text primary key, percorso text not null default '', radice text not null, stato text not null default 'da_vedere',
  errore text, visto_il timestamptz);
create table if not exists public.drive_inventario (
  drive_id text primary key, nome text, mime text, md5 text, dimensione bigint, parent_id text, percorso text, radice text,
  e_cartella boolean default false, visto_il timestamptz default now());
alter table public.drive_inventario_cartelle enable row level security;
alter table public.drive_inventario enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'drive_inventario_cartelle' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.drive_inventario_cartelle for select to authenticated using ((select public.ammesso())); end if;
  if not exists (select 1 from pg_policies where tablename = 'drive_inventario' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.drive_inventario for select to authenticated using ((select public.ammesso())); end if;
end $$;
create or replace function public.avvia_inventario(p_azione text, p_radice text default null, p_cartelle integer default 15)
returns bigint language plpgsql security definer set search_path to '' as $$
declare v_chiave text; v_id bigint;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') then raise exception 'non autorizzato'; end if;
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-inventario',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('azione', p_azione, 'radice', p_radice, 'cartelle', p_cartelle),
    timeout_milliseconds := 120000) into v_id;
  return v_id;
end $$;
