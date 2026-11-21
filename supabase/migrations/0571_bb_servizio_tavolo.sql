-- 0571 (applicata sul database con il nome 0570_bb_servizio_tavolo; rinumerata nel deposito perché esiste anche 0570_assegni_gruppi_e_somme): B&B, servizio al tavolo (risposta del titolare, 21/11/2026, promemoria 53):
-- «il prezzo è per persona, e lo paga l'albergatore; quando ordina sceglie se far consumare al banco o al tavolo con il supplemento» (1,50 € a persona).
-- Ogni QR (= una persona) ha ora servizio 'banco' (nessun supplemento) o 'tavolo' (supplemento = impostazione bb_tavolo_supplemento, fissato al momento della richiesta).
-- Il credito dell'albergatore è impegnato per importo + supplemento al momento della richiesta e scalato alla lettura del banco (regola di sempre: mai all'emissione).
-- Le funzioni vecchie non si cancellano: bb_alb_emetti (7 argomenti) resta, emette solo QR «al banco»; la nuova è bb_alb_emetti_servizio (8 argomenti).
alter table public.bb_voucher add column if not exists servizio text not null default 'banco';
alter table public.bb_voucher add column if not exists supplemento numeric(8,2) not null default 0;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'bb_voucher_servizio_check') then
    alter table public.bb_voucher add constraint bb_voucher_servizio_check check (servizio in ('banco', 'tavolo'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'bb_voucher_supplemento_check') then
    alter table public.bb_voucher add constraint bb_voucher_supplemento_check check (supplemento >= 0 and (servizio = 'tavolo' or supplemento = 0));
  end if;
end $$;
insert into public.impostazioni (chiave, valore) values ('bb_tavolo_supplemento', '1.50') on conflict (chiave) do nothing;

-- Il credito disponibile tiene conto del supplemento dei QR validi.
create or replace function public.bb_disponibile(p_struttura uuid) returns numeric
language sql stable security definer set search_path to '' as $$
  select (select coalesce(sum(importo), 0) from public.bb_movimenti_wallet where struttura_id = p_struttura)
       - (select coalesce(sum(importo + supplemento), 0) from public.bb_voucher where struttura_id = p_struttura and stato = 'valido')
       - (select coalesce(sum(impegnato), 0) from public.bb_asporto where struttura_id = p_struttura and stato = 'ordinato')
$$;

-- Emissione con scelta del servizio (stessi controlli di bb_alb_emetti; totale = persone × (menu + supplemento)).
create or replace function public.bb_alb_emetti_servizio(p_token text, p_camera text, p_numero integer, p_importo numeric, p_chiave text,
  p_principale bigint default null, p_bevanda bigint default null, p_servizio text default 'banco') returns jsonb
language plpgsql security definer set search_path to '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_disp numeric; v_tot numeric; i integer; v_codici jsonb;
  v_configurata boolean; v_np text; v_nb text; v_pp numeric; v_pb numeric; v_scelta text; v_prezzo numeric;
  v_serv text := lower(btrim(coalesce(p_servizio, 'banco'))); v_supp numeric := 0;
begin
  if v_serv not in ('banco', 'tavolo') then raise exception 'scegli se al banco o al tavolo'; end if;
  if v_serv = 'tavolo' then
    begin v_supp := coalesce((select valore from public.impostazioni where chiave = 'bb_tavolo_supplemento')::numeric, 0); exception when others then v_supp := 0; end;
    if v_supp <= 0 then raise exception 'il servizio al tavolo non è attivo: il supplemento non è impostato'; end if;
  end if;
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
  v_disp := public.bb_disponibile(v_s); v_tot := p_numero * (p_importo + v_supp);
  if v_tot > v_disp then return jsonb_build_object('esito', 'credito_insufficiente', 'mancano', v_tot - v_disp, 'disponibile', v_disp, 'serve', v_tot); end if;
  for i in 1..p_numero loop
    insert into public.bb_voucher (codice, struttura_id, camera, importo, chiave, posizione, principale_id, bevanda_id, scelta, prezzo_scelta, servizio, supplemento)
    values (upper(substr(encode(extensions.gen_random_bytes(9), 'hex'), 1, 14)), v_s, btrim(p_camera), p_importo, p_chiave, i, p_principale, p_bevanda, v_scelta, v_prezzo, v_serv, v_supp);
  end loop;
  select jsonb_agg(codice order by posizione) into v_codici from public.bb_voucher where struttura_id = v_s and chiave = p_chiave;
  return jsonb_build_object('esito', 'creati', 'codici', v_codici, 'totale', v_tot, 'scelta', v_scelta, 'servizio', v_serv, 'supplemento', v_supp);
end $$;
revoke execute on function public.bb_alb_emetti_servizio(text, text, integer, numeric, text, bigint, bigint, text) from public, anon, authenticated;
grant execute on function public.bb_alb_emetti_servizio(text, text, integer, numeric, text, bigint, bigint, text) to service_role;

-- Il banco scala menu + supplemento alla lettura e vede il servizio.
create or replace function public.bb_voucher_consuma(p_codice text) returns jsonb
language plpgsql security definer set search_path to '' as $$
declare v public.bb_voucher%rowtype;
begin
  select * into v from public.bb_voucher where codice = upper(btrim(p_codice)) for update;
  if not found then return jsonb_build_object('esito', 'sconosciuto'); end if;
  if v.stato <> 'valido' then return jsonb_build_object('esito', v.stato, 'camera', v.camera, 'scelta', v.scelta, 'servizio', v.servizio); end if;
  update public.bb_voucher set stato = 'usato', usato_il = now() where id = v.id;
  insert into public.bb_movimenti_wallet (struttura_id, tipo, importo, voucher_id) values (v.struttura_id, 'consumo', -(v.importo + v.supplemento), v.id);
  return jsonb_build_object('esito', 'consumato', 'camera', v.camera, 'importo', v.importo, 'supplemento', v.supplemento, 'servizio', v.servizio, 'scelta', v.scelta);
end $$;

-- Ultime letture al banco: con il servizio.
create or replace function public.bb_banco_ultime(p_token text) returns jsonb
language plpgsql security definer set search_path to '' as $$
begin
  perform public.bb_banco_sessione(p_token);
  return coalesce((select jsonb_agg(x) from (select s.nome as struttura, v.camera, v.importo, v.scelta, v.usato_il, v.servizio from public.bb_voucher v
    join public.bb_strutture s on s.id = v.struttura_id where v.stato = 'usato' order by v.usato_il desc limit 30) x), '[]'::jsonb);
end $$;

-- Pagina dell'ospite: dice solo il servizio (nessun importo).
create or replace function public.bb_ospite_apri(p_codice text) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v public.bb_voucher%rowtype; v_cod text := upper(btrim(regexp_replace(coalesce(p_codice, ''), '^BBQ:', '', 'i')));
begin
  if v_cod !~ '^[A-Z0-9]{8,20}$' then return jsonb_build_object('esito', 'non_trovato'); end if;
  select * into v from public.bb_voucher where codice = v_cod;
  if not found then return jsonb_build_object('esito', 'non_trovato'); end if;
  return jsonb_build_object(
    'esito', 'ok',
    'codice', v.codice,
    'stato', v.stato,
    'struttura', (select s.nome from public.bb_strutture s where s.id = v.struttura_id),
    'camera', v.camera,
    'scelta', v.scelta,
    'servizio', v.servizio,
    'usato_il', v.usato_il,
    'prodotti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome,
        'allergeni_confermati', p.allergeni_confermati,
        'allergeni', case when p.allergeni_confermati then to_jsonb(coalesce(p.allergeni, array[]::text[])) else null end,
        'tracce', case when p.allergeni_confermati then to_jsonb(coalesce(p.tracce, array[]::text[])) else null end) order by p.nome)
      from public.prodotti p where p.id in (v.principale_id, v.bevanda_id)), '[]'::jsonb),
    'allergeni_nomi', coalesce((select jsonb_agg(jsonb_build_object('codice', a.codice, 'nome', a.nome) order by a.ordine) from public.allergeni a), '[]'::jsonb),
    'recensioni_link', case when v.stato = 'usato' then nullif((select i.valore from public.impostazioni i where i.chiave = 'bb_recensioni_link'), '') end);
