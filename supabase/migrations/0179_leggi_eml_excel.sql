-- Lettura di e-mail (.eml) e fogli di calcolo (.xlsx, .xls, .xlsm, .csv) che il database non conosce.
-- Il contenuto va in documenti + documenti_testo + documenti_posizioni (da classificare). Sola lettura su Drive, nessuno spostamento.
create table if not exists public.altri_errori (drive_id text primary key, tentativi int default 0, errore text, aggiornato_il timestamptz default now());
alter table public.altri_errori enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'altri_errori' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.altri_errori for select to authenticated using ((select public.ammesso())); end if;
end $$;
create or replace view public.altri_da_leggere with (security_invoker = true) as
select i.drive_id, i.nome, i.dimensione,
  case when lower(i.nome) like '%.eml' then 'eml' when lower(i.nome) like '%.csv' then 'csv' else 'excel' end tipo
from public.drive_inventario i
where not i.e_cartella and lower(i.nome) ~ '\.(eml|xlsx|xls|xlsm|csv)$' and i.dimensione <= 5000000
  and not exists (select 1 from public.drive_pdf x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_file x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_altri x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_immagini x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.documenti_posizioni x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.altri_errori e where e.drive_id = i.drive_id and e.tentativi >= 3);
create or replace function public.avvia_leggi_altri(p_limite integer default 15)
returns bigint language plpgsql security definer set search_path to '' as $$
declare v_chiave text; v_id bigint;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') then raise exception 'non autorizzato'; end if;
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-leggi-altri',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('limite', p_limite), timeout_milliseconds := 120000) into v_id;
  return v_id;
end $$;
