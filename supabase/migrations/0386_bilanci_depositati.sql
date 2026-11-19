-- Aggiornato il 19/11/2026: allineato alle funzioni presenti sul database (migrazioni applicate: bilanci_depositati, ..._prima_occorrenza, ..._xbrl, ..._xbrl_durata, ..._xbrl_righe_per_sezione, ..._voci_attiva).
-- 0386: bilanci depositati in Camera di Commercio, letti dal testo dei PDF «BILANCIO ABBREVIATO D'ESERCIZIO» e dei prospetti (19/11/2026, piano del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire (la lettura aggiorna le stesse righe). Nessuna parola di cancellazione.
-- Il testo del bilancio depositato è ordinato: ogni riga è «voce  importo anno  importo anno precedente» (importi in euro interi, «-» = zero, tra parentesi = negativo).
-- Ogni documento dà due anni (quello di chiusura e il precedente). Una lettura vale solo se: totale attivo = totale passivo e la somma dei totali A + B + C + D dell'attivo coincide con il totale attivo,
-- per entrambe le colonne (tolleranza di 3 euro per gli arrotondamenti). Altrimenti si salva solo l'esito, senza righe.
create table if not exists public.bilanci_depositati (
  documento_id uuid primary key references public.documenti(id),
  data_chiusura date, data_precedente date,
  tot_attivo numeric, tot_passivo numeric, tot_attivo_prec numeric, utile numeric, utile_prec numeric,
  n_voci integer, quadra boolean, note text,
  letto_il timestamptz not null default now()
);
create table if not exists public.bilancio_depositato_voci (
  documento_id uuid not null references public.documenti(id),
  sezione text not null check (sezione in ('patrimoniale', 'economico')),
  riga integer not null,
  etichetta text not null,
  importo numeric, importo_prec numeric,
  titolo boolean not null default false,
  attiva boolean not null default true,
  primary key (documento_id, sezione, riga)
);
alter table public.bilanci_depositati enable row level security;
alter table public.bilancio_depositato_voci enable row level security;
do $p$ declare t text; begin
  foreach t in array array['bilanci_depositati', 'bilancio_depositato_voci'] loop
    if not exists (select 1 from pg_policy where polrelid = ('public.' || t)::regclass and polname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $p$;

create or replace function public.bilancio_dep_numero(t text) returns numeric language sql immutable set search_path to '' as
$$ select case when t = '-' then 0 when t like '(%)' then -(replace(btrim(t, '()'), '.', '')::numeric) else replace(t, '.', '')::numeric end $$;


CREATE OR REPLACE FUNCTION public.bilancio_dep_parse(p_testo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
declare ln record; l text; prev text := ''; sez text; riga integer := 0; acc jsonb := '[]'::jsonb; d1 text; d2 text; m text[];
  num text := '(?:\(?\d{1,3}(?:\.\d{3})*\)?|-)';
begin
  for ln in select x.l, x.n from regexp_split_to_table(p_testo, E'\n') with ordinality as x(l, n) order by x.n loop
    l := btrim(regexp_replace(translate(ln.l, E' ', ' '), '\s+', ' ', 'g'));
    if l = '' then continue; end if;
    if l ~ '^\d{2}-\d{2}-\d{4} \d{2}-\d{2}-\d{4}$' or l ~ '^\d{4}-\d{2}-\d{2} \d{4}-\d{2}-\d{2}$' then
      if prev ilike 'stato patrimoniale' then sez := 'patrimoniale'; elsif prev ilike 'conto economico' and sez is not null then sez := 'economico'; end if;
      if d1 is null and sez = 'patrimoniale' then d1 := split_part(l, ' ', 1); d2 := split_part(l, ' ', 2); end if;
      prev := l; continue;
    end if;
    prev := l;
    if sez is null or l ilike 'stato patrimoniale' or l ilike 'conto economico' then continue; end if;
    m := regexp_match(l, '^(.+?) (' || num || ') (' || num || ')$');
    if m is not null and m[1] !~ '^\d' or (m is not null and m[1] ~ '^\d{1,2}\)') then
      riga := riga + 1;
      acc := acc || jsonb_build_object('sezione', sez, 'riga', riga, 'etichetta', m[1], 'importo', public.bilancio_dep_numero(m[2]), 'importo_prec', public.bilancio_dep_numero(m[3]), 'titolo', false);
      if sez = 'economico' and m[1] ilike '%utile (perdita) dell%esercizio%' then exit; end if;
    elsif l ~ '^([A-E]\)|[IVX]+ -|\d{1,2}\)|Attivo$|Passivo$)' then
      riga := riga + 1; acc := acc || jsonb_build_object('sezione', sez, 'riga', riga, 'etichetta', l, 'importo', null, 'importo_prec', null, 'titolo', true);
    end if;
  end loop;
  return jsonb_build_object('voci', acc, 'd1', d1, 'd2', d2);
end $function$;

CREATE OR REPLACE FUNCTION public.bilancio_dep_leggi()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d record; r jsonb; v jsonb; d1 text; d2 text; v_n integer := 0; a numeric; p numeric; a2 numeric; b numeric; c numeric; dd numeric; aa numeric; b2 numeric; c2 numeric; dd2 numeric; aa2 numeric; ut numeric; ut2 numeric; quadra boolean; nota text; v_cd date; v_dp date;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  for d in select dd0.id, tt.testo from public.documenti dd0 join public.documenti_testo tt on tt.documento_id = dd0.id
            where tt.testo ~ '(Stato patrimoniale|Stato Patrimoniale)' and tt.testo ~* 'Totale attivo' and tt.testo ~ '(Registro Imprese|BILANCIO ABBREVIATO|Bilancio di esercizio al)' and tt.testo !~ '^\s*<\?xml' loop
    r := public.bilancio_dep_parse(d.testo); v := r -> 'voci'; d1 := r ->> 'd1'; d2 := r ->> 'd2';
    if d1 is null then continue; end if;
    v_cd := case when d1 ~ '^\d{4}' then d1::date else to_date(d1, 'DD-MM-YYYY') end; v_dp := case when d2 ~ '^\d{4}' then d2::date else to_date(d2, 'DD-MM-YYYY') end;
    with x as (select * from jsonb_to_recordset(v) as q(sezione text, riga integer, etichetta text, importo numeric, importo_prec numeric, titolo boolean) order by q.riga)
    select (array_agg(importo) filter (where etichetta ilike 'Totale attivo'))[1], (select (array_agg(importo) filter (where etichetta ilike 'Totale passivo'))[1] from x),
           (array_agg(importo_prec) filter (where etichetta ilike 'Totale attivo'))[1],
           (array_agg(importo) filter (where etichetta ilike 'Totale immobilizzazioni (B)%'))[1], (array_agg(importo) filter (where etichetta ilike 'Totale attivo circolante (C)%'))[1],
           coalesce((array_agg(importo) filter (where (etichetta ilike 'Totale ratei e risconti%' or etichetta ilike 'D) Ratei e risconti%') and importo is not null))[1], 0),
           coalesce((array_agg(importo) filter (where etichetta ilike 'Totale crediti verso soci%'))[1], 0),
           (array_agg(importo_prec) filter (where etichetta ilike 'Totale immobilizzazioni (B)%'))[1], (array_agg(importo_prec) filter (where etichetta ilike 'Totale attivo circolante (C)%'))[1],
           coalesce((array_agg(importo_prec) filter (where (etichetta ilike 'Totale ratei e risconti%' or etichetta ilike 'D) Ratei e risconti%') and importo is not null))[1], 0),
           coalesce((array_agg(importo_prec) filter (where etichetta ilike 'Totale crediti verso soci%'))[1], 0),
           (array_agg(importo) filter (where sezione = 'economico' and etichetta ilike '%utile (perdita) dell%esercizio%'))[1], (array_agg(importo_prec) filter (where sezione = 'economico' and etichetta ilike '%utile (perdita) dell%esercizio%'))[1]
      into a, p, a2, b, c, dd, aa, b2, c2, dd2, aa2, ut, ut2 from x;
    quadra := a is not null and p is not null and abs(a - p) <= 1 and b is not null and c is not null and abs(coalesce(aa, 0) + b + c + coalesce(dd, 0) - a) <= 3
              and a2 is not null and b2 is not null and c2 is not null and abs(coalesce(aa2, 0) + b2 + c2 + coalesce(dd2, 0) - a2) <= 3;
    nota := case when quadra then 'quadra: attivo = passivo e A + B + C + D = totale attivo (anno e anno precedente)' else 'non quadra: righe non salvate (formato diverso o riga non letta)' end;
    insert into public.bilanci_depositati (documento_id, data_chiusura, data_precedente, tot_attivo, tot_passivo, tot_attivo_prec, utile, utile_prec, n_voci, quadra, note, letto_il)
    values (d.id, v_cd, v_dp, a, p, a2, ut, ut2, jsonb_array_length(v), quadra, nota, now())
    on conflict (documento_id) do update set data_chiusura = excluded.data_chiusura, data_precedente = excluded.data_precedente, tot_attivo = excluded.tot_attivo, tot_passivo = excluded.tot_passivo, tot_attivo_prec = excluded.tot_attivo_prec,
      utile = excluded.utile, utile_prec = excluded.utile_prec, n_voci = excluded.n_voci, quadra = excluded.quadra, note = excluded.note, letto_il = now();
    if quadra then
      insert into public.bilancio_depositato_voci (documento_id, sezione, riga, etichetta, importo, importo_prec, titolo)
      select d.id, x.sezione, x.riga, x.etichetta, x.importo, x.importo_prec, x.titolo from jsonb_to_recordset(v) as x(sezione text, riga integer, etichetta text, importo numeric, importo_prec numeric, titolo boolean)
      on conflict (documento_id, sezione, riga) do update set etichetta = excluded.etichetta, importo = excluded.importo, importo_prec = excluded.importo_prec, titolo = excluded.titolo;
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end $function$;

-- Lettura dei bilanci depositati in formato XBRL (file ufficiale della Camera di Commercio): 2017, 2023, 2025.
-- Contesti: c0 = anno di chiusura, c1 = anno precedente; «_i» = a una data (stato patrimoniale), «_d» = su un periodo (conto economico).
-- Le righe di una lettura precedente non si cancellano: si segnano attiva = false e quelle lette di nuovo tornano attiva = true.
CREATE OR REPLACE FUNCTION public.bilancio_dep_xbrl_leggi()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d record; v_n integer := 0; v_cd date; v_dp date; a numeric; p numeric; a2 numeric; p2 numeric; b numeric; c numeric; r numeric; cs numeric; b2 numeric; c2 numeric; r2 numeric; cs2 numeric; ut numeric; ut2 numeric; v_ok boolean; nota text; acc jsonb;
begin
  if not public.ammesso() and auth.role() <> 'service_role' then raise exception 'accesso non consentito'; end if;
  for d in select dd0.id, tt.testo from public.documenti dd0 join public.documenti_testo tt on tt.documento_id = dd0.id where tt.testo ~ '<itcc-ci:TotaleAttivo contextRef' loop
    v_cd := (regexp_match(d.testo, '<context id="c0_i">.*?<instant>(\d{4}-\d\d-\d\d)</instant>', 's'))[1]::date;
    v_dp := (regexp_match(d.testo, '<context id="c1_i">.*?<instant>(\d{4}-\d\d-\d\d)</instant>', 's'))[1]::date;
    if v_cd is null then continue; end if;
    select coalesce(jsonb_agg(jsonb_build_object('tag', m[1], 'ctx', left(m[2], 2), 'val', m[3]::numeric)), '[]'::jsonb) into acc from regexp_matches(d.testo, '<itcc-ci:(\w+) contextRef="(c[01]_[id])"[^>]*>(-?\d+)</itcc-ci:\1>', 'g') m;
    with t as (select * from jsonb_to_recordset(acc) as q(tag text, ctx text, val numeric))
    select max(val) filter (where tag='TotaleAttivo' and ctx='c0'), max(val) filter (where tag='TotalePassivo' and ctx='c0'), max(val) filter (where tag='TotaleAttivo' and ctx='c1'), max(val) filter (where tag='TotalePassivo' and ctx='c1'),
           max(val) filter (where tag='TotaleImmobilizzazioni' and ctx='c0'), max(val) filter (where tag='TotaleAttivoCircolante' and ctx='c0'), coalesce(max(val) filter (where tag='AttivoRateiRisconti' and ctx='c0'),0), coalesce(max(val) filter (where tag='TotaleCreditiVersoSociVersamentiAncoraDovuti' and ctx='c0'),0),
           max(val) filter (where tag='TotaleImmobilizzazioni' and ctx='c1'), max(val) filter (where tag='TotaleAttivoCircolante' and ctx='c1'), coalesce(max(val) filter (where tag='AttivoRateiRisconti' and ctx='c1'),0), coalesce(max(val) filter (where tag='TotaleCreditiVersoSociVersamentiAncoraDovuti' and ctx='c1'),0),
           max(val) filter (where tag='UtilePerditaEsercizio' and ctx='c0'), max(val) filter (where tag='UtilePerditaEsercizio' and ctx='c1')
      into a, p, a2, p2, b, c, r, cs, b2, c2, r2, cs2, ut, ut2 from t;
    v_ok := a is not null and p is not null and abs(a-p) <= 1 and b is not null and c is not null and abs(b + c + r + cs - a) <= 3 and (a2 is null or (p2 is not null and abs(a2-p2) <= 1 and b2 is not null and c2 is not null and abs(b2 + c2 + r2 + cs2 - a2) <= 3));
    nota := case when v_ok then 'letto dal file XBRL: attivo = passivo e B + C + D = totale attivo' else 'XBRL non quadra: righe non salvate' end || case when ut is null then '; utile non presente nel testo letto' else '' end;
    insert into public.bilanci_depositati (documento_id, data_chiusura, data_precedente, tot_attivo, tot_passivo, tot_attivo_prec, utile, utile_prec, n_voci, quadra, note, letto_il)
    values (d.id, v_cd, v_dp, a, p, a2, ut, ut2, jsonb_array_length(acc), v_ok, nota, now())
    on conflict (documento_id) do update set data_chiusura = excluded.data_chiusura, data_precedente = excluded.data_precedente, tot_attivo = excluded.tot_attivo, tot_passivo = excluded.tot_passivo, tot_attivo_prec = excluded.tot_attivo_prec, utile = excluded.utile, utile_prec = excluded.utile_prec, n_voci = excluded.n_voci, quadra = excluded.quadra, note = excluded.note, letto_il = now();
    if v_ok then
      update public.bilancio_depositato_voci set attiva = false where documento_id = d.id;
      insert into public.bilancio_depositato_voci (documento_id, sezione, riga, etichetta, importo, importo_prec, titolo)
      select d.id, case when g.tag ~ '^(CostiProduzione|ValoreProduzione|ProventiOneri|RettificheValore|Imposte|Differenza|Risultato|UtilePerdita|TotaleCostiProduzione|TotaleValoreProduzione|TotaleProventiOneri|TotaleRettifiche)' then 'economico' else 'patrimoniale' end,
             row_number() over (partition by (g.tag ~ '^(CostiProduzione|ValoreProduzione|ProventiOneri|RettificheValore|Imposte|Differenza|Risultato|UtilePerdita|TotaleCostiProduzione|TotaleValoreProduzione|TotaleProventiOneri|TotaleRettifiche)') order by g.tag)::integer, initcap(trim(regexp_replace(g.tag, '([a-z])([A-Z])', '\1 \2', 'g'))), g.v0, g.v1, false
      from (select tag, max(val) filter (where ctx='c0') v0, max(val) filter (where ctx='c1') v1 from jsonb_to_recordset(acc) as q(tag text, ctx text, val numeric)
             where tag ~ '^(Totale(Attivo|Passivo|Immobil|Crediti|Rimanenze|Debiti|Disponib|PatrimonioNetto|FondiRischi|AttivitaFin|CostiProduzione|ValoreProduzione|ProventiOneri|Rettifiche)|Patrimonio|Credit|Debit|TrattamentoFine|AttivoRatei|PassivoRatei|Differenza|Risultato|UtilePerdita|ImposteRedditoEsercizioCorrentiDifferiteAnticipateTotale)' group by tag) g
      where coalesce(g.v0, 0) <> 0 or coalesce(g.v1, 0) <> 0 or g.tag ~ '^Totale'
      on conflict (documento_id, sezione, riga) do update set etichetta = excluded.etichetta, importo = excluded.importo, importo_prec = excluded.importo_prec, attiva = true;
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end $function$;

create or replace view public.bilanci_depositati_elenco with (security_invoker = true) as
select b.*, (select x.drive_id from public.documenti_posizioni x where x.documento_id = b.documento_id order by x.id limit 1) as drive_id
  from public.bilanci_depositati b;
