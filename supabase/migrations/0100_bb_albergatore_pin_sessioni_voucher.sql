-- B&B · area dell'albergatore: PIN per struttura, sessione di 30 minuti dall'ultimo uso, credito libero, QR ospite per camera.
-- Regole (vecchio gestionale, decisioni del 07/11/2026): il credito si scala alla lettura del banco, non all'emissione; credito libero =
-- saldo - QR ospite validi; se non basta per tutti i QR di una camera non se ne crea nessuno e si dice quanto manca; massimo 60 QR a richiesta;
-- stessa chiave = stessa richiesta (nessun doppione); l'albergatore annulla un QR non usato senza toccare il credito; nessuna scadenza dei buoni.
-- Il PIN non si conserva in chiaro; 5 PIN sbagliati bloccano l'accesso per 15 minuti. (bb_alb_accedi è definita in 0101.)
alter table public.bb_strutture add column if not exists pin_hash text;
alter table public.bb_strutture add column if not exists pin_impostato_il timestamptz;
alter table public.bb_strutture add column if not exists pin_tentativi integer not null default 0;
alter table public.bb_strutture add column if not exists pin_bloccato_fino timestamptz;

create table if not exists public.bb_sessioni (
  token_hash text primary key,
  struttura_id uuid not null references public.bb_strutture (id),
  creato_il timestamptz not null default now(),
  ultimo_uso timestamptz not null default now(),
  scade_il timestamptz not null default now() + interval '30 minutes',
  chiusa_il timestamptz
);
alter table public.bb_sessioni enable row level security;
revoke all on public.bb_sessioni from anon, authenticated;

create table if not exists public.bb_voucher (
  id uuid primary key default gen_random_uuid(),
  codice text not null unique,
  struttura_id uuid not null references public.bb_strutture (id),
  camera text not null,
  importo numeric(12,2) not null check (importo > 0),
  stato text not null default 'valido' check (stato in ('valido','usato','annullato')),
  chiave text,
  posizione integer,
  creato_il timestamptz not null default now(),
  usato_il timestamptz,
  annullato_il timestamptz
);
create unique index if not exists bb_voucher_chiave_pos on public.bb_voucher (struttura_id, chiave, posizione) where chiave is not null;
alter table public.bb_voucher enable row level security;
create policy lettura_ammessi on public.bb_voucher for select to authenticated using (public.ammesso());
revoke all on public.bb_voucher from anon;
grant select on public.bb_voucher to authenticated;
alter table public.bb_movimenti_wallet add column if not exists voucher_id uuid unique references public.bb_voucher (id);
insert into public.impostazioni (chiave, valore) values ('bb_offerte', '4,5,6,7,12') on conflict (chiave) do nothing;

