-- B&B: borsellino delle strutture e ricariche con PayPal (SANDBOX finché il titolare non approva la regola).
-- Proposta in docs/bb_credito_colazioni_PayPal_proposta.md. Il credito entra solo dopo la cattura verificata sul server di PayPal
-- (stato COMPLETED, importo e valuta uguali alla richiesta); la stessa ricarica non accredita mai due volte.
create table if not exists public.bb_strutture (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  creato_il timestamptz not null default now()
);
create table if not exists public.bb_ricariche (
  id uuid primary key default gen_random_uuid(),
  struttura_id uuid not null references public.bb_strutture (id),
  importo numeric(12,2) not null check (importo > 0),
  stato text not null default 'preparata' check (stato in ('preparata','in_attesa','catturata','annullata','da_verificare','rimborsata')),
  ambiente text not null default 'sandbox' check (ambiente in ('sandbox','live')),
  paypal_order_id text unique,
  paypal_capture_id text unique,
  importo_catturato numeric(12,2),
  valuta text,
  nota text,
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now()
);
create table if not exists public.bb_movimenti_wallet (
  id bigserial primary key,
  struttura_id uuid not null references public.bb_strutture (id),
  ricarica_id uuid references public.bb_ricariche (id),
  tipo text not null check (tipo in ('ricarica','rimborso','impegno','consumo','storno')),
  importo numeric(12,2) not null check (importo <> 0),
  creato_il timestamptz not null default now(),
  unique (ricarica_id, tipo)
);
create or replace view public.bb_borsellino with (security_invoker = true) as
  select s.id as struttura_id, s.nome, coalesce(sum(m.importo), 0)::numeric(12,2) as saldo
  from public.bb_strutture s left join public.bb_movimenti_wallet m on m.struttura_id = s.id group by s.id, s.nome;

alter table public.bb_strutture enable row level security;
alter table public.bb_ricariche enable row level security;
alter table public.bb_movimenti_wallet enable row level security;
create policy lettura_ammessi on public.bb_strutture for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.bb_ricariche for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.bb_movimenti_wallet for select to authenticated using (public.ammesso());
revoke all on public.bb_strutture, public.bb_ricariche, public.bb_movimenti_wallet, public.bb_borsellino from anon;
grant select on public.bb_strutture, public.bb_ricariche, public.bb_movimenti_wallet, public.bb_borsellino to authenticated;

insert into public.impostazioni (chiave, valore) values
  ('bb_ricarica_min', '20'), ('bb_ricarica_max', '1000'), ('bb_ricarica_tagli', '50,100,200,500')
on conflict (chiave) do nothing;

-- Prepara una ricarica: l'importo lo decide il server entro i limiti (impostazioni).
create or replace function public.bb_ricarica_prepara(p_struttura uuid, p_importo numeric)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_min numeric; v_max numeric; v_id uuid;
begin
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  if p_importo is null or p_importo <> round(p_importo, 2) or p_importo < v_min or p_importo > v_max then
    raise exception 'importo non ammesso: da % a % euro, al centesimo', v_min, v_max;
  end if;
  insert into public.bb_ricariche (struttura_id, importo) values (p_struttura, p_importo) returning id into v_id;
  return v_id;
end $$;

-- Applica l'esito verificato di PayPal. Idempotente: una ricarica già catturata non si accredita di nuovo.
create or replace function public.bb_ricarica_applica(p_ricarica uuid, p_order text, p_capture text, p_importo numeric, p_valuta text, p_stato text)
returns text language plpgsql security definer set search_path = '' as $$
declare r public.bb_ricariche%rowtype;
begin
  select * into r from public.bb_ricariche where id = p_ricarica for update;
  if not found then raise exception 'ricarica inesistente'; end if;
  if r.stato = 'catturata' or r.stato = 'rimborsata' then return r.stato; end if;
  if p_order is distinct from r.paypal_order_id then
    update public.bb_ricariche set stato = 'da_verificare', nota = 'ordine PayPal diverso da quello registrato', aggiornato_il = now() where id = r.id;
    return 'da_verificare';
  end if;
  if p_stato = 'COMPLETED' and p_valuta = 'EUR' and p_importo = r.importo and p_capture is not null then
    update public.bb_ricariche set stato = 'catturata', paypal_capture_id = p_capture, importo_catturato = p_importo, valuta = p_valuta, nota = null, aggiornato_il = now() where id = r.id;
    insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo) values (r.struttura_id, r.id, 'ricarica', r.importo)
      on conflict (ricarica_id, tipo) do nothing;
    return 'catturata';
  end if;
  update public.bb_ricariche set stato = 'da_verificare', importo_catturato = p_importo, valuta = p_valuta, paypal_capture_id = p_capture,
    nota = format('esito PayPal non conforme: stato %s, importo %s %s, richiesti %s EUR', p_stato, p_importo, p_valuta, r.importo), aggiornato_il = now()
  where id = r.id;
  return 'da_verificare';
end $$;
revoke all on function public.bb_ricarica_prepara(uuid, numeric), public.bb_ricarica_applica(uuid, text, text, numeric, text, text) from public, anon, authenticated;
