-- Cedolini di giugno 2022 (titolare, 12/11/2026): 77 documenti non si possono trattare come quattordicesime. Sono
-- 13 persone e più copie; 36 hanno la riga «QUATTORDICESIMA MENS.», gli altri sono buste paga di giugno 2022.
-- La regola «14a MENS.» di 0070 ha preso anche le buste regolari: qui il lettore riconosce la quattordicesima solo
-- dalla riga «QUATTORDICESIMA MENS.». Tutti i 77 vanno in «Da verificare» con il titolo DA VERIFICARE: non si cancellano
-- e non si eliminano; il titolare li controlla.

-- 1) titolo: il motivo «da verificare» diventa il titolo DA VERIFICARE
create or replace function public.titolo_anomalia(p_motivo text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_motivo is null then null
    when p_motivo ~ '^da verificare' then 'DA VERIFICARE'
    when p_motivo ~ 'nessuna riga tributo' then 'RIGHE MANCANTI'
    when p_motivo ~ 'non distinguibile' then 'DEBITO O CREDITO NON CHIARO'
    when p_motivo ~ 'non quadra' then 'NON QUADRA'
    when p_motivo ~ 'saldo finale non letto' then 'SALDO NON LETTO'
    when p_motivo ~ 'data del versamento non letta' then 'DATA NON LETTA'
    when p_motivo ~ 'IBAN non letto' then 'IBAN NON LETTO'
    when p_motivo ~ 'più dipendenti nello stesso PDF' then 'DA DIVIDERE PER DIPENDENTE'
    when p_motivo ~ 'codice fiscale non letto' then 'CODICE FISCALE NON LETTO'
    when p_motivo ~ 'mese non letto' then 'MESE NON LETTO'
    when p_motivo ~ 'non intestata alla società' then 'FATTURA NON DELLA SOCIETÀ'
    when p_motivo ~ 'copia di cortesia: fattura XML non trovata' then 'CORTESIA SENZA XML'
    when p_motivo ~ '^fattura estera, .*totale non letto' then 'ESTERA TOTALE NON LETTO'
    when p_motivo ~ '^fattura estera, .*(numero|data) non lett' then 'ESTERA DATI MANCANTI'
    when p_motivo ~ '^fattura estera, .*applicato l''IVA' then 'ESTERA CON IVA'
    when p_motivo ~ ' non letto:' then 'NON LETTO'
  end
$$;

-- 2) i 77 documenti: categoria «Da verificare» (cartella «Documenti/Da verificare») e motivo che dice cosa si vede
update public.documenti d
set categoria = 'Da verificare',
    motivo = case
      when exists (select 1 from public.documenti_testo t where t.documento_id = d.id and t.testo ~ 'QUATTORDICESIMA MENS\.')
        then 'da verificare: quattordicesima di giugno 2022 (stampata il 20/06/22), copia di un cedolino già visto'
      else 'da verificare: busta paga di giugno 2022, non quattordicesima'
    end
where d.motivo like 'cedolino 06/2022 di %';

