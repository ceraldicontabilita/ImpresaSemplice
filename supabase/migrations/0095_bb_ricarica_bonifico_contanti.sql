-- B&B: ricarica del borsellino con bonifico e con contanti (oltre a PayPal sandbox).
--  • bonifico: la ricarica nasce «in attesa» con un codice da scrivere nella causale; il credito entra solo quando in banca c'è UN
--    movimento in entrata con quel codice e l'importo uguale al centesimo (un movimento serve una sola ricarica); importo diverso = «da verificare»;
--  • contanti: li registra il titolare al banco, il credito entra subito; non è ricavo (il ricavo nasce al consumo).
-- Le ricariche con bonifico e contanti sono denaro vero (ambiente «live»): le prove si fanno solo con prove annullate.
alter table public.bb_ricariche add column if not exists metodo text not null default 'paypal';
alter table public.bb_ricariche add column if not exists codice text;
alter table public.bb_ricariche add column if not exists movimento_id bigint;
alter table public.bb_ricariche add column if not exists registrata_da text;
alter table public.bb_ricariche drop constraint if exists bb_ricariche_metodo_check;
alter table public.bb_ricariche add constraint bb_ricariche_metodo_check check (metodo in ('paypal','bonifico','contanti'));
create unique index if not exists bb_ricariche_codice_unico on public.bb_ricariche (codice) where codice is not null;
create unique index if not exists bb_ricariche_movimento_unico on public.bb_ricariche (movimento_id) where movimento_id is not null;

create or replace function public.bb_ricarica_prepara_bonifico(p_struttura uuid, p_importo numeric)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_min numeric; v_max numeric; v_id uuid; v_codice text; v_iban text; i integer := 0;
begin
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  if p_importo is null or p_importo <> round(p_importo, 2) or p_importo < v_min or p_importo > v_max then
    raise exception 'importo non ammesso: da % a % euro, al centesimo', v_min, v_max;
  end if;
  select iban into v_iban from public.conti where iban = 'IT13X0503403406000000005462';
  loop
    v_codice := 'RICB' || (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '') from generate_series(1, 6));
    begin
      insert into public.bb_ricariche (struttura_id, importo, metodo, ambiente, stato, codice)
      values (p_struttura, p_importo, 'bonifico', 'live', 'in_attesa', v_codice) returning id into v_id;
      exit;
    exception when unique_violation then i := i + 1; if i > 5 then raise; end if;
    end;
  end loop;
  return jsonb_build_object('ricarica_id', v_id, 'codice', v_codice, 'importo', p_importo, 'iban', v_iban,
    'causale', 'Ricarica colazioni ' || v_codice);
end $$;

create or replace function public.bb_ricarica_contanti(p_struttura uuid, p_importo numeric, p_registrata_da text default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_min numeric; v_max numeric; v_id uuid;
begin
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  if p_importo is null or p_importo <> round(p_importo, 2) or p_importo < v_min or p_importo > v_max then
    raise exception 'importo non ammesso: da % a % euro, al centesimo', v_min, v_max;
  end if;
  insert into public.bb_ricariche (struttura_id, importo, metodo, ambiente, stato, importo_catturato, valuta, registrata_da)
  values (p_struttura, p_importo, 'contanti', 'live', 'catturata', p_importo, 'EUR', p_registrata_da) returning id into v_id;
  insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo) values (p_struttura, v_id, 'ricarica', p_importo);
  return v_id;
end $$;

create or replace function public.bb_ricarica_riconcilia_bonifici()
returns table (controllate integer, accreditate integer, da_verificare integer, ancora_in_attesa integer)
language plpgsql security definer set search_path = '' as $$
declare r public.bb_ricariche%rowtype; m record; n integer; v_ctrl integer := 0; v_ok integer := 0; v_ver integer := 0; v_att integer := 0; v_cod text;
begin
  for r in select * from public.bb_ricariche where metodo = 'bonifico' and stato = 'in_attesa' order by creato_il for update loop
    v_ctrl := v_ctrl + 1;
    v_cod := regexp_replace(upper(r.codice), '[^A-Z0-9]', '', 'g');
    select count(*) into n from public.movimenti_banca b
      where b.importo > 0 and b.data_contabile >= (r.creato_il::date - 1)
        and regexp_replace(upper(b.descrizione), '[^A-Z0-9]', '', 'g') like '%' || v_cod || '%'
        and not exists (select 1 from public.bb_ricariche x where x.movimento_id = b.id);
    if n = 0 then v_att := v_att + 1; continue; end if;
    if n > 1 then
      update public.bb_ricariche set stato = 'da_verificare', nota = 'più movimenti in banca con lo stesso codice', aggiornato_il = now() where id = r.id;
      v_ver := v_ver + 1; continue;
    end if;
    select b.id, b.importo into m from public.movimenti_banca b
      where b.importo > 0 and b.data_contabile >= (r.creato_il::date - 1)
        and regexp_replace(upper(b.descrizione), '[^A-Z0-9]', '', 'g') like '%' || v_cod || '%'
        and not exists (select 1 from public.bb_ricariche x where x.movimento_id = b.id);
    if m.importo = r.importo then
      update public.bb_ricariche set stato = 'catturata', movimento_id = m.id, importo_catturato = m.importo, valuta = 'EUR', nota = null, aggiornato_il = now() where id = r.id;
      insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo) values (r.struttura_id, r.id, 'ricarica', r.importo)
        on conflict (ricarica_id, tipo) do nothing;
      v_ok := v_ok + 1;
    else
      update public.bb_ricariche set stato = 'da_verificare', movimento_id = m.id, importo_catturato = m.importo, valuta = 'EUR',
        nota = format('bonifico di importo diverso: ricevuti %s euro, richiesti %s euro', m.importo, r.importo), aggiornato_il = now() where id = r.id;
      v_ver := v_ver + 1;
    end if;
  end loop;
  return query select v_ctrl, v_ok, v_ver, v_att;
end $$;

revoke all on function public.bb_ricarica_prepara_bonifico(uuid, numeric), public.bb_ricarica_contanti(uuid, numeric, text), public.bb_ricarica_riconcilia_bonifici() from public, anon, authenticated;
select cron.schedule('bb-ricariche-bonifici', '*/15 * * * *', $$select * from public.bb_ricarica_riconcilia_bonifici()$$);
