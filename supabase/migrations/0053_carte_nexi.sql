-- Estratti delle carte di credito Nexi (titolare, 12/11/2026): stessa regola del centesimo degli estratti PayPal.
-- Un estratto entra tutto o niente: la somma dei movimenti fa il totale delle spese; spese, eventuale residuo a credito
-- del mese precedente, bollo e spese di invio fanno l'addebito sul conto, al centesimo. Altrimenti il file prende il
-- titolo «NON QUADRA» (per esempio movimenti in valuta o descritti su due righe, che il lettore non legge).
-- Doppi: stesso numero di carta e stessa data di chiusura già letti da un altro file → «Estratti carte doppi».
-- Non ancora letti: estratti BNL (carta), rendiconti POS (Axepta, Worldline, Numia): altre migrazioni.

create table public.carte_estratti (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  carta text not null,
  chiusura date not null,
  spese numeric not null,
  precedente numeric not null default 0,
  bollo numeric not null default 0,
  spese_invio numeric not null default 0,
  addebito numeric not null,
  movimenti integer not null,
  letto_il timestamptz not null default now()
);
create index on public.carte_estratti (carta, chiusura);

create table public.carte_movimenti (
  documento_id uuid not null references public.documenti(id) on delete cascade,
  ordine integer not null,
  carta text not null,
  data date not null,
  descrizione text not null,
  importo numeric not null,
  primary key (documento_id, ordine)
);
create index on public.carte_movimenti (data);

do $$ declare t text; begin
  foreach t in array array['carte_estratti', 'carte_movimenti'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Importo in formato italiano («3.656,51», «- 327,42» = storno), con segno.
create or replace function public.importo_carta(t text) returns numeric
language sql immutable set search_path = '' as $$
  select case when t is null then null
    else (case when t like '-%' then -1 else 1 end)
      * replace(replace(replace(replace(t, '-', ''), ' ', ''), '.', ''), ',', '.')::numeric end
$$;

-- Legge un estratto Nexi: numero carta, chiusura, totali, movimenti (una riga per data) e dice se quadra.
create or replace function public.analizza_carta_nexi(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  a int; b int; sez text; carta text; chiusura date;
  spese numeric; prec numeric; bollo numeric; invio numeric; addebito numeric;
  m text[]; righe jsonb := '[]'; ord int := 0; imp numeric; somma numeric := 0; n_date int; ok boolean;
begin
  a := position('DETTAGLIO DEI SUOI' in p_testo);
  b := position('TOTALE SPESE' in p_testo);
  if a = 0 or b <= a then
    return jsonb_build_object('ok', false, 'motivo', 'sezione dei movimenti non letta');
  end if;
  sez := substr(p_testo, a, b - a);
  carta := (regexp_match(p_testo, 'CARTA NUMERO[ *]+(\d{4})'))[1];
  chiusura := to_date((regexp_match(p_testo, 'Debito residuo al (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
  spese := public.importo_carta((regexp_match(p_testo, '(?i)totale spese(?: con carte a saldo)? (-?[\d.]+,\d{2})'))[1]);
  prec := public.importo_carta((regexp_match(p_testo, '(?i)debito residuo al mese precedente (-? ?[\d.]+,\d{2})'))[1]);
  bollo := public.importo_carta((regexp_match(p_testo, '(?i)imposta di bollo (-?[\d.]+,\d{2})'))[1]);
  invio := public.importo_carta((regexp_match(p_testo, '(?i)spese invio estratto conto (-?[\d.]+,\d{2})'))[1]);
  addebito := public.importo_carta((regexp_match(p_testo, '(?i)totale addebito sul suo c/c (-?[\d.]+,\d{2})'))[1]);
  for m in select regexp_matches(sez, '(?:^|\n)(\d{2}/\d{2}/\d{2}) ([^\n]+?)(?: [A-Z])? ((?:- ?)?[\d.]+,\d{2})(?=\n)', 'g') loop
    ord := ord + 1;
    imp := public.importo_carta(m[3]);
    somma := somma + imp;
    righe := righe || jsonb_build_object('ordine', ord, 'data', to_date(m[1], 'DD/MM/YY'), 'descrizione', m[2], 'importo', imp);
  end loop;
  n_date := (select count(*) from regexp_matches(sez, '(?:^|\n)\d{2}/\d{2}/\d{2} ', 'g'));
  ok := coalesce(spese is not null and addebito is not null and carta is not null and chiusura is not null
    and ord > 0 and ord = n_date and somma = spese
    and spese + coalesce(prec, 0) + coalesce(bollo, 0) + coalesce(invio, 0) = addebito, false);
  return jsonb_build_object('ok', ok, 'carta', carta, 'chiusura', chiusura, 'spese', spese,
    'precedente', coalesce(prec, 0), 'bollo', coalesce(bollo, 0), 'spese_invio', coalesce(invio, 0),
    'addebito', addebito, 'somma', somma, 'righe_lette', ord, 'righe_trovate', n_date, 'movimenti', righe);
end $$;

-- Carica un estratto: tutto o niente. Doppio se lo stesso periodo della stessa carta è già letto da un altro file.
create or replace function public.carica_carta_nexi(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare t text; a jsonb;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_carta_nexi(t);
  if not coalesce((a->>'ok')::boolean, false) then
    update public.documenti set motivo = 'carta non quadra: ' || coalesce(a->>'motivo',
      'movimenti letti ' || (a->>'righe_lette') || ' su ' || (a->>'righe_trovate')
      || ', spese ' || coalesce(a->>'spese', '?') || ', addebito ' || coalesce(a->>'addebito', '?'))
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.carte_estratti e
             where e.carta = a->>'carta' and e.chiusura = (a->>'chiusura')::date and e.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti carte doppi',
      motivo = 'estratto di carta dello stesso periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  insert into public.carte_estratti (documento_id, carta, chiusura, spese, precedente, bollo, spese_invio, addebito, movimenti)
  values (p_documento, a->>'carta', (a->>'chiusura')::date, (a->>'spese')::numeric, (a->>'precedente')::numeric,
    (a->>'bollo')::numeric, (a->>'spese_invio')::numeric, (a->>'addebito')::numeric, (a->>'righe_lette')::int)
  on conflict (documento_id) do nothing;
  insert into public.carte_movimenti (documento_id, ordine, carta, data, descrizione, importo)
  select p_documento, (x->>'ordine')::int, a->>'carta', (x->>'data')::date, x->>'descrizione', (x->>'importo')::numeric
  from jsonb_array_elements(a->'movimenti') x
  on conflict (documento_id, ordine) do nothing;
  update public.documenti set categoria = 'Carte di credito', anno_riferimento = extract(year from (a->>'chiusura')::date)::int,
    motivo = 'estratto carta letto: ' || (a->>'righe_lette') || ' movimenti'
  where id = p_documento;
  return 'letto';
end $$;

-- Giro: prende gli estratti Nexi non ancora letti. Quelli che non quadrano restano con il motivo «non quadra».
create or replace function public.leggi_carte(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'RIEPILOGO DEI SUOI MOVIMENTI' and t.testo ~* 'nexi'
      and not exists (select 1 from public.carte_estratti e where e.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_carta_nexi(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('leggi-carte', '8-59/15 * * * *', $$select public.leggi_carte(100)$$);
