-- B&B: rimborsi delle ricariche. Regole: li decide il titolare, caso per caso, col metodo della ricarica; mai più di quanto è stato pagato né
-- più del credito libero; il credito scende solo a rimborso eseguito; nulla si cancella (un rimborso fallito resta con il motivo).
create table if not exists public.bb_rimborsi (
  id bigserial primary key,
  ricarica_id uuid not null references public.bb_ricariche (id),
  struttura_id uuid not null references public.bb_strutture (id),
  importo numeric(12,2) not null check (importo > 0),
  metodo text not null,
  stato text not null default 'richiesto' check (stato in ('richiesto','eseguito','fallito')),
  motivo text not null check (btrim(motivo) <> ''),
  riferimento text,
  nota text,
  registrato_da text,
  creato_il timestamptz not null default now(),
  eseguito_il timestamptz
);
alter table public.bb_rimborsi enable row level security;
create policy lettura_ammessi on public.bb_rimborsi for select to authenticated using (public.ammesso());
revoke all on public.bb_rimborsi from anon;
grant select on public.bb_rimborsi to authenticated;
alter table public.bb_movimenti_wallet add column if not exists rimborso_id bigint unique references public.bb_rimborsi (id);

create or replace function public.bb_rimborso_prepara(p_ricarica uuid, p_importo numeric, p_motivo text, p_registrato_da text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r public.bb_ricariche%rowtype; v_rimb numeric; v_saldo numeric; v_att numeric; v_id bigint; v_tx text;
begin
  select * into r from public.bb_ricariche where id = p_ricarica for update;
  if not found then raise exception 'ricarica inesistente'; end if;
  if r.stato <> 'catturata' then raise exception 'si rimborsa solo una ricarica accreditata (stato attuale: %)', r.stato; end if;
  if p_importo is null or p_importo <= 0 or p_importo <> round(p_importo, 2) then raise exception 'importo non valido'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'serve il motivo del rimborso'; end if;
  select coalesce(sum(importo), 0) into v_rimb from public.bb_rimborsi where ricarica_id = r.id and stato in ('richiesto','eseguito');
  if p_importo > r.importo_catturato - v_rimb then
    raise exception 'si può rimborsare al massimo % euro (pagati % euro, già rimborsati o in corso % euro)', r.importo_catturato - v_rimb, r.importo_catturato, v_rimb;
  end if;
  select coalesce(sum(importo), 0) into v_saldo from public.bb_movimenti_wallet where struttura_id = r.struttura_id;
  select coalesce(sum(importo), 0) into v_att from public.bb_rimborsi where struttura_id = r.struttura_id and stato = 'richiesto';
  if p_importo > v_saldo - v_att then raise exception 'credito libero insufficiente: % euro disponibili', v_saldo - v_att; end if;
  insert into public.bb_rimborsi (ricarica_id, struttura_id, importo, metodo, motivo, registrato_da)
  values (r.id, r.struttura_id, p_importo, r.metodo, btrim(p_motivo), p_registrato_da) returning id into v_id;
  select dati->>'id' into v_tx from public.sumup_transazioni where codice = r.sumup_codice;
  return jsonb_build_object('id', v_id, 'metodo', r.metodo, 'importo', p_importo, 'ambiente', r.ambiente,
    'paypal_capture_id', r.paypal_capture_id, 'sumup_transaction_id', v_tx);
end $$;

create or replace function public.bb_rimborso_conferma(p_id bigint, p_riferimento text default null)
returns text language plpgsql security definer set search_path = '' as $$
declare x public.bb_rimborsi%rowtype; v_tot numeric; v_cat numeric;
begin
  select * into x from public.bb_rimborsi where id = p_id for update;
  if not found then raise exception 'rimborso inesistente'; end if;
  if x.stato = 'eseguito' then return 'eseguito'; end if;
  if x.stato = 'fallito' then raise exception 'rimborso già segnato come fallito'; end if;
  update public.bb_rimborsi set stato = 'eseguito', riferimento = p_riferimento, eseguito_il = now() where id = x.id;
  insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo, rimborso_id) values (x.struttura_id, null, 'rimborso', -x.importo, x.id);
  select coalesce(sum(importo), 0) into v_tot from public.bb_rimborsi where ricarica_id = x.ricarica_id and stato = 'eseguito';
  select importo_catturato into v_cat from public.bb_ricariche where id = x.ricarica_id;
  if v_tot >= v_cat then update public.bb_ricariche set stato = 'rimborsata', aggiornato_il = now() where id = x.ricarica_id; end if;
  return 'eseguito';
end $$;

create or replace function public.bb_rimborso_fallisci(p_id bigint, p_motivo text)
returns text language plpgsql security definer set search_path = '' as $$
begin
  update public.bb_rimborsi set stato = 'fallito', nota = p_motivo where id = p_id and stato = 'richiesto';
  return 'fallito';
end $$;

-- Rimborsi fatti direttamente su SumUp: il denaro è già uscito, quindi si registrano (il credito può risultare negativo se era già speso).
create or replace function public.bb_rimborsi_da_sumup()
returns integer language plpgsql security definer set search_path = '' as $$
declare r record; v_gia numeric; v_rif numeric; v_id bigint; n integer := 0;
begin
  for r in select b.id, b.struttura_id, b.importo_catturato, t.dati from public.bb_ricariche b
           join public.sumup_transazioni t on t.codice = b.sumup_codice
           where b.metodo = 'carta' and b.stato in ('catturata','rimborsata') loop
    v_rif := coalesce((r.dati->>'refunded_amount')::numeric, 0);
    select coalesce(sum(importo), 0) into v_gia from public.bb_rimborsi where ricarica_id = r.id and stato in ('richiesto','eseguito');
    if v_rif > v_gia then
      insert into public.bb_rimborsi (ricarica_id, struttura_id, importo, metodo, motivo, registrato_da, nota)
      values (r.id, r.struttura_id, v_rif - v_gia, 'carta', 'rimborso eseguito direttamente su SumUp', 'SumUp', 'letto dai dati SumUp') returning id into v_id;
      perform public.bb_rimborso_conferma(v_id, 'SumUp');
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;
revoke all on function public.bb_rimborso_prepara(uuid, numeric, text, text), public.bb_rimborso_conferma(bigint, text), public.bb_rimborso_fallisci(bigint, text), public.bb_rimborsi_da_sumup() from public, anon, authenticated;
select cron.schedule('bb-rimborsi-sumup', '5,20,35,50 * * * *', $$select public.bb_rimborsi_da_sumup()$$);
