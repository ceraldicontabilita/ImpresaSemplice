-- Lettore del modello F24 preparato dal commercialista o dal consulente del lavoro («COPIA PER LA BANCA/POSTE/
-- AGENTE DELLA RISCOSSIONE»): la delega da pagare, non la prova del pagamento.
-- Regola: docs/AGENT_RULES.md, «Dovuto provvisorio dai modelli F24 della posta» (decisione del titolare 12/11/2026).
--
-- I modelli stanno in tabelle proprie (f24_modelli, f24_modelli_righe), MAI nella tabella f24: lì ci sono solo
-- quietanze e copie di sportello, e controllo_770 le tratta come versamenti. Un modello dichiara, non prova.
--
-- Tre impaginazioni lette (dai testi conservati al 12/11/2026): SISTEMI (dott.ssa Marotta, Studio Ferrantini),
-- stampa con invio Entratel (paghe), SmartForms (2020). Nel testo conservato le colonne «debito» e «credito»
-- non sempre si distinguono: una riga con la virgola davanti all'importo è un credito, una riga «importo, ,» è
-- un debito, le altre si decidono con il saldo della sezione (TOTALE … + saldo). Se la combinazione non è una
-- sola, o i conti non tornano al centesimo con il SALDO FINALE, il modello NON entra e il documento resta
-- conservato con il motivo scritto.

create table public.f24_modelli (
  id uuid primary key default gen_random_uuid(),
  documento_id uuid not null references public.documenti(id),
  numero int not null,                      -- posizione del modello dentro il PDF (1, 2, 3…)
  impronta text not null unique,            -- codice fiscale, saldo e righe: lo stesso modello in due file è uno solo
  codice_fiscale text,
  scadenza date,                            -- «entro il …» / «Scadenza …», se scritta
  saldo numeric(14,2) not null,
  totale_debito numeric(14,2) not null,
  totale_credito numeric(14,2) not null,
  impaginazione text,
  creato_il timestamptz not null default now(),
  unique (documento_id, numero)
);
create table public.f24_modelli_righe (
  modello_id uuid not null references public.f24_modelli(id) on delete cascade,
  riga int not null,
  sezione text not null,
  ente text,
  codice text,
  riferimento text,
  mese int,
  anno int,
  debito numeric(14,2) not null,
  credito numeric(14,2) not null,
  testo text not null,
  primary key (modello_id, riga)
);
create index on public.f24_modelli_righe (codice, anno, mese);
alter table public.f24_modelli enable row level security;
alter table public.f24_modelli_righe enable row level security;
create policy lettura_ammessi on public.f24_modelli for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_modelli_righe for select to authenticated using ((select public.ammesso()));
revoke all on public.f24_modelli, public.f24_modelli_righe from anon;
revoke insert, update, delete, truncate on public.f24_modelli, public.f24_modelli_righe from authenticated;
grant select on public.f24_modelli, public.f24_modelli_righe to authenticated;

-- Decide debito o credito delle righe incerte (segno «?») con i saldi di sezione e il saldo finale.
-- p_righe: [{sezione, importo, segno 'D'|'C'|'?', …}]; p_totali: {"ERARIO": 1632.95, …} saldo di sezione (debiti − crediti).
-- Restituisce {"righe": […]} con segno deciso, oppure {"errore": "…"}.
create function public.f24_modello_quadra(p_righe jsonb, p_totali jsonb, p_saldo numeric) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare
  v_gruppi text[]; g text; v_bersaglio numeric; v_fisso numeric; v_idx int[]; v_amt numeric[]; n int;
  maschera int; trovate int; buona int; s numeric; i int; r jsonb; v_out jsonb := p_righe; v_somma_sez numeric := 0;
