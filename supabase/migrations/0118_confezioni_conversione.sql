-- Conversione dei confezionamenti (richiesta del titolare 13/11/2026): «nelle fatture, se c'è CT c'è anche da quanti pezzi è composto il collo».
-- La quantità per collo si legge dalla DESCRIZIONE della riga: «X 6», «CTX24», «CL33X24», «(CT 2CF)», «2X5KG», «CF 400PZ»; il peso totale
-- del cartone (KAR) è la misura più grande («22G 2.64KG»). Se la descrizione non basta, la riga NON si converte (resta da scaricare a mano):
-- niente quantità inventate. Esempio che NON si converte: «SKIPPER LT.1» in CT, perché non dice quanti pezzi ci sono nel collo.
create or replace function public.confezione_base(p_descr text, p_unita text) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare d text := upper(replace(coalesce(p_descr, ''), ',', '.')); u text := upper(btrim(coalesce(p_unita, '')));
        mm text[]; fam text; famm text := null; v numeric; mmax numeric := null; mcount integer := 0;
        nxm text[]; n_ctcf numeric; n_x numeric; n_pz numeric;
begin
  for mm in select m from regexp_matches(d, '(\d+(?:\.\d+)?)\s*(KG|GR|G|LT|L|ML|CL)(?![A-Z])', 'g') as r(m) loop
    fam := case when mm[2] in ('KG','GR','G') then 'massa' else 'volume' end;
    v := mm[1]::numeric * case mm[2] when 'KG' then 1000 when 'GR' then 1 when 'G' then 1 when 'LT' then 1000 when 'L' then 1000 when 'ML' then 1 else 10 end;
    if famm is not null and famm <> fam then return null; end if;
    famm := fam; mcount := mcount + 1; mmax := greatest(coalesce(mmax, 0), v);
  end loop;
  for mm in select m from regexp_matches(d, '(?:^|[^A-Z])(KG|GR|LT|ML|CL)\.?\s*(\d+(?:\.\d+)?)', 'g') as r(m) loop
    fam := case when mm[1] in ('KG','GR') then 'massa' else 'volume' end;
    v := mm[2]::numeric * case mm[1] when 'KG' then 1000 when 'GR' then 1 when 'LT' then 1000 when 'ML' then 1 else 10 end;
    if famm is not null and famm <> fam then return null; end if;
    famm := fam; mcount := mcount + 1; mmax := greatest(coalesce(mmax, 0), v);
  end loop;
  nxm := regexp_match(d, '(\d+)\s*X\s*(\d+(?:\.\d+)?)\s*(KG|GR|G|LT|L|ML|CL)(?![A-Z])');
  n_ctcf := (regexp_match(d, 'CT\s*X?\s*(\d+)\s*CF'))[1]::numeric;
  n_x := (regexp_match(d, '(?:^|[^A-Z])(?:CT)?X\s*(\d+)(?![0-9.]*\s*(?:KG|GR|G|LT|L|ML|CL))'))[1]::numeric;
  n_pz := (regexp_match(d, '(\d+)\s*(?:PZ|PEZZI)'))[1]::numeric;
  if u in ('CT','C5','CRT','CARTONE','KAR') then
    if nxm is not null and mcount = 1 then return jsonb_build_object('famiglia', famm, 'base', nxm[1]::numeric * mmax);
    elsif n_ctcf is not null and mcount = 1 then return jsonb_build_object('famiglia', famm, 'base', n_ctcf * mmax);
    elsif n_x is not null and mcount = 1 then return jsonb_build_object('famiglia', famm, 'base', n_x * mmax);
    elsif n_x is not null and mcount = 0 then return jsonb_build_object('famiglia', 'pezzi', 'base', n_x);
    elsif u in ('KAR','CRT') and mcount >= 1 then return jsonb_build_object('famiglia', famm, 'base', mmax);
    end if;
    return null;
  elsif u in ('CF','CONFEZIONI','CONF','B4','BT') then
    if n_pz is not null and mcount = 0 then return jsonb_build_object('famiglia', 'pezzi', 'base', n_pz);
    elsif mcount = 1 then return jsonb_build_object('famiglia', famm, 'base', mmax);
    end if;
    return null;
  end if;
  return null;
end $$;

create or replace function public.lotto_fattore(p_descr text, p_unita text) returns jsonb
language sql immutable set search_path = '' as $$
  select case when public.unita_famiglia(p_unita) is not null
              then jsonb_build_object('famiglia', public.unita_famiglia(p_unita), 'base', public.unita_fattore(p_unita))
              else public.confezione_base(p_descr, p_unita) end
$$;

