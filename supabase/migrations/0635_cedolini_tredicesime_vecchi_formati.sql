-- 0635 (23/11/2026): tredicesime e quattordicesime dei vecchi formati (Libro Unico «formato B», Zucchetti fino al 2022).
-- Il cedolino della tredicesima porta in testa «DICEMBRE AAAA» come la busta di dicembre: senza questa regola la busta vera
-- di dicembre veniva scartata come doppione. Ora un cedolino che paga solo la voce 850 «13 MENSILITA'» è tipo 'tredicesima',
-- solo la voce 852 «14A MENSILITA'» è tipo 'quattordicesima' (la voce 999 TFR non conta). Il mese resta quello letto.
-- Poi si correggono le righe già scritte e si rileggono i cedolini scartati come doppioni.
create or replace function public.carica_cedolino(p_documento uuid)
 returns text
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  t text; v_cfs text[]; v_cf text; m text[]; m2 text[]; v_anno int; v_mese int; v_nome text; v_netto numeric; v_formato text;
  v_eccezioni text[]; v_storico boolean; v_esist record; v_nuovo boolean; v_tipo text; v_n int; v_codici text[];
  r record; v_nuovi int := 0; v_miei int := 0; v_gia int := 0; v_vecchi int := 0; v_tot int := 0;
  c_mese constant text := '(?:PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE)[\s\S]{0,250}?(Gennaio|Febbraio|Marzo|Aprile|Maggio|Giugno|Luglio|Agosto|Settembre|Ottobre|Novembre|Dicembre|Tredicesima|Quattordicesima) (\d{4})';
  c_dip constant text := 'COGNOMEsEsNOME[^\n]*\n([A-Z][A-Z'' ]+?)\n[^\n]*?([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])';
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  v_nuovo := t ~ 'ZUCCHETTI' and t ~ 'PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE';
  if t is null or (left(t, 400) !~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria' and not v_nuovo) then
    return 'non è un cedolino';
  end if;
  if v_nuovo and t !~ 'NETTOsDELsMESE' then return 'solo foglio presenze, senza il cedolino'; end if;
  select string_to_array(valore, ',') into v_eccezioni from public.impostazioni where chiave = 'cedolini_da_12_2022';

  -- ── Zucchetti 2023: un cedolino per ogni intestazione, uno o più dipendenti nello stesso PDF ──
  if v_nuovo and t ~ 'CodicesAzienda RagionesSociale' then
    if exists (select 1 from regexp_split_to_table(t, 'CodicesAzienda RagionesSociale') with ordinality as s(pezzo, o)
               where s.o > 1 and (regexp_match(s.pezzo, c_dip) is null or regexp_match(s.pezzo, c_mese, 'i') is null)) then
      return 'Libro Unico non letto: dipendente o mese non letto in una pagina';
    end if;
    for r in
      with dt as (
        select s.o, regexp_match(s.pezzo, c_dip) as a, regexp_match(s.pezzo, c_mese, 'i') as p,
               regexp_match(s.pezzo, 'NETTOsDELsMESE\s*\n(-?)([\d.]+,\d{2}) ') as nt,
               s.pezzo ~ 'NETTOsDELsMESE\s*\nCOMUNICAZIONI' as zero
        from regexp_split_to_table(t, 'CodicesAzienda RagionesSociale') with ordinality as s(pezzo, o) where s.o > 1
      )
      select a[2] as cf, min(a[1]) as nome, public.mese_numero(p[1]) as mese, p[2]::int as anno,
             (array_agg(case when nt is not null then public.importo_it(nt[2]) * case when nt[1] = '-' then -1 else 1 end else 0 end order by o desc)
                filter (where nt is not null or zero))[1] as netto
      from dt group by a[2], public.mese_numero(p[1]), p[2]::int
    loop
      v_tot := v_tot + 1; v_anno := r.anno;
      v_tipo := case r.mese when 13 then 'tredicesima' when 14 then 'quattordicesima' else 'mensile' end;
      v_mese := case r.mese when 13 then 12 when 14 then 6 else r.mese end;
      if (r.anno, v_mese) < (2023, 1) and not (r.cf = any(coalesce(v_eccezioni, '{}')) and (r.anno, v_mese) >= (2022, 12)) then
        v_vecchi := v_vecchi + 1;
      end if;
      select * into v_esist from public.cedolini where codice_fiscale = r.cf and anno = r.anno and mese = v_mese and tipo = v_tipo;
      if found then
        if v_esist.documento_id = p_documento then
          update public.cedolini set nominativo = coalesce(nominativo, r.nome), netto = coalesce(netto, r.netto)
          where id = v_esist.id and (nominativo is null or netto is null);
          v_miei := v_miei + 1;
        else v_gia := v_gia + 1; end if;
        continue;
      end if;
      insert into public.cedolini(documento_id, codice_fiscale, nominativo, anno, mese, netto, formato, tipo)
      values (p_documento, r.cf, r.nome, r.anno, v_mese, r.netto, 'Zucchetti 2023', v_tipo);
      v_nuovi := v_nuovi + 1;
    end loop;
    if v_tot = 0 then return 'Libro Unico non letto: nessun cedolino trovato'; end if;
    v_storico := v_vecchi = v_tot;
    if v_nuovi = 0 and v_miei > 0 then return 'già letto'; end if;
    if v_nuovi > 0 then
      update public.documenti set tipo = case when v_storico then 'cedolino_pregresso' else 'cedolino' end, esito_lettura = 'letto',
        motivo = case when v_storico then format('cedolini storici %s/%s (%s dipendenti): nel portale del dipendente', lpad(v_mese::text, 2, '0'), v_anno, v_tot) end,
        categoria = null where id = p_documento;
    else
      update public.documenti set tipo = case when v_storico then 'cedolino_pregresso' else 'cedolino' end, esito_lettura = 'scartato',
        motivo = case when v_tot = 1 then format('stesso cedolino %s/%s già presente da un altro file', lpad(v_mese::text, 2, '0'), v_anno)
                      else format('stessi cedolini %s/%s (%s dipendenti) già presenti da altri file', lpad(v_mese::text, 2, '0'), v_anno, v_tot) end
      where id = p_documento;
    end if;
    update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
    from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
    return format('cedolino %s/%s: %s dipendenti, %s nuovi, %s già presenti%s',
                  lpad(v_mese::text, 2, '0'), v_anno, v_tot, v_nuovi, v_gia, case when v_storico then ', storico' else '' end);
  end if;

  -- ── gli altri formati: un dipendente per PDF ──
  select array_agg(distinct x[1]) into v_cfs from regexp_matches(t, '([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])', 'g') x;
  if v_cfs is null then return 'codice fiscale non letto'; end if;
  if array_length(v_cfs, 1) > 1 then return 'più dipendenti nello stesso PDF: da dividere'; end if;
  v_cf := v_cfs[1];
  if v_nuovo then
    m := regexp_match(t, c_mese, 'i');
  else
    m := regexp_match(t, '(?i)(GENNAIO|FEBBRAIO|MARZO|APRILE|MAGGIO|GIUGNO|LUGLIO|AGOSTO|SETTEMBRE|OTTOBRE|NOVEMBRE|DICEMBRE|TREDICESIMA|QUATTORDICESIMA) (\d{4})');
  end if;
  if m is not null then
    v_n := public.mese_numero(m[1]); v_anno := m[2]::int;
    v_tipo := case v_n when 13 then 'tredicesima' when 14 then 'quattordicesima' else 'mensile' end;
    v_mese := case v_n when 13 then 12 when 14 then 6 else v_n end;
  elsif t ~ 'QUATTORDICESIMA MENS\.' then
    -- quattordicesima senza periodo scritto: il mese è quello di stampa («stampato il gg/mm/aa»)
    m2 := regexp_match(t, 'stampato il (\d{2})/(\d{2})/(\d{2}) ');
    if m2 is null then return 'mese non letto'; end if;
    v_mese := m2[2]::int; v_anno := 2000 + m2[3]::int; v_tipo := 'quattordicesima';
  else
    return 'mese non letto';
  end if;
  -- un cedolino che paga SOLO la voce 850 «13 MENSILITA'» (o solo la 852 «14A MENSILITA'») è la tredicesima
  -- (o la quattordicesima), anche se in testa porta il mese: la voce 999 è il TFR e non conta.
  if not v_nuovo and v_tipo = 'mensile' then
    select array_agg(distinct y[1] order by y[1]) into v_codici
    from regexp_matches(substring(t from 'CODICE D E S C R I Z I O N E[\s\S]*?TOTALE COMPETENZE'), '\n(\d{1,4}) \S', 'g') y where y[1] <> '999';
    if v_codici = array['850'] then v_tipo := 'tredicesima';
    elsif v_codici = array['852'] then v_tipo := 'quattordicesima'; end if;
  end if;
  v_formato := case when v_nuovo then 'Zucchetti 2023' when t ~ 'Zucchetti' then 'Zucchetti' when t ~* 'Autorizzazione numerazione unitaria' then 'formato A'
                    when t ~ 'DATA: \d\d/\d\d/\d{4} ORA' then 'formato B' else 'altro' end;
  v_nome := substring(t from '\d\d/\d\d/\d{4} ([A-Z'' ]+?) \d\d/\d\d/\d{4} ' || v_cf);
  if v_nuovo then
    v_nome := coalesce(v_nome, substring(t from '\d{6}/\d{7}/\d{10}/\s*\n([A-Z][A-Z'' ]+?)\n'),
                       substring(t from 'COGNOMEsEsNOME[^\n]*\n([A-Z][A-Z'' ]+?)\n'));
    m := regexp_match(t, 'NETTOsDELsMESE\s*\n(-?)([\d.]+,\d{2}) ');
    v_netto := public.importo_it(m[2]) * case when m[1] = '-' then -1 else 1 end;
    if v_netto is null and t ~ 'NETTOsDELsMESE\s*\nCOMUNICAZIONI' then v_netto := 0; end if;
  else
    v_netto := public.importo_it(substring(t from 'TOTALE NETTO\s*\n[-\d.,]+ [-\d.,]+ ([\d.]+,\d{2})[+]'));
  end if;

  v_storico := (v_anno, v_mese) < (2023, 1) and not (v_cf = any(coalesce(v_eccezioni, '{}')) and (v_anno, v_mese) >= (2022, 12));

  select * into v_esist from public.cedolini where codice_fiscale = v_cf and anno = v_anno and mese = v_mese and tipo = v_tipo;
  if found then
    if v_esist.documento_id = p_documento then
      update public.cedolini set nominativo = coalesce(nominativo, v_nome), netto = coalesce(netto, v_netto)
      where id = v_esist.id and (nominativo is null or netto is null);
      return 'già letto';
    end if;
    update public.documenti set tipo = case when v_storico then 'cedolino_pregresso' else 'cedolino' end, esito_lettura = 'scartato',
      motivo = format('stesso cedolino %s %s/%s di %s già presente da un altro file', v_tipo, lpad(v_mese::text, 2, '0'), v_anno, v_cf)
    where id = p_documento;
  else
    insert into public.cedolini(documento_id, codice_fiscale, nominativo, anno, mese, netto, formato, tipo)
    values (p_documento, v_cf, v_nome, v_anno, v_mese, v_netto, v_formato, v_tipo);
    update public.documenti set tipo = case when v_storico then 'cedolino_pregresso' else 'cedolino' end, esito_lettura = 'letto',
      motivo = case when v_storico then format('cedolino storico %s %s/%s di %s: nel portale del dipendente', v_tipo, lpad(v_mese::text, 2, '0'), v_anno, v_cf) end,
      categoria = null where id = p_documento;
  end if;
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return format('cedolino %s %s/%s%s', v_tipo, lpad(v_mese::text, 2, '0'), v_anno, case when v_storico then ' storico' else '' end);
end $function$;