begin
  select coalesce(array_agg(k order by k), '{}') into v_gruppi from jsonb_object_keys(p_totali) k;
  select coalesce(sum(v.value::numeric), 0) into v_somma_sez from jsonb_each_text(p_totali) v;
  v_gruppi := v_gruppi || '(senza totale)'::text;
  foreach g in array v_gruppi loop
    v_fisso := 0; v_idx := '{}'; v_amt := '{}';
    for i in 0 .. jsonb_array_length(p_righe) - 1 loop
      r := p_righe -> i;
      if (g = '(senza totale)' and not (p_totali ? (r->>'sezione'))) or g = r->>'sezione' then
        if r->>'segno' = 'D' then v_fisso := v_fisso + (r->>'importo')::numeric + 0;
        elsif r->>'segno' = 'C' then v_fisso := v_fisso - (r->>'importo')::numeric;
        elsif r->>'segno' = 'DC' then v_fisso := v_fisso + (r->>'importo')::numeric - (r->>'importo2')::numeric;
        else v_idx := v_idx || i; v_amt := v_amt || (r->>'importo')::numeric; end if;
      end if;
    end loop;
    v_bersaglio := case when g = '(senza totale)' then p_saldo - v_somma_sez else (p_totali->>g)::numeric end;
    n := cardinality(v_idx);
    if n > 16 then return jsonb_build_object('errore', 'troppe righe senza colonna leggibile nella sezione ' || g); end if;
    trovate := 0; buona := 0;
    for maschera in 0 .. (1 << n) - 1 loop
      s := v_fisso;
      for i in 1 .. n loop
        if (maschera >> (i - 1)) & 1 = 1 then s := s - v_amt[i]; else s := s + v_amt[i]; end if;
      end loop;
      if s = v_bersaglio then trovate := trovate + 1; buona := maschera; exit when trovate > 1; end if;
    end loop;
    if trovate = 0 then
      return jsonb_build_object('errore', 'non quadra: sezione ' || g || ', saldo scritto ' || v_bersaglio);
    elsif trovate > 1 then
      return jsonb_build_object('errore', 'debito o credito non distinguibile nella sezione ' || g);
    end if;
    for i in 1 .. n loop
      v_out := jsonb_set(v_out, array[v_idx[i]::text, 'segno'], to_jsonb(case when (buona >> (i - 1)) & 1 = 1 then 'C' else 'D' end));
    end loop;
  end loop;
  return jsonb_build_object('righe', v_out);
end $$;

-- Legge dal testo conservato tutti i modelli F24 del documento, senza scrivere niente.
-- Restituisce [{numero, codice_fiscale, scadenza, saldo, impaginazione, righe:[…]} | {numero, errore}].
create function public.analizza_f24_modello(p_testo text) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare
  c_amt constant text := '(?<![\d.,])(\d{1,3}(?:\.\d{3})*) ?[, ] ?(\d{2})(?!\d)';
  x text; nl text; v_sez text := null; v_dentro boolean := false; v_cerca_saldo int := 0;
  v_testa text := ''; v_modelli jsonb := '[]'; v_righe jsonb := '[]'; v_totali jsonb := '{}'; v_saldo numeric;
  v_num int := 0; p int; v_id text; v_imp text; m text[]; a text[]; v_n int; v_segno text; v_riga jsonb;
  v_ente text; v_cod text; v_rata text; v_anno int; v_mese int; v_rif text; v_ds text; v_esito jsonb; v_imp1 numeric; v_imp2 numeric;
  v_cf text; v_scad date; v_pag text;
begin
  if p_testo is null then return '[]'; end if;
  for x in select s.riga from regexp_split_to_table(p_testo, E'\n') with ordinality as s(riga, o) order by o loop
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
      v_cf := coalesce(substring(v_ds from 'CODICEFISCALE(\d{11})(?!\d)'), substring(v_ds from 'CODICEFISCALE([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])'));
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