-- Scarico FIFO in unità base (g, ml, pezzi): ogni lotto si converte con il suo fattore; mai sotto zero; stesso comando = nessun secondo scarico.
create or replace function public.magazzino_scarica_base(p_nome uuid, p_base numeric, p_famiglia text, p_origine text, p_chiave uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_nome text; v_limite date; v_oggi date := (now() at time zone 'Europe/Rome')::date; v_disp numeric; v_resto numeric := p_base; l record; f numeric; v_prendo numeric; v_mov jsonb := '[]'::jsonb;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_base is null or p_base <= 0 then raise exception 'la quantità deve essere positiva'; end if;
  if btrim(coalesce(p_origine, '')) = '' then raise exception 'indica l''origine dello scarico'; end if;
  if p_chiave is null then raise exception 'manca la chiave del comando'; end if;
  if exists (select 1 from public.magazzino_movimenti where chiave = p_chiave and tipo = 'scarico') then return jsonb_build_object('esito', 'gia_scaricato'); end if;
  select nome into v_nome from public.nomi_nostri where id = p_nome;
  if v_nome is null then raise exception 'nome nostro inesistente'; end if;
  perform pg_advisory_xact_lock(hashtext('magazzino_' || p_nome::text));
  v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
  select coalesce(sum(x.giacenza * (x.fatt->>'base')::numeric), 0) into v_disp from (
    select giacenza, public.lotto_fattore(descrizione, unita) as fatt from public.magazzino_lotti
     where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite) x where x.fatt->>'famiglia' = p_famiglia;
  if v_disp < p_base then return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', v_disp, 'richiesta', p_base); end if;
  for l in select riga_id, giacenza, unita, public.lotto_fattore(descrizione, unita) as fatt from public.magazzino_lotti
            where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite order by data_fattura, riga_id loop
    exit when v_resto < 0.5;
    if l.fatt is null or l.fatt->>'famiglia' <> p_famiglia then continue; end if;
    f := (l.fatt->>'base')::numeric;
    v_prendo := least(l.giacenza, greatest(0.001, round(v_resto / f, 3)));
    insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, chiave, operatore)
    values (l.riga_id, 'scarico', v_prendo, l.unita, 'fifo', btrim(p_origine), p_chiave, coalesce(auth.jwt()->>'email', 'sistema'));
    v_resto := v_resto - v_prendo * f;
    v_mov := v_mov || jsonb_build_object('riga_id', l.riga_id, 'quantita', v_prendo, 'unita', l.unita);
  end loop;
  return jsonb_build_object('esito', 'scaricato', 'movimenti', v_mov);
end $$;
revoke all on function public.magazzino_scarica_base(uuid, numeric, text, text, uuid) from public, anon;
grant execute on function public.magazzino_scarica_base(uuid, numeric, text, text, uuid) to authenticated;

