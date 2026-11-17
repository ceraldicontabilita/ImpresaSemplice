-- 0280 · B&B: camere di ogni struttura.
-- Dal vecchio gestionale (tabella bb_camere): l'albergatore sceglie la camera da un elenco invece di scriverla a mano.
-- Il titolare tiene l'elenco; una camera non si cancella, si disattiva. L'albergatore può sempre scrivere una camera a mano.
-- Nessun dato del vecchio gestionale importato. Nessuna parola di cancellazione.

create table if not exists public.bb_camere (
  id bigint generated always as identity primary key,
  struttura_id uuid not null references public.bb_strutture (id),
  nome text not null check (btrim(nome) <> ''),
  ospiti integer not null default 2 check (ospiti between 1 and 10),
  attiva boolean not null default true,
  nota text,
  creato_il timestamptz not null default now()
);
create unique index if not exists bb_camere_unica on public.bb_camere (struttura_id, lower(btrim(nome)));
alter table public.bb_camere enable row level security;
create policy lettura_ammessi on public.bb_camere for select to authenticated using ((select public.ammesso()));

-- Titolare: aggiunge o aggiorna una camera (se esiste già con lo stesso nome la riattiva e aggiorna i dati).
create or replace function public.bb_camera_salva(p_struttura uuid, p_nome text, p_ospiti integer default 2, p_nota text default null) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_nome, '')) = '' then raise exception 'scrivi il nome della camera'; end if;
  if not exists (select 1 from public.bb_strutture where id = p_struttura) then raise exception 'struttura inesistente'; end if;
  insert into public.bb_camere (struttura_id, nome, ospiti, nota)
  values (p_struttura, btrim(p_nome), coalesce(p_ospiti, 2), nullif(btrim(coalesce(p_nota, '')), ''))
  on conflict (struttura_id, lower(btrim(nome))) do update
    set ospiti = excluded.ospiti, nota = excluded.nota, attiva = true
  returning id into v_id;
  return v_id;
end $$;

-- Titolare: disattiva o riattiva una camera.
create or replace function public.bb_camera_attiva(p_id bigint, p_attiva boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.bb_camere set attiva = coalesce(p_attiva, true) where id = p_id;
  if not found then raise exception 'camera inesistente'; end if;
end $$;

-- Albergatore (con la sessione del PIN): elenco delle sue camere attive.
-- bb_alb_sessione rinnova la sessione (scrive): la funzione resta volatile. Il token è l'unica chiave: non dà accesso ad altre strutture.
create or replace function public.bb_alb_camere(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token);
begin
  return coalesce((select jsonb_agg(jsonb_build_object('nome', c.nome, 'ospiti', c.ospiti) order by lower(c.nome))
                   from public.bb_camere c where c.struttura_id = v_s and c.attiva), '[]'::jsonb);
end $$;
