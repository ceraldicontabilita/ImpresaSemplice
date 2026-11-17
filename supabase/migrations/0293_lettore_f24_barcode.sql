-- 0293: LETTORE dei modelli F24 con codice a barre «B…» (categoria «F24»). 17/11/2026.
-- Sono modelli F24 compilati (stampe del commercialista), NON quietanze: il testo e solo la riga del codice a barre e le righe tributo.
-- Legge il TESTO dei documenti (documenti_testo), MAI il nome del file. Una riga per documento in «f24_barcode_letti»,
-- le righe tributo in «f24_barcode_righe» (gia usata per i candidati dei 770: qui si completano le sezioni INPS e INAIL e i documenti mai letti).
-- Controllo di quadratura: saldo scritto nel codice a barre = somma debiti - somma crediti delle righe lette.
-- Campo non trovato = NULL. Per ogni documento chiama public.imposta_sottotipo. Rieseguibile. Nessuna parola di cancellazione.
-- Le funzioni lv_importo e lv_data vengono dalla migrazione 0289.

create or replace function public.f24_barcode_leggi(p_testo text) returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  s text := regexp_replace(coalesce(p_testo, ''), '\s+', ' ', 'g');
  amt constant text := '(\d{1,3}(?:\.\d{3})*,\d{2}|\d+,\d{2})';
  h text[]; v_data date; v_prog text; v_saldo numeric; v_abi text; v_cab text;
  corpo text; tok text; m text[]; righe jsonb := '[]'::jsonb; non_lette jsonb := '[]'::jsonb;
  v_sez text; v_cod text; v_ente text; v_rata text; v_anno int; v_mese int; v_per text; v_deb numeric; v_cre numeric;
begin
  h := regexp_match(s, '^B(\d{5})(\d{5})(\d{6}) (\d+) (\d{1,3}(?:\.\d{3})*,\d{2}|\d+,\d{2}) ');
  if h is null then return null; end if;
  v_abi := h[1]; v_cab := h[2]; v_prog := h[4]; v_saldo := public.lv_importo(h[5]);
  begin v_data := make_date(2000 + substr(h[3], 5, 2)::int, substr(h[3], 3, 2)::int, substr(h[3], 1, 2)::int); exception when others then v_data := null; end;
  corpo := substring(s from ' (?:ERARIO|INPS|REGIONI|IMU/TRIB\.LOCALI|INAIL) .*$');
  if corpo is null then return jsonb_build_object('data_versamento', v_data, 'progressivo', v_prog, 'saldo', v_saldo, 'abi', v_abi, 'cab', v_cab, 'righe', righe, 'non_lette', non_lette); end if;
  for tok in select trim(x) from regexp_split_to_table(corpo, ' (?=(?:ERARIO|INPS|REGIONI|IMU/TRIB\.LOCALI|INAIL) )') x where trim(x) <> '' loop
    v_sez := null; v_cod := null; v_ente := null; v_rata := null; v_anno := null; v_mese := null; v_per := null; v_deb := null; v_cre := null;
    if tok ~ '^ERARIO ' then
      m := regexp_match(tok, '^ERARIO (\d{4}) (?:(\d{4}) )?(\d{4}) ' || amt || ' ' || amt || '$');
      if m is not null then v_sez := 'ERARIO'; v_cod := m[1]; v_rata := m[2]; v_anno := m[3]::int; v_deb := public.lv_importo(m[4]); v_cre := public.lv_importo(m[5]); end if;
    elsif tok ~ '^REGIONI ' then
      m := regexp_match(tok, '^REGIONI (\d{2}) (\d{4}) (?:(\d{4}) )?(\d{4}) ' || amt || ' ' || amt || '$');
      if m is not null then v_sez := 'REGIONI'; v_ente := m[1]; v_cod := m[2]; v_rata := m[3]; v_anno := m[4]::int; v_deb := public.lv_importo(m[5]); v_cre := public.lv_importo(m[6]); end if;
    elsif tok ~ '^IMU/TRIB\.LOCALI ' then
      m := regexp_match(tok, '^IMU/TRIB\.LOCALI (\w{2,4}) (\w{4}) (?:[X-] \| [X-] \| [X-] \| [X-] \| \d+ \| \d+[.,]\d{2} )?(?:(\d{4}) )?(\d{4}) ' || amt || ' ' || amt || '$');
      if m is not null then v_sez := 'TRIB.LOCALI'; v_ente := m[1]; v_cod := m[2]; v_rata := m[3]; v_anno := m[4]::int; v_deb := public.lv_importo(m[5]); v_cre := public.lv_importo(m[6]); end if;
    elsif tok ~ '^INPS ' then
      m := regexp_match(tok, '^INPS (\d{4}) (\w{2,5}) (\S+) (\d{2})/(\d{4})(?: \d{2}/\d{4})? ' || amt || ' ' || amt || '$');
      if m is not null then v_sez := 'INPS'; v_ente := m[1]; v_cod := m[2]; v_mese := m[4]::int; v_anno := m[5]::int; v_per := m[3]; v_deb := public.lv_importo(m[6]); v_cre := public.lv_importo(m[7]); end if;
    elsif tok ~ '^INAIL ' then
      m := regexp_match(tok, '^INAIL (\d{5}) (\d{6}) - (\w) (\d+) / (\d{2}) ' || amt || ' ' || amt || '$');
      if m is not null then v_sez := 'INAIL'; v_ente := m[1]; v_cod := 'INAIL'; v_per := m[2]; v_deb := public.lv_importo(m[6]); v_cre := public.lv_importo(m[7]); end if;
    end if;
    if v_sez is null or v_deb is null or v_cre is null then
      non_lette := non_lette || to_jsonb(left(tok, 80));
      continue;
    end if;
    if v_rata ~ '^00(0[1-9]|1[0-2])$' then v_mese := substr(v_rata, 3)::int; end if;
    righe := righe || jsonb_build_object('sezione', v_sez, 'codice', v_cod, 'ente', v_ente, 'mese', v_mese, 'anno', v_anno, 'rata', v_rata, 'periodo', v_per, 'debito', v_deb, 'credito', v_cre);
  end loop;
  return jsonb_build_object('data_versamento', v_data, 'progressivo', v_prog, 'saldo', v_saldo, 'abi', v_abi, 'cab', v_cab, 'righe', righe, 'non_lette', non_lette);
