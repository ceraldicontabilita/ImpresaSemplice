-- La quietanza può comprendere più moduli addebitati insieme.
create or replace view public.f24_banca_collegati with (security_invoker=true) as
with quietanze as (
  select f.protocollo, f.data_versamento, f.codice_fiscale, f.abi, f.cab,
         array_agg(f.id order by f.modello) ids, sum(f.saldo) importo
  from public.f24_unici f
  where f.fonte='quietanza Agenzia delle Entrate' and f.protocollo ~ '^[0-9]+/[0-9]+$'
  group by f.protocollo,f.data_versamento,f.codice_fiscale,f.abi,f.cab
  having count(*)=count(distinct f.modello) and min(f.saldo)>=0 and sum(f.saldo)>0
), addebiti as (
  select m.id,m.data_contabile,m.data_valuta,m.descrizione,abs(m.importo) importo,
         coalesce(to_date(substring(upper(m.descrizione) from 'DATA INCASSO ([0-9]{2}/[0-9]{2}/[0-9]{4})'),'DD/MM/YYYY'),m.data_valuta,m.data_contabile) incasso,
         substr(c.iban,6,5) abi,substr(c.iban,11,5) cab
  from public.movimenti_banca m join public.conti c on c.id=m.conto_id
  where m.importo<0 and (m.descrizione ilike 'I24 AGENZIA%' or m.descrizione ilike 'F24 TELEMATICO%')
), candidati as (
  select q.*,m.id movimento_id,m.data_contabile,m.data_valuta,m.descrizione,
         count(*) over(partition by m.id) n_quietanze,
         count(*) over(partition by q.protocollo,q.data_versamento,q.codice_fiscale,q.abi,q.cab) n_addebiti
  from quietanze q join addebiti m on m.importo=q.importo and m.incasso=q.data_versamento and m.abi=q.abi and m.cab=q.cab
  where q.codice_fiscale=(select valore from public.impostazioni where chiave='partita_iva_societa')
), accertati as (
  select * from candidati c where n_quietanze=1 and n_addebiti=1
    and not exists (select 1 from public.f24_movimenti h where h.movimento_id=c.movimento_id or h.f24_id=any(c.ids))
) 
select fm.f24_id, fm.movimento_id, fm.certezza, fm.fonte, m.data_contabile, m.data_valuta,
       abs(m.importo) as importo, m.descrizione, false as documentale, null::numeric as quota
from public.f24_movimenti fm join public.movimenti_banca m on m.id=fm.movimento_id
where fm.attivo
union all
select f.id, c.movimento_id, 'alta', 'Quietanza AdE ' || c.protocollo, c.data_contabile, c.data_valuta,
       c.importo, c.descrizione, true, f.saldo
from accertati c cross join lateral unnest(c.ids) as modulo(id)
join public.f24 f on f.id=modulo.id;

create or replace view public.f24_banca_movimenti_senza_f24 with (security_invoker=true) as
 SELECT id AS movimento_id,
    data_contabile,
    abs(importo) AS importo,
    descrizione
   FROM movimenti_banca m
  WHERE importo < 0::numeric AND (descrizione ~~* 'I24 AGENZIA%'::text OR descrizione ~~* 'F24 TELEMATICO%'::text OR descrizione ~~* '%Imposte e Tasse%'::text) AND NOT (EXISTS ( SELECT 1
           FROM public.f24_banca_collegati x
          WHERE x.movimento_id = m.id));