create or replace function public.produzione_righe(p_ricetta uuid, p_dosi numeric, p_modalita text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare i record; v_out jsonb := '[]'::jsonb; v_fam text; v_fatt numeric; v_q numeric; v_disp numeric; v_esito text; v_giorni integer; v_nome text;
        v_oggi date := (now() at time zone 'Europe/Rome')::date; v_limite date;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  for i in select * from public.ricette_ingredienti where ricetta_id = p_ricetta order by ordine, id loop
    v_fam := public.unita_famiglia(i.unita); v_fatt := public.unita_fattore(i.unita); v_q := null; v_disp := null; v_giorni := null; v_nome := null;
    if i.nome_nostro_id is not null then
      select nome into v_nome from public.nomi_nostri where id = i.nome_nostro_id;
      select giorni into v_giorni from public.conservazione_durate where nome_nostro_id = i.nome_nostro_id and modalita = p_modalita;
    end if;
    if i.testo ~* '^\s*(acqua|ghiaccio)\M' then v_esito := 'saltato';
    elsif i.quantita is null then v_esito := 'senza_quantita';
    elsif i.unita is null or btrim(i.unita) = '' then v_esito := 'nessuna_unita';
    elsif v_fam is null then v_esito := 'non_convertibile';
    elsif i.nome_nostro_id is null then v_esito := 'senza_nome'; v_q := round(i.quantita * v_fatt * p_dosi, 3);
    else
      v_q := round(i.quantita * v_fatt * p_dosi, 3);
      v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
      select coalesce(sum(l.giacenza * (public.lotto_fattore(l.descrizione, l.unita)->>'base')::numeric), 0) into v_disp from public.magazzino_lotti l
       where l.nome_nostro_id = i.nome_nostro_id and public.lotto_fattore(l.descrizione, l.unita)->>'famiglia' = v_fam and l.giacenza > 0 and l.data_fattura >= v_limite;
      v_esito := case when v_disp >= v_q then 'scaricato' else 'insufficiente' end;
    end if;
    v_out := v_out || jsonb_build_object('ingrediente_id', i.id, 'testo', i.testo, 'nome_nostro_id', i.nome_nostro_id, 'nome_nostro', v_nome,
      'richiesto_base', v_q, 'famiglia', v_fam, 'disponibile_base', v_disp, 'esito', v_esito, 'giorni', v_giorni);
  end loop;
  return v_out;
end $$;
revoke all on function public.produzione_righe(uuid, numeric, text) from public, anon;
grant execute on function public.produzione_righe(uuid, numeric, text) to authenticated;

create or replace function public.produzione_registra(p_request uuid, p_ricetta uuid, p_quantita numeric, p_unita text, p_destinazione text, p_modalita text, p_data date default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_exist public.produzioni; v_data date := coalesce(p_data, (now() at time zone 'Europe/Rome')::date);
        v_dosi numeric; v_righe jsonb; v_sc jsonb; v_n integer; v_lotto text; v_id bigint; x jsonb; v_esito text; v_unita text; v_q numeric; v_res jsonb;
        v_chiave uuid;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into v_exist from public.produzioni where request_id = p_request;
  if found then return jsonb_build_object('esito', 'gia_registrata', 'id', v_exist.id, 'lotto', v_exist.lotto_codice); end if;
  if p_unita not in ('kg','pz') then raise exception 'unità non valida'; end if;
  if p_quantita is null or p_quantita <= 0 then raise exception 'la quantità deve essere positiva'; end if;
  if p_unita = 'pz' and p_quantita <> trunc(p_quantita) then raise exception 'i pezzi sono numeri interi'; end if;
  if p_destinazione not in ('banco','riserve','standard') then raise exception 'destinazione non valida'; end if;
  if p_modalita not in ('frigo','congelatore','abbattitore','ambiente') then raise exception 'modalità non valida'; end if;
  perform pg_advisory_xact_lock(hashtext('produzione_' || v_data::text));
  v_dosi := public.produzione_dosi(p_ricetta, p_quantita, p_unita);
  v_righe := public.produzione_righe(p_ricetta, v_dosi, p_modalita);
  v_sc := public.produzione_scadenza(v_righe, v_data);
  select count(*) + 1 into v_n from public.produzioni where data_produzione = v_data;
  v_lotto := 'P' || to_char(v_data, 'YYMMDD') || '-' || lpad(v_n::text, 3, '0');
  insert into public.produzioni (request_id, ricetta_id, quantita, unita, dosi, destinazione, modalita, data_produzione, scadenza, scadenza_stato, lotto_codice, operatore)
  values (p_request, p_ricetta, p_quantita, p_unita, v_dosi, p_destinazione, p_modalita, v_data, nullif(v_sc->>'scadenza', '')::date, v_sc->>'stato', v_lotto, coalesce(auth.jwt()->>'email', 'sistema'))
  returning id into v_id;
  for x in select * from jsonb_array_elements(v_righe) loop
    v_esito := x->>'esito'; v_unita := null; v_q := null;
    if v_esito = 'scaricato' then
      -- unità del lotto con più giacenza nella stessa famiglia
      v_chiave := md5(p_request::text || '/' || (x->>'ingrediente_id'))::uuid;
      v_res := public.magazzino_scarica_base((x->>'nome_nostro_id')::uuid, (x->>'richiesto_base')::numeric, x->>'famiglia', 'Produzione ' || v_lotto, v_chiave);
      if v_res->>'esito' in ('scaricato','gia_scaricato') then
        update public.magazzino_movimenti set produzione_id = v_id where chiave = v_chiave and produzione_id is null;
        v_q := (x->>'richiesto_base')::numeric; v_unita := case x->>'famiglia' when 'massa' then 'g' when 'volume' then 'ml' else 'pz' end;
      else v_esito := 'insufficiente'; v_q := null; v_unita := null; end if;
    end if;
    insert into public.produzioni_ingredienti (produzione_id, testo, nome_nostro_id, richiesto_base, famiglia, esito, scaricato_quantita, scaricato_unita)
    values (v_id, x->>'testo', nullif(x->>'nome_nostro_id', '')::uuid, nullif(x->>'richiesto_base', '')::numeric, x->>'famiglia', v_esito, v_q, v_unita);
  end loop;
  return jsonb_build_object('esito', 'registrata', 'id', v_id, 'lotto', v_lotto, 'scadenza', v_sc);
end $$;
revoke all on function public.produzione_registra(uuid, uuid, numeric, text, text, text, date) from public, anon;
grant execute on function public.produzione_registra(uuid, uuid, numeric, text, text, text, date) to authenticated;