end $$;

create table if not exists public.f24_barcode_letti (
  documento_id uuid primary key,
  data_versamento date,
  progressivo text,
  saldo numeric,
  abi text,
  cab text,
  n_righe integer,
  n_non_lette integer,
  totale_debito numeric,
  totale_credito numeric,
  quadra boolean,
  letto_il timestamptz default now()
);
comment on table public.f24_barcode_letti is 'Modelli F24 con codice a barre B… (compilati, NON quietanze) letti dal CONTENUTO dei PDF. Una riga per documento. Scritta da leggi_f24_barcode(). quadra = saldo del codice a barre uguale a debiti meno crediti delle righe lette e nessuna riga non letta.';
alter table public.f24_barcode_letti enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'f24_barcode_letti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.f24_barcode_letti for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.leggi_f24_barcode()
returns table(letti integer, riconosciuti integer, quadrano integer, righe_nuove integer, non_riconosciuti integer)
language plpgsql set search_path = '' as $$
declare r record; j jsonb; n_letti int := 0; n_ric int := 0; n_quad int := 0; n_new int := 0; n_res int := 0;
  td numeric; tc numeric; ok boolean; nr int;
  lettura constant text := 'letto dal testo del modello F24 con codice a barre B…: candidato, non quietanza (lettore completo 0293)';
begin
  for r in
    select d.id, tt.testo from public.documenti d join public.documenti_testo tt on tt.documento_id = d.id
     where d.categoria = 'F24' and tt.testo ~ '^\s*B\d{16,18} ' and (d.sottotipo is null or d.motivo ilike '%tipo da riconoscere%')
  loop
    n_letti := n_letti + 1;
    j := public.f24_barcode_leggi(r.testo);
    if j is null then n_res := n_res + 1; continue; end if;
    n_ric := n_ric + 1;
    select coalesce(sum((e->>'debito')::numeric), 0), coalesce(sum((e->>'credito')::numeric), 0), count(*)
      into td, tc, nr from jsonb_array_elements(j->'righe') e;
    ok := (j->>'saldo') is not null and nr > 0 and jsonb_array_length(j->'non_lette') = 0 and abs((j->>'saldo')::numeric - (td - tc)) < 0.005;
    if ok then n_quad := n_quad + 1; end if;
    insert into public.f24_barcode_letti (documento_id, data_versamento, progressivo, saldo, abi, cab, n_righe, n_non_lette, totale_debito, totale_credito, quadra)
    values (r.id, (j->>'data_versamento')::date, j->>'progressivo', (j->>'saldo')::numeric, j->>'abi', j->>'cab', nr, jsonb_array_length(j->'non_lette'), td, tc, ok)
    on conflict (documento_id) do update set data_versamento = excluded.data_versamento, progressivo = excluded.progressivo, saldo = excluded.saldo,
      abi = excluded.abi, cab = excluded.cab, n_righe = excluded.n_righe, n_non_lette = excluded.n_non_lette, totale_debito = excluded.totale_debito,
      totale_credito = excluded.totale_credito, quadra = excluded.quadra, letto_il = now();
    -- righe tributo: i documenti gia letti in passato tengono le loro righe; si aggiungono le sezioni mancanti (INPS e INAIL sempre)
    insert into public.f24_barcode_righe (documento_id, riga, data_versamento, sezione, codice, mese, anno, debito, credito, lettura)
    select r.id,
           (case t.sez when 'ERARIO' then 0 when 'REGIONI' then 100 when 'TRIB.LOCALI' then 200 when 'INPS' then 300 else 400 end)
             + row_number() over (partition by t.sez order by t.n),
           (j->>'data_versamento')::date, t.sez, t.e->>'codice', (t.e->>'mese')::int, (t.e->>'anno')::int,
           (t.e->>'debito')::numeric, (t.e->>'credito')::numeric, lettura
      from (select e, n, e->>'sezione' sez from jsonb_array_elements(j->'righe') with ordinality as q(e, n)) t
     where t.sez in ('INPS', 'INAIL')
        or not exists (select 1 from public.f24_barcode_righe b where b.documento_id = r.id and b.sezione = t.sez)
    on conflict (documento_id, riga) do nothing;
    get diagnostics nr = row_count; n_new := n_new + nr;
    perform public.imposta_sottotipo(r.id, 'modello F24 con codice a barre (B…)');
  end loop;
  return query select n_letti, n_ric, n_quad, n_new, n_res;
end $$;
