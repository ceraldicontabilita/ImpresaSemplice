-- 0654: lettore dell'elenco «Lista buste paga» dello studio paghe (fogli Excel già scaricati, prima rimasti «conservati» e mai letti).
-- Ogni riga è una busta emessa (persona, mese o «Tredicesima»/«Quattordicesima», anno, data di emissione, netto). Le 13ª e 14ª sono buste separate:
-- se dal 2023 una di loro non è né nei cedolini né nel partitario, la funzione scrive la riga nel partitario (netto letto, nota con la fonte), come la 0653.
-- La persona si riconosce dal nome solo se le parole dell'elenco sono tutte nel nominativo di UNA sola persona dell'anagrafica (almeno due parole); i nomi dubbi si saltano.
-- I mesi normali non si toccano: hanno il loro PDF. Lavoro pianificato ogni 30 minuti (si ferma con cron.alter_job).
create or replace function public.elenco_buste_leggi() returns integer
language plpgsql security definer set search_path = public as $fn$
declare r record; v_dip uuid; v_nom text; v_n integer := 0; v_cnt integer; v_tipo text; v_data date;
begin
  for r in
    with righe as (
      select regexp_split_to_table(t.testo, E'\n') l from public.documenti_testo t where t.testo like '## FOGLIO «Lista buste paga»%'),
    p as (
      select upper(btrim(split_part(l, ',', 1))) nome, split_part(l, ',', 2) mese, split_part(l, ',', 3)::int anno,
             to_date(split_part(l, ',', 4), 'DD-MM-YYYY') emissione, nullif(split_part(l, ',', 5), '')::numeric netto
      from righe where l ~ '^[A-Za-z][^,]*,(Tredicesima|Quattordicesima),20[0-9]{2},[0-9]{2}-[0-9]{2}-[0-9]{4},[0-9.]+')
    select distinct on (nome, mese, anno) nome, mese, anno, emissione, netto from p where anno >= 2023 order by nome, mese, anno, emissione desc
  loop
    v_tipo := case r.mese when 'Tredicesima' then 'tredicesima' else 'quattordicesima' end;
    v_data := case r.mese when 'Tredicesima' then make_date(r.anno, 12, 31) else make_date(r.anno, 6, 30) end;
    select count(*), min(id::text)::uuid, min(upper(nominativo)) into v_cnt, v_dip, v_nom from public.dipendenti
      where array_length(string_to_array(r.nome, ' '), 1) >= 2 and string_to_array(r.nome, ' ') <@ string_to_array(upper(nominativo), ' ');
    if v_cnt <> 1 then continue; end if;
    if exists (select 1 from public.cedolini c where c.dipendente_id = v_dip and c.tipo = v_tipo and c.anno = r.anno) then continue; end if;
    if exists (select 1 from public.partitario_stipendi p where p.dipendente_id = v_dip and p.tipo = 'cedolino' and p.riferimento = v_tipo || ' ' || to_char(v_data, 'MM/YYYY')) then continue; end if;
    insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, nota)
    values (v_nom, v_data, 'cedolino', v_tipo || ' ' || to_char(v_data, 'MM/YYYY'), r.netto,
            '[0654] netto letto dall''elenco «Lista buste paga» dello studio (' || v_tipo || ' emessa il ' || to_char(r.emissione, 'DD/MM/YYYY') || '); cedolino separato non in archivio');
    v_n := v_n + 1;
  end loop;
  return v_n;
end $fn$;
revoke all on function public.elenco_buste_leggi() from public, anon, authenticated;
select public.elenco_buste_leggi();
select cron.schedule('elenco-buste-leggi', '17,47 * * * *', $$select public.elenco_buste_leggi()$$);
