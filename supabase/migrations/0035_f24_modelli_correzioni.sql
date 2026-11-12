-- Correzioni al lettore dei modelli F24 (0034), dopo la prova in sola lettura su 292 documenti (247 letti, 45 no):
--  1. stampa «Da inviare Entratel» del 2022: importi senza separatore dei decimali («1.10906,» = 1.109,06);
--  2. etichetta «SALDO (I L)» stampata in coda a una riga INAIL: la riga veniva presa per un totale;
--  3. diritto camerale 3850: l'ente è la provincia, due lettere («N A»);
--  4. stampa Entratel: il codice fiscale del contribuente è scritto prima dell'etichetta «CODICE FISCALE».
-- Restano fuori di proposito gli F24 «Elementi identificativi» (ELIDE): è un altro modello.

create or replace function public.analizza_f24_modello(p_testo text) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare
  c_amt constant text := '(?<![\d.,])(\d{1,3}(?:\.\d{3})*) ?[, ] ?(\d{2})(?!\d)';
  x text; nl text; v_sez text := null; v_dentro boolean := false; v_cerca_saldo int := 0;
  v_testa text := ''; v_modelli jsonb := '[]'; v_righe jsonb := '[]'; v_totali jsonb := '{}'; v_saldo numeric;
  v_num int := 0; p int; v_id text; v_imp text; m text[]; a text[]; v_n int; v_segno text; v_riga jsonb;
  v_ente text; v_cod text; v_rata text; v_anno int; v_mese int; v_rif text; v_ds text; v_esito jsonb; v_imp1 numeric; v_imp2 numeric;
  v_cf text; v_scad date; v_pag text; v_attaccati boolean;
