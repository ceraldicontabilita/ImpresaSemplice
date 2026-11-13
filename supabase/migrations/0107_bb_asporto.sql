-- B&B · QR asporto (regole del vecchio gestionale, §8, con il ritiro entro le 12:00 deciso dal titolare il 13/11/2026):
--  • l'albergatore ordina prodotti ai prezzi BANCO per un giorno e un'ora di ritiro (entro le 12:00); l'importo è IMPEGNATO sul borsellino (non spendibile, non addebitato);
--  • si addebita alla consegna, sulla quantità effettivamente consegnata; consegna parziale: la differenza torna disponibile con un avviso (saldo prima e dopo);
--  • l'albergatore annulla fino a un'ora prima del ritiro e l'impegno si libera; dopo il limite delle 12:00 un ordine non ritirato si addebita (il prodotto è stato preparato);
--  • credito libero = saldo - QR ospite validi - impegni degli ordini asporto; stessa chiave = stessa richiesta.
create table if not exists public.bb_asporto (
  id uuid primary key default gen_random_uuid(),
  codice text not null unique,
  struttura_id uuid not null references public.bb_strutture (id),
  giorno date not null,
  ora time not null,
  stato text not null default 'ordinato' check (stato in ('ordinato','consegnato','annullato','non_ritirato')),
  impegnato numeric(12,2) not null check (impegnato > 0),
  addebitato numeric(12,2),
  chiave text,
  nota text,
  creato_il timestamptz not null default now(),
  consegnato_il timestamptz,
  annullato_il timestamptz,
  unique (struttura_id, chiave)
);
create table if not exists public.bb_asporto_righe (
  id bigserial primary key,
  asporto_id uuid not null references public.bb_asporto (id),
  prodotto_id bigint references public.prodotti (id),
  nome text not null,
  prezzo numeric(10,2) not null check (prezzo > 0),
  quantita integer not null check (quantita > 0),
  consegnata integer check (consegnata is null or consegnata >= 0)
);
create table if not exists public.bb_notifiche (
  id bigserial primary key,
  struttura_id uuid not null references public.bb_strutture (id),
  testo text not null,
  creato_il timestamptz not null default now(),
  letta_il timestamptz
);
alter table public.bb_asporto enable row level security;
alter table public.bb_asporto_righe enable row level security;
alter table public.bb_notifiche enable row level security;
create policy lettura_ammessi on public.bb_asporto for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.bb_asporto_righe for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.bb_notifiche for select to authenticated using (public.ammesso());
revoke all on public.bb_asporto, public.bb_asporto_righe, public.bb_notifiche from anon;
grant select on public.bb_asporto, public.bb_asporto_righe, public.bb_notifiche to authenticated;
alter table public.bb_movimenti_wallet add column if not exists asporto_id uuid unique references public.bb_asporto (id);
insert into public.impostazioni (chiave, valore) values ('bb_asporto_annullo_ore', '1') on conflict (chiave) do nothing;

create or replace function public.bb_disponibile(p_struttura uuid) returns numeric
language sql stable security definer set search_path = '' as $$
  select (select coalesce(sum(importo), 0) from public.bb_movimenti_wallet where struttura_id = p_struttura)
       - (select coalesce(sum(importo), 0) from public.bb_voucher where struttura_id = p_struttura and stato = 'valido')
       - (select coalesce(sum(impegnato), 0) from public.bb_asporto where struttura_id = p_struttura and stato = 'ordinato')
$$;

