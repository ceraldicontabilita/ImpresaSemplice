-- B&B: ricarica del borsellino con carta tramite SumUp (denaro vero, ambiente «live»).
--  • un pagamento SumUp creato dal sistema per ogni ricarica (checkout con riferimento = id ricarica): il credito entra solo quando
--    SumUp conferma PAID/SUCCESSFUL, in EUR e per l'importo richiesto al centesimo;
--  • i link di pagamento fissi e riutilizzabili (es. 100 € e 200 €) non portano un riferimento: i loro pagamenti compaiono come
--    transazioni ECOM e il titolare li assegna a una struttura con bb_ricarica_da_transazione (verificata sulla transazione SumUp).
alter table public.bb_ricariche add column if not exists sumup_checkout_id text;
alter table public.bb_ricariche add column if not exists sumup_codice text;
alter table public.bb_ricariche drop constraint if exists bb_ricariche_metodo_check;
alter table public.bb_ricariche add constraint bb_ricariche_metodo_check check (metodo in ('paypal','bonifico','contanti','carta'));
create unique index if not exists bb_ricariche_sumup_checkout_unico on public.bb_ricariche (sumup_checkout_id) where sumup_checkout_id is not null;
create unique index if not exists bb_ricariche_sumup_codice_unico on public.bb_ricariche (sumup_codice) where sumup_codice is not null;

create or replace function public.bb_ricarica_prepara_carta(p_struttura uuid, p_importo numeric)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_min numeric; v_max numeric; v_id uuid;
begin
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  if p_importo is null or p_importo <> round(p_importo, 2) or p_importo < v_min or p_importo > v_max then
    raise exception 'importo non ammesso: da % a % euro, al centesimo', v_min, v_max;
  end if;
  insert into public.bb_ricariche (struttura_id, importo, metodo, ambiente) values (p_struttura, p_importo, 'carta', 'live') returning id into v_id;
  return v_id;
end $$;

create or replace function public.bb_ricarica_applica_carta(p_ricarica uuid, p_checkout text, p_codice text, p_importo numeric, p_valuta text, p_stato text)
returns text language plpgsql security definer set search_path = '' as $$
declare r public.bb_ricariche%rowtype;
begin
  select * into r from public.bb_ricariche where id = p_ricarica for update;
  if not found then raise exception 'ricarica inesistente'; end if;
  if r.stato in ('catturata','rimborsata') then return r.stato; end if;
  if p_checkout is distinct from r.sumup_checkout_id then
    update public.bb_ricariche set stato = 'da_verificare', nota = 'pagamento SumUp diverso da quello registrato', aggiornato_il = now() where id = r.id;
    return 'da_verificare';
  end if;
  if p_stato in ('PAID','SUCCESSFUL') and p_valuta = 'EUR' and p_importo = r.importo and p_codice is not null then
    update public.bb_ricariche set stato = 'catturata', sumup_codice = p_codice, importo_catturato = p_importo, valuta = p_valuta, nota = null, aggiornato_il = now() where id = r.id;
    insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo) values (r.struttura_id, r.id, 'ricarica', r.importo)
      on conflict (ricarica_id, tipo) do nothing;
    return 'catturata';
  end if;
  if p_stato in ('FAILED','EXPIRED') then
    update public.bb_ricariche set stato = 'annullata', nota = 'pagamento SumUp ' || p_stato, aggiornato_il = now() where id = r.id;
    return 'annullata';
  end if;
  update public.bb_ricariche set stato = 'da_verificare', importo_catturato = p_importo, valuta = p_valuta, sumup_codice = p_codice,
    nota = format('esito SumUp non conforme: stato %s, importo %s %s, richiesti %s EUR', p_stato, p_importo, p_valuta, r.importo), aggiornato_il = now() where id = r.id;
  return 'da_verificare';
end $$;

-- Pagamenti ricevuti dai link fissi (transazioni e-commerce riuscite) non ancora assegnati a una struttura.
create or replace view public.sumup_ricariche_da_assegnare with (security_invoker = true) as
  select t.codice, t.data, t.importo, t.valuta
  from public.sumup_transazioni t
  where t.dati->>'payment_type' = 'ECOM' and t.stato = 'SUCCESSFUL' and t.valuta = 'EUR'
    and not exists (select 1 from public.bb_ricariche r where r.sumup_codice = t.codice);
grant select on public.sumup_ricariche_da_assegnare to authenticated;
revoke all on public.sumup_ricariche_da_assegnare from anon;

create or replace function public.bb_ricarica_da_transazione(p_struttura uuid, p_codice text, p_registrata_da text default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare t record; v_min numeric; v_max numeric; v_id uuid;
begin
  select * into t from public.sumup_transazioni where codice = p_codice;
  if not found then raise exception 'transazione SumUp non trovata'; end if;
  if t.dati->>'payment_type' <> 'ECOM' or t.stato <> 'SUCCESSFUL' or t.valuta <> 'EUR' then
    raise exception 'la transazione non è un pagamento online riuscito in euro';
  end if;
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  if t.importo < v_min or t.importo > v_max then raise exception 'importo fuori dai limiti della ricarica'; end if;
  if exists (select 1 from public.bb_ricariche where sumup_codice = p_codice) then raise exception 'transazione già assegnata a una ricarica'; end if;
  insert into public.bb_ricariche (struttura_id, importo, metodo, ambiente, stato, sumup_codice, importo_catturato, valuta, registrata_da, nota)
  values (p_struttura, t.importo, 'carta', 'live', 'catturata', p_codice, t.importo, 'EUR', p_registrata_da, 'link di pagamento fisso, assegnato dal titolare') returning id into v_id;
  insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo) values (p_struttura, v_id, 'ricarica', t.importo);
  return v_id;
end $$;
revoke all on function public.bb_ricarica_prepara_carta(uuid, numeric), public.bb_ricarica_applica_carta(uuid, text, text, numeric, text, text), public.bb_ricarica_da_transazione(uuid, text, text) from public, anon, authenticated;
select cron.schedule('bb-ricariche-carta', '*/15 * * * *', $$select public.avvia_funzione('bb-ricarica-sumup', '{"azione":"sincronizza"}'::jsonb)$$);
