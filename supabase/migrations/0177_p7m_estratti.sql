-- File firmati .p7m (CAdES): si apre la busta e si legge il contenuto (fattura XML, PDF firmato, bilancio XBRL). Sola lettura su Drive.
-- Si leggono solo i .p7m che non hanno già un XML con lo stesso nome nel database (gli altri sono duplicati di fatture già lette).
create table if not exists public.p7m_estratti (
  drive_id text primary key, nome text, contenuto text, lunghezza integer, sha256 text,
  numero text, data_doc text, piva_cedente text, totale text, xml text, testo text, errore text, letto_il timestamptz default now());
alter table public.p7m_estratti enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'p7m_estratti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.p7m_estratti for select to authenticated using ((select public.ammesso())); end if;
end $$;
create or replace view public.p7m_da_estrarre with (security_invoker = true) as
select i.drive_id, i.nome, i.dimensione from public.drive_inventario i
where not i.e_cartella and lower(i.nome) like '%.p7m'
  and not exists (select 1 from public.drive_file f where lower(f.nome) = replace(lower(i.nome), '.p7m', ''))
  and not exists (select 1 from public.p7m_estratti e where e.drive_id = i.drive_id);
create or replace function public.avvia_p7m(p_limite integer default 10)
returns bigint language plpgsql security definer set search_path to '' as $$
declare v_chiave text; v_id bigint;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') then raise exception 'non autorizzato'; end if;
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-p7m',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('limite', p_limite), timeout_milliseconds := 120000) into v_id;
  return v_id;
end $$;