end $$;

-- Area dell'albergatore: impegnato con il supplemento; elenco QR con servizio; supplemento in vigore.
create or replace function public.bb_alb_borsellino(p_token text) returns jsonb
language plpgsql security definer set search_path to '' as $$
declare v_s uuid := public.bb_alb_sessione(p_token); v_saldo numeric; v_imp numeric; v_asp numeric; v_nome text;
begin
  select nome into v_nome from public.bb_strutture where id = v_s;
  select coalesce(sum(importo), 0) into v_saldo from public.bb_movimenti_wallet where struttura_id = v_s;
  select coalesce(sum(importo + supplemento), 0) into v_imp from public.bb_voucher where struttura_id = v_s and stato = 'valido';
  select coalesce(sum(impegnato), 0) into v_asp from public.bb_asporto where struttura_id = v_s and stato = 'ordinato';
  return jsonb_build_object('nome', v_nome, 'saldo', v_saldo, 'impegnato', v_imp + v_asp, 'impegnato_qr', v_imp, 'impegnato_asporto', v_asp, 'disponibile', v_saldo - v_imp - v_asp,
    'offerte', (select valore from public.impostazioni where chiave = 'bb_offerte'),
    'tavolo_supplemento', (select valore from public.impostazioni where chiave = 'bb_tavolo_supplemento'),
    'menu', public.bb_menu_offerte(),
    'ritiro_entro', (select valore from public.impostazioni where chiave = 'bb_asporto_ritiro_entro'),
    'ricarica_min', (select valore from public.impostazioni where chiave = 'bb_ricarica_min'),
    'ricarica_max', (select valore from public.impostazioni where chiave = 'bb_ricarica_max'),
    'tagli', (select valore from public.impostazioni where chiave = 'bb_ricarica_tagli'),
    'ricariche', coalesce((select jsonb_agg(x) from (select creato_il, metodo, importo, stato, codice from public.bb_ricariche where struttura_id = v_s and stato <> 'preparata' order by creato_il desc limit 15) x), '[]'::jsonb),
    'qr', coalesce((select jsonb_agg(x) from (select codice, camera, importo, stato, creato_il, scelta, servizio, supplemento from public.bb_voucher where struttura_id = v_s and (stato = 'valido' or creato_il > now() - interval '7 days') order by creato_il desc limit 120) x), '[]'::jsonb),
    'asporto_prodotti', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'nome', p.nome, 'prezzo', p.prezzo_banco, 'categoria', c.nome) order by c.ordine nulls last, p.nome)
        from public.prodotti p left join public.menu_categorie c on c.id = p.categoria_id where p.bb and p.prezzo_banco is not null and p.visibilita <> 'esaurito'), '[]'::jsonb),
    'asporto', coalesce((select jsonb_agg(x order by x.giorno desc, x.ora desc) from (select a.codice, a.giorno, a.ora, a.stato, a.impegnato, a.addebitato,
        (select jsonb_agg(jsonb_build_object('nome', r.nome, 'quantita', r.quantita, 'consegnata', r.consegnata) order by r.id) from public.bb_asporto_righe r where r.asporto_id = a.id) as righe
        from public.bb_asporto a where a.struttura_id = v_s and (a.stato = 'ordinato' or a.giorno > (now() at time zone 'Europe/Rome')::date - 14) order by a.giorno desc limit 60) x), '[]'::jsonb),
    'avvisi', coalesce((select jsonb_agg(x) from (select testo, creato_il from public.bb_notifiche where struttura_id = v_s and letta_il is null order by creato_il desc limit 20) x), '[]'::jsonb));
