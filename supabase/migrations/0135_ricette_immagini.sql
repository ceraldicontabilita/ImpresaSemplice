-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Immagini del ricettario (illustrazioni, non fotografie): dal Drive del titolare (cartella tenuta fuori dal giro «Copie da eliminare»,
-- impostazione drive_immagini_escludi) a un contenitore pubblico di Supabase, ridotte, e collegate alle ricette per nome ESATTO.
-- Applicata in produzione il 13/11/2026: tabella ricette_immagini, colonna ricette.foto_url, bucket «ricette»,
-- funzioni nome_norm(), ricette_immagini_collega() e avvia_ricette_immagini() (chiama la Edge Function ricette-immagini).
-- ATTENZIONE: avvia_ricette_immagini() esiste nel database ma non compare nel SQL qui sotto né in nessun'altra migrazione registrata: va recuperata con pg_get_functiondef.
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113060344) ──
-- Immagini del ricettario (illustrazioni, non fotografie): dal Drive del titolare (cartella tenuta fuori dal giro «Copie da eliminare»)
-- a un contenitore pubblico di Supabase, ridotte, e collegate alle ricette per nome ESATTO (nessun abbinamento a caso).
alter table public.ricette add column if not exists foto_url text;
create table if not exists public.ricette_immagini (
  drive_id text primary key,
  nome_file text not null,
  url text,
  ricetta_id uuid references public.ricette(id),
  importata_il timestamptz,
  errore text,
  visto_il timestamptz not null default now()
);
alter table public.ricette_immagini enable row level security;
create policy lettura_ammessi on public.ricette_immagini for select to authenticated using ((select public.ammesso()));
revoke all on public.ricette_immagini from anon;
revoke insert, update, delete, truncate on public.ricette_immagini from authenticated;
grant select on public.ricette_immagini to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('ricette', 'ricette', true, 3000000, array['image/png','image/jpeg','image/webp'])
on conflict (id) do nothing;

create or replace function public.nome_norm(t text) returns text language sql immutable set search_path = '' as $$
  select regexp_replace(lower(translate(coalesce(t, ''), 'àèéìòùÀÈÉÌÒÙ’ç', 'aeeiouaeeiou''c')), '[^a-z0-9]+', '', 'g')
$$;

-- Collega per nome esatto (dopo aver tolto «.png» e scritto «:» come «-», come fa il nome file); i nomi doppi non si collegano.
create or replace function public.ricette_immagini_collega() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_coll integer; v_prod integer; v_amb integer;
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  with f as (select drive_id, public.nome_norm(regexp_replace(nome_file, '\.png$', '', 'i')) n from public.ricette_immagini where url is not null and ricetta_id is null),
       r as (select id, public.nome_norm(replace(nome, ':', ' -')) n from public.ricette),
       m as (select f.drive_id, (array_agg(r.id))[1] rid, count(*) c from f join r on r.n = f.n group by f.drive_id),
       u as (select rid from m where c = 1 group by rid having count(*) = 1)
  update public.ricette_immagini i set ricetta_id = m.rid from m where i.drive_id = m.drive_id and m.c = 1 and m.rid in (select rid from u)
    and not exists (select 1 from public.ricette_immagini x where x.ricetta_id = m.rid);
  get diagnostics v_coll = row_count;
  update public.ricette r set foto_url = i.url from public.ricette_immagini i where i.ricetta_id = r.id and r.foto_url is distinct from i.url;
  update public.prodotti p set foto_url = r.foto_url from public.ricette r where p.ricetta_id = r.id and r.foto_url is not null and coalesce(p.foto_url, '') = '';
  get diagnostics v_prod = row_count;
  select count(*) into v_amb from public.ricette_immagini where url is not null and ricetta_id is null;
  return jsonb_build_object('collegate', v_coll, 'prodotti_con_foto', v_prod, 'senza_ricetta', v_amb);
end $$;
revoke all on function public.ricette_immagini_collega() from public, anon;
grant execute on function public.ricette_immagini_collega() to authenticated, service_role;
