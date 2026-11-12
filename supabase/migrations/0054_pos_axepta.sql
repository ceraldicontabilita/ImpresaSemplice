-- Rendiconti del POS Axepta / Worldline (titolare, regola 17): si tengono solo i totali del periodo
-- (transazioni, importo, commissioni, bollo, debito), mai il dettaglio delle transazioni.
-- Stessa regola del centesimo: entra solo se il transato è uguale al totale transazioni e commissioni,
-- altre commissioni, spese e bollo fanno il debito. Altrimenti il file prende il titolo «NON QUADRA».
-- Doppi: stesso esercente e stesso periodo già letti da un altro file → «Estratti POS doppi».
-- Non ancora letti: rendiconti Nexi (Commissioni POS Nexi), BNL, Numia, SumUp: altre migrazioni.

create table public.pos_estratti (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  esercente text not null,
  periodo date not null,
  transazioni integer not null,
  importo numeric not null,
  commissioni numeric not null,
  altre_commissioni numeric not null default 0,
  spese numeric not null default 0,
  bollo numeric not null default 0,
  debito numeric not null,
  letto_il timestamptz not null default now()
);
create index on public.pos_estratti (esercente, periodo);

do $$ declare t text; begin
  foreach t in array array['pos_estratti'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Legge il riepilogo di un rendiconto Axepta/Worldline e dice se quadra.
create or replace function public.analizza_pos_axepta(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  periodo date; esercente text; n_tr int; imp_tr numeric; n_tot int; imp_tot numeric;
  comm numeric; altre numeric; spese numeric; bollo numeric; debito numeric; ok boolean;
begin
  periodo := to_date((regexp_match(p_testo, 'Data Estratto Conto (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
  esercente := (regexp_match(p_testo, 'Codice Esercente (\d+)'))[1];
  n_tr := (regexp_match(p_testo, '\nTransazioni (\d+) [\d.]+,\d{2}'))[1]::int;
  imp_tr := public.importo_carta((regexp_match(p_testo, '\nTransazioni \d+ (-?[\d.]+,\d{2})'))[1]);
  n_tot := (regexp_match(p_testo, 'Totale transazioni (\d+) [\d.]+,\d{2}'))[1]::int;
  imp_tot := public.importo_carta((regexp_match(p_testo, 'Totale transazioni \d+ (-?[\d.]+,\d{2})'))[1]);
  comm := public.importo_carta((regexp_match(p_testo, 'Totale commissioni sul transato (-?[\d.]+,\d{2})'))[1]);
  altre := public.importo_carta((regexp_match(p_testo, 'Totale altre commissioni (-?[\d.]+,\d{2})'))[1]);
  spese := public.importo_carta((regexp_match(p_testo, 'Spese di produzione ed invio estratto conto (-?[\d.]+,\d{2})'))[1]);
  bollo := public.importo_carta((regexp_match(p_testo, 'Imposta di bollo (-?[\d.]+,\d{2})'))[1]);
  debito := public.importo_carta((regexp_match(p_testo, 'Totale a vostro debito al \d{2}/\d{2}/\d{4} (-?[\d.]+,\d{2})'))[1]);
  ok := coalesce(periodo is not null and esercente is not null and n_tot is not null and imp_tot is not null
    and n_tot = n_tr and imp_tot = imp_tr
    and comm is not null and altre is not null and debito is not null
    and comm + altre + coalesce(spese, 0) + coalesce(bollo, 0) = debito, false);
  return jsonb_build_object('ok', ok, 'periodo', periodo, 'esercente', esercente, 'transazioni', n_tot,
    'importo', imp_tot, 'commissioni', comm, 'altre_commissioni', altre, 'spese', coalesce(spese, 0),
    'bollo', coalesce(bollo, 0), 'debito', debito, 'transazioni_lette', n_tr, 'importo_letto', imp_tr);
end $$;

-- Carica un rendiconto: tutto o niente. Doppio se lo stesso esercente e periodo sono già letti da un altro file.
create or replace function public.carica_pos_axepta(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare t text; a jsonb;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_pos_axepta(t);
  if not coalesce((a->>'ok')::boolean, false) then
    update public.documenti set motivo = 'non quadra: rendiconto POS, esercente ' || coalesce(a->>'esercente', '?')
      || ', periodo ' || coalesce(a->>'periodo', '?') || ', transato ' || coalesce(a->>'importo', '?')
      || ', commissioni ' || coalesce(a->>'commissioni', 'non lette') || ', debito ' || coalesce(a->>'debito', '?')
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.pos_estratti e
             where e.esercente = a->>'esercente' and e.periodo = (a->>'periodo')::date and e.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti POS doppi',
      motivo = 'rendiconto POS dello stesso esercente e periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  insert into public.pos_estratti (documento_id, esercente, periodo, transazioni, importo, commissioni,
    altre_commissioni, spese, bollo, debito)
  values (p_documento, a->>'esercente', (a->>'periodo')::date, (a->>'transazioni')::int, (a->>'importo')::numeric,
    (a->>'commissioni')::numeric, (a->>'altre_commissioni')::numeric, (a->>'spese')::numeric,
    (a->>'bollo')::numeric, (a->>'debito')::numeric)
  on conflict (documento_id) do nothing;
  update public.documenti set categoria = 'POS e pagamenti elettronici',
    anno_riferimento = extract(year from (a->>'periodo')::date)::int,
    motivo = 'rendiconto POS letto: esercente ' || (a->>'esercente')
  where id = p_documento;
  return 'letto';
end $$;

-- Giro: prende i rendiconti Axepta/Worldline non ancora letti.
create or replace function public.leggi_pos(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'Totale a vostro debito' and (t.testo ~* 'axepta' or t.testo ~* 'worldline')
      and not exists (select 1 from public.pos_estratti e where e.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_pos_axepta(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('leggi-pos', '13-59/15 * * * *', $$select public.leggi_pos(100)$$);