-- righe già scritte come «mensile» che sono tredicesime o quattordicesime
with k as (
  select c.id, (select array_agg(distinct y[1] order by y[1])
                from regexp_matches(substring(t.testo from 'CODICE D E S C R I Z I O N E[\s\S]*?TOTALE COMPETENZE'), '\n(\d{1,4}) \S', 'g') y
                where y[1] <> '999') cod
  from public.cedolini c join public.documenti_testo t on t.documento_id = c.documento_id
  where c.tipo = 'mensile' and c.formato <> 'Zucchetti 2023'
)
update public.cedolini c set tipo = case when k.cod = array['850'] then 'tredicesima' else 'quattordicesima' end
from k where k.id = c.id and k.cod in (array['850'], array['852'])
  and not exists (select 1 from public.cedolini o where o.codice_fiscale = c.codice_fiscale and o.anno = c.anno and o.mese = c.mese
                  and o.tipo = case when k.cod = array['850'] then 'tredicesima' else 'quattordicesima' end);

-- si rileggono i cedolini scartati come doppioni (ora il doppione si cerca anche per tipo)
select public.carica_cedolino(d.id) from public.documenti d
where d.tipo in ('cedolino', 'cedolino_pregresso') and d.esito_lettura = 'scartato' and d.motivo like 'stess%';

-- il motivo del documento dice il tipo giusto
update public.documenti d set motivo = replace(d.motivo, ' mensile ', ' ' || c.tipo || ' ')
from public.cedolini c where c.documento_id = d.id and c.tipo <> 'mensile' and d.motivo like '% mensile %';