create or replace function public.bb_alb_asporto_crea(p_token text, p_giorno date, p_ora time, p_righe jsonb, p_chiave text, p_nota text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_limite time; v_oggi date := (now() at time zone 'Europe/Rome')::date; r jsonb; p public.prodotti%rowtype;
  v_q integer; v_tot numeric := 0; v_righe jsonb := '[]'::jsonb; v_disp numeric; v_id uuid; v_cod text; v_esistente text; v_n integer := 0;
begin
  if p_chiave is null or btrim(p_chiave) = '' then raise exception 'manca la chiave della richiesta'; end if;
  select codice into v_esistente from public.bb_asporto where struttura_id = v_s and chiave = p_chiave;
  if v_esistente is not null then return jsonb_build_object('esito', 'gia_creato', 'codice', v_esistente); end if;
  select valore::time into v_limite from public.impostazioni where chiave = 'bb_asporto_ritiro_entro';
  if p_giorno is null or p_ora is null then raise exception 'indica giorno e ora del ritiro'; end if;
  if p_ora > v_limite then raise exception 'il ritiro è possibile entro le %', to_char(v_limite, 'HH24:MI'); end if;
  if ((p_giorno + p_ora) at time zone 'Europe/Rome') <= now() then raise exception 'il ritiro deve essere in un momento futuro'; end if;
  if p_righe is null or jsonb_typeof(p_righe) <> 'array' or jsonb_array_length(p_righe) = 0 then raise exception 'scegli almeno un prodotto'; end if;
  for r in select * from jsonb_array_elements(p_righe) loop
    v_n := v_n + 1; if v_n > 50 then raise exception 'troppi prodotti in un ordine'; end if;
    v_q := (r->>'quantita')::integer;
    if v_q is null or v_q <= 0 or v_q > 500 then raise exception 'quantità non valida'; end if;
    select * into p from public.prodotti where id = (r->>'prodotto_id')::bigint;
    if not found or not p.bb or p.prezzo_banco is null or p.visibilita = 'esaurito' then raise exception 'prodotto non disponibile per l''asporto'; end if;
    v_tot := v_tot + p.prezzo_banco * v_q;
    v_righe := v_righe || jsonb_build_object('prodotto_id', p.id, 'nome', p.nome, 'prezzo', p.prezzo_banco, 'quantita', v_q);
  end loop;
  perform 1 from public.bb_strutture where id = v_s for update;
  v_disp := public.bb_disponibile(v_s);
  if v_tot > v_disp then return jsonb_build_object('esito', 'credito_insufficiente', 'mancano', v_tot - v_disp, 'disponibile', v_disp, 'serve', v_tot); end if;
  v_cod := upper(substr(encode(extensions.gen_random_bytes(9), 'hex'), 1, 14));
  insert into public.bb_asporto (codice, struttura_id, giorno, ora, impegnato, chiave, nota) values (v_cod, v_s, p_giorno, p_ora, v_tot, p_chiave, nullif(btrim(p_nota), '')) returning id into v_id;
  insert into public.bb_asporto_righe (asporto_id, prodotto_id, nome, prezzo, quantita)
  select v_id, (x->>'prodotto_id')::bigint, x->>'nome', (x->>'prezzo')::numeric, (x->>'quantita')::integer from jsonb_array_elements(v_righe) x;
  return jsonb_build_object('esito', 'creato', 'codice', v_cod, 'totale', v_tot);
end $$;

create or replace function public.bb_alb_asporto_annulla(p_token text, p_codice text) returns text
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); a public.bb_asporto%rowtype; v_ore numeric;
begin
  select * into a from public.bb_asporto where codice = p_codice and struttura_id = v_s for update;
  if not found or a.stato <> 'ordinato' then return 'non_annullabile'; end if;
  select valore::numeric into v_ore from public.impostazioni where chiave = 'bb_asporto_annullo_ore';
  if ((a.giorno + a.ora) at time zone 'Europe/Rome') - make_interval(hours => v_ore::integer) <= now() then return 'oltre_il_termine'; end if;
  update public.bb_asporto set stato = 'annullato', annullato_il = now() where id = a.id;
  return 'annullato';
end $$;

