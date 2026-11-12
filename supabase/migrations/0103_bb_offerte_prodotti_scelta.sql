-- B&B: le offerte colazione (4, 5, 6, 7, 12 €) collegate al Menu. Regole del vecchio gestionale: un'offerta è un prodotto più una bevanda tra alternative
-- scelte dal titolare; si propongono solo combinazioni che non superano l'importo, ai prezzi BANCO del Menu; ogni QR conserva la scelta e i prezzi del momento;
-- una sola scelta per richiesta, uguale per tutti gli ospiti. Senza prodotti collegati all'offerta resta valido il QR «a importo».
create table if not exists public.bb_offerte_prodotti (
  offerta numeric(12,2) not null,
  prodotto_id bigint not null references public.prodotti (id),
  ruolo text not null check (ruolo in ('principale','bevanda')),
  attivo boolean not null default true,
  primary key (offerta, prodotto_id)
);
alter table public.bb_offerte_prodotti enable row level security;
create policy lettura_ammessi on public.bb_offerte_prodotti for select to authenticated using (public.ammesso());
revoke all on public.bb_offerte_prodotti from anon;
grant select on public.bb_offerte_prodotti to authenticated;

alter table public.bb_voucher add column if not exists principale_id bigint references public.prodotti (id);
alter table public.bb_voucher add column if not exists bevanda_id bigint references public.prodotti (id);
alter table public.bb_voucher add column if not exists scelta text;
alter table public.bb_voucher add column if not exists prezzo_scelta numeric(12,2);

create or replace function public.bb_offerta_imposta(p_offerta numeric, p_prodotto bigint, p_ruolo text, p_attivo boolean default true) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_ruolo not in ('principale','bevanda') then raise exception 'ruolo non valido'; end if;
  if not exists (select 1 from public.prodotti where id = p_prodotto) then raise exception 'prodotto inesistente'; end if;
  insert into public.bb_offerte_prodotti (offerta, prodotto_id, ruolo, attivo) values (p_offerta, p_prodotto, p_ruolo, coalesce(p_attivo, true))
  on conflict (offerta, prodotto_id) do update set ruolo = excluded.ruolo, attivo = excluded.attivo;
end $$;
revoke all on function public.bb_offerta_imposta(numeric, bigint, text, boolean) from public, anon;
grant execute on function public.bb_offerta_imposta(numeric, bigint, text, boolean) to authenticated;

-- Menu delle offerte per l'albergatore: prodotti attivi con prezzo banco deciso (un prezzo non deciso non si inventa) e disponibili per i B&B.
create or replace function public.bb_menu_offerte() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('importo', o.importo,
    'principali', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'prezzo', p.prezzo_banco) order by p.nome)
                             from public.bb_offerte_prodotti x join public.prodotti p on p.id = x.prodotto_id
                             where x.offerta = o.importo and x.ruolo = 'principale' and x.attivo and p.bb and p.prezzo_banco is not null), '[]'::jsonb),
    'bevande', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'prezzo', p.prezzo_banco) order by p.nome)
                          from public.bb_offerte_prodotti x join public.prodotti p on p.id = x.prodotto_id
                          where x.offerta = o.importo and x.ruolo = 'bevanda' and x.attivo and p.bb and p.prezzo_banco is not null), '[]'::jsonb)) order by o.importo), '[]'::jsonb)
  from (select unnest(string_to_array((select valore from public.impostazioni where chiave = 'bb_offerte'), ','))::numeric(12,2) as importo) o
$$;
revoke all on function public.bb_menu_offerte() from public, anon, authenticated;