-- 3) il lettore delle quattordicesime: solo la riga «QUATTORDICESIMA MENS.», non la sola dicitura «14a MENS.»
create or replace function public.carica_cedolino(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t text; v_cfs text[]; v_cf text; m text[]; m2 text[]; v_anno int; v_mese int; v_nome text; v_netto numeric; v_formato text;
  v_eccezioni text[]; v_tenere boolean; v_esist record; v_nuovo boolean;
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
      v_tot := v_tot + 1; v_mese := r.mese; v_anno := r.anno;
      v_tenere := (r.anno, r.mese) >= (2023, 1) or (r.cf = any(v_eccezioni) and (r.anno, r.mese) >= (2022, 12));
      if not v_tenere then v_vecchi := v_vecchi + 1; continue; end if;
      select * into v_esist from public.cedolini where codice_fiscale = r.cf and anno = r.anno and mese = r.mese;
      if found then
        if v_esist.documento_id = p_documento then
          update public.cedolini set nominativo = coalesce(nominativo, r.nome), netto = coalesce(netto, r.netto)
          where id = v_esist.id and (nominativo is null or netto is null);
          v_miei := v_miei + 1;
        else v_gia := v_gia + 1; end if;
        continue;
      end if;
      insert into public.cedolini(documento_id, codice_fiscale, nominativo, anno, mese, netto, formato)
      values (p_documento, r.cf, r.nome, r.anno, r.mese, r.netto, 'Zucchetti 2023');
      v_nuovi := v_nuovi + 1;
    end loop;
    if v_tot = 0 then return 'Libro Unico non letto: nessun cedolino trovato'; end if;
    if v_nuovi = 0 and v_miei > 0 then return 'già letto'; end if;
    if v_nuovi > 0 then
      update public.documenti set tipo = 'cedolino', esito_lettura = 'letto', motivo = null, categoria = null where id = p_documento;
    elsif v_gia > 0 then
      update public.documenti set tipo = 'cedolino', esito_lettura = 'scartato',
        motivo = case when v_tot = 1 then format('stesso cedolino %s/%s già presente da un altro file', lpad(v_mese::text, 2, '0'), v_anno)
                      else format('stessi cedolini %s/%s (%s dipendenti) già presenti da altri file', lpad(v_mese::text, 2, '0'), v_anno, v_tot) end
      where id = p_documento;
    else
      update public.documenti set tipo = 'cedolino_pregresso', esito_lettura = 'conservato', categoria = null,
        motivo = format('cedolini %s/%s (%s dipendenti): precedenti al periodo tenuto, vanno eliminati', lpad(v_mese::text, 2, '0'), v_anno, v_tot)
      where id = p_documento;
    end if;
    update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
    from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
    return format('cedolino %s/%s: %s dipendenti, %s nuovi, %s già presenti, %s precedenti al periodo tenuto',
                  lpad(v_mese::text, 2, '0'), v_anno, v_tot, v_nuovi, v_gia, v_vecchi);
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
    v_mese := public.mese_numero(m[1]); v_anno := m[2]::int;
  elsif t ~ 'QUATTORDICESIMA MENS\.' then
    -- quattordicesima: il periodo è il mese di emissione (data «stampato il gg/mm/aa»)
    m2 := regexp_match(t, 'stampato il (\d{2})/(\d{2})/(\d{2}) ');
    if m2 is null then return 'mese non letto'; end if;
    v_mese := m2[2]::int; v_anno := 2000 + m2[3]::int;
  else
    return 'mese non letto';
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

  v_tenere := (v_anno, v_mese) >= (2023, 1) or (v_cf = any(v_eccezioni) and (v_anno, v_mese) >= (2022, 12));

  if not v_tenere then
    update public.documenti set tipo = 'cedolino_pregresso', esito_lettura = 'conservato', categoria = null,
      motivo = format('cedolino %s/%s di %s: precedente al periodo tenuto, va eliminato', lpad(v_mese::text, 2, '0'), v_anno, v_cf)
    where id = p_documento;
  else
    select * into v_esist from public.cedolini where codice_fiscale = v_cf and anno = v_anno and mese = v_mese;
    if found then
      if v_esist.documento_id = p_documento then
        update public.cedolini set nominativo = coalesce(nominativo, v_nome), netto = coalesce(netto, v_netto)
        where id = v_esist.id and (nominativo is null or netto is null);
        return 'già letto';
      end if;
      update public.documenti set tipo = 'cedolino', esito_lettura = 'scartato',
        motivo = format('stesso cedolino %s/%s di %s già presente da un altro file', lpad(v_mese::text, 2, '0'), v_anno, v_cf)
      where id = p_documento;
    else
      insert into public.cedolini(documento_id, codice_fiscale, nominativo, anno, mese, netto, formato)
      values (p_documento, v_cf, v_nome, v_anno, v_mese, v_netto, v_formato);
      update public.documenti set tipo = 'cedolino', esito_lettura = 'letto', motivo = null, categoria = null where id = p_documento;
    end if;
  end if;
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return format('cedolino %s/%s %s', lpad(v_mese::text, 2, '0'), v_anno, case when v_tenere then 'tenuto' else 'da eliminare' end);
end $$;
revoke execute on function public.carica_cedolino(uuid) from public, anon, authenticated;
