-- 0318: LETTORE degli F24 «di terzi» in forma di elenco: stampe dei versamenti dal Cassetto fiscale dell'Agenzia delle Entrate
-- (2009-2015, «VERSAMENTI effettuati con modello F24») e elenchi F24 dell'INPS (Cassetto previdenziale: dettaglio per anno,
-- elenco per codice tributo, riepilogo annuo). 18/11/2026. Categoria «F24».
-- Legge il TESTO dei documenti (documenti_testo), MAI il nome del file. Una riga per documento nelle tabelle di riepilogo,
-- una riga per versamento nelle tabelle di dettaglio. Campo non trovato = NULL. Per ogni documento chiama public.imposta_sottotipo.
-- Controllo di quadratura sulle stampe del Cassetto fiscale: somma dei versamenti = riga TOTALI della stessa stampa.
-- Rieseguibile. Nessuna parola di cancellazione. lv_data e lv_importo vengono dalla migrazione 0289.

-- ---------- 1. Cassetto fiscale: versamenti F24 ----------
-- (le righe che hanno la stessa data di versamento riportano la data solo sulla prima: le altre la ereditano, vedi v_ultima)
create or replace function public.cassetto_f24_leggi(p_testo text) returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  s text := regexp_replace(coalesce(p_testo, ''), '\s+', ' ', 'g');
  amt constant text := '(\d{1,3}(?:\.\d{3})*,\d{2}|\d+,\d{2})';
  blocchi jsonb := '[]'::jsonb; blocco text; n int := 0; v_sez text; regione text; riga text; m text[]; righe jsonb;
  td numeric; tc numeric; tv numeric; mt text[]; v_ultima date;
begin
  if s !~ 'VERSAMENTI effettuati con modello F24' then return null; end if;
  for blocco in select trim(x) from regexp_split_to_table(s, ' ?(?=Data: \d{2}/\d{2}/\d{4} - Ore:)') x where trim(x) like 'Data: %' loop
    n := n + 1; righe := '[]'::jsonb;
    v_sez := substring(blocco from 'Sezione ([A-Z]+)');
    regione := substring(blocco from 'VERSATO COMPENSATO (.*)$');
    td := null; tc := null; tv := null;
    mt := regexp_match(coalesce(regione, ''), ' TOTALI ' || amt || ' ' || amt);
    if mt is not null then td := public.lv_importo(mt[1]); tc := public.lv_importo(mt[2]); end if;
    tv := public.lv_importo(substring(blocco from 'Versamento TOTALE ' || amt));
    if regione is not null then
      regione := regexp_replace(regione, ' TOTALI .*$', '');
      for riga in select trim(x) from regexp_split_to_table(regexp_replace(regione, '(\d{1,3}(?:\.\d{3})*,\d{2}|\d+,\d{2}) (\d{1,3}(?:\.\d{3})*,\d{2}|\d+,\d{2})', '\1 \2~', 'g'), '~') x where trim(x) <> '' loop
        m := regexp_match(riga, '^(?:(\d{1,2}/\d{1,2}/\d{4}) )?(.+) ' || amt || ' ' || amt || '$');
        if m is null then continue; end if;
        if m[1] is not null then v_ultima := public.lv_data(m[1]); end if;
        righe := righe || jsonb_build_object('data', v_ultima,
          'codice', case when v_sez = 'INPS' then split_part(m[2], ' ', 2) else split_part(m[2], ' ', 1) end,
          'dettaglio', m[2], 'debito', public.lv_importo(m[3]), 'credito', public.lv_importo(m[4]));
      end loop;
    end if;
    blocchi := blocchi || jsonb_build_object('blocco', n,
      'data_stampa', public.lv_data(substring(blocco from '^Data: (\d{2}/\d{2}/\d{4})')),
      'anno_acquisizione', substring(blocco from 'Versamenti acquisiti nel (\d{4})')::int,
      'richiesta', substring(blocco from 'Richiesti i versamenti per ([A-Z ]+?) _'),
      'sezione', v_sez, 'totale_debito', td, 'totale_credito', tc, 'totale_versato', tv, 'righe', righe);
  end loop;
  return jsonb_build_object('blocchi', blocchi);
