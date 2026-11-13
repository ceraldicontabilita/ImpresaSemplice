-- Righe di fattura senza unità (per esempio Metro, 13/11/2026): la quantità con decimali («1/8 GRANA PADANO 5,058», «MISTO SALUMI 2,064») è in KG;
-- la quantità intera con una misura nella descrizione («ML500», «G800», «LT5», «5L», «GR70X12») sono confezioni di quella misura (unità CF).
-- Una quantità intera senza misura resta senza unità: non si inventa. L'unità dedotta compare in Magazzino al posto del vuoto.
create or replace function public.unita_dedotta(p_descr text, p_unita text, p_quantita numeric) returns text
language sql immutable set search_path = '' as $$
  select case
    when btrim(coalesce(p_unita, '')) <> '' then p_unita
    when p_quantita is not null and p_quantita <> trunc(p_quantita) then 'KG'
    when public.confezione_base(p_descr, 'CF') is not null then 'CF'
    else null end
$$;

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
  for mm in select m from regexp_matches(d, '(?:^|[^A-Z])(KG|GR|LT|ML|CL|G|L)\.?\s*(\d+(?:\.\d+)?)', 'g') as r(m) loop
    fam := case when mm[1] in ('KG','GR','G') then 'massa' else 'volume' end;
    v := mm[2]::numeric * case mm[1] when 'KG' then 1000 when 'GR' then 1 when 'G' then 1 when 'LT' then 1000 when 'L' then 1000 when 'ML' then 1 else 10 end;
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
    if n_x is not null and mcount = 1 then pz := n_x; misura := n_x * mmax;
    elsif n_pz is not null and mcount = 0 then pz := n_pz;
    elsif mcount = 1 then pz := 1; misura := mmax;
    end if;
  end if;
  if pz is null and misura is null then return null; end if;
  return jsonb_strip_nulls(jsonb_build_object('pezzi', pz, coalesce(famm, 'misura'), misura));
end $$;


create or replace view public.magazzino_lotti with (security_invoker = true) as
select fr.id as riga_id, f.id as fattura_id, f.numero, f.data as data_fattura, s.id as soggetto_id, s.denominazione as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione, nn.id as nome_nostro_id, nn.nome as nome_nostro,
       public.lotti_codice_fornitore(fr.descrizione) as lotto_fornitore,
       (f.numero || ' · ' || to_char(f.data, 'DD/MM/YYYY') || ' · ' || s.denominazione) as lotto,
       fr.quantita as carico, e.u as unita,
       coalesce(m.scaricato, 0) as scaricato, fr.quantita - coalesce(m.scaricato, 0) as giacenza,
       (public.lotto_base(fr.descrizione, e.u, 'pezzi')->>'base')::numeric as pezzi_per_unita,
       (fr.quantita - coalesce(m.scaricato, 0)) * (public.lotto_base(fr.descrizione, e.u, 'pezzi')->>'base')::numeric as pezzi_giacenza
from public.fatture_righe fr
cross join lateral (select public.unita_dedotta(fr.descrizione, fr.unita_misura, fr.quantita) as u) e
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