CREATE OR REPLACE FUNCTION public.f24_collega_banca()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_n integer;
begin
  with collegati as materialized (select f24_id, movimento_id from public.f24_banca_collegati), mv as (
    select m.id, abs(m.importo) s,
           coalesce(to_date(substring(m.descrizione from 'DATA INCASSO (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'), m.data_valuta, m.data_contabile) d
    from public.movimenti_banca m
    where m.importo < 0 and (m.descrizione ilike 'I24 AGENZIA%' or m.descrizione ilike 'F24 TELEMATICO%' or m.descrizione ilike '%Imposte e Tasse%')
      and not exists (select 1 from collegati x where x.movimento_id = m.id)),
  fx as (
    select f.id, f.saldo s, f.data_versamento d from public.f24_unici f
    where f.saldo > 0 and not exists (select 1 from collegati x where x.f24_id = f.id)),
  cand as (select fx.id f_id, mv.id m_id, (fx.d = mv.d) esatto from fx join mv on mv.s = fx.s and fx.d between mv.d - 5 and mv.d + 5),
  ex as (select f_id, m_id from cand where esatto),
  okx as (select f_id, m_id from ex
          where f_id in (select f_id from ex group by 1 having count(*) = 1) and m_id in (select m_id from ex group by 1 having count(*) = 1)),
  rest as (select f_id, m_id from cand where f_id not in (select f_id from okx) and m_id not in (select m_id from okx)),
  okn as (select f_id, m_id from rest
          where f_id in (select f_id from rest group by 1 having count(*) = 1) and m_id in (select m_id from rest group by 1 having count(*) = 1)),
  ins as (
    insert into public.f24_movimenti (f24_id, movimento_id, certezza, fonte)
    select f_id, m_id, 'alta', 'stesso importo e stessa data di incasso, coppia unica' from okx where not exists (select 1 from public.f24_movimenti h where h.f24_id=f_id and h.movimento_id=m_id)
    union all select f_id, m_id, 'media', 'stesso importo, data entro 5 giorni, coppia unica' from okn where not exists (select 1 from public.f24_movimenti h where h.f24_id=f_id and h.movimento_id=m_id)
    on conflict do nothing
    returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $function$;

CREATE OR REPLACE FUNCTION public.f24_collega_banca_manuale(p_f24 uuid, p_movimento bigint)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_id bigint; m public.movimenti_banca%rowtype;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select * into m from public.movimenti_banca where id = p_movimento;
  if not found or m.importo >= 0 then raise exception 'il movimento non è un pagamento in uscita'; end if;
  if not exists (select 1 from public.f24 where id = p_f24) then raise exception 'F24 non trovato'; end if;
  if exists (select 1 from public.f24_banca_collegati where f24_id = p_f24 ) then raise exception 'questo F24 ha già un movimento collegato'; end if;
  if exists (select 1 from public.f24_banca_collegati where movimento_id = p_movimento ) then raise exception 'questo movimento è già collegato a un F24'; end if;
  insert into public.f24_movimenti (f24_id, movimento_id, certezza, fonte) values (p_f24, p_movimento, 'confermato dal titolare', 'collegato a mano dalla pagina F24') returning id into v_id;
  return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.f24_movimenti_candidati(p_f24 uuid)
 RETURNS TABLE(movimento_id bigint, data date, importo numeric, descrizione text, giorni integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select m.id, m.data_contabile, abs(m.importo), m.descrizione, (m.data_contabile - f.data_versamento)::integer
  from public.f24 f join public.movimenti_banca m on m.importo < 0 and abs(m.importo) = f.saldo and m.data_contabile between f.data_versamento - 10 and f.data_versamento + 15
  where f.id = p_f24 and public.ammesso() and not exists (select 1 from public.f24_banca_collegati x where (x.movimento_id = m.id or x.f24_id = p_f24))
  order by abs(m.data_contabile - f.data_versamento), m.id;
$function$;

CREATE OR REPLACE FUNCTION public.f24_scollega_banca(p_f24 uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_n integer;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  update public.f24_movimenti set attivo = false, scollegato_il = now() where f24_id = p_f24 and attivo;
  get diagnostics v_n = row_count;
  if v_n = 0 then
    insert into public.f24_movimenti (f24_id, movimento_id, certezza, fonte, attivo, scollegato_il)
    select b.f24_id, b.movimento_id, 'alta', b.fonte, false, now()
    from public.f24_banca_collegati b where b.f24_id = p_f24 and b.documentale;
    get diagnostics v_n = row_count;
  end if;
  return v_n;
end $function$;

CREATE OR REPLACE FUNCTION public.carica_cedolino(p_documento uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  t text; v_cfs text[]; v_cf text; m text[]; m2 text[]; v_anno int; v_mese int; v_nome text; v_netto numeric; v_formato text;
  v_eccezioni text[]; v_storico boolean; v_esist record; v_nuovo boolean; v_tipo text; v_n int; v_codici text[];
  r record; v_nuovi int := 0; v_miei int := 0; v_gia int := 0; v_vecchi int := 0; v_tot int := 0;
  c_mese constant text := '(?:PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE)[\s\S]{0,250}?(Gennaio|Febbraio|Marzo|Aprile|Maggio|Giugno|Luglio|Agosto|Settembre|Ottobre|Novembre|Dicembre|Tredicesima|Quattordicesima) (\d{4})([[:blank:]]+AGG\.)?';
  c_dip constant text := 'COGNOMEsEsNOME[^\n]*\n([A-Z][A-Z'' ]+?)\n[^\n]*?([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])';
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  v_nuovo := t ~ 'ZUCCHETTI' and t ~ 'PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE';
  if t is null or (left(t, 400) !~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria' and not v_nuovo) then
    return 'non è un cedolino';
  end if;
  if v_nuovo and t !~ 'NETTOsDELsMESE' then return 'solo foglio presenze, senza il cedolino'; end if;
  select string_to_array(valore, ',') into v_eccezioni from public.impostazioni where chiave = 'cedolini_da_12_2022';

  if v_nuovo and t ~ 'CodicesAzienda RagionesSociale' then
    if exists (select 1 from regexp_split_to_table(t, 'CodicesAzienda RagionesSociale') with ordinality as s(pezzo, o)
               where s.o > 1 and (regexp_match(s.pezzo, c_dip) is null or regexp_match(s.pezzo, c_mese, 'i') is null)) then
      return 'Libro Unico non letto: dipendente o mese non letto in una pagina';
    end if;
    for r in
      with dt as (
        select s.o, regexp_match(s.pezzo, c_dip) as a, regexp_match(s.pezzo, c_mese, 'i') as p,
               regexp_match(s.pezzo, 'NETTOsDELsMESE\s*\n(-?)([\d.]+,\d{2}) ') as nt,
               s.pezzo ~ 'NETTOsDELsMESE\s*\nCOMUNICAZIONI' as zero,
               s.pezzo ~* 'Z50022[[:blank:]]+14ma' as voce14
        from regexp_split_to_table(t, 'CodicesAzienda RagionesSociale') with ordinality as s(pezzo, o) where s.o > 1
      )
      select a[2] as cf, min(a[1]) as nome, public.mese_numero(p[1]) as mese, p[2]::int as anno, (p[3] is not null and voce14) as agg14,
             (array_agg(case when nt is not null then public.importo_it(nt[2]) * case when nt[1] = '-' then -1 else 1 end else 0 end order by o desc)
                filter (where nt is not null or zero))[1] as netto
      from dt group by a[2], public.mese_numero(p[1]), p[2]::int, (p[3] is not null and voce14)
    loop
      v_tot := v_tot + 1; v_anno := r.anno;
      v_tipo := case when r.agg14 then 'quattordicesima' when r.mese=13 then 'tredicesima' when r.mese=14 then 'quattordicesima' else 'mensile' end;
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

  select array_agg(distinct x[1]) into v_cfs from regexp_matches(t, '([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])', 'g') x;
  if v_cfs is null then return 'codice fiscale non letto'; end if;
  if array_length(v_cfs, 1) > 1 then return 'più dipendenti nello stesso PDF: da dividere'; end if;
  v_cf := v_cfs[1];
  if v_nuovo then
    m := regexp_match(t, c_mese, 'i');
  else
    m := regexp_match(t, '(?i)(GENNAIO|FEBBRAIO|MARZO|APRILE|MAGGIO|GIUGNO|LUGLIO|AGOSTO|SETTEMBRE|OTTOBRE|NOVEMBRE|DICEMBRE|TREDICESIMA|QUATTORDICESIMA) (\d{4})');
  end if;
  m2 := regexp_match(t, '(1[34])a MENS\. (\d{4})');
  if not v_nuovo and m2 is not null then m := array[case when m2[1] = '13' then 'TREDICESIMA' else 'QUATTORDICESIMA' end, m2[2]]; end if;
  if m is not null then
    v_n := public.mese_numero(m[1]); v_anno := m[2]::int;
    v_tipo := case when v_nuovo and m[3] is not null and t ~* 'Z50022[[:blank:]]+14ma' then 'quattordicesima' when v_n=13 then 'tredicesima' when v_n=14 then 'quattordicesima' else 'mensile' end;
    v_mese := case v_n when 13 then 12 when 14 then 6 else v_n end;
  elsif t ~ 'QUATTORDICESIMA MENS\.' then
    m2 := regexp_match(t, 'stampato il (\d{2})/(\d{2})/(\d{2}) ');
    if m2 is null then return 'mese non letto'; end if;
    v_mese := m2[2]::int; v_anno := 2000 + m2[3]::int; v_tipo := 'quattordicesima';
  else
    return 'mese non letto';
  end if;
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

do $$
begin
  if exists (select 1 from public.f24_banca_collegati where documentale group by movimento_id having sum(quota) <> max(importo)) then
    raise exception 'Le quote della quietanza non quadrano con l’addebito';
  end if;
end $$;
