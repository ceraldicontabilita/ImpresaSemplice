-- Quietanze F24 con la stampa del 2020-2022 (protocollo, «Saldo delega» e importo sulla stessa riga; data e codice
-- fiscale scritti prima della loro etichetta): 28 documenti al 12/11/2026, restavano «protocollo non letto» senza
-- motivo e il giro li riprovava a ogni passaggio. Prova in sola lettura: 28 su 28 letti, tutti quadrano al centesimo.
-- Ora un protocollo o una data non letti scrivono il motivo («F24 non letto: …»), così il file prende il titolo.
-- Le quietanze di altri contribuenti (familiari) vanno in «File personali/F24 quietanze/<anno>».

create or replace function public.carica_f24_quietanza(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t text; m text[]; v_prot text; v_saldo numeric; v_data date; v_abi text; v_cab text; v_cf text;
  v_id uuid; r text; n int := 0; tok text[]; v_sez text; v_resto text; v_deb numeric; v_cre numeric;
  v_ente text; v_cod text; v_per text; v_anno int; v_mese int; v_tot_d numeric := 0; v_tot_c numeric := 0;
  v_righe text[]; v_impronta text; v_esist record; v_modello int;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  if t is null or t !~ 'QUIETANZA DI VERSAMENTO' or t !~ 'PROTOCOLLO TELEMATICO' then return 'non è una quietanza F24'; end if;
  m := regexp_match(t, 'PROTOCOLLO TELEMATICO\s*\n(\d{17}) (\d{6}) ([0-9., ]+)\n');
  -- stampa 2020-2022: protocollo e saldo sulla stessa riga («PROTOCOLLO TELEMATICO … 000001 Saldo delega 533,1 6»)
  if m is null then m := regexp_match(t, 'PROTOCOLLO TELEMATICO (\d{17}) (\d{6}) Saldo delega ([0-9., ]+)\n'); end if;
  if m is null then
    update public.documenti set motivo = 'F24 non letto: protocollo non letto' where id = p_documento;
    return 'protocollo non letto';
  end if;
  v_prot := m[1] || '/' || m[2];
  v_saldo := (regexp_replace(m[3], '\D', '', 'g'))::numeric / 100;
  m := regexp_match(t, 'DATA DEL VERSAMENTO ((?:\d ){8})(\d{5}) (\d{5})');
  -- stampa 2020-2022: la data è sulla riga prima di «DATA DEL VERSAMENTO»
  if m is null then m := regexp_match(t, '\n((?:\d ){7}\d) (\d{5}) (\d{5})\s*\nDATA DEL VERSAMENTO'); end if;
  if m is null then
    update public.documenti set motivo = 'F24 non letto: data del versamento non letta' where id = p_documento;
    return 'data del versamento non letta';
  end if;
  m[1] := replace(m[1], ' ', '');
  v_data := make_date(substr(m[1],5,4)::int, substr(m[1],3,2)::int, substr(m[1],1,2)::int);
  v_abi := nullif(m[2], '00000'); v_cab := nullif(m[3], '00000');
  v_cf := replace(coalesce(substring(t from 'CONTRIBUENTE\s*\nCODICE FISCALE ([0-9A-Z ]+)\n'),
                           substring(t from '\nCONTRIBUENTE\s*\n([0-9A-Z ]{11,40})\nCODICE FISCALE')), ' ', '');

  select array_agg(x order by o) into v_righe from regexp_split_to_table(t, '\n') with ordinality as s(x, o)
  where x ~ '^(ERARIO|INPS|INAIL|REGIONI|TRIB\.LOCALI|IMU|ALTRI ENTI|ENTI PREV) .* \d[\d.]*,\d{2} \d[\d.]*,\d{2}$';
  if v_righe is null then
    update public.documenti set motivo = 'F24 non letto: nessuna riga tributo letta' where id = p_documento;
    return 'non letto: nessuna riga tributo';
  end if;
  v_impronta := md5(v_saldo::text || '|' || array_to_string(v_righe, '|'));

  select * into v_esist from public.f24 where protocollo = v_prot and impronta = v_impronta;
  if found then
    if v_esist.documento_id = p_documento then return 'già letto'; end if;
    update public.documenti set tipo = 'f24', esito_lettura = 'scartato', categoria = 'F24',
      motivo = 'stesso F24 già presente da un altro file (protocollo ' || v_prot || ', modello ' || v_esist.modello || ')' where id = p_documento;
    return 'stesso F24 già presente (protocollo ' || v_prot || ')';
  end if;
  select coalesce(max(modello), 0) + 1 into v_modello from public.f24 where protocollo = v_prot;

  insert into public.f24(documento_id, protocollo, modello, impronta, data_versamento, saldo, totale_debito, totale_credito, abi, cab, codice_fiscale, fonte)
  values (p_documento, v_prot, v_modello, v_impronta, v_data, v_saldo, 0, 0, v_abi, v_cab, v_cf, 'quietanza Agenzia delle Entrate')
  returning id into v_id;

  foreach r in array v_righe loop
    n := n + 1;
    m := regexp_match(r, '^(ERARIO|INPS|INAIL|REGIONI|TRIB\.LOCALI|IMU|ALTRI ENTI|ENTI PREV) (.*) (\d[\d.]*,\d{2}) (\d[\d.]*,\d{2})$');
    v_sez := m[1]; v_resto := m[2]; v_deb := public.importo_it(m[3]); v_cre := public.importo_it(m[4]);
    if v_deb is null or v_cre is null then raise exception 'importo non letto nella riga: %', r; end if;
    tok := regexp_split_to_array(v_resto, ' ');
    v_ente := null; v_cod := null; v_mese := null;
    if v_sez = 'ERARIO' then v_cod := tok[1];
    elsif v_sez = 'INAIL' then v_ente := tok[1];
    else v_ente := tok[1]; v_cod := tok[2]; end if;
    v_per := array_to_string(tok[(case v_sez when 'ERARIO' then 1 when 'INPS' then 3 when 'INAIL' then 99 else 2 end) + 1:], ' ');
    v_anno := (substring(v_per from '(?:^| )((?:19|20)\d{2})(?: |$)'))::int;
    if v_sez in ('ERARIO', 'INPS') then
      v_mese := (substring(v_per from '(?:^| )(\d{1,2}) (?:19|20)\d{2}(?: |$)'))::int;
      if v_mese not between 1 and 12 then v_mese := null; end if;
    end if;
    insert into public.f24_righe(f24_id, riga, sezione, ente, codice, riferimento, mese, anno, debito, credito, testo)
    values (v_id, n, v_sez, v_ente, v_cod, v_resto, v_mese, v_anno, v_deb, v_cre, r);
    v_tot_d := v_tot_d + v_deb; v_tot_c := v_tot_c + v_cre;
  end loop;

  if v_tot_d - v_tot_c <> v_saldo then
    raise exception 'non quadra: debiti % - crediti % = %, saldo scritto %', v_tot_d, v_tot_c, v_tot_d - v_tot_c, v_saldo;
  end if;
  update public.f24 set totale_debito = v_tot_d, totale_credito = v_tot_c where id = v_id;
  update public.documenti set tipo = 'f24', esito_lettura = 'letto', motivo = null, categoria = 'F24' where id = p_documento;
  -- se il file era già stato messo in Documenti/… torna da spostare nella cartella giusta
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return 'letto: ' || v_prot || ' modello ' || v_modello || ', ' || n || ' righe';
exception when others then
  update public.documenti set motivo = 'F24 non letto: ' || sqlerrm where id = p_documento;
  return 'non letto: ' || sqlerrm;
end $$;
revoke execute on function public.carica_f24_quietanza(uuid) from public, anon, authenticated;

create or replace view public.drive_da_spostare as
with azienda as (
  select codice_fiscale as cf from public.f24 where fonte like 'quietanza%' and codice_fiscale is not null
  group by codice_fiscale order by count(*) desc limit 1
), f as (
  select 'xml'::text as coda, drive_id, nome, esito, tentativi_spostamento, spostato_il, spostato_in, titolo
  from public.drive_file where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf'::text, x.drive_id, x.nome, x.esito, x.tentativi_spostamento, x.spostato_il, x.spostato_in, x.titolo
  from public.drive_pdf x
  where x.stato = 'fatto' and x.tentativi_spostamento < 3
    and (x.spostato_il is null or x.titolo is not null
         or x.drive_id in (select p.drive_id from public.documenti_posizioni p join public.documenti doc on doc.id = p.documento_id
                           where doc.esito_lettura = 'conservato' and public.titolo_anomalia(doc.motivo) is not null))
), d as (
  select f.coda, f.drive_id, f.nome, f.esito, f.tentativi_spostamento, f.spostato_il, f.spostato_in, f.titolo as titolo_messo,
         doc.id as documento_id, doc.tipo, doc.esito_lettura, doc.categoria, doc.anno_riferimento, doc.motivo,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale,
         case when doc.esito_lettura = 'conservato' then public.titolo_anomalia(doc.motivo) end as anomalia
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
), dest as (
  select d.coda, d.drive_id, d.nome, d.documento_id, d.tentativi_spostamento, d.spostato_il,
    case
      when d.spostato_il is not null then d.spostato_in   -- già al suo posto: resta lì, cambia solo il nome
      when d.esito = any (array['copia', 'gia_presente']) or not d.originale then 'Copie da eliminare/Copie identiche'
      when d.esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
      -- da eliminare per decisione del titolare (12/11/2026): file metadato delle fatture e copie di cortesia già lette come XML
      when d.esito_lettura = 'conservato' and d.motivo ~ 'tipo: (metadatiFattura|FileMetadati)\)' then 'Copie da eliminare/File metadato'
      when d.esito_lettura = 'conservato' and d.categoria = 'Copia di cortesia' then 'Copie da eliminare/Fatture di cortesia'
      -- regola generale: una categoria «Da eliminare - X» porta il file in «Copie da eliminare/X»
      when d.esito_lettura = 'conservato' and d.categoria like 'Da eliminare - %' then 'Copie da eliminare/' || substr(d.categoria, 16)
      when d.esito_lettura = 'letto' and d.tipo = 'fattura_xml' then (
        select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::integer
        from public.fatture fa where fa.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'corrispettivo_xml' then (
        select 'Corrispettivi/' || extract(year from c.data)::integer from public.corrispettivi c where c.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'estratto_conto' then (
        select (('Estratti conto/' || min(co.banca)) || ' ') || right(min(co.iban), 4)
        from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'f24' and d.categoria = 'F24 - modelli'
           and not exists (select 1 from public.f24_modelli m where m.documento_id = d.documento_id and m.codice_fiscale = (select cf from azienda)) then
        'File personali/F24 modelli/' || coalesce(d.anno_riferimento::text, 'senza anno')
      when d.esito_lettura = 'letto' and d.tipo = 'f24' and d.categoria = 'F24 - modelli' then
        'F24/Modelli/' || coalesce(d.anno_riferimento::text, 'senza anno')
      -- quietanze e copie di sportello di altri contribuenti (familiari): file personali
      when d.esito_lettura = 'letto' and d.tipo = 'f24'
           and exists (select 1 from public.f24 x where x.documento_id = d.documento_id and x.codice_fiscale <> (select cf from azienda)) then (
        select 'File personali/F24 quietanze/' || extract(year from min(x.data_versamento))::integer from public.f24 x where x.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'f24' then (
        select 'F24/' || extract(year from min(x.data_versamento))::integer from public.f24 x where x.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'cedolino' then (
        select 'Personale/Cedolini/' || min(c.anno) from public.cedolini c where c.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'dichiarazione_770' then 'Dichiarazioni/770/' || d.anno_riferimento
      when d.tipo = 'cedolino_pregresso' then 'Copie da eliminare/Cedolini precedenti al 2023'
      when d.esito_lettura = 'conservato' and d.tipo = 'estratto_conto' then 'Conservati da classificare/Estratti che non quadrano'
      when d.esito_lettura = 'conservato' and d.tipo = 'corrispettivo_xml' then 'Conservati da classificare/Corrispettivi non letti'
      when d.esito_lettura = 'conservato' and d.coda = 'xml' then 'Conservati da classificare/XML'
      when d.esito_lettura = 'conservato' and d.categoria = 'altro' then 'Conservati da classificare/PDF'
      when d.esito_lettura = 'conservato' and d.categoria is not null then ('Documenti/' || d.categoria) || coalesce('/' || d.anno_riferimento, '')
      else null
    end as destinazione,
    -- nome che il file deve avere: con il motivo davanti se non è stato letto, altrimenti il suo nome
    case when d.coda = 'pdf' and d.originale and not (d.esito = any (array['copia', 'gia_presente']))
              and coalesce(d.anomalia || ' - ', '') || d.nome <> coalesce(d.titolo_messo, d.nome)
         then coalesce(d.anomalia || ' - ', '') || d.nome end as titolo
  from d
)
select coda, drive_id, nome, documento_id, destinazione, tentativi_spostamento, titolo
from dest
where (spostato_il is null and destinazione is not null) or titolo is not null;

-- Le 28 quietanze si leggono subito (lo farebbe comunque il giro «leggi-f24» entro 5 minuti).
select public.leggi_f24_quietanze();

-- Le quietanze di altri contribuenti già messe in «F24/<anno>» tornano da spostare (una volta).
update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
from public.documenti_posizioni p join public.f24 x on x.documento_id = p.documento_id
where p.drive_id = f.drive_id and f.spostato_in ~ '^F24/\d{4}$'
  and x.codice_fiscale <> (select codice_fiscale from public.f24 where fonte like 'quietanza%' and codice_fiscale is not null
                           group by codice_fiscale order by count(*) desc limit 1);
