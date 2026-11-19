-- 0391: buchi dei modelli F24 (19/11/2026, richiesta del titolare «parti con i buchi dei modelli F24»).
-- Già applicato sul database il 19/11/2026 in tre migrazioni (f24_sportello_riga_totali_ici, f24_semplificato_lettura + _saldo_variante, f24_motivi_letti_dal_contenuto); questo file le conserva. Nessuna parola di cancellazione.
-- 1) F24 allo sportello: la riga dei totali dei tributi locali («abitazione principale  40,91  0,00  40,91») veniva letta come riga tributo e sballava i crediti.
--    Risultato: 49 F24 che «non quadravano» ora sono letti e quadrano (f24: 897 -> 946).
do $do$ declare s text; a text; b text; begin
  s := pg_get_functiondef('public.carica_f24_sportello(uuid)'::regprocedure);
  a := $q$and x !~ 'TOTALE|SALDO' and x !~ '\d,\d{2} [A-Z] ' then$q$;
  b := $q$and x !~ 'TOTALE|SALDO' and x !~ '\d,\d{2} [A-Z] ' and x !~ '^\d[\d.]*,\d{2} \d[\d.]*,\d{2} \d[\d.]*,\d{2}$' then$q$;
  if position(b in s) = 0 then
    if position(a in s) = 0 then raise exception 'testo non trovato'; end if;
    execute replace(s, a, b);
  end if;
end $do$;
-- 2) Modello F24 semplificato (IMU 2014-2018, non pagato): lettura con somma righe = saldo finale. Va tra i modelli.
-- Nel PDF gli importi sono scritti come «parte intera» + «due cifre decimali separate» (es. 1029 0 4 = 1.029,04).
-- La lettura vale solo se la somma delle righe coincide con il saldo finale; non è un versamento (data vuota), quindi va in f24_modelli.
create or replace function public.carica_f24_semplificato(p_documento uuid) returns text language plpgsql security definer set search_path = '' as $f$
declare
  t text; blocco text; riga text; m text[]; v_cf text; v_id uuid; n int := 0; v_tot numeric := 0; v_saldo numeric; v_impronta text; v_righe text[] := '{}'; v_anno int; v_cod text; v_altro uuid; r text; v_max int;
begin
  select dt.testo into t from public.documenti_testo dt where dt.documento_id = p_documento;
  if t is null or t !~ 'Mod\. F24 Semplificato' then return 'non è un F24 semplificato'; end if;
  blocco := split_part(t, '✄', 1);
  v_cf := replace(substring(blocco from 'CODICE FISCALE\s*\n?((?:\d ){10}\d)'), ' ', '');
  for riga in select s.l from regexp_split_to_table(blocco, E'\n') with ordinality as s(l, o) order by o loop
    m := regexp_match(btrim(riga), '^E L (\d{4}) F 8 3 9 X (\d) (\d{4}) (\d{4}) , (\d+) (\d) (\d)$');
    if m is not null then
      v_righe := v_righe || (m[1] || '|' || m[2] || '|' || m[3] || '|' || m[4] || '|' || m[5] || ',' || m[6] || m[7]);
    end if;
  end loop;
  if cardinality(v_righe) = 0 then return 'nessuna riga tributo letta'; end if;
  m := regexp_match(blocco, E'\\+\\nEURO (\\d+) (\\d) (\\d),\\nSALDO');
  if m is null then m := regexp_match(blocco, E'\\+\\s*\\nEURO\\s+(\\d+) (\\d) (\\d)'); end if;
  if m is null then m := regexp_match(blocco, E'\\+ (\\d+) (\\d) (\\d)\\nEURO'); end if;
  if m is null then update public.documenti set motivo = 'F24 semplificato non letto: saldo finale non letto' where id = p_documento; return 'saldo finale non letto'; end if;
  v_saldo := (m[1] || '.' || m[2] || m[3])::numeric;
  foreach r in array v_righe loop
    v_tot := v_tot + replace(split_part(r, '|', 5), ',', '.')::numeric;
  end loop;
  if v_tot <> v_saldo then
    update public.documenti set motivo = left('F24 semplificato non letto: non quadra: righe ' || v_tot || ', saldo scritto ' || v_saldo, 400) where id = p_documento;
    return 'non quadra: righe ' || v_tot || ', saldo ' || v_saldo;
  end if;
  v_impronta := md5(coalesce(v_cf, '') || '|' || v_saldo::text || '|' || array_to_string(v_righe, '|'));
  select documento_id into v_altro from public.f24_modelli where impronta = v_impronta;
  if found then
    if v_altro = p_documento then return 'già letto'; end if;
    update public.documenti set tipo = 'f24', esito_lettura = 'scartato', categoria = 'F24 - modelli', motivo = 'stesso modello F24 già presente da un altro file' where id = p_documento;
    return 'stesso modello già presente';
  end if;
  select coalesce(max(numero), 0) + 1 into v_max from public.f24_modelli where documento_id = p_documento;
  insert into public.f24_modelli (documento_id, numero, impronta, codice_fiscale, scadenza, saldo, totale_debito, totale_credito, impaginazione)
  values (p_documento, v_max, v_impronta, v_cf, null, v_saldo, v_saldo, 0, 'F24 semplificato (IMU), copia per chi versa') returning id into v_id;
  foreach r in array v_righe loop
    n := n + 1;
    v_cod := split_part(r, '|', 1); v_anno := split_part(r, '|', 4)::int;
    insert into public.f24_modelli_righe (modello_id, riga, sezione, ente, codice, riferimento, mese, anno, debito, credito, testo)
    values (v_id, n, 'TRIB.LOCALI', 'F839', v_cod, 'rata ' || split_part(r, '|', 2) || ' ' || split_part(r, '|', 3) || ' ' || v_anno, null, v_anno, replace(split_part(r, '|', 5), ',', '.')::numeric, 0, r);
  end loop;
  update public.documenti set tipo = 'f24', esito_lettura = 'letto', categoria = 'F24 - modelli', anno_riferimento = (select max(anno) from public.f24_modelli_righe where modello_id = v_id), motivo = null where id = p_documento;
  return 'letto: ' || n || ' righe, saldo ' || v_saldo;
exception when others then
  update public.documenti set motivo = left('F24 semplificato non letto: ' || sqlerrm, 400) where id = p_documento;
  return 'non letto: ' || sqlerrm;
end $f$;

-- 3) Motivi corretti dopo aver letto il contenuto: niente più «F24 non letto» su documenti che non sono F24 o sono in bianco.
update public.documenti set motivo = 'modulo F24 semplificato in bianco: nessun tributo e nessun importo (letto il 19/11/2026)'
 where nome_file = 'modelloF24semplificato.pdf' and motivo like 'F24 non letto: data%';
update public.documenti set motivo = 'F24 semplificato IMU 2014 (3 righe, saldo 714,00) nella categoria «Da eliminare - F24 pregressi»: non letto di proposito (letto il 19/11/2026)'
 where nome_file = 'F24 2014.pdf' and motivo like 'F24 non letto: data%';
update public.documenti set motivo = 'non è un F24: avviso del Comune di Napoli (TARI/IMU) con i modelli F24 allegati (letto il 19/11/2026)'
 where motivo like 'F24 non letto: data%' and nome_file ~ 'WF8392';
