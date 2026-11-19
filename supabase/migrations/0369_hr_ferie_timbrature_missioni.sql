-- 0369: HR, «Ferie e permessi», «Timbrature» e «Missioni» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati.
-- Nessuna parola di cancellazione: le righe sbagliate si segnano «annullata», non si tolgono.
-- Sono dati operativi (richieste, timbrature, missioni) inseriti dal titolare o, più avanti, dal portale dei collaboratori: nessun dato viene inventato.
--  - Una richiesta approvata scrive i giorni anche nel foglio presenze (stessa voce); restano com'erano i giorni di riposo, chiusura e festività.
--  - Le timbrature portano la sede, la posizione e la distanza; «fuori raggio» se la distanza supera il raggio ammesso della sede.

create table if not exists public.richieste_assenza (
  id bigint generated always as identity primary key,
  dipendente_id uuid not null references public.dipendenti(id),
  tipo text not null check (tipo in ('ferie', 'permesso', 'permesso non retribuito', 'ROL', 'malattia')),
  dal date not null,
  al date not null,
  ore numeric,
  motivo text,
  stato text not null default 'in attesa' check (stato in ('in attesa', 'approvata', 'rifiutata', 'annullata')),
  origine text not null default 'titolare',
  creata_il timestamptz not null default now(),
  deciso_il timestamptz,
  nota_decisione text,
  check (al >= dal)
);
create table if not exists public.sedi (
  id uuid primary key default gen_random_uuid(),
  nome text not null unique,
  lat numeric(9, 6), lon numeric(9, 6),
  raggio_m integer check (raggio_m is null or raggio_m between 10 and 5000),
  attiva boolean not null default true,
  creata_il timestamptz not null default now()
);
create table if not exists public.timbrature (
  id bigint generated always as identity primary key,
  dipendente_id uuid not null references public.dipendenti(id),
  momento timestamptz not null,
  tipo text not null check (tipo in ('entrata', 'uscita')),
  sede_id uuid references public.sedi(id),
  lat numeric(9, 6), lon numeric(9, 6),
  distanza_m integer,
  fuori_raggio boolean not null default false,
  fonte text not null default 'titolare',
  nota text,
  annullata boolean not null default false,
  creata_il timestamptz not null default now()
);
create table if not exists public.missioni (
  id bigint generated always as identity primary key,
  dipendente_id uuid not null references public.dipendenti(id),
  dal date not null,
  al date not null,
  destinazione text not null,
  motivo text,
  spese numeric,
  stato text not null default 'programmata' check (stato in ('programmata', 'conclusa', 'annullata')),
  nota text,
  creata_il timestamptz not null default now(),
  check (al >= dal)
);
do $p$
declare t text;
begin
  foreach t in array array['richieste_assenza', 'sedi', 'timbrature', 'missioni'] loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policy where polrelid = ('public.' || t)::regclass and polname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $p$;
create index if not exists richieste_assenza_dal_idx on public.richieste_assenza (dal);
create index if not exists timbrature_momento_idx on public.timbrature (momento);
create index if not exists missioni_dal_idx on public.missioni (dal);

-- FERIE E PERMESSI
-- Decide una richiesta in attesa. Se approvata, scrive la voce nel foglio presenze per ogni giorno, tranne i giorni di riposo, chiusura e festività.
create or replace function public.richiesta_assenza_decidi(p_id bigint, p_approva boolean, p_nota text default null)
returns integer language plpgsql security definer set search_path to '' as $f$
declare r public.richieste_assenza%rowtype; g date; n integer := 0; v text;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into r from public.richieste_assenza where id = p_id;
  if not found then raise exception 'richiesta % non trovata', p_id; end if;
  if r.stato <> 'in attesa' then raise exception 'la richiesta è già %', r.stato; end if;
  update public.richieste_assenza set stato = case when p_approva then 'approvata' else 'rifiutata' end, deciso_il = now(), nota_decisione = nullif(btrim(p_nota), '') where id = p_id;
  if p_approva then
    for g in select generate_series(r.dal, r.al, interval '1 day')::date loop
      select voce into v from public.presenze where dipendente_id = r.dipendente_id and data = g;
      if v is null or v not in ('riposo settimanale', 'chiuso', 'festività non lavorata') then
        perform public.presenza_imposta(r.dipendente_id, g, r.tipo, 'richiesta n. ' || r.id); n := n + 1;
      end if;
    end loop;
  end if;
  return n;
end $f$;

