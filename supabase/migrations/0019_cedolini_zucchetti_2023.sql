-- Lettore cedolini: anche il formato Zucchetti in uso dal 2023 (presenze + cedolino per dipendente).
create or replace function public.carica_cedolino(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t text; v_cfs text[]; v_cf text; m text[]; v_anno int; v_mese int; v_nome text; v_netto numeric; v_formato text;
  v_eccezioni text[]; v_tenere boolean; v_esist record; v_nuovo boolean;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  -- è un cedolino solo se il Libro Unico è nell'intestazione (i contratti lo citano nel testo)
  -- formato Zucchetti nuovo (dal 2023): «PERIODO DI RIFERIMENTO» sulla pagina presenze, «PERIODOsDIsRETRIBUZIONE»
  -- e «NETTOsDELsMESE» sulla pagina cedolino (la «s» al posto dello spazio è com'è scritto nel PDF)
  v_nuovo := t ~ 'ZUCCHETTI' and t ~ 'PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE';
  if t is null or (left(t, 400) !~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria' and not v_nuovo) then
    return 'non è un cedolino';
  end if;
  if v_nuovo and t !~ 'NETTOsDELsMESE' then return 'solo foglio presenze, senza il cedolino'; end if;
  select array_agg(distinct x[1]) into v_cfs from regexp_matches(t, '([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])', 'g') x;
  if v_cfs is null then return 'codice fiscale non letto'; end if;
  if array_length(v_cfs, 1) > 1 then return 'più dipendenti nello stesso PDF: da dividere'; end if;
  v_cf := v_cfs[1];
  if v_nuovo then
    -- (Postgres accetta al massimo 255 ripetizioni in {m,n})
    m := regexp_match(t, '(?:PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE)[\s\S]{0,250}?(Gennaio|Febbraio|Marzo|Aprile|Maggio|Giugno|Luglio|Agosto|Settembre|Ottobre|Novembre|Dicembre|Tredicesima|Quattordicesima) (\d{4})', 'i');
  else
    m := regexp_match(t, '(?i)(GENNAIO|FEBBRAIO|MARZO|APRILE|MAGGIO|GIUGNO|LUGLIO|AGOSTO|SETTEMBRE|OTTOBRE|NOVEMBRE|DICEMBRE|TREDICESIMA|QUATTORDICESIMA) (\d{4})');
  end if;
  if m is null then return 'mese non letto'; end if;
  v_mese := public.mese_numero(m[1]); v_anno := m[2]::int;
  v_formato := case when v_nuovo then 'Zucchetti 2023' when t ~ 'Zucchetti' then 'Zucchetti' when t ~* 'Autorizzazione numerazione unitaria' then 'formato A'
                    when t ~ 'DATA: \d\d/\d\d/\d{4} ORA' then 'formato B' else 'altro' end;
  v_nome := substring(t from '\d\d/\d\d/\d{4} ([A-Z'' ]+?) \d\d/\d\d/\d{4} ' || v_cf);
  if v_nuovo then
    v_nome := coalesce(v_nome, substring(t from '\d{6}/\d{7}/\d{10}/\s*\n([A-Z][A-Z'' ]+?)\n'),
                       substring(t from 'COGNOMEsEsNOME[^\n]*\n([A-Z][A-Z'' ]+?)\n'));
    -- il netto può essere negativo («-1,15 €»); se dopo NETTO DEL MESE non c'è nessuna cifra il netto è zero
    m := regexp_match(t, 'NETTOsDELsMESE\s*\n(-?)([\d.]+,\d{2}) ');
    v_netto := public.importo_it(m[2]) * case when m[1] = '-' then -1 else 1 end;
    if v_netto is null and t ~ 'NETTOsDELsMESE\s*\nCOMUNICAZIONI' then v_netto := 0; end if;
  else
    v_netto := public.importo_it(substring(t from 'TOTALE NETTO\s*\n[-\d.,]+ [-\d.,]+ ([\d.]+,\d{2})[+]'));
  end if;

  select string_to_array(valore, ',') into v_eccezioni from public.impostazioni where chiave = 'cedolini_da_12_2022';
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
  -- i file finiti per errore in un'altra cartella di Documenti si rispostano
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return format('cedolino %s/%s %s', lpad(v_mese::text, 2, '0'), v_anno, case when v_tenere then 'tenuto' else 'da eliminare' end);
end $$;
revoke execute on function public.carica_cedolino(uuid) from public, anon, authenticated;

create or replace function public.leggi_cedolini() returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.tipo = 'da_classificare' and doc.esito_lettura = 'conservato'
             and (left(t.testo, 400) ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria'
                  or (t.testo ~ 'ZUCCHETTI' and t.testo ~ 'PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE'))
             and (doc.motivo is null or doc.motivo not like 'cedolino:%')
  loop
    esito := public.carica_cedolino(d);
    if esito like 'cedolino %' then n := n + 1;
    elsif esito <> 'già letto' then
      -- non letto (per esempio più dipendenti nello stesso PDF): si annota e non si riprova a ogni giro
      update public.documenti set motivo = 'cedolino: ' || esito where id = d;
    end if;
  end loop;
  return n;
end $$;
revoke execute on function public.leggi_cedolini() from public, anon, authenticated;