-- Il titolare imposta il PIN (6 cifre) dalla scheda Strutture.
create or replace function public.bb_struttura_imposta_pin(p_id uuid, p_pin text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_pin !~ '^[0-9]{6}$' then raise exception 'il PIN è di 6 cifre'; end if;
  update public.bb_strutture set pin_hash = extensions.crypt(p_pin, extensions.gen_salt('bf')), pin_impostato_il = now(), pin_tentativi = 0, pin_bloccato_fino = null where id = p_id;
  if not found then raise exception 'struttura inesistente'; end if;
  update public.bb_sessioni set chiusa_il = now() where struttura_id = p_id and chiusa_il is null;
end $$;
revoke all on function public.bb_struttura_imposta_pin(uuid, text) from public, anon;
grant execute on function public.bb_struttura_imposta_pin(uuid, text) to authenticated;

-- Verifica e rinnova la sessione (30 minuti dall'ultimo uso). Restituisce la struttura.
create or replace function public.bb_alb_sessione(p_token text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_s uuid;
begin
  update public.bb_sessioni set ultimo_uso = now(), scade_il = now() + interval '30 minutes'
  where token_hash = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex') and chiusa_il is null and scade_il > now()
  returning struttura_id into v_s;
  if v_s is null then raise exception 'sessione scaduta'; end if;
  return v_s;
end $$;

create or replace function public.bb_alb_esci(p_token text) returns void
language sql security definer set search_path = '' as $$
  update public.bb_sessioni set chiusa_il = now() where token_hash = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex') and chiusa_il is null
$$;

create or replace function public.bb_alb_borsellino(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_saldo numeric; v_imp numeric; v_nome text;
begin
  select nome into v_nome from public.bb_strutture where id = v_s;
  select coalesce(sum(importo), 0) into v_saldo from public.bb_movimenti_wallet where struttura_id = v_s;
  select coalesce(sum(importo), 0) into v_imp from public.bb_voucher where struttura_id = v_s and stato = 'valido';
  return jsonb_build_object('nome', v_nome, 'saldo', v_saldo, 'impegnato', v_imp, 'disponibile', v_saldo - v_imp,
    'offerte', (select valore from public.impostazioni where chiave = 'bb_offerte'),
    'ricarica_min', (select valore from public.impostazioni where chiave = 'bb_ricarica_min'),
    'ricarica_max', (select valore from public.impostazioni where chiave = 'bb_ricarica_max'),
    'tagli', (select valore from public.impostazioni where chiave = 'bb_ricarica_tagli'),
    'ricariche', coalesce((select jsonb_agg(x) from (select creato_il, metodo, importo, stato, codice from public.bb_ricariche where struttura_id = v_s and stato <> 'preparata' order by creato_il desc limit 15) x), '[]'::jsonb),
    'qr', coalesce((select jsonb_agg(x) from (select codice, camera, importo, stato, creato_il from public.bb_voucher where struttura_id = v_s and (stato = 'valido' or creato_il > now() - interval '7 days') order by creato_il desc limit 120) x), '[]'::jsonb));
end $$;

create or replace function public.bb_alb_ospite_emetti(p_token text, p_camera text, p_numero integer, p_importo numeric, p_chiave text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_saldo numeric; v_imp numeric; v_disp numeric; v_tot numeric; i integer; v_codici jsonb;
begin
  if btrim(coalesce(p_camera, '')) = '' then raise exception 'indica la camera'; end if;
  if p_numero is null or p_numero < 1 or p_numero > 60 then raise exception 'da 1 a 60 QR per richiesta'; end if;
  if p_chiave is null or btrim(p_chiave) = '' then raise exception 'manca la chiave della richiesta'; end if;
  if not (p_importo::text = any (string_to_array((select valore from public.impostazioni where chiave = 'bb_offerte'), ','))
          or to_char(p_importo, 'FM999990') = any (string_to_array((select valore from public.impostazioni where chiave = 'bb_offerte'), ','))) then
    raise exception 'offerta non disponibile'; end if;
  if exists (select 1 from public.bb_voucher where struttura_id = v_s and chiave = p_chiave) then
    return jsonb_build_object('esito', 'gia_creati', 'codici', (select jsonb_agg(codice order by posizione) from public.bb_voucher where struttura_id = v_s and chiave = p_chiave));
  end if;
  perform 1 from public.bb_strutture where id = v_s for update;
  select coalesce(sum(importo), 0) into v_saldo from public.bb_movimenti_wallet where struttura_id = v_s;
  select coalesce(sum(importo), 0) into v_imp from public.bb_voucher where struttura_id = v_s and stato = 'valido';
  v_disp := v_saldo - v_imp; v_tot := p_numero * p_importo;
  if v_tot > v_disp then return jsonb_build_object('esito', 'credito_insufficiente', 'mancano', v_tot - v_disp, 'disponibile', v_disp, 'serve', v_tot); end if;
  for i in 1..p_numero loop
    insert into public.bb_voucher (codice, struttura_id, camera, importo, chiave, posizione)
    values (upper(substr(encode(extensions.gen_random_bytes(9), 'hex'), 1, 14)), v_s, btrim(p_camera), p_importo, p_chiave, i);
  end loop;
  select jsonb_agg(codice order by posizione) into v_codici from public.bb_voucher where struttura_id = v_s and chiave = p_chiave;
  return jsonb_build_object('esito', 'creati', 'codici', v_codici, 'totale', v_tot);
end $$;

create or replace function public.bb_alb_voucher_annulla(p_token text, p_codice text) returns text
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token);
begin
  update public.bb_voucher set stato = 'annullato', annullato_il = now() where codice = p_codice and struttura_id = v_s and stato = 'valido';
  if not found then return 'non_annullabile'; end if;
  return 'annullato';
end $$;

-- Lettura del QR al banco: il credito si scala qui. Un QR si consuma una sola volta.
create or replace function public.bb_voucher_consuma(p_codice text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v public.bb_voucher%rowtype;
begin
  select * into v from public.bb_voucher where codice = upper(btrim(p_codice)) for update;
  if not found then return jsonb_build_object('esito', 'sconosciuto'); end if;
  if v.stato <> 'valido' then return jsonb_build_object('esito', v.stato, 'camera', v.camera); end if;
  update public.bb_voucher set stato = 'usato', usato_il = now() where id = v.id;
  insert into public.bb_movimenti_wallet (struttura_id, tipo, importo, voucher_id) values (v.struttura_id, 'consumo', -v.importo, v.id);
  return jsonb_build_object('esito', 'consumato', 'camera', v.camera, 'importo', v.importo);
end $$;
revoke all on function public.bb_alb_sessione(text), public.bb_alb_esci(text), public.bb_alb_borsellino(text),
  public.bb_alb_ospite_emetti(text, text, integer, numeric, text), public.bb_alb_voucher_annulla(text, text), public.bb_voucher_consuma(text) from public, anon, authenticated;
