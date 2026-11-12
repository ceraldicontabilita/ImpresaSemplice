-- Estratti della carta di credito BNL Business (titolare, 12/11/2026), stessa regola del centesimo.
-- Quadratura dell'estratto (tutto o niente):
--   * saldo precedente + spese/addebiti − pagamenti/accrediti = saldo attuale;
--   * pagamenti/accrediti = saldo precedente + accrediti della sezione «Saldo CARTA» (il saldo precedente
--     viene pagato dal conto, più eventuali accrediti);
--   * la somma di tutte le righe di movimento = spese/addebiti + accrediti della sezione «Saldo CARTA».
-- Nelle righe non è indicato quale movimento sia l'accredito (ad aprile 2019 ci sono due righe identiche da 213,50 €):
-- l'importo degli accrediti resta registrato sull'estratto, senza attribuirlo a una riga.
-- Doppi: stesso numero di posizione e stessa data di estratto già letti da un altro file → «Estratti carte doppi».

create table public.carte_bnl_estratti (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  posizione text not null,
  data_estratto date not null,
  saldo_precedente numeric not null,
  pagamenti numeric not null,
  spese numeric not null,
  accrediti_sezione numeric not null default 0,
  saldo_attuale numeric not null,
  movimenti integer not null,
  letto_il timestamptz not null default now()
);
create index on public.carte_bnl_estratti (posizione, data_estratto);

create table public.carte_bnl_movimenti (
  documento_id uuid not null references public.documenti(id) on delete cascade,
  ordine integer not null,
  posizione text not null,
  data_operazione date not null,
  data_contabile date not null,
  riferimento text not null,
  descrizione text not null,
  importo numeric not null,
  primary key (documento_id, ordine)
);
create index on public.carte_bnl_movimenti (data_operazione);