create or replace function public.richiesta_assenza_crea(p_dip uuid, p_tipo text, p_dal date, p_al date, p_ore numeric default null, p_motivo text default null, p_approva boolean default false)
returns bigint language plpgsql security definer set search_path to '' as $f$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_dal is null or p_al is null or p_al < p_dal then raise exception 'date non valide'; end if;
  if p_al - p_dal > 61 then raise exception 'al massimo 62 giorni per volta'; end if;
  insert into public.richieste_assenza (dipendente_id, tipo, dal, al, ore, motivo) values (p_dip, p_tipo, p_dal, p_al, p_ore, nullif(btrim(p_motivo), '')) returning id into v_id;
  if p_approva then perform public.richiesta_assenza_decidi(v_id, true, 'inserita già approvata dal titolare'); end if;
  return v_id;
end $f$;

create or replace function public.richiesta_assenza_annulla(p_id bigint)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.richieste_assenza set stato = 'annullata', deciso_il = now() where id = p_id and stato = 'in attesa';
  if not found then raise exception 'si annullano solo le richieste in attesa (le altre si correggono nel foglio presenze)'; end if;
end $f$;

-- TIMBRATURE
create or replace function public.sede_salva(p_id uuid, p_nome text, p_lat numeric, p_lon numeric, p_raggio integer, p_attiva boolean default true)
returns uuid language plpgsql security definer set search_path to '' as $f$
declare v_id uuid := p_id;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if nullif(btrim(p_nome), '') is null then raise exception 'scrivi il nome della sede'; end if;
  begin
    if v_id is null then
      insert into public.sedi (nome, lat, lon, raggio_m, attiva) values (btrim(p_nome), p_lat, p_lon, p_raggio, coalesce(p_attiva, true)) returning id into v_id;
    else
      update public.sedi set nome = btrim(p_nome), lat = p_lat, lon = p_lon, raggio_m = p_raggio, attiva = coalesce(p_attiva, true) where id = v_id;
    end if;
  exception when unique_violation then raise exception 'esiste già una sede con questo nome';
  end;
  return v_id;
end $f$;

-- Timbratura scritta dal titolare (correzione o dimenticanza); la distanza dalla sede si calcola solo se arriva una posizione.
create or replace function public.timbratura_registra(p_dip uuid, p_momento timestamptz, p_tipo text, p_nota text default null, p_sede uuid default null, p_lat numeric default null, p_lon numeric default null)
returns bigint language plpgsql security definer set search_path to '' as $f$
declare v_id bigint; s public.sedi%rowtype; d integer; fuori boolean := false;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_tipo not in ('entrata', 'uscita') then raise exception 'tipo non valido'; end if;
  if p_sede is not null then select * into s from public.sedi where id = p_sede; end if;
  if s.id is not null and s.lat is not null and s.lon is not null and p_lat is not null and p_lon is not null then
    -- distanza approssimata in metri (formula dell'haversine)
    d := round(2 * 6371000 * asin(sqrt(power(sin(radians(p_lat - s.lat) / 2), 2) + cos(radians(s.lat)) * cos(radians(p_lat)) * power(sin(radians(p_lon - s.lon) / 2), 2))));
    fuori := s.raggio_m is not null and d > s.raggio_m;
  end if;
  insert into public.timbrature (dipendente_id, momento, tipo, sede_id, lat, lon, distanza_m, fuori_raggio, nota)
  values (p_dip, p_momento, p_tipo, p_sede, p_lat, p_lon, d, fuori, nullif(btrim(p_nota), '')) returning id into v_id;
  return v_id;
end $f$;

create or replace function public.timbratura_annulla(p_id bigint, p_nota text default null)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.timbrature set annullata = true, nota = concat_ws(' | ', nullif(nota, ''), 'annullata: ' || coalesce(nullif(btrim(p_nota), ''), 'scelta del titolare')) where id = p_id;
end $f$;

-- MISSIONI
create or replace function public.missione_salva(p_id bigint, p_dip uuid, p_dal date, p_al date, p_destinazione text, p_motivo text default null, p_spese numeric default null, p_nota text default null)
returns bigint language plpgsql security definer set search_path to '' as $f$
declare v_id bigint := p_id;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_dal is null or p_al is null or p_al < p_dal then raise exception 'date non valide'; end if;
  if nullif(btrim(p_destinazione), '') is null then raise exception 'scrivi dove va'; end if;
  if v_id is null then
    insert into public.missioni (dipendente_id, dal, al, destinazione, motivo, spese, nota) values (p_dip, p_dal, p_al, btrim(p_destinazione), nullif(btrim(p_motivo), ''), p_spese, nullif(btrim(p_nota), '')) returning id into v_id;
  else
    update public.missioni set dipendente_id = p_dip, dal = p_dal, al = p_al, destinazione = btrim(p_destinazione), motivo = nullif(btrim(p_motivo), ''), spese = p_spese, nota = nullif(btrim(p_nota), '') where id = v_id;
  end if;
  return v_id;
end $f$;

create or replace function public.missione_stato(p_id bigint, p_stato text)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_stato not in ('programmata', 'conclusa', 'annullata') then raise exception 'stato non valido'; end if;
  update public.missioni set stato = p_stato where id = p_id;
end $f$;
