-- I file del vecchio Drive che non sono in ImpresaSemplice si portano dentro (spostamento, mai cancellazione).
-- Il registro dello spostamento sta in drive_inventario: dove era (percorso) e dove è andato (spostato_in).
alter table public.drive_inventario add column if not exists spostato_in text;
alter table public.drive_inventario add column if not exists spostato_il timestamptz;
alter table public.drive_inventario add column if not exists errore text;
create or replace function public.avvia_porta_dentro(p_radice text, p_destinazione text, p_limite integer default 60)
returns bigint language plpgsql security definer set search_path to '' as $$
declare v_chiave text; v_id bigint;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') then raise exception 'non autorizzato'; end if;
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-porta-dentro',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('radice', p_radice, 'destinazione', p_destinazione, 'limite', p_limite),
    timeout_milliseconds := 120000) into v_id;
  return v_id;
end $$;
-- file dell'inventario che il database non conosce e che non sono ancora stati portati dentro
create or replace view public.da_portare_dentro with (security_invoker = true) as
select i.drive_id, i.parent_id, i.radice, i.nome, i.percorso
from public.drive_inventario i
where not i.e_cartella and i.spostato_il is null
  and not exists (select 1 from public.drive_pdf x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_file x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_altri x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_immagini x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.documenti_posizioni x where x.drive_id = i.drive_id);