begin
  if p_testo is null then return '[]'; end if;
  -- stampa «Da inviare Entratel» (2022): importi senza separatore dei decimali («1.10906,» = 1.109,06)
  v_attaccati := p_testo ~ 'Da inviare Entratel';
  for x in select s.riga from regexp_split_to_table(p_testo, E'\n') with ordinality as s(riga, o) order by o loop
    if v_attaccati then x := regexp_replace(x, '(?<![\d.,])(\d{1,3}(?:\.\d{3})*)(\d{2}),', '\1,\2,', 'g'); end if;
    -- etichetta «SALDO (I L)» stampata in coda a una riga tributo
    if v_dentro and x ~ '\d' then x := regexp_replace(x, ' *(?:\+/[-–]? ?)?SALDO ?\([A-Z] ?-? ?[A-Z] ?\) *$', ''); end if;
    nl := upper(regexp_replace(x, '\s', '', 'g'));
    if nl ~ '^SEZIONEERARIO' then
      if v_dentro then   -- il modello precedente non ha chiuso con il saldo finale
        v_num := v_num + 1;
        v_modelli := v_modelli || jsonb_build_object('numero', v_num, 'errore', 'saldo finale non letto');
        v_testa := '';
      end if;
      v_dentro := true; v_sez := 'ERARIO'; v_righe := '[]'; v_totali := '{}'; v_saldo := null; v_cerca_saldo := 0;
      continue;
    end if;
    if not v_dentro then
      if v_cerca_saldo = 0 then v_testa := v_testa || x || E'\n'; end if;
      continue;
    end if;

    if v_cerca_saldo > 0 then
      -- dopo «SALDO FINALE»: il primo importo nelle righe seguenti
      m := regexp_match(x, c_amt);
      if m is not null then
        v_saldo := replace(m[1], '.', '')::numeric + m[2]::numeric / 100;
      else
        v_cerca_saldo := v_cerca_saldo - 1;
        if v_cerca_saldo > 0 then continue; end if;
      end if;
      -- chiusura del modello
      v_num := v_num + 1;
      v_ds := upper(regexp_replace(v_testa, '\s', '', 'g'));
      v_cf := coalesce(substring(v_ds from 'CODICEFISCALE(\d{11})(?!\d)'), substring(v_ds from 'CODICEFISCALE([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])'),
                       -- stampa Entratel: il codice è scritto prima dell'etichetta
                       substring(v_ds from '(?<!\d)(\d{11})CODICEFISCALE'), substring(v_ds from '([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])CODICEFISCALE'));
      v_pag := coalesce(substring(v_testa from '(?:entro il|Scadenza) (\d{2}/\d{2}/\d{4})'), null);
      v_scad := case when v_pag is not null then to_date(v_pag, 'DD/MM/YYYY') end;
      if v_saldo is null then
        v_modelli := v_modelli || jsonb_build_object('numero', v_num, 'errore', 'saldo finale non letto');
      elsif jsonb_array_length(v_righe) = 0 then
        v_modelli := v_modelli || jsonb_build_object('numero', v_num, 'errore', 'nessuna riga tributo letta');
      else
        v_esito := public.f24_modello_quadra(v_righe, v_totali, v_saldo);
        if v_esito ? 'errore' then
          v_modelli := v_modelli || jsonb_build_object('numero', v_num, 'errore', v_esito->>'errore');
        else
          v_modelli := v_modelli || jsonb_build_object('numero', v_num, 'codice_fiscale', v_cf, 'scadenza', v_scad, 'saldo', v_saldo,
            'impaginazione', case when v_ds ~ 'INTERMEDIARIO:|DAPRESENTAREENTRO' then 'SISTEMI' when v_ds ~ 'MOD\.INVIOENTRATEL' then 'Entratel' else 'altra' end,
            'righe', v_esito->'righe');
        end if;
      end if;
      v_dentro := false; v_sez := null; v_testa := ''; v_cerca_saldo := 0;
      continue;
    end if;

    if nl ~ 'SALDOFINALE' then v_cerca_saldo := 8; v_sez := null; continue;
    elsif nl ~ '^SEZIONEINPS' then v_sez := 'INPS'; continue;
    elsif nl ~ '^SEZIONEREGIONI' then v_sez := 'REGIONI'; continue;
    elsif nl ~ '^SEZIONEIMU' then v_sez := 'TRIB.LOCALI'; continue;
    elsif nl ~ '^SEZIONEALTRIENTI' then v_sez := 'INAIL'; continue;
    end if;
    if v_sez is null then continue; end if;

    -- riga dei totali di sezione: «… + saldo» (o «− saldo»)
    m := regexp_match(x, '([+-])[ ,]*(\d{1,3}(?:\.\d{3})*) ?[, ] ?(\d{2})[ ,]*$');
    if m is not null then
      v_totali := v_totali || jsonb_build_object(v_sez,
        coalesce((v_totali->>v_sez)::numeric, 0) + (case m[1] when '-' then -1 else 1 end) * (replace(m[2], '.', '')::numeric + m[3]::numeric / 100));
      continue;
    end if;
    if nl ~ 'TOTALE|SALDO' or x ~ '\+' then continue; end if;

    -- riga tributo: identificativo, poi uno o due importi
    x := regexp_replace(x, '^(?:[a-z''./]+ +)+', '');
    p := regexp_instr(x, c_amt);
    if p is null or p < 2 then continue; end if;
    v_id := btrim(substr(x, 1, p - 1)); v_imp := substr(x, p);
    v_segno := '?';
    if v_id ~ ',$' then v_segno := 'C'; v_id := btrim(regexp_replace(v_id, '[ ,]+$', '')); end if;
    v_n := regexp_count(v_imp, c_amt);
    a := regexp_match(v_imp, '^' || c_amt || '([ ,]*)(?:' || c_amt || ')?([ ,]*)$');
    if a is null or v_n > 2 then continue; end if;
    v_imp1 := replace(a[1], '.', '')::numeric + a[2]::numeric / 100;
    v_imp2 := case when a[4] is not null then replace(a[4], '.', '')::numeric + a[5]::numeric / 100 end;
    if v_imp2 is not null then
      if v_segno = 'C' then continue; end if;
      v_segno := 'DC';
    elsif v_segno = '?' and a[3] ~ '^ ?, ?,$' then v_segno := 'D';
    end if;

    v_ente := null; v_cod := null; v_rata := null; v_anno := null; v_mese := null; v_rif := null;
    if v_sez = 'ERARIO' then
      m := regexp_match(v_id, '^([0-9A-Z]) ?([0-9A-Z]) ?([0-9A-Z]) ?([0-9A-Z])(?: (\d{4}))? ((?:19|20)\d{2})$');
      if m is null then continue; end if;
      v_cod := m[1] || m[2] || m[3] || m[4]; v_rata := m[5]; v_anno := m[6]::int;
      if v_rata ~ '^00(0[1-9]|1[0-2])$' then v_mese := substr(v_rata, 3)::int; end if;
      v_rif := v_cod || coalesce(' ' || case when v_mese is not null then lpad(v_mese::text, 2, '0') else v_rata end, '') || ' ' || v_anno;
    elsif v_sez = 'INPS' then
      m := regexp_match(v_id, '^(\d{4}) ([A-Z0-9]{2,5}) (\S+) (\d{2}) ((?:19|20)\d{2})(?: (\d{2}) ((?:19|20)\d{2}))?$');
      if m is null then continue; end if;
      v_ente := m[1]; v_cod := m[2]; v_mese := m[4]::int; v_anno := m[5]::int;
      if v_mese not between 1 and 12 then v_mese := null; end if;
      v_rif := m[1] || ' ' || m[2] || ' ' || m[3] || ' ' || m[4]::int || ' ' || m[5];
    elsif v_sez = 'REGIONI' then
      m := regexp_match(v_id, '^(\d) ?(\d) (\d) ?(\d) ?(\d) ?(\d)(?: (\d{4}))? ((?:19|20)\d{2})$');
      if m is null then continue; end if;
      v_ente := m[1] || m[2]; v_cod := m[3] || m[4] || m[5] || m[6]; v_rata := m[7]; v_anno := m[8]::int;
      v_rif := v_ente || ' ' || v_cod || coalesce(' ' || substr(v_rata, 1, 2) || '/' || substr(v_rata, 3, 2), '') || ' ' || v_anno;
    elsif v_sez = 'TRIB.LOCALI' then
      m := regexp_match(v_id, '^([A-Z]) ?(\d) ?(\d) ?(\d) ([0-9A-Z]) ?([0-9A-Z]) ?([0-9A-Z]) ?([0-9A-Z])(?: (\d{4}))? ((?:19|20)\d{2})$');
      if m is null then   -- ente di due lettere (provincia: diritto camerale 3850 «N A»)
        m := regexp_match(v_id, '^([A-Z]) ?([A-Z])() ?() ([0-9A-Z]) ?([0-9A-Z]) ?([0-9A-Z]) ?([0-9A-Z])(?: (\d{4}))? ((?:19|20)\d{2})$');
      end if;
      if m is null then continue; end if;
      v_ente := m[1] || m[2] || m[3] || m[4]; v_cod := m[5] || m[6] || m[7] || m[8]; v_rata := m[9]; v_anno := m[10]::int;
      v_rif := v_ente || ' ' || v_cod || coalesce(' ' || substr(v_rata, 1, 2) || '/' || substr(v_rata, 3, 2), '') || ' ' || v_anno;
    else
      m := regexp_match(v_id, '^(\d{5}) (\d{8}) (\d{2}) (\d{6})(?: ([A-Z]))?$');
      if m is null then continue; end if;
      v_ente := m[1]; v_rif := v_id;
      v_anno := case when substr(m[4], 3) ~ '^(19|20)\d{2}$' then substr(m[4], 3)::int end;
    end if;
    v_riga := jsonb_build_object('sezione', v_sez, 'ente', v_ente, 'codice', v_cod, 'riferimento', v_rif, 'mese', v_mese, 'anno', v_anno,
      'importo', v_imp1, 'importo2', v_imp2, 'segno', v_segno, 'testo', v_sez || ' ' || x);
    v_righe := v_righe || v_riga;
  end loop;
  if v_dentro then
    v_num := v_num + 1;
    v_modelli := v_modelli || jsonb_build_object('numero', v_num, 'errore', 'saldo finale non letto');
  end if;
  return v_modelli;
