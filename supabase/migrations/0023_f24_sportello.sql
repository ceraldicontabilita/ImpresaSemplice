-- DA APPLICARE insieme alla 0022 (in attesa di conferma del titolare).
-- F24 pagati allo sportello (banca o posta): il PDF dell'Agenzia è la «COPIA PER IL SOGGETTO CHE EFFETTUA IL VERSAMENTO».
-- Contiene i tributi, il saldo finale, la data del versamento e ABI/CAB nella riga sotto «tratto / emesso su»
-- («1 5 1 1 2 0 2 2 36081 40029» = 15/11/2022, ABI 36081, CAB 40029). Non contiene il protocollo:
-- si prende dal nome del file scritto dall'elenco dell'Agenzia (F24_aaaa-mm-gg_P…-nnnnnnn.pdf).
-- La data in alto («Data: … Ore: …») è quella dello scaricamento e non si usa.
-- Le righe tributo non hanno il nome della sezione davanti: la sezione è l'ultima «SEZIONE …» letta sopra.

create or replace function public.carica_f24_sportello(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t text; v_nome text; m text[]; v_prot text; v_saldo numeric; v_data date; v_abi text; v_cab text; v_cf text;
  v_id uuid; x text; n int := 0; tok text[]; v_sez text := null; v_resto text; v_deb numeric; v_cre numeric;
  v_ente text; v_cod text; v_per text; v_anno int; v_mese int; v_tot_d numeric := 0; v_tot_c numeric := 0;
  v_righe text[] := '{}'; v_impronta text; v_esist record; v_modello int;
begin
  select dt.testo, d.nome_file into t, v_nome from public.documenti_testo dt join public.documenti d on d.id = dt.documento_id
  where dt.documento_id = p_documento;
  if t is null or t !~ 'COPIA PER IL SOGGETTO CHE EFFETTUA IL VERSAMENTO' or t !~ 'Mod\. F24' then return 'non è un F24 allo sportello'; end if;

  m := regexp_match(t, '\n((?:\d ){7}\d) (\d{5}) (\d{5})\n');
  if m is null then return 'data del versamento non letta'; end if;
  m[1] := replace(m[1], ' ', '');
  v_data := make_date(substr(m[1],5,4)::int, substr(m[1],3,2)::int, substr(m[1],1,2)::int);
  v_abi := m[2]; v_cab := m[3];
  v_saldo := public.importo_it(substring(t from 'SALDO FINALE\s*\nEURO \+?\s*\n?([\d.]+,\d{2})'));
  if v_saldo is null then return 'saldo finale non letto'; end if;
  m := regexp_match(coalesce(v_nome, ''), '_(P[0-9A-Z]+)-(\d+)(?:_mod\d+)?\.pdf$');
  v_prot := case when m is not null then m[1] || '/' || m[2]
                 else 'SPORTELLO ' || to_char(v_data, 'YYYY-MM-DD') || ' ' || v_abi || ' ' || v_cab || ' ' || v_saldo end;
  v_cf := replace(substring(t from 'CODICE FISCALE ([0-9A-Z ]{11,40})\n'), ' ', '');

  for x in select s.riga from regexp_split_to_table(t, E'\n') with ordinality as s(riga, o) order by o loop
    if x ~ '^SEZIONE ERARIO' then v_sez := 'ERARIO';
    elsif x ~ '^SEZIONE INPS' then v_sez := 'INPS';
    elsif x ~ '^SEZIONE REGIONI' then v_sez := 'REGIONI';
    elsif x ~ '^SEZIONE IMU' then v_sez := 'TRIB.LOCALI';
    elsif x ~ '^SEZIONE ALTRI ENTI' then v_sez := 'INAIL';
    elsif x ~ '^SALDO FINALE' then v_sez := null;
    elsif v_sez is not null and x ~ '^\S.* \d[\d.]*,\d{2} \d[\d.]*,\d{2}$' and x !~ 'TOTALE|SALDO' then
      v_righe := v_righe || (v_sez || ' ' || x);
    end if;
  end loop;
  if cardinality(v_righe) = 0 then
    update public.documenti set motivo = 'F24 non letto: nessuna riga tributo letta' where id = p_documento;
    return 'non letto: nessuna riga tributo';
  end if;
  v_impronta := md5(v_saldo::text || '|' || array_to_string(v_righe, '|'));

  select * into v_esist from public.f24 where protocollo = v_prot and impronta = v_impronta;
  if found then
    if v_esist.documento_id = p_documento then return 'già letto'; end if;
    update public.documenti set tipo = 'f24', esito_lettura = 'scartato', categoria = 'F24',
      motivo = 'stesso F24 già presente da un altro file (protocollo ' || v_prot || ')' where id = p_documento;
    return 'stesso F24 già presente (protocollo ' || v_prot || ')';
  end if;
  select coalesce(max(modello), 0) + 1 into v_modello from public.f24 where protocollo = v_prot;

  insert into public.f24(documento_id, protocollo, modello, impronta, data_versamento, saldo, totale_debito, totale_credito, abi, cab, codice_fiscale, fonte)
  values (p_documento, v_prot, v_modello, v_impronta, v_data, v_saldo, 0, 0, v_abi, v_cab, v_cf, 'F24 allo sportello (copia per chi versa)')
  returning id into v_id;

  foreach x in array v_righe loop
    n := n + 1;
    m := regexp_match(x, '^(ERARIO|INPS|INAIL|REGIONI|TRIB\.LOCALI) (.*) (\d[\d.]*,\d{2}) (\d[\d.]*,\d{2})$');
    v_sez := m[1]; v_resto := m[2]; v_deb := public.importo_it(m[3]); v_cre := public.importo_it(m[4]);
    if v_deb is null or v_cre is null then raise exception 'importo non letto nella riga: %', x; end if;
    -- codici scritti cifra per cifra («0 5 3800 …» = regione 05; «F 8 3 9 3848 …» = comune F839)
    v_resto := regexp_replace(v_resto, '^(\d) (\d) ', '\1\2 ');
    v_resto := regexp_replace(v_resto, '^([A-Z]) (\d) (\d) (\d) ', '\1\2\3\4 ');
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
    values (v_id, n, v_sez, v_ente, v_cod, v_resto, v_mese, v_anno, v_deb, v_cre, x);
    v_tot_d := v_tot_d + v_deb; v_tot_c := v_tot_c + v_cre;
  end loop;

  if v_tot_d - v_tot_c <> v_saldo then
    raise exception 'non quadra: debiti % - crediti % = %, saldo scritto %', v_tot_d, v_tot_c, v_tot_d - v_tot_c, v_saldo;
  end if;
  update public.f24 set totale_debito = v_tot_d, totale_credito = v_tot_c where id = v_id;
  update public.documenti set tipo = 'f24', esito_lettura = 'letto', motivo = null, categoria = 'F24' where id = p_documento;
  -- se era già finito in Documenti/F24 si risposta in F24/<anno>
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return 'letto: ' || v_prot || ' modello ' || v_modello || ', ' || n || ' righe';
exception when others then
  update public.documenti set motivo = 'F24 non letto: ' || sqlerrm where id = p_documento;
  return 'non letto: ' || sqlerrm;
end $$;
revoke execute on function public.carica_f24_sportello(uuid) from public, anon, authenticated;

create or replace function public.leggi_f24_quietanze() returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.esito_lettura = 'conservato' and doc.tipo = 'da_classificare'
             and (doc.motivo is null or doc.motivo not like 'F24 non letto:%')
             and t.testo ~ 'QUIETANZA DI VERSAMENTO' and t.testo ~ 'PROTOCOLLO TELEMATICO'
  loop
    esito := public.carica_f24_quietanza(d);
    if esito like 'letto:%' then n := n + 1; end if;
  end loop;

  -- F24 allo sportello (anche se il riconoscimento li ha già messi in una categoria di Documenti)
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.esito_lettura = 'conservato' and doc.tipo in ('da_classificare', 'altro')
             and (doc.motivo is null or doc.motivo not like 'F24 non letto:%')
             and t.testo ~ 'COPIA PER IL SOGGETTO CHE EFFETTUA IL VERSAMENTO' and t.testo ~ 'Mod\. F24'
  loop
    esito := public.carica_f24_sportello(d);
    if esito like 'letto:%' then n := n + 1; end if;
  end loop;

  create temporary table if not exists _mod (id uuid, protocollo text, dal_nome int) on commit drop;
  truncate pg_temp._mod;
  insert into pg_temp._mod
  select f.id, f.protocollo, (substring(doc.nome_file from '_mod(\d+)\.pdf$'))::int
  from public.f24 f join public.documenti doc on doc.id = f.documento_id
  where doc.nome_file ~ '_mod\d+\.pdf$';
  update public.f24 f set modello = f.modello + 1000
  where f.protocollo in (select m.protocollo from pg_temp._mod m join public.f24 x on x.id = m.id where x.modello <> m.dal_nome)
    and not exists (select 1 from public.f24 y where y.protocollo = f.protocollo and y.id not in (select id from pg_temp._mod));
  update public.f24 f set modello = m.dal_nome from pg_temp._mod m where m.id = f.id and f.modello >= 1000;
  return n;
end $$;
revoke execute on function public.leggi_f24_quietanze() from public, anon, authenticated;