do $$ declare t text; begin
  foreach t in array array['carte_bnl_estratti', 'carte_bnl_movimenti'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Legge un estratto BNL carta: riepilogo, saldi e una riga per movimento (data operazione, data contabile, riferimento).
create or replace function public.analizza_carta_bnl(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  a int; b int; sez text; lines text[]; i int; line text; m text[];
  data_estratto date; posizione text; prec numeric; pagamenti numeric; spese numeric; att numeric; acc numeric;
  righe jsonb := '[]'; ord int := 0; imp numeric; somma numeric := 0; n_date int := 0; ok boolean;
begin
  data_estratto := to_date((regexp_match(p_testo, 'Estratto Conto n\. \d+ del (\d{2}\.\d{2}\.\d{4})'))[1], 'DD.MM.YYYY');
  posizione := (regexp_match(p_testo, 'Numero posizione (\d+)'))[1];
  prec := public.importo_carta((regexp_match(p_testo, 'Saldo precedente E/C (-?[\d.]+,\d{2})'))[1]);
  pagamenti := public.importo_carta((regexp_match(p_testo, 'Pagamenti / Accrediti (-?[\d.]+,\d{2})'))[1]);
  spese := public.importo_carta((regexp_match(p_testo, 'Spese / Addebiti (-?[\d.]+,\d{2})'))[1]);
  att := public.importo_carta((regexp_match(p_testo, 'Saldo attuale E/C (-?[\d.]+,\d{2})'))[1]);
  acc := public.importo_carta((regexp_match(p_testo, '\nSaldo CARTA[^\n]*? ((?:- ?)?[\d.]+,\d{2}) (?:- ?)?[\d.]+,\d{2}(?=\n)'))[1]);

  a := position('DETTAGLIO OPERAZIONI' in p_testo);
  b := position('Saldo CARTA' in p_testo);
  if a = 0 or b <= a then
    return jsonb_build_object('ok', false, 'motivo', 'sezione dei movimenti non letta');
  end if;
  sez := substr(p_testo, a, b - a);
  lines := regexp_split_to_array(sez, '\n');
  for i in 1 .. coalesce(array_length(lines, 1), 0) loop
    line := lines[i];
    if line ~ '^\d{2}\.\d{2}\.\d{4} \d{2}\.\d{2}\.\d{4} ' then
      n_date := n_date + 1;
    end if;
    m := regexp_match(line, '^(\d{2}\.\d{2}\.\d{4}) (\d{2}\.\d{2}\.\d{4}) (\d+) (.+?) ((?:- ?)?[\d.]+,\d{2})$');
    if m is null then
      continue;
    end if;
    imp := public.importo_carta(m[5]);
    ord := ord + 1;
    somma := somma + imp;
    righe := righe || jsonb_build_object('ordine', ord, 'data_operazione', to_date(m[1], 'DD.MM.YYYY'),
      'data_contabile', to_date(m[2], 'DD.MM.YYYY'), 'riferimento', m[3], 'descrizione', m[4], 'importo', imp);
  end loop;

  ok := coalesce(data_estratto is not null and posizione is not null and prec is not null and pagamenti is not null
    and spese is not null and att is not null
    and ord > 0 and ord = n_date
    and somma = spese + coalesce(acc, 0)
    and pagamenti = prec + coalesce(acc, 0)
    and prec + spese - pagamenti = att, false);
  return jsonb_build_object('ok', ok, 'posizione', posizione, 'data_estratto', data_estratto,
    'saldo_precedente', prec, 'pagamenti', pagamenti, 'spese', spese, 'accrediti_sezione', coalesce(acc, 0),
    'saldo_attuale', att, 'somma_righe', somma, 'righe_lette', ord, 'righe_trovate', n_date, 'movimenti', righe);
end $$;

-- Carica un estratto: tutto o niente. Doppio se la stessa posizione e data di estratto sono già lette.
create or replace function public.carica_carta_bnl(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare t text; a jsonb;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_carta_bnl(t);
  if not coalesce((a->>'ok')::boolean, false) then
    update public.documenti set motivo = 'carta BNL non quadra: ' || coalesce(a->>'motivo',
      'righe lette ' || (a->>'righe_lette') || ' su ' || (a->>'righe_trovate')
      || ', spese ' || coalesce(a->>'spese', '?') || ', saldo attuale ' || coalesce(a->>'saldo_attuale', '?'))
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.carte_bnl_estratti e
             where e.posizione = a->>'posizione' and e.data_estratto = (a->>'data_estratto')::date and e.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti carte doppi',
      motivo = 'estratto di carta BNL dello stesso periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  insert into public.carte_bnl_estratti (documento_id, posizione, data_estratto, saldo_precedente, pagamenti, spese,
    accrediti_sezione, saldo_attuale, movimenti)
  values (p_documento, a->>'posizione', (a->>'data_estratto')::date, (a->>'saldo_precedente')::numeric,
    (a->>'pagamenti')::numeric, (a->>'spese')::numeric, (a->>'accrediti_sezione')::numeric,
    (a->>'saldo_attuale')::numeric, (a->>'righe_lette')::int)
  on conflict (documento_id) do nothing;
  insert into public.carte_bnl_movimenti (documento_id, ordine, posizione, data_operazione, data_contabile,
    riferimento, descrizione, importo)
  select p_documento, (x->>'ordine')::int, a->>'posizione', (x->>'data_operazione')::date, (x->>'data_contabile')::date,
    x->>'riferimento', x->>'descrizione', (x->>'importo')::numeric
  from jsonb_array_elements(a->'movimenti') x
  on conflict (documento_id, ordine) do nothing;
  update public.documenti set categoria = 'Carte di credito',
    anno_riferimento = extract(year from (a->>'data_estratto')::date)::int,
    motivo = 'estratto carta BNL letto: ' || (a->>'righe_lette') || ' movimenti'
  where id = p_documento;
  return 'letto';
end $$;

-- Giro: prende gli estratti della carta BNL non ancora letti.
create or replace function public.leggi_carte_bnl(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'CARTE DI CREDITO' and t.testo ~ 'RIEPILOGO OPERAZIONI' and t.testo ~ 'BNL BUSINESS|Numero posizione'
      and not exists (select 1 from public.carte_bnl_estratti e where e.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_carta_bnl(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('leggi-carte-bnl', '11-59/15 * * * *', $$select public.leggi_carte_bnl(100)$$);
