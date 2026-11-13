-- Le bevande e i prodotti a collo si scaricano a PEZZI (richiesta del titolare 13/11/2026): la descrizione «CL33X24» in CT vale 24 pezzi,
-- non 7,92 litri. Per ogni lotto si conoscono, quando la descrizione lo dice, i pezzi del collo e (se serve a una ricetta) anche kg/litri totali;
-- chi scarica sceglie la famiglia: pezzi, massa (g) o volume (ml). L'acqua del rubinetto (ingrediente «acqua» senza nome nostro) non è un acquisto e non si scarica.
create or replace function public.confezione_base(p_descr text, p_unita text) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare d text := upper(replace(coalesce(p_descr, ''), ',', '.')); u text := upper(btrim(coalesce(p_unita, '')));
        mm text[]; fam text; famm text := null; v numeric; mmax numeric := null; mcount integer := 0;
        nxm text[]; n_ctcf numeric; n_x numeric; n_pz numeric; pz numeric := null; misura numeric := null;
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
    if nxm is not null and mcount = 1 then pz := nxm[1]::numeric; misura := nxm[1]::numeric * mmax;
    elsif n_ctcf is not null then pz := n_ctcf; if mcount = 1 then misura := n_ctcf * mmax; end if;
    elsif n_x is not null then pz := n_x; if mcount = 1 then misura := n_x * mmax; end if;
    elsif u in ('KAR','CRT') and mcount >= 1 then misura := mmax;
    end if;
  elsif u in ('CF','CONFEZIONI','CONF','B4','BT') then
    if n_pz is not null and mcount = 0 then pz := n_pz;
    elsif mcount = 1 then pz := 1; misura := mmax;
    end if;
  end if;
  if pz is null and misura is null then return null; end if;
  return jsonb_strip_nulls(jsonb_build_object('pezzi', pz, coalesce(famm, 'misura'), misura));
end $$;

create or replace function public.lotto_base(p_descr text, p_unita text, p_famiglia text) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare uf text := public.unita_famiglia(p_unita); m jsonb; k text;
begin
  if uf is not null then
    if p_famiglia is null or p_famiglia = uf then return jsonb_build_object('famiglia', uf, 'base', public.unita_fattore(p_unita)); end if;
    return null;
  end if;
  m := public.confezione_base(p_descr, p_unita);
  if m is null then return null; end if;
  k := coalesce(p_famiglia, case when m ? 'pezzi' then 'pezzi' else (select key from jsonb_each(m) limit 1) end);
  if not (m ? k) then return null; end if;
  return jsonb_build_object('famiglia', k, 'base', (m->>k)::numeric);
end $$;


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
    select giacenza, public.lotto_base(descrizione, unita, p_famiglia) as fatt from public.magazzino_lotti
     where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite) x where x.fatt->>'famiglia' = p_famiglia;
  if v_disp < p_base then return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', v_disp, 'richiesta', p_base); end if;
  for l in select riga_id, giacenza, unita, public.lotto_base(descrizione, unita, p_famiglia) as fatt from public.magazzino_lotti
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
    if i.nome_nostro_id is null and i.testo ~* '^\s*(acqua(\s+(tiepida|fredda|calda|bollente|fresca|del rubinetto|di rubinetto|q\.?b\.?))*|ghiaccio)\s*$' then v_esito := 'saltato';
    elsif i.quantita is null then v_esito := 'senza_quantita';
    elsif i.unita is null or btrim(i.unita) = '' then v_esito := 'nessuna_unita';
    elsif v_fam is null then v_esito := 'non_convertibile';
    elsif i.nome_nostro_id is null then v_esito := 'senza_nome'; v_q := round(i.quantita * v_fatt * p_dosi, 3);
    else
      v_q := round(i.quantita * v_fatt * p_dosi, 3);
      v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
      select coalesce(sum(l.giacenza * (public.lotto_base(l.descrizione, l.unita, v_fam)->>'base')::numeric), 0) into v_disp from public.magazzino_lotti l
       where l.nome_nostro_id = i.nome_nostro_id and public.lotto_base(l.descrizione, l.unita, v_fam) is not null and l.giacenza > 0 and l.data_fattura >= v_limite;
      v_esito := case when v_disp >= v_q then 'scaricato' else 'insufficiente' end;
    end if;
    v_out := v_out || jsonb_build_object('ingrediente_id', i.id, 'testo', i.testo, 'nome_nostro_id', i.nome_nostro_id, 'nome_nostro', v_nome,
      'richiesto_base', v_q, 'famiglia', v_fam, 'disponibile_base', v_disp, 'esito', v_esito, 'giorni', v_giorni);
  end loop;
  return v_out;
end $$;
revoke all on function public.produzione_righe(uuid, numeric, text) from public, anon;
grant execute on function public.produzione_righe(uuid, numeric, text) to authenticated;

create or replace view public.magazzino_lotti with (security_invoker = true) as
select fr.id as riga_id, f.id as fattura_id, f.numero, f.data as data_fattura, s.id as soggetto_id, s.denominazione as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione, nn.id as nome_nostro_id, nn.nome as nome_nostro,
       public.lotti_codice_fornitore(fr.descrizione) as lotto_fornitore,
       (f.numero || ' · ' || to_char(f.data, 'DD/MM/YYYY') || ' · ' || s.denominazione) as lotto,
       fr.quantita as carico, fr.unita_misura as unita,
       coalesce(m.scaricato, 0) as scaricato, fr.quantita - coalesce(m.scaricato, 0) as giacenza,
       (public.lotto_base(fr.descrizione, fr.unita_misura, 'pezzi')->>'base')::numeric as pezzi_per_unita,
       (fr.quantita - coalesce(m.scaricato, 0)) * (public.lotto_base(fr.descrizione, fr.unita_misura, 'pezzi')->>'base')::numeric as pezzi_giacenza
from public.fatture_righe fr
join public.fatture f on f.id = fr.fattura_id
join public.soggetti s on s.id = f.soggetto_id
join public.lotti_fornitori lf on lf.soggetto_id = f.soggetto_id and lf.stato = 'merce'
left join public.articoli_fornitore af on af.soggetto_id = f.soggetto_id and af.chiave = public.lotti_chiave(fr.descrizione)
left join public.nomi_nostri nn on nn.id = af.nome_nostro_id
left join (select riga_id, sum(case when tipo = 'storno' then -quantita else quantita end) as scaricato from public.magazzino_movimenti group by riga_id) m on m.riga_id = fr.id
where f.verso = 'ricevuta' and f.data >= date '2026-09-01' and not coalesce(f.nota_credito, false)
  and coalesce(fr.prezzo_totale, 0) <> 0 and coalesce(fr.quantita, 0) > 0 and coalesce(af.stato, 'da_associare') <> 'escluso';
grant select on public.magazzino_lotti to authenticated;
revoke all on public.magazzino_lotti from anon;

-- La vecchia lotto_fattore(descrizione, unità) resta come scorciatoia: famiglia prevalente (pezzi se noti).
create or replace function public.lotto_fattore(p_descr text, p_unita text) returns jsonb
language sql immutable set search_path = '' as $$ select public.lotto_base(p_descr, p_unita, null) $$;
