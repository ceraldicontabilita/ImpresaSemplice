-- 0429: collegamento esplicito tra l'Archivio Dolce (file `public/archivio_dolce.json`, immutabile) e le ricette operative (19/11/2026).
-- Identità della fonte: (source_sha256, kind, archivio_id). Il nome è solo un'etichetta: nessun collegamento automatico per nome.
-- Il collegamento non copia dosi, non calcola costi e non conferma allergeni: serve solo a passare dalla ricetta operativa alla scheda sorgente e ritorno.
create table if not exists public.ricette_archivio_collegamenti (
  id bigserial primary key,
  ricetta_id uuid not null references public.ricette(id),
  source_sha256 text not null,
  kind text not null check (kind in ('recipe','component')),
  archivio_id text not null,
  nome_archivio text,
  fonte_archivio text,
  attivo boolean not null default true,
  creato_da text not null default 'titolare',
  creato_il timestamptz not null default now(),
  nota text,
  unique (ricetta_id, source_sha256, kind, archivio_id)
);
alter table public.ricette_archivio_collegamenti enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='ricette_archivio_collegamenti' and policyname='lettura_ammessi') then
    create policy lettura_ammessi on public.ricette_archivio_collegamenti for select using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.ricetta_archivio_collega(p_ricetta uuid, p_kind text, p_id text, p_sha text, p_nome text, p_fonte text)
returns bigint language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  if not (auth.role() = 'service_role' or public.ammesso()) then raise exception 'non autorizzato'; end if;
  insert into public.ricette_archivio_collegamenti (ricetta_id, source_sha256, kind, archivio_id, nome_archivio, fonte_archivio, creato_da)
  values (p_ricetta, p_sha, p_kind, p_id, p_nome, p_fonte, coalesce(nullif(auth.jwt() ->> 'email',''), 'titolare'))
  on conflict (ricetta_id, source_sha256, kind, archivio_id) do update set attivo = true
  returning id into v;
  return v;
end $$;

create or replace function public.ricetta_archivio_scollega(p_id bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not (auth.role() = 'service_role' or public.ammesso()) then raise exception 'non autorizzato'; end if;
  update public.ricette_archivio_collegamenti set attivo = false where id = p_id;
end $$;

revoke all on function public.ricetta_archivio_collega(uuid, text, text, text, text, text) from public, anon;
revoke all on function public.ricetta_archivio_scollega(bigint) from public, anon;
grant execute on function public.ricetta_archivio_collega(uuid, text, text, text, text, text) to authenticated, service_role;
grant execute on function public.ricetta_archivio_scollega(bigint) to authenticated, service_role;