end $$;

create table if not exists public.cassetto_versamenti_blocchi (
  documento_id uuid not null,
  blocco integer not null,
  data_stampa date,
  anno_acquisizione integer,
  richiesta text,
  sezione text,
  n_righe integer,
  totale_debito numeric,
  totale_credito numeric,
  totale_versato numeric,
  somma_debito numeric,
  somma_credito numeric,
  quadra boolean,
  letto_il timestamptz default now(),
  primary key (documento_id, blocco)
);
comment on table public.cassetto_versamenti_blocchi is 'Stampe dei versamenti F24 dal Cassetto fiscale (documenti dell''Agenzia delle Entrate), una riga per blocco di stampa. quadra = somma dei versamenti letti uguale alla riga TOTALI della stampa. Scritta da leggi_f24_cassetto_inps().';
create table if not exists public.cassetto_versamenti_righe (
  documento_id uuid not null,
  blocco integer not null,
  riga integer not null,
  sezione text,
  data_versamento date,
  codice text,
  dettaglio text,
  debito numeric,
  credito numeric,
  primary key (documento_id, blocco, riga)
);
comment on table public.cassetto_versamenti_righe is 'Un versamento F24 per riga, dalle stampe del Cassetto fiscale. codice = codice tributo (ERARIO) o causale (INPS: DM10, RC01...). debito = importo versato, credito = importo compensato.';

-- ---------- 2. INPS: elenchi F24 del Cassetto previdenziale ----------
create or replace function public.inps_f24_leggi(p_testo text) returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  s text := regexp_replace(coalesce(p_testo, ''), '\s+', ' ', 'g');
  amt constant text := '(\d{1,3}(?:\.\d{3})*,\d{2})';
  v_sot text; v_anno int; v_imp numeric; righe jsonb := '[]'::jsonb; ann jsonb := '[]'::jsonb; m text[];
begin
  if s ~ '^F24 \| Dati INPS \| \d{4} F24 - dettaglio' then
    v_sot := 'INPS: dettaglio F24 per anno';
    v_anno := substring(s from '^F24 \| Dati INPS \| (\d{4})')::int;
    v_imp := public.lv_importo(substring(s from 'riepilogo annuo: ' || amt));
  elsif s ~ '^INPS-CPC Lista F24 Codice Tributo' then
    v_sot := 'INPS: elenco F24 per codice tributo';
  elsif s ~ '^F24 \| Riepilogo F24' or s ~ '^INPS-CPC Lista F24 Anno' then
    v_sot := 'INPS: riepilogo annuo F24';
  else
    return null;
  end if;
  if v_sot <> 'INPS: riepilogo annuo F24' then
    for m in select x from regexp_matches(s, '(\w{3,5}) (\d{4}/\d{2})(?: (\d{4}/\d{2}))? (\d{2}/\d{2}/\d{4}) (\d{2}/\d{2}/\d{4}) (\d{1,3}(?:\.\d{3})*,\d{2}|0) (\d{1,3}(?:\.\d{3})*,\d{2}|0)', 'g') x loop
      righe := righe || jsonb_build_object('codice', m[1], 'rif_dal', m[2], 'rif_al', m[3],
        'data_bonifico', public.lv_data(m[4]), 'data_versamento', public.lv_data(m[5]),
        'pagamento', case when m[6] = '0' then 0 else public.lv_importo(m[6]) end,
        'compensazione', case when m[7] = '0' then 0 else public.lv_importo(m[7]) end);
    end loop;
  else
    for m in select x from regexp_matches(s, '((?:19|20)\d{2}) (\d{10}) ' || amt || ' ([A-Za-z]+(?: [A-Za-z]+)?)', 'g') x loop
      ann := ann || jsonb_build_object('anno', m[1]::int, 'matricola', m[2], 'importo', public.lv_importo(m[3]), 'gestione', m[4]);
    end loop;
  end if;
  return jsonb_build_object('sottotipo', v_sot, 'anno', v_anno, 'importo_riepilogo', v_imp, 'righe', righe, 'annuale', ann);
end $$;

