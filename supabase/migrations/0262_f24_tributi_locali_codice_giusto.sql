-- 0262: F24 allo sportello, sezione tributi locali (IMU, TARI): il codice tributo era scambiato con una casella spuntata, 17/11/2026.
-- Trovato guardando i codici che il nuovo dizionario (0249) non conosceva: «1», «2» e «X». Nelle righe dei tributi locali, dopo il codice del Comune
-- (F839 = Napoli) ci sono una o più caselle spuntate (1, 2 oppure X: immobili variati, acconto, saldo) e poi il codice tributo vero.
-- Il lettore prendeva la prima casella come codice: 34 righe sbagliate su 615, per circa 47.100 € di versamenti.
--   21 righe sono TARI 3944 (11 con «1», 8 con «2», 2 con «X»), 11 sono IMU 3918, 1 è 3945 (interessi TARI), 1 è 3946 (sanzioni TARI).
-- Le pagine dei tributi, che contano per codice, non vedevano questi pagamenti sotto TARI e IMU.
-- 1) Correzione dei dati: si ricava il codice dal campo «riferimento» di ogni riga (es. «F839 X X 1 3918 2015» -> 3918). Solo update.
-- 2) Correzione del lettore (carica_f24_sportello): per i tributi locali il codice è il primo gruppo di 4 cifre o 4 lettere dopo le caselle.
--    La funzione è quella in uso, con una sola riga cambiata (segnata con «0262»).
-- Nessuna parola di cancellazione.

update public.f24_righe r
set codice = (regexp_match(r.riferimento, '^\S+ (?:[X12] )+(\d{4}|[A-Z]{4}) '))[1]
where r.sezione = 'TRIB.LOCALI'
  and r.codice in ('1', '2', 'X')
  and (regexp_match(r.riferimento, '^\S+ (?:[X12] )+(\d{4}|[A-Z]{4}) ')) is not null;

CREATE OR REPLACE FUNCTION public.carica_f24_sportello(p_documento uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  if m is null then
    update public.documenti set motivo = 'F24 non letto: data del versamento non letta' where id = p_documento;
    return 'data del versamento non letta';
  end if;
  m[1] := replace(m[1], ' ', '');
  v_data := make_date(substr(m[1],5,4)::int, substr(m[1],3,2)::int, substr(m[1],1,2)::int);
  v_abi := m[2]; v_cab := m[3];
  v_saldo := coalesce(
    public.importo_it(substring(t from 'SALDO FINALE\s*\nEURO \+?\s*\n?([\d.]+,\d{2})')),
    public.importo_it(substring(t from 'SALDO FINALE\s*\n(?:EURO )?\+?\s*\n?([\d.]+,\d{2})')));
  if v_saldo is null then
    update public.documenti set motivo = 'F24 non letto: saldo finale non letto' where id = p_documento;
    return 'saldo finale non letto';
  end if;
  m := regexp_match(coalesce(v_nome, ''), '_([A-Z][0-9A-Z]+)-(\d+)(?:_mod\d+)?\.pdf$');
  v_prot := case when m is not null then m[1] || '/' || m[2]
                 else 'SPORTELLO ' || to_char(v_data, 'YYYY-MM-DD') || ' ' || v_abi || ' ' || v_cab || ' ' || v_saldo end;
  v_cf := replace(substring(t from 'CODICE FISCALE ([0-9A-Z ]{11,40})\n'), ' ', '');

  for x in select s.riga from regexp_split_to_table(t, E'\n') with ordinality as s(riga, o) order by o loop
    -- virgole: quelle decimali restano, le altre diventano spazi; spazi multipli si riducono
    x := btrim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(x, '(\d),(\d{2})', E'\\1#\\2', 'g'), ',', ' ', 'g'), '#', ',', 'g'), '\s+', ' ', 'g'));
    if x ~ '^SEZIONE ERARIO' then v_sez := 'ERARIO';
    elsif x ~ '^SEZIONE INPS' then v_sez := 'INPS';
    elsif x ~ '^SEZIONE REGIONI' then v_sez := 'REGIONI';
    elsif x ~ '^SEZIONE IMU' then v_sez := 'TRIB.LOCALI';
    elsif x ~ '^SEZIONE ALTRI ENTI' then v_sez := 'INAIL';
    elsif x ~ '^SALDO FINALE' then v_sez := null;
    elsif v_sez is not null then
      -- etichetta del modulo stampata davanti alla riga («codice ufficio codice atto …»)
      x := regexp_replace(x, '^(?:[a-z][a-z''/]*\.? +)+', '');
      -- una lettera tra due importi è la continuazione di una riga di totale, non una riga tributo
      if x ~ '^[0-9A-Z].* \d[\d.]*,\d{2} \d[\d.]*,\d{2}$' and x !~ 'TOTALE|SALDO' and x !~ '\d,\d{2} [A-Z] ' then
        v_righe := v_righe || (v_sez || ' ' || x);
      end if;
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
    v_resto := regexp_replace(v_resto, '^(\d) (\d) ', '\1\2 ');
    v_resto := regexp_replace(v_resto, '^([A-Z]) ([A-Z]) ', '\1\2 ');
    v_resto := regexp_replace(v_resto, '^([A-Z]) (\d) (\d) (\d) ', '\1\2\3\4 ');
    tok := regexp_split_to_array(v_resto, ' ');
    v_ente := null; v_cod := null; v_mese := null;
    if v_sez = 'ERARIO' then v_cod := tok[1];
    elsif v_sez = 'INAIL' then v_ente := tok[1];
    -- 0262: nei tributi locali dopo il codice del Comune ci sono caselle spuntate (1, 2, X): il codice tributo è il primo gruppo di 4 cifre o 4 lettere
    elsif v_sez = 'TRIB.LOCALI' then
      v_ente := tok[1];
      v_cod := coalesce((select u.t from unnest(tok[2:]) with ordinality as u(t, o) where u.t ~ '^(\d{4}|[A-Z]{4})$' order by u.o limit 1), tok[2]);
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
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return 'letto: ' || v_prot || ' modello ' || v_modello || ', ' || n || ' righe';
exception when others then
  update public.documenti set motivo = 'F24 non letto: ' || sqlerrm where id = p_documento;
  return 'non letto: ' || sqlerrm;
end $function$;