end $$;

-- Impostazione modificabile dal titolare: il supplemento del servizio al tavolo (euro per persona, da 0 a 20; 0 = servizio spento).
create or replace function public.bb_impostazione_salva(p_chiave text, p_valore text) returns void
language plpgsql security definer set search_path to '' as $$
declare v text := btrim(coalesce(p_valore, '')); n numeric; x text; lista text[]; norm text[] := array[]::text[]; v_min numeric; v_max numeric; t time; v_tetto numeric;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_chiave in ('bb_ricarica_min', 'bb_ricarica_max') then
    begin n := replace(v, ',', '.')::numeric; exception when others then raise exception 'importo non valido'; end;
    if n <= 0 or n > 100000 then raise exception 'importo fuori limite'; end if;
    v := trim(trailing '.' from to_char(n, 'FM999990.99'));
    select coalesce((select valore::numeric from public.impostazioni where chiave = 'bb_ricarica_min'), 0) into v_min;
    select coalesce((select valore::numeric from public.impostazioni where chiave = 'bb_ricarica_max'), 100000) into v_max;
    if p_chiave = 'bb_ricarica_min' then v_min := n; else v_max := n; end if;
    if v_min > v_max then raise exception 'il minimo non può superare il massimo'; end if;
  elsif p_chiave = 'bb_tavolo_supplemento' then
    begin n := replace(v, ',', '.')::numeric; exception when others then raise exception 'importo non valido'; end;
    if n < 0 or n > 20 then raise exception 'supplemento fuori limite (da 0 a 20 euro per persona)'; end if;
    v := to_char(n, 'FM999990.00');
  elsif p_chiave in ('bb_ricarica_tagli', 'bb_offerte') then
    lista := string_to_array(replace(replace(v, ' ', ''), ';', ','), ',');
    if array_length(lista, 1) is null or array_length(lista, 1) > 8 then raise exception 'da 1 a 8 importi, separati da virgola'; end if;
    v_tetto := 10000; if p_chiave = 'bb_offerte' then v_tetto := 100; end if;
    foreach x in array lista loop
      if x = '' then continue; end if;
      if x !~ '^[0-9]{1,5}$' then raise exception 'importo non valido (solo euro interi): %', x; end if;
      n := x::numeric;
      if n <= 0 or n > v_tetto then raise exception 'importo fuori limite: %', x; end if;
      norm := array_append(norm, n::integer::text);
    end loop;
    if array_length(norm, 1) is null then raise exception 'scrivi almeno un importo'; end if;
    v := array_to_string(norm, ',');
  elsif p_chiave = 'bb_asporto_ritiro_entro' then
    begin t := v::time; exception when others then raise exception 'orario non valido (ore:minuti)'; end;
    if t < time '06:00' or t > time '23:30' then raise exception 'orario fuori limite (dalle 06:00 alle 23:30)'; end if;
    v := to_char(t, 'HH24:MI');
  elsif p_chiave = 'bb_asporto_annullo_ore' then
    if v !~ '^[0-9]{1,2}$' or v::integer > 48 then raise exception 'ore non valide (da 0 a 48)'; end if;
    v := v::integer::text;
  elsif p_chiave = 'bb_recensioni_link' then
    if v <> '' and (v !~ '^https://[^[:space:]]+$' or length(v) > 500) then raise exception 'il link deve iniziare con https://'; end if;
  else
    raise exception 'impostazione non modificabile da qui';
  end if;
  insert into public.impostazioni (chiave, valore) values (p_chiave, v)
  on conflict (chiave) do update set valore = excluded.valore;