create table if not exists public.inps_f24_documenti (
  documento_id uuid primary key,
  sottotipo text,
  anno_dettaglio integer,
  importo_riepilogo numeric,
  n_righe integer,
  somma_pagamenti numeric,
  somma_compensazioni numeric,
  completo boolean,
  letto_il timestamptz default now()
);
comment on table public.inps_f24_documenti is 'Elenchi F24 dell''INPS (Cassetto previdenziale) letti dal CONTENUTO. importo_riepilogo = importo pagato indicato nel riepilogo annuo; somma_pagamenti puo essere diversa perche il dettaglio contiene anche pagamenti di anni diversi. Scritta da leggi_f24_cassetto_inps().';
create table if not exists public.inps_f24_righe (
  documento_id uuid not null,
  riga integer not null,
  codice text,
  rif_dal text,
  rif_al text,
  data_bonifico date,
  data_versamento date,
  importo_pagamento numeric,
  importo_compensazione numeric,
  primary key (documento_id, riga)
);
comment on table public.inps_f24_righe is 'Un versamento o una compensazione INPS per riga (codice DM10, DMRA, RC01...), dal dettaglio per anno e dagli elenchi per codice tributo del Cassetto previdenziale. Le stesse righe possono comparire in piu documenti (viste per anno diverse): contare con attenzione.';
create table if not exists public.inps_f24_riepilogo_annuo (
  documento_id uuid not null,
  anno integer not null,
  matricola text,
  importo_pagato numeric,
  gestione text,
  primary key (documento_id, anno)
);
comment on table public.inps_f24_riepilogo_annuo is 'Riepilogo annuo dei versamenti F24 registrati dall''INPS (importo pagato per anno), dal portale.';

do $$ declare t text; begin
  foreach t in array array['cassetto_versamenti_blocchi','cassetto_versamenti_righe','inps_f24_documenti','inps_f24_righe','inps_f24_riepilogo_annuo'] loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policies where tablename = t and policyname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    end if;
  end loop;
end $$;

-- ---------- 3. lettore ----------
create or replace function public.leggi_f24_cassetto_inps()
returns table(documenti integer, cassetto_blocchi integer, cassetto_quadrano integer, inps_documenti integer, inps_righe integer, residui integer)
language plpgsql set search_path = '' as $$
declare r record; j jsonb; b jsonb; e jsonb; k int; sd numeric; sc numeric; ok boolean;
  n_doc int := 0; n_bl int := 0; n_q int := 0; n_inps int := 0; n_ri int := 0; n_res int := 0; nr int; tot_p numeric; tot_c numeric;