-- Carica i modelli di un documento. Tutto o niente: se un modello del PDF non si legge, il documento resta conservato.
create function public.carica_f24_modello(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t text; v_mod jsonb; md jsonb; r jsonb; v_impronta text; v_id uuid; n int; v_nuovi int := 0; v_gia int := 0; v_miei int := 0;
  v_deb numeric; v_cre numeric; v_tot_d numeric; v_tot_c numeric; v_anno int; v_err text; v_altro uuid;
begin
  select dt.testo into t from public.documenti_testo dt where dt.documento_id = p_documento;
  v_mod := public.analizza_f24_modello(t);
  if jsonb_array_length(v_mod) = 0 then return 'non è un modello F24'; end if;
  select string_agg('modello ' || (e->>'numero') || ': ' || (e->>'errore'), '; ') into v_err from jsonb_array_elements(v_mod) e where e ? 'errore';
  if v_err is not null then
    update public.documenti set motivo = left('Modello F24 non letto: ' || v_err, 400) where id = p_documento;
    return 'non letto: ' || v_err;
  end if;

  for md in select e from jsonb_array_elements(v_mod) e loop
    select md5(coalesce(md->>'codice_fiscale', '') || '|' || (md->>'saldo') || '|' ||
               string_agg(concat_ws('~', q->>'sezione', q->>'ente', q->>'codice', q->>'riferimento', q->>'importo', q->>'importo2', q->>'segno'), '|' order by o))
      into v_impronta from jsonb_array_elements(md->'righe') with ordinality as s(q, o);
    select documento_id into v_altro from public.f24_modelli where impronta = v_impronta;
    if found then
      if v_altro = p_documento then v_miei := v_miei + 1; else v_gia := v_gia + 1; end if;
      continue;
    end if;
    insert into public.f24_modelli(documento_id, numero, impronta, codice_fiscale, scadenza, saldo, totale_debito, totale_credito, impaginazione)
    values (p_documento, (md->>'numero')::int, v_impronta, md->>'codice_fiscale', (md->>'scadenza')::date, (md->>'saldo')::numeric, 0, 0, md->>'impaginazione')
    returning id into v_id;
    n := 0; v_tot_d := 0; v_tot_c := 0;
    for r in select e from jsonb_array_elements(md->'righe') e loop
      n := n + 1;
      v_deb := case r->>'segno' when 'D' then (r->>'importo')::numeric when 'DC' then (r->>'importo')::numeric else 0 end;
      v_cre := case r->>'segno' when 'C' then (r->>'importo')::numeric when 'DC' then (r->>'importo2')::numeric else 0 end;
      insert into public.f24_modelli_righe(modello_id, riga, sezione, ente, codice, riferimento, mese, anno, debito, credito, testo)
      values (v_id, n, r->>'sezione', r->>'ente', r->>'codice', r->>'riferimento', (r->>'mese')::int, (r->>'anno')::int, v_deb, v_cre, r->>'testo');
      v_tot_d := v_tot_d + v_deb; v_tot_c := v_tot_c + v_cre;
    end loop;
    if v_tot_d - v_tot_c <> (md->>'saldo')::numeric then
      raise exception 'non quadra: debiti % - crediti % = %, saldo scritto %', v_tot_d, v_tot_c, v_tot_d - v_tot_c, md->>'saldo';
    end if;
    update public.f24_modelli set totale_debito = v_tot_d, totale_credito = v_tot_c where id = v_id;
    v_nuovi := v_nuovi + 1;
  end loop;

  if v_nuovi = 0 and v_miei > 0 then return 'già letto'; end if;
  if v_nuovi = 0 then
    update public.documenti set tipo = 'f24', esito_lettura = 'scartato', categoria = 'F24 - modelli',
      motivo = 'stesso modello F24 già presente da un altro file' where id = p_documento;
  else
    select coalesce(extract(year from max(scadenza))::int, (select max(x.anno) from public.f24_modelli_righe x join public.f24_modelli y on y.id = x.modello_id where y.documento_id = p_documento))
      into v_anno from public.f24_modelli where documento_id = p_documento;
    update public.documenti set tipo = 'f24', esito_lettura = 'letto', categoria = 'F24 - modelli', anno_riferimento = v_anno, motivo = null where id = p_documento;
  end if;
  -- se il file era già stato messo in Documenti/… (o non era stato spostato) torna da spostare nella cartella giusta
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return case when v_nuovi = 0 then 'stesso modello già presente' else 'letto: ' || v_nuovi || ' modelli' || case when v_gia > 0 then ', ' || v_gia || ' già presenti' else '' end end;
exception when others then
  update public.documenti set motivo = left('Modello F24 non letto: ' || sqlerrm, 400) where id = p_documento;
  return 'non letto: ' || sqlerrm;
end $$;
revoke execute on function public.carica_f24_modello(uuid) from public, anon, authenticated;

-- Giro: legge i modelli tra i documenti conservati. Le copie di sportello restano al loro lettore.
create function public.leggi_f24_modelli(p_limite int default 500) returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.esito_lettura = 'conservato' and doc.tipo in ('da_classificare', 'altro')
             and (doc.motivo is null or doc.motivo not like 'Modello F24 non letto:%')
             and t.testo ~* 'f ?2 ?4'
             and upper(regexp_replace(t.testo, '\s', '', 'g')) ~ 'DELEGAIRREVOCABILE'
             and upper(regexp_replace(t.testo, '\s', '', 'g')) ~ 'SALDOFINALE'
             and not (t.testo ~ 'COPIA PER IL SOGGETTO CHE EFFETTUA IL VERSAMENTO' and t.testo ~ 'Mod\. F24')
           limit p_limite
  loop
    esito := public.carica_f24_modello(d);
    if esito like 'letto:%' then n := n + 1; end if;
  end loop;
  return n;
end $$;
revoke execute on function public.leggi_f24_modelli(int) from public, anon, authenticated;