create or replace function public.bb_asporto_apri(p_codice text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a public.bb_asporto%rowtype; v_cod text := upper(btrim(regexp_replace(coalesce(p_codice, ''), '^BBA:', '', 'i')));
begin
  select * into a from public.bb_asporto where codice = v_cod;
  if not found then return jsonb_build_object('esito', 'sconosciuto'); end if;
  return jsonb_build_object('esito', a.stato, 'codice', a.codice, 'struttura', (select nome from public.bb_strutture where id = a.struttura_id),
    'giorno', a.giorno, 'ora', a.ora, 'impegnato', a.impegnato, 'addebitato', a.addebitato,
    'righe', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nome', r.nome, 'prezzo', r.prezzo, 'quantita', r.quantita, 'consegnata', r.consegnata) order by r.id) from public.bb_asporto_righe r where r.asporto_id = a.id), '[]'::jsonb));
end $$;

-- Consegna al banco: p_consegnate = [{"riga_id": 1, "quantita": 8}] (le righe non indicate si considerano consegnate per intero). L'addebito è sulla quantità consegnata.
create or replace function public.bb_asporto_consegna(p_codice text, p_consegnate jsonb default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a public.bb_asporto%rowtype; r public.bb_asporto_righe%rowtype; v_q integer; v_add numeric := 0; v_saldo_prima numeric; v_diff numeric; v_cod text := upper(btrim(regexp_replace(coalesce(p_codice, ''), '^BBA:', '', 'i')));
  v_x jsonb;
begin
  select * into a from public.bb_asporto where codice = v_cod for update;
  if not found then return jsonb_build_object('esito', 'sconosciuto'); end if;
  if a.stato <> 'ordinato' then return jsonb_build_object('esito', a.stato); end if;
  select coalesce(sum(importo), 0) into v_saldo_prima from public.bb_movimenti_wallet where struttura_id = a.struttura_id;
  for r in select * from public.bb_asporto_righe where asporto_id = a.id order by id loop
    v_q := r.quantita;
    if p_consegnate is not null then
      select x into v_x from jsonb_array_elements(p_consegnate) x where (x->>'riga_id')::bigint = r.id limit 1;
      if v_x is not null then
        v_q := (v_x->>'quantita')::integer;
        if v_q is null or v_q < 0 or v_q > r.quantita then raise exception 'quantità consegnata non valida per %', r.nome; end if;
      end if;
    end if;
    update public.bb_asporto_righe set consegnata = v_q where id = r.id;
    v_add := v_add + v_q * r.prezzo;
  end loop;
  update public.bb_asporto set stato = 'consegnato', addebitato = v_add, consegnato_il = now() where id = a.id;
  if v_add > 0 then insert into public.bb_movimenti_wallet (struttura_id, tipo, importo, asporto_id) values (a.struttura_id, 'consumo', -v_add, a.id); end if;
  v_diff := a.impegnato - v_add;
  if v_diff > 0 then
    insert into public.bb_notifiche (struttura_id, testo) values (a.struttura_id,
      format('Ritiro parziale dell''ordine asporto del %s: addebitati %s euro su %s impegnati. Tornano %s euro nel tuo credito (saldo prima %s euro, dopo %s euro).',
             to_char(a.giorno, 'DD/MM/YYYY'), v_add, a.impegnato, v_diff, v_saldo_prima, v_saldo_prima - v_add));
  end if;
  return jsonb_build_object('esito', 'consegnato', 'addebitato', v_add, 'impegnato', a.impegnato, 'tornano', greatest(v_diff, 0));
end $$;

-- Ordini non ritirati entro il limite: l'importo impegnato si addebita (il prodotto è stato preparato) e l'albergatore è avvisato.
create or replace function public.bb_asporto_scadenze() returns integer
language plpgsql security definer set search_path = '' as $$
declare a public.bb_asporto%rowtype; v_limite time; n integer := 0;
begin
  select valore::time into v_limite from public.impostazioni where chiave = 'bb_asporto_ritiro_entro';
  for a in select * from public.bb_asporto where stato = 'ordinato' and ((giorno + v_limite) at time zone 'Europe/Rome') < now() for update loop
    update public.bb_asporto set stato = 'non_ritirato', addebitato = a.impegnato where id = a.id;
    insert into public.bb_movimenti_wallet (struttura_id, tipo, importo, asporto_id) values (a.struttura_id, 'consumo', -a.impegnato, a.id);
    insert into public.bb_notifiche (struttura_id, testo) values (a.struttura_id,
      format('L''ordine asporto del %s non è stato ritirato entro le %s: addebitati %s euro, perché il prodotto era stato preparato.', to_char(a.giorno, 'DD/MM/YYYY'), to_char(v_limite, 'HH24:MI'), a.impegnato));
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function public.bb_alb_avvisi_letti(p_token text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token);
begin update public.bb_notifiche set letta_il = now() where struttura_id = v_s and letta_il is null; end $$;

-- QR ospite: il credito libero ora tiene conto anche degli ordini asporto
create or replace function public.bb_alb_emetti(p_token text, p_camera text, p_numero integer, p_importo numeric, p_chiave text, p_principale bigint default null, p_bevanda bigint default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_disp numeric; v_tot numeric; i integer; v_codici jsonb;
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
  v_disp := public.bb_disponibile(v_s); v_tot := p_numero * p_importo;
  if v_tot > v_disp then return jsonb_build_object('esito', 'credito_insufficiente', 'mancano', v_tot - v_disp, 'disponibile', v_disp, 'serve', v_tot); end if;
  for i in 1..p_numero loop
    insert into public.bb_voucher (codice, struttura_id, camera, importo, chiave, posizione, principale_id, bevanda_id, scelta, prezzo_scelta)
    values (upper(substr(encode(extensions.gen_random_bytes(9), 'hex'), 1, 14)), v_s, btrim(p_camera), p_importo, p_chiave, i, p_principale, p_bevanda, v_scelta, v_prezzo);
  end loop;
  select jsonb_agg(codice order by posizione) into v_codici from public.bb_voucher where struttura_id = v_s and chiave = p_chiave;
  return jsonb_build_object('esito', 'creati', 'codici', v_codici, 'totale', v_tot, 'scelta', v_scelta);
end $$;

create or replace function public.bb_alb_borsellino(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_saldo numeric; v_imp numeric; v_asp numeric; v_nome text;
begin
  select nome into v_nome from public.bb_strutture where id = v_s;
  select coalesce(sum(importo), 0) into v_saldo from public.bb_movimenti_wallet where struttura_id = v_s;
  select coalesce(sum(importo), 0) into v_imp from public.bb_voucher where struttura_id = v_s and stato = 'valido';
  select coalesce(sum(impegnato), 0) into v_asp from public.bb_asporto where struttura_id = v_s and stato = 'ordinato';
  return jsonb_build_object('nome', v_nome, 'saldo', v_saldo, 'impegnato', v_imp + v_asp, 'impegnato_qr', v_imp, 'impegnato_asporto', v_asp, 'disponibile', v_saldo - v_imp - v_asp,
    'offerte', (select valore from public.impostazioni where chiave = 'bb_offerte'),
    'menu', public.bb_menu_offerte(),
    'ritiro_entro', (select valore from public.impostazioni where chiave = 'bb_asporto_ritiro_entro'),
    'ricarica_min', (select valore from public.impostazioni where chiave = 'bb_ricarica_min'),
    'ricarica_max', (select valore from public.impostazioni where chiave = 'bb_ricarica_max'),
    'tagli', (select valore from public.impostazioni where chiave = 'bb_ricarica_tagli'),
    'ricariche', coalesce((select jsonb_agg(x) from (select creato_il, metodo, importo, stato, codice from public.bb_ricariche where struttura_id = v_s and stato <> 'preparata' order by creato_il desc limit 15) x), '[]'::jsonb),
    'qr', coalesce((select jsonb_agg(x) from (select codice, camera, importo, stato, creato_il, scelta from public.bb_voucher where struttura_id = v_s and (stato = 'valido' or creato_il > now() - interval '7 days') order by creato_il desc limit 120) x), '[]'::jsonb),
    'asporto_prodotti', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'prezzo', p.prezzo_banco, 'categoria', c.nome) order by c.ordine nulls last, p.nome)
        from public.prodotti p left join public.menu_categorie c on c.id = p.categoria_id where p.bb and p.prezzo_banco is not null and p.visibilita <> 'esaurito'), '[]'::jsonb),
    'asporto', coalesce((select jsonb_agg(x order by x.giorno desc, x.ora desc) from (select a.codice, a.giorno, a.ora, a.stato, a.impegnato, a.addebitato,
        (select jsonb_agg(jsonb_build_object('nome', r.nome, 'quantita', r.quantita, 'consegnata', r.consegnata) order by r.id) from public.bb_asporto_righe r where r.asporto_id = a.id) as righe
        from public.bb_asporto a where a.struttura_id = v_s and (a.stato = 'ordinato' or a.giorno > (now() at time zone 'Europe/Rome')::date - 14) order by a.giorno desc limit 60) x), '[]'::jsonb),
    'avvisi', coalesce((select jsonb_agg(x) from (select testo, creato_il from public.bb_notifiche where struttura_id = v_s and letta_il is null order by creato_il desc limit 20) x), '[]'::jsonb));
end $$;

revoke all on function public.bb_disponibile(uuid), public.bb_alb_asporto_crea(text, date, time, jsonb, text, text), public.bb_alb_asporto_annulla(text, text),
  public.bb_asporto_apri(text), public.bb_asporto_consegna(text, jsonb), public.bb_asporto_scadenze(), public.bb_alb_avvisi_letti(text),
  public.bb_alb_emetti(text, text, integer, numeric, text, bigint, bigint), public.bb_alb_borsellino(text) from public, anon, authenticated;
select cron.schedule('bb-asporto-scadenze', '7,22,37,52 * * * *', $$select public.bb_asporto_scadenze()$$);