begin
  for r in
    select d.id, tt.testo from public.documenti d join public.documenti_testo tt on tt.documento_id = d.id
     where d.categoria = 'F24' and (d.sottotipo is null or d.motivo ilike '%tipo da riconoscere%')
  loop
    -- a) Cassetto fiscale
    j := public.cassetto_f24_leggi(r.testo);
    if j is not null and jsonb_array_length(j->'blocchi') > 0 then
      n_doc := n_doc + 1;
      for b in select x from jsonb_array_elements(j->'blocchi') x loop
        select coalesce(sum((e2->>'debito')::numeric), 0), coalesce(sum((e2->>'credito')::numeric), 0), count(*)
          into sd, sc, nr from jsonb_array_elements(b->'righe') e2;
        ok := (b->>'totale_debito') is not null and nr > 0 and abs(sd - (b->>'totale_debito')::numeric) < 0.005 and abs(sc - coalesce((b->>'totale_credito')::numeric, 0)) < 0.005;
        n_bl := n_bl + 1; if ok then n_q := n_q + 1; end if;
        insert into public.cassetto_versamenti_blocchi (documento_id, blocco, data_stampa, anno_acquisizione, richiesta, sezione, n_righe, totale_debito, totale_credito, totale_versato, somma_debito, somma_credito, quadra)
        values (r.id, (b->>'blocco')::int, (b->>'data_stampa')::date, (b->>'anno_acquisizione')::int, b->>'richiesta', b->>'sezione', nr,
                (b->>'totale_debito')::numeric, (b->>'totale_credito')::numeric, (b->>'totale_versato')::numeric, sd, sc, ok)
        on conflict (documento_id, blocco) do update set data_stampa = excluded.data_stampa, anno_acquisizione = excluded.anno_acquisizione, richiesta = excluded.richiesta,
          sezione = excluded.sezione, n_righe = excluded.n_righe, totale_debito = excluded.totale_debito, totale_credito = excluded.totale_credito,
          totale_versato = excluded.totale_versato, somma_debito = excluded.somma_debito, somma_credito = excluded.somma_credito, quadra = excluded.quadra, letto_il = now();
        k := 0;
        for e in select x from jsonb_array_elements(b->'righe') x loop
          k := k + 1;
          insert into public.cassetto_versamenti_righe (documento_id, blocco, riga, sezione, data_versamento, codice, dettaglio, debito, credito)
          values (r.id, (b->>'blocco')::int, k, b->>'sezione', (e->>'data')::date, e->>'codice', e->>'dettaglio', (e->>'debito')::numeric, (e->>'credito')::numeric)
          on conflict (documento_id, blocco, riga) do update set sezione = excluded.sezione, data_versamento = excluded.data_versamento, codice = excluded.codice,
            dettaglio = excluded.dettaglio, debito = excluded.debito, credito = excluded.credito;
        end loop;
      end loop;
      perform public.imposta_sottotipo(r.id, 'Cassetto fiscale: versamenti F24 (' || (j->'blocchi'->0->>'richiesta') || ')');
      continue;
    end if;
    -- b) INPS
    j := public.inps_f24_leggi(r.testo);
    if j is not null then
      n_inps := n_inps + 1;
      select coalesce(sum((e2->>'pagamento')::numeric), 0), coalesce(sum((e2->>'compensazione')::numeric), 0), count(*)
        into tot_p, tot_c, nr from jsonb_array_elements(j->'righe') e2;
      insert into public.inps_f24_documenti (documento_id, sottotipo, anno_dettaglio, importo_riepilogo, n_righe, somma_pagamenti, somma_compensazioni, completo)
      values (r.id, j->>'sottotipo', (j->>'anno')::int, (j->>'importo_riepilogo')::numeric,
              case when nr > 0 then nr else jsonb_array_length(j->'annuale') end, tot_p, tot_c,
              (nr > 0 or jsonb_array_length(j->'annuale') > 0))
      on conflict (documento_id) do update set sottotipo = excluded.sottotipo, anno_dettaglio = excluded.anno_dettaglio, importo_riepilogo = excluded.importo_riepilogo,
        n_righe = excluded.n_righe, somma_pagamenti = excluded.somma_pagamenti, somma_compensazioni = excluded.somma_compensazioni, completo = excluded.completo, letto_il = now();
      k := 0;
      for e in select x from jsonb_array_elements(j->'righe') x loop
        k := k + 1; n_ri := n_ri + 1;
        insert into public.inps_f24_righe (documento_id, riga, codice, rif_dal, rif_al, data_bonifico, data_versamento, importo_pagamento, importo_compensazione)
        values (r.id, k, e->>'codice', e->>'rif_dal', e->>'rif_al', (e->>'data_bonifico')::date, (e->>'data_versamento')::date, (e->>'pagamento')::numeric, (e->>'compensazione')::numeric)
        on conflict (documento_id, riga) do update set codice = excluded.codice, rif_dal = excluded.rif_dal, rif_al = excluded.rif_al, data_bonifico = excluded.data_bonifico,
          data_versamento = excluded.data_versamento, importo_pagamento = excluded.importo_pagamento, importo_compensazione = excluded.importo_compensazione;
      end loop;
      for e in select x from jsonb_array_elements(j->'annuale') x loop
        insert into public.inps_f24_riepilogo_annuo (documento_id, anno, matricola, importo_pagato, gestione)
        values (r.id, (e->>'anno')::int, e->>'matricola', (e->>'importo')::numeric, e->>'gestione')
        on conflict (documento_id, anno) do update set matricola = excluded.matricola, importo_pagato = excluded.importo_pagato, gestione = excluded.gestione;
      end loop;
      perform public.imposta_sottotipo(r.id, j->>'sottotipo');
      continue;
    end if;
    n_res := n_res + 1;
  end loop;
  return query select n_doc, n_bl, n_q, n_inps, n_ri, n_res;
end $$;
