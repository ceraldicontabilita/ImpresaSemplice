-- B&B · banco da tablet condiviso: un PIN del banco (6 cifre, lo imposta il titolare), sessione di 10 ore dall'ultimo uso, 5 errori = blocco di 15 minuti.
-- Il tablet legge i QR (credito scalato una sola volta per QR) ma non vede altro del gestionale.
-- Regola del titolare (13/11/2026): il ritiro dei QR asporto avviene entro le 12:00 (impostazione bb_asporto_ritiro_entro = 12:00; il QR asporto è da costruire).
insert into public.impostazioni (chiave, valore) values ('bb_asporto_ritiro_entro', '12:00') on conflict (chiave) do update set valore = excluded.valore;
create table if not exists public.bb_banco_accesso (
  id integer primary key check (id = 1),
  pin_hash text,
  pin_impostato_il timestamptz,
  tentativi integer not null default 0,
  bloccato_fino timestamptz
);
create table if not exists public.bb_banco_sessioni (
  token_hash text primary key,
  creato_il timestamptz not null default now(),
  ultimo_uso timestamptz not null default now(),
  scade_il timestamptz not null default now() + interval '10 hours',
  chiusa_il timestamptz
);
alter table public.bb_banco_accesso enable row level security;
alter table public.bb_banco_sessioni enable row level security;
revoke all on public.bb_banco_accesso, public.bb_banco_sessioni from anon, authenticated;
insert into public.bb_banco_accesso (id) values (1) on conflict (id) do nothing;

create or replace function public.bb_banco_imposta_pin(p_pin text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if coalesce(p_pin, '') !~ '^[0-9]{6}$' then raise exception 'il PIN è di 6 cifre'; end if;
  if p_pin ~ '^(\d)\1{5}$' or '0123456789012' like '%' || p_pin || '%' or '9876543210987' like '%' || p_pin || '%' then raise exception 'PIN troppo facile (cifre uguali o in sequenza)'; end if;
  update public.bb_banco_accesso set pin_hash = extensions.crypt(p_pin, extensions.gen_salt('bf')), pin_impostato_il = now(), tentativi = 0, bloccato_fino = null where id = 1;
  update public.bb_banco_sessioni set chiusa_il = now() where chiusa_il is null;
end $$;
revoke all on function public.bb_banco_imposta_pin(text) from public, anon;
grant execute on function public.bb_banco_imposta_pin(text) to authenticated;

create or replace function public.bb_banco_accedi(p_pin text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a public.bb_banco_accesso%rowtype; v_token text; v_nuovi integer;
begin
  select * into a from public.bb_banco_accesso where id = 1 for update;
  if a.pin_hash is null then return jsonb_build_object('esito', 'non_configurato'); end if;
  if a.bloccato_fino is not null and a.bloccato_fino > now() then return jsonb_build_object('esito', 'bloccato', 'fino', a.bloccato_fino); end if;
  if extensions.crypt(coalesce(p_pin, ''), a.pin_hash) <> a.pin_hash then
    v_nuovi := a.tentativi + 1;
    update public.bb_banco_accesso set tentativi = case when v_nuovi >= 5 then 0 else v_nuovi end,
      bloccato_fino = case when v_nuovi >= 5 then now() + interval '15 minutes' else null end where id = 1;
    return jsonb_build_object('esito', case when v_nuovi >= 5 then 'bloccato' else 'accesso_negato' end);
  end if;
  update public.bb_banco_accesso set tentativi = 0, bloccato_fino = null where id = 1;
  v_token := encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.bb_banco_sessioni (token_hash) values (encode(extensions.digest(v_token, 'sha256'), 'hex'));
  return jsonb_build_object('esito', 'ok', 'token', v_token);
end $$;

create or replace function public.bb_banco_sessione(p_token text) returns void
language plpgsql security definer set search_path = '' as $$
declare v integer;
begin
  update public.bb_banco_sessioni set ultimo_uso = now(), scade_il = now() + interval '10 hours'
   where token_hash = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex') and chiusa_il is null and scade_il > now();
  get diagnostics v = row_count;
  if v = 0 then raise exception 'sessione scaduta'; end if;
end $$;

create or replace function public.bb_banco_esci(p_token text) returns void
language sql security definer set search_path = '' as $$
  update public.bb_banco_sessioni set chiusa_il = now() where token_hash = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex') and chiusa_il is null
$$;

create or replace function public.bb_banco_leggi(p_token text, p_codice text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare r jsonb; v_nome text; v_cod text := upper(btrim(regexp_replace(coalesce(p_codice, ''), '^BBQ:', '', 'i')));
begin
  perform public.bb_banco_sessione(p_token);
  if v_cod !~ '^[A-Z0-9]{8,20}$' then return jsonb_build_object('esito', 'codice_non_valido'); end if;
  r := public.bb_voucher_consuma(v_cod);
  select s.nome into v_nome from public.bb_voucher v join public.bb_strutture s on s.id = v.struttura_id where v.codice = v_cod;
  return r || jsonb_build_object('struttura', v_nome, 'codice', v_cod);
end $$;

create or replace function public.bb_banco_ultime(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.bb_banco_sessione(p_token);
  return coalesce((select jsonb_agg(x) from (select s.nome as struttura, v.camera, v.importo, v.scelta, v.usato_il from public.bb_voucher v
    join public.bb_strutture s on s.id = v.struttura_id where v.stato = 'usato' order by v.usato_il desc limit 30) x), '[]'::jsonb);
end $$;
revoke all on function public.bb_banco_accedi(text), public.bb_banco_sessione(text), public.bb_banco_esci(text), public.bb_banco_leggi(text, text), public.bb_banco_ultime(text) from public, anon, authenticated;