end $$;

-- Incassi: il supplemento del tavolo si vede a parte (colonna in fondo; il resto della vista non cambia).
create or replace view public.bb_riepilogo_mensile with (security_invoker = true) as
 SELECT (date_trunc('month'::text, (m.creato_il AT TIME ZONE 'Europe/Rome'::text)))::date AS mese,
    m.struttura_id,
    s.nome,
    (COALESCE(sum(m.importo) FILTER (WHERE (m.tipo = 'ricarica'::text)), (0)::numeric))::numeric(12,2) AS ricariche,
    ((- COALESCE(sum(m.importo) FILTER (WHERE (m.tipo = 'rimborso'::text)), (0)::numeric)))::numeric(12,2) AS rimborsi,
    ((- COALESCE(sum(m.importo) FILTER (WHERE ((m.tipo = 'consumo'::text) AND (m.voucher_id IS NOT NULL))), (0)::numeric)))::numeric(12,2) AS consumi_qr,
    ((- COALESCE(sum(m.importo) FILTER (WHERE ((m.tipo = 'consumo'::text) AND (m.asporto_id IS NOT NULL))), (0)::numeric)))::numeric(12,2) AS consumi_asporto,
    (COALESCE(sum(m.importo) FILTER (WHERE (m.tipo = 'storno'::text)), (0)::numeric))::numeric(12,2) AS storni,
    count(*) FILTER (WHERE ((m.tipo = 'consumo'::text) AND (m.voucher_id IS NOT NULL))) AS colazioni,
    (COALESCE(sum(v.supplemento) FILTER (WHERE ((m.tipo = 'consumo'::text) AND (m.voucher_id IS NOT NULL))), (0)::numeric))::numeric(12,2) AS supplementi_tavolo
   FROM ((public.bb_movimenti_wallet m
     JOIN public.bb_strutture s ON ((s.id = m.struttura_id)))
     LEFT JOIN public.bb_voucher v ON ((v.id = m.voucher_id)))
  GROUP BY ((date_trunc('month'::text, (m.creato_il AT TIME ZONE 'Europe/Rome'::text)))::date), m.struttura_id, s.nome;
alter view public.bb_riepilogo_mensile set (security_invoker = true);
grant select on public.bb_riepilogo_mensile to authenticated;

-- Promemoria 53 risolto.
update public.promemoria_titolare set stato = 'chiuso' where argomento = 'B&B: servizio al tavolo per camera' and stato = 'aperto';