end $$;

-- I modelli letti vanno in «F24/Modelli/<anno>» (prima finivano in «Documenti/F24» come conservati).
-- Stessa vista di prima, con un ramo in più per i modelli; nient'altro cambia.
create or replace view public.drive_da_spostare as
with f as (
  select 'xml'::text as coda, drive_id, nome, esito, tentativi_spostamento
  from public.drive_file where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf'::text, drive_id, nome, esito, tentativi_spostamento
  from public.drive_pdf where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
), d as (
  select f.coda, f.drive_id, f.nome, f.esito, f.tentativi_spostamento,
         doc.id as documento_id, doc.tipo, doc.esito_lettura, doc.categoria, doc.anno_riferimento,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
), dest as (
  select d.coda, d.drive_id, d.nome, d.documento_id, d.tentativi_spostamento,
    case
      when d.esito = any (array['copia', 'gia_presente']) or not d.originale then 'Copie da eliminare/Copie identiche'
      when d.esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
      when d.esito_lettura = 'letto' and d.tipo = 'fattura_xml' then (
        select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::integer
        from public.fatture fa where fa.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'corrispettivo_xml' then (
        select 'Corrispettivi/' || extract(year from c.data)::integer from public.corrispettivi c where c.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'estratto_conto' then (
        select (('Estratti conto/' || min(co.banca)) || ' ') || right(min(co.iban), 4)
        from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'f24' and d.categoria = 'F24 - modelli' then
        'F24/Modelli/' || coalesce(d.anno_riferimento::text, 'senza anno')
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
    end as destinazione
  from d
)
select coda, drive_id, nome, documento_id, destinazione, tentativi_spostamento
from dest where destinazione is not null;

-- Giro ogni 5 minuti, come gli altri lettori.
select cron.schedule('leggi-f24-modelli', '*/5 * * * *', $$select public.leggi_f24_modelli(500)$$);
