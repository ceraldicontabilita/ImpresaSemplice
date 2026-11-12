-- B&B: anagrafica dell'albergatore e invito per scegliere da sé il PIN. Il titolare crea l'anagrafica e invia il link (WhatsApp o posta):
-- il cliente apre il link, sceglie il suo PIN (6 cifre, il titolare non lo vede mai) e da quel momento entra col PIN.
-- L'invito è segreto e monouso (7 giorni); un nuovo invito serve anche per reimpostare un PIN dimenticato.
alter table public.bb_strutture add column if not exists referente text;
alter table public.bb_strutture add column if not exists email text;
alter table public.bb_strutture add column if not exists telefono text;
alter table public.bb_strutture add column if not exists partita_iva text;
alter table public.bb_strutture add column if not exists codice_destinatario text;
alter table public.bb_strutture add column if not exists pec text;
alter table public.bb_strutture add column if not exists indirizzo text;
alter table public.bb_strutture add column if not exists note text;

create table if not exists public.bb_inviti (
  id bigserial primary key,
  struttura_id uuid not null references public.bb_strutture (id),
  token_hash text not null unique,
  creato_il timestamptz not null default now(),
  scade_il timestamptz not null default now() + interval '7 days',
  usato_il timestamptz
);
alter table public.bb_inviti enable row level security;
revoke all on public.bb_inviti from anon, authenticated;

create or replace view public.bb_borsellino with (security_invoker = true) as
  select s.id as struttura_id, s.nome, coalesce(sum(m.importo), 0)::numeric(12,2) as saldo,
         s.pin_impostato_il, s.referente, s.email, s.telefono, s.partita_iva, s.indirizzo
  from public.bb_strutture s left join public.bb_movimenti_wallet m on m.struttura_id = s.id group by s.id, s.nome;

create or replace function public.bb_struttura_crea_anagrafica(p_nome text, p_referente text, p_email text, p_telefono text, p_partita_iva text, p_indirizzo text, p_note text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if public.bb_norm_nome(p_nome) = '' then raise exception 'il nome non può essere vuoto'; end if;
  if exists (select 1 from public.bb_strutture_nomi where nome_norm = public.bb_norm_nome(p_nome)) then raise exception 'esiste già una struttura con questo nome'; end if;
  insert into public.bb_strutture (nome, referente, email, telefono, partita_iva, indirizzo, note)
  values (btrim(p_nome), nullif(btrim(p_referente), ''), nullif(btrim(p_email), ''), nullif(btrim(p_telefono), ''), nullif(btrim(p_partita_iva), ''), nullif(btrim(p_indirizzo), ''), nullif(btrim(p_note), ''))
  returning id into v_id;
  insert into public.bb_strutture_nomi (struttura_id, nome, nome_norm) values (v_id, btrim(p_nome), public.bb_norm_nome(p_nome));
  return v_id;
end $$;

create or replace function public.bb_struttura_aggiorna_anagrafica(p_id uuid, p_referente text, p_email text, p_telefono text, p_partita_iva text, p_indirizzo text, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.bb_strutture set referente = nullif(btrim(p_referente), ''), email = nullif(btrim(p_email), ''), telefono = nullif(btrim(p_telefono), ''),
    partita_iva = nullif(btrim(p_partita_iva), ''), indirizzo = nullif(btrim(p_indirizzo), ''), note = nullif(btrim(p_note), '') where id = p_id;
  if not found then raise exception 'struttura inesistente'; end if;
end $$;

-- Nuovo invito: il vecchio, se non usato, smette di valere. Il token in chiaro si restituisce una volta sola.
create or replace function public.bb_struttura_invito(p_id uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare v_token text;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if not exists (select 1 from public.bb_strutture where id = p_id) then raise exception 'struttura inesistente'; end if;
  update public.bb_inviti set scade_il = now() where struttura_id = p_id and usato_il is null and scade_il > now();
  v_token := encode(extensions.gen_random_bytes(18), 'hex');
  insert into public.bb_inviti (struttura_id, token_hash) values (p_id, encode(extensions.digest(v_token, 'sha256'), 'hex'));
  return v_token;
end $$;

create or replace function public.bb_alb_invito_stato(p_struttura uuid, p_invito text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_nome text;
begin
  select s.nome into v_nome from public.bb_inviti i join public.bb_strutture s on s.id = i.struttura_id
  where i.struttura_id = p_struttura and i.token_hash = encode(extensions.digest(coalesce(p_invito, ''), 'sha256'), 'hex') and i.usato_il is null and i.scade_il > now();
  if v_nome is null then return jsonb_build_object('valido', false); end if;
  return jsonb_build_object('valido', true, 'nome', v_nome);
end $$;

-- L'albergatore sceglie il PIN con l'invito; poi entra direttamente.
create or replace function public.bb_alb_imposta_pin(p_struttura uuid, p_invito text, p_pin text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_id bigint; v_token text; v_nome text; p text := coalesce(p_pin, '');
begin
  if p !~ '^[0-9]{6}$' then return jsonb_build_object('esito', 'pin_non_valido', 'motivo', 'Il PIN è di 6 cifre.'); end if;
  if p ~ '^(\d)\1{5}$' or '0123456789012' like '%' || p || '%' or '9876543210987' like '%' || p || '%' then
    return jsonb_build_object('esito', 'pin_debole', 'motivo', 'PIN troppo facile (cifre uguali o in sequenza): scegline un altro.');
  end if;
  select i.id, s.nome into v_id, v_nome from public.bb_inviti i join public.bb_strutture s on s.id = i.struttura_id
   where i.struttura_id = p_struttura and i.token_hash = encode(extensions.digest(coalesce(p_invito, ''), 'sha256'), 'hex') and i.usato_il is null and i.scade_il > now() for update of i;
  if v_id is null then return jsonb_build_object('esito', 'invito_non_valido'); end if;
  update public.bb_inviti set usato_il = now() where id = v_id;
  update public.bb_strutture set pin_hash = extensions.crypt(p, extensions.gen_salt('bf')), pin_impostato_il = now(), pin_tentativi = 0, pin_bloccato_fino = null where id = p_struttura;
  update public.bb_sessioni set chiusa_il = now() where struttura_id = p_struttura and chiusa_il is null;
  v_token := encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.bb_sessioni (token_hash, struttura_id) values (encode(extensions.digest(v_token, 'sha256'), 'hex'), p_struttura);
  return jsonb_build_object('esito', 'ok', 'token', v_token, 'nome', v_nome);
end $$;

revoke all on function public.bb_struttura_crea_anagrafica(text, text, text, text, text, text, text), public.bb_struttura_aggiorna_anagrafica(uuid, text, text, text, text, text, text),
  public.bb_struttura_invito(uuid), public.bb_alb_invito_stato(uuid, text), public.bb_alb_imposta_pin(uuid, text, text) from public, anon;
grant execute on function public.bb_struttura_crea_anagrafica(text, text, text, text, text, text, text), public.bb_struttura_aggiorna_anagrafica(uuid, text, text, text, text, text, text),
  public.bb_struttura_invito(uuid) to authenticated;
revoke all on function public.bb_alb_invito_stato(uuid, text), public.bb_alb_imposta_pin(uuid, text, text) from authenticated;
-- il PIN lo sceglie l'albergatore: il titolare non può più impostarlo
revoke execute on function public.bb_struttura_imposta_pin(uuid, text) from authenticated;