create or replace function public.bb_alb_borsellino(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_saldo numeric; v_imp numeric; v_nome text;
begin
  select nome into v_nome from public.bb_strutture where id = v_s;
  select coalesce(sum(importo), 0) into v_saldo from public.bb_movimenti_wallet where struttura_id = v_s;
  select coalesce(sum(importo), 0) into v_imp from public.bb_voucher where struttura_id = v_s and stato = 'valido';
  return jsonb_build_object('nome', v_nome, 'saldo', v_saldo, 'impegnato', v_imp, 'disponibile', v_saldo - v_imp,
    'offerte', (select valore from public.impostazioni where chiave = 'bb_offerte'),
    'menu', public.bb_menu_offerte(),
    'ricarica_min', (select valore from public.impostazioni where chiave = 'bb_ricarica_min'),
    'ricarica_max', (select valore from public.impostazioni where chiave = 'bb_ricarica_max'),
    'tagli', (select valore from public.impostazioni where chiave = 'bb_ricarica_tagli'),
    'ricariche', coalesce((select jsonb_agg(x) from (select creato_il, metodo, importo, stato, codice from public.bb_ricariche where struttura_id = v_s and stato <> 'preparata' order by creato_il desc limit 15) x), '[]'::jsonb),
    'qr', coalesce((select jsonb_agg(x) from (select codice, camera, importo, stato, creato_il, scelta from public.bb_voucher where struttura_id = v_s and (stato = 'valido' or creato_il > now() - interval '7 days') order by creato_il desc limit 120) x), '[]'::jsonb));
end $$;

create or replace function public.bb_alb_emetti(p_token text, p_camera text, p_numero integer, p_importo numeric, p_chiave text, p_principale bigint default null, p_bevanda bigint default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_saldo numeric; v_imp numeric; v_disp numeric; v_tot numeric; i integer; v_codici jsonb;
  v_configurata boolean; v_np text; v_nb text; v_pp numeric; v_pb numeric; v_scelta text; v_prezzo numeric;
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
  select exists (select 1 from jsonb_array_elements(public.bb_menu_offerte()) m where (m->>'importo')::numeric = p_importo and (jsonb_array_length(m->'principali') > 0 or jsonb_array_length(m->'bevande') > 0)) into v_configurata;
  if v_configurata then
    if p_principale is null or p_bevanda is null then raise exception 'scegli il prodotto e la bevanda'; end if;
    select p.nome, p.prezzo_banco into v_np, v_pp from public.bb_offerte_prodotti x join public.prodotti p on p.id = x.prodotto_id
      where x.offerta = p_importo and x.prodotto_id = p_principale and x.ruolo = 'principale' and x.attivo and p.bb and p.prezzo_banco is not null;
    select p.nome, p.prezzo_banco into v_nb, v_pb from public.bb_offerte_prodotti x join public.prodotti p on p.id = x.prodotto_id
      where x.offerta = p_importo and x.prodotto_id = p_bevanda and x.ruolo = 'bevanda' and x.attivo and p.bb and p.prezzo_banco is not null;
    if v_np is null or v_nb is null then raise exception 'scelta non disponibile per questo menu'; end if;
    if v_pp + v_pb > p_importo then raise exception 'la scelta supera l''importo del menu'; end if;
    v_scelta := v_np || ' + ' || v_nb; v_prezzo := v_pp + v_pb;
  elsif p_principale is not null or p_bevanda is not null then
    raise exception 'questo menu non ha prodotti collegati';
  end if;
  perform 1 from public.bb_strutture where id = v_s for update;
  select coalesce(sum(importo), 0) into v_saldo from public.bb_movimenti_wallet where struttura_id = v_s;
  select coalesce(sum(importo), 0) into v_imp from public.bb_voucher where struttura_id = v_s and stato = 'valido';
  v_disp := v_saldo - v_imp; v_tot := p_numero * p_importo;
  if v_tot > v_disp then return jsonb_build_object('esito', 'credito_insufficiente', 'mancano', v_tot - v_disp, 'disponibile', v_disp, 'serve', v_tot); end if;
  for i in 1..p_numero loop
    insert into public.bb_voucher (codice, struttura_id, camera, importo, chiave, posizione, principale_id, bevanda_id, scelta, prezzo_scelta)
    values (upper(substr(encode(extensions.gen_random_bytes(9), 'hex'), 1, 14)), v_s, btrim(p_camera), p_importo, p_chiave, i, p_principale, p_bevanda, v_scelta, v_prezzo);
  end loop;
  select jsonb_agg(codice order by posizione) into v_codici from public.bb_voucher where struttura_id = v_s and chiave = p_chiave;
  return jsonb_build_object('esito', 'creati', 'codici', v_codici, 'totale', v_tot, 'scelta', v_scelta);
end $$;

-- la vecchia funzione (senza scelta) passa dalla nuova
create or replace function public.bb_alb_ospite_emetti(p_token text, p_camera text, p_numero integer, p_importo numeric, p_chiave text) returns jsonb
language sql security definer set search_path = '' as $$
  select public.bb_alb_emetti(p_token, p_camera, p_numero, p_importo, p_chiave, null, null)
$$;

create or replace function public.bb_voucher_consuma(p_codice text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v public.bb_voucher%rowtype;
begin
  select * into v from public.bb_voucher where codice = upper(btrim(p_codice)) for update;
  if not found then return jsonb_build_object('esito', 'sconosciuto'); end if;
  if v.stato <> 'valido' then return jsonb_build_object('esito', v.stato, 'camera', v.camera, 'scelta', v.scelta); end if;
  update public.bb_voucher set stato = 'usato', usato_il = now() where id = v.id;
  insert into public.bb_movimenti_wallet (struttura_id, tipo, importo, voucher_id) values (v.struttura_id, 'consumo', -v.importo, v.id);
  return jsonb_build_object('esito', 'consumato', 'camera', v.camera, 'importo', v.importo, 'scelta', v.scelta);
end $$;
revoke all on function public.bb_alb_borsellino(text), public.bb_alb_emetti(text, text, integer, numeric, text, bigint, bigint),
  public.bb_alb_ospite_emetti(text, text, integer, numeric, text), public.bb_voucher_consuma(text) from public, anon, authenticated;
