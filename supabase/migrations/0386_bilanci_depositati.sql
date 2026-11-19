-- ATTENZIONE (lavoro in corso): questo file è una versione precedente delle funzioni nel database.
-- Nel database le funzioni bilancio_dep_parse e bilancio_dep_leggi sono già state corrette; va riallineato prima dell unione in main.
-- Manca anche bilancio_dep_xbrl_leggi (lettura bilanci 2017 e 2025 in XBRL), non confermata sul database.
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

create or replace function public.bilancio_dep_parse(p_testo text) returns jsonb language plpgsql immutable set search_path to '' as $f$
declare ln record; l text; prev text := ''; sez text; riga integer := 0; acc jsonb := '[]'::jsonb; d1 text; d2 text; m text[]; fine boolean := false;
  num text := '(?:\(?\d{1,3}(?:\.\d{3})*\)?|-)';
begin
  for ln in select x.l from regexp_split_to_table(p_testo, E'\n') with ordinality as x(l, n) order by x.n loop
    l := btrim(regexp_replace(ln.l, '\s+', ' ', 'g'));
    if l = '' then continue; end if;
    if l ~ '^\d{2}-\d{2}-\d{4} \d{2}-\d{2}-\d{4}$' or l ~ '^\d{4}-\d{2}-\d{2} \d{4}-\d{2}-\d{2}$' then
      if prev ilike 'stato patrimoniale' then sez := 'patrimoniale'; elsif prev ilike 'conto economico' and sez is not null then sez := 'economico'; end if;
      if d1 is null and sez = 'patrimoniale' then d1 := split_part(l, ' ', 1); d2 := split_part(l, ' ', 2); end if;
      prev := l; continue;
    end if;
    prev := l;
    if sez is null or l ilike 'stato patrimoniale' or l ilike 'conto economico' then continue; end if;
    m := regexp_match(l, '^(.+?) (' || num || ') (' || num || ')$');
    if m is not null and m[1] !~ '^\d' then
      riga := riga + 1;
      acc := acc || jsonb_build_object('sezione', sez, 'riga', riga, 'etichetta', m[1], 'importo', public.bilancio_dep_numero(m[2]), 'importo_prec', public.bilancio_dep_numero(m[3]), 'titolo', false);
      if sez = 'economico' and m[1] ilike 'Utile (perdita) dell%esercizio' then exit; end if;
    elsif l ~ '^([A-E]\)|[IVX]+ -|\d{1,2}\)|Attivo$|Passivo$)' then
      riga := riga + 1; acc := acc || jsonb_build_object('sezione', sez, 'riga', riga, 'etichetta', l, 'importo', null, 'importo_prec', null, 'titolo', true);
    end if;
  end loop;
  return jsonb_build_object('voci', acc, 'd1', d1, 'd2', d2);
end $f$;

create or replace function public.bilancio_dep_leggi() returns integer language plpgsql security definer set search_path to '' as $f$
declare d record; r jsonb; v jsonb; d1 text; d2 text; v_n integer := 0; a numeric; p numeric; a2 numeric; p2 numeric; b numeric; c numeric; dd numeric; aa numeric; b2 numeric; c2 numeric; dd2 numeric; aa2 numeric; ut numeric; ut2 numeric; quadra boolean; nota text; v_cd date; v_dp date;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  for d in select dd0.id, tt.testo from public.documenti dd0 join public.documenti_testo tt on tt.documento_id = dd0.id
            where tt.testo ~ '(Stato patrimoniale|Stato Patrimoniale)' and tt.testo ~* 'Totale attivo' and tt.testo ~ '(Registro Imprese|BILANCIO ABBREVIATO|Bilancio di esercizio al)' and tt.testo !~ '^\s*<\?xml' loop
    r := public.bilancio_dep_parse(d.testo); v := r -> 'voci'; d1 := r ->> 'd1'; d2 := r ->> 'd2';
    if d1 is null then continue; end if;
    v_cd := case when d1 ~ '^\d{4}' then d1::date else to_date(d1, 'DD-MM-YYYY') end; v_dp := case when d2 ~ '^\d{4}' then d2::date else to_date(d2, 'DD-MM-YYYY') end;
    select max(x.importo) filter (where x.etichetta ilike 'Totale attivo'), max(x.importo) filter (where x.etichetta ilike 'Totale passivo'),
           max(x.importo_prec) filter (where x.etichetta ilike 'Totale attivo'), max(x.importo_prec) filter (where x.etichetta ilike 'Totale passivo'),
           max(x.importo) filter (where x.etichetta ilike 'Totale immobilizzazioni (B)%'), max(x.importo) filter (where x.etichetta ilike 'Totale attivo circolante (C)%'),
           coalesce(max(x.importo) filter (where x.etichetta ilike 'Totale ratei e risconti%'), max(x.importo) filter (where x.etichetta ilike 'D) Ratei e risconti%')),
           coalesce(max(x.importo) filter (where x.etichetta ilike 'Totale crediti verso soci%'), 0),
           max(x.importo_prec) filter (where x.etichetta ilike 'Totale immobilizzazioni (B)%'), max(x.importo_prec) filter (where x.etichetta ilike 'Totale attivo circolante (C)%'),
           coalesce(max(x.importo_prec) filter (where x.etichetta ilike 'Totale ratei e risconti%'), max(x.importo_prec) filter (where x.etichetta ilike 'D) Ratei e risconti%')),
           coalesce(max(x.importo_prec) filter (where x.etichetta ilike 'Totale crediti verso soci%'), 0),
           max(x.importo) filter (where x.sezione = 'economico' and x.etichetta ilike 'Utile (perdita) dell%esercizio'), max(x.importo_prec) filter (where x.sezione = 'economico' and x.etichetta ilike 'Utile (perdita) dell%esercizio')
      into a, p, a2, p2, b, c, dd, aa, b2, c2, dd2, aa2, ut, ut2
      from jsonb_to_recordset(v) as x(sezione text, riga integer, etichetta text, importo numeric, importo_prec numeric, titolo boolean);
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
end $f$;
