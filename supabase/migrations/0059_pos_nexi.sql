-- Rendiconti Nexi del POS (titolare, regola 17): si tengono i totali giornalieri (lordo, commissioni, netto), mai il
-- dettaglio delle transazioni. Quadratura, tutto o niente:
--   * ogni giorno: lordo + commissioni + «Err.» = netto, al centesimo;
--   * la somma dei giorni = «TOTALE GENERALE» del rendiconto, sia per il lordo sia per le commissioni.
-- Non quadrano per ora: i rendiconti in cui la somma dei giorni supera il totale (es. gennaio 2022, +48,00 €;
-- aprile 2022, +80,00 €) e quelli senza il quadro B. Doppi: stesso ultimo giorno e stesso lordo già letti → «Estratti POS doppi».
-- Non inclusa per ora la «Commissione di Acquiring in euro» fissa (2,50 €): è nel prospetto, non nei giorni.

create table public.pos_nexi_estratti (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  periodo_inizio date not null,
  periodo_fine date not null,
  giorni integer not null,
  lordo numeric not null,
  commissioni numeric not null,
  netto numeric not null,
  letto_il timestamptz not null default now()
);
create index on public.pos_nexi_estratti (periodo_fine, lordo);

create table public.pos_nexi_giorni (
  documento_id uuid not null references public.documenti(id) on delete cascade,
  ordine integer not null,
  data date not null,
  lordo numeric not null,
  commissioni numeric not null,
  err numeric not null default 0,
  netto numeric not null,
  primary key (documento_id, ordine)
);
create index on public.pos_nexi_giorni (data);

do $$ declare t text; begin
  foreach t in array array['pos_nexi_estratti', 'pos_nexi_giorni'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Legge il quadro B (una riga per giorno) e il TOTALE GENERALE; dice se quadra.
create or replace function public.analizza_pos_nexi(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  m text[]; righe jsonb := '[]'; ord int := 0; bad int := 0;
  d date; lordo numeric; comm numeric; err numeric; netto numeric;
  somma_lordo numeric := 0; somma_comm numeric := 0; somma_netto numeric := 0;
  tot_lordo numeric; tot_comm numeric; ok boolean; inizio date; fine date;
begin
  tot_lordo := public.importo_carta((regexp_match(p_testo, 'TOTALE GENERALE (-?[\d.]+,\d{2}) '))[1]);
  tot_comm := public.importo_carta((regexp_match(p_testo, 'TOTALE GENERALE -?[\d.]+,\d{2} ((?:- ?)?[\d.]+,\d{2})'))[1]);
  for m in select regexp_matches(replace(p_testo, E'\n', ' '),
      '(\d{2}\.\d{2}\.\d{4}) (?:\d{4}-\d{5} )?(-?[\d.]+,\d{2}) ((?:- ?)?[\d.]+,\d{2}) (-?[\d.]+,\d{2}) ((?:- ?)?[\d.]+,\d{2})', 'g') loop
    d := to_date(m[1], 'DD.MM.YYYY');
    lordo := public.importo_carta(m[2]);
    comm := public.importo_carta(m[3]);
    err := public.importo_carta(m[4]);
    netto := public.importo_carta(m[5]);
    ord := ord + 1;
    if lordo + comm + err <> netto then bad := bad + 1; end if;
    somma_lordo := somma_lordo + lordo;
    somma_comm := somma_comm + comm;
    somma_netto := somma_netto + netto;
    righe := righe || jsonb_build_object('ordine', ord, 'data', d, 'lordo', lordo, 'commissioni', comm, 'err', err, 'netto', netto);
  end loop;
  select min((r->>'data')::date), max((r->>'data')::date) into inizio, fine from jsonb_array_elements(righe) r;
  ok := coalesce(ord > 0 and bad = 0 and tot_lordo is not null and tot_comm is not null
    and somma_lordo = tot_lordo and somma_comm = tot_comm, false);
  return jsonb_build_object('ok', ok, 'giorni', ord, 'periodo_inizio', inizio, 'periodo_fine', fine,
    'lordo', somma_lordo, 'commissioni', somma_comm, 'netto', somma_netto,
    'tot_lordo', tot_lordo, 'tot_commissioni', tot_comm, 'righe_non_quadrano', bad, 'righe', righe);
end $$;

-- Carica un rendiconto: tutto o niente. Doppio se l'ultimo giorno e il lordo sono già letti da un altro file.
create or replace function public.carica_pos_nexi(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare t text; a jsonb;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_pos_nexi(t);
  if not coalesce((a->>'ok')::boolean, false) then
    update public.documenti set motivo = 'non quadra: rendiconto POS Nexi, giorni ' || (a->>'giorni')
      || ', lordo giorni ' || coalesce(a->>'lordo', '?') || ' contro totale ' || coalesce(a->>'tot_lordo', 'non letto')
      || ', commissioni giorni ' || coalesce(a->>'commissioni', '?') || ' contro totale ' || coalesce(a->>'tot_commissioni', 'non letto')
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.pos_nexi_estratti e
             where e.periodo_fine = (a->>'periodo_fine')::date and e.lordo = (a->>'lordo')::numeric
               and e.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti POS doppi',
      motivo = 'rendiconto POS Nexi dello stesso periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  insert into public.pos_nexi_estratti (documento_id, periodo_inizio, periodo_fine, giorni, lordo, commissioni, netto)
  values (p_documento, (a->>'periodo_inizio')::date, (a->>'periodo_fine')::date, (a->>'giorni')::int,
    (a->>'lordo')::numeric, (a->>'commissioni')::numeric, (a->>'netto')::numeric)
  on conflict (documento_id) do nothing;
  insert into public.pos_nexi_giorni (documento_id, ordine, data, lordo, commissioni, err, netto)
  select p_documento, (x->>'ordine')::int, (x->>'data')::date, (x->>'lordo')::numeric, (x->>'commissioni')::numeric,
    (x->>'err')::numeric, (x->>'netto')::numeric
  from jsonb_array_elements(a->'righe') x
  on conflict (documento_id, ordine) do nothing;
  update public.documenti set categoria = 'POS e pagamenti elettronici',
    anno_riferimento = extract(year from (a->>'periodo_fine')::date)::int,
    motivo = 'rendiconto POS Nexi letto: ' || (a->>'giorni') || ' giorni'
  where id = p_documento;
  return 'letto';
end $$;

-- Giro: prende i rendiconti Nexi POS non ancora letti (con il quadro B dei giorni).
create or replace function public.leggi_pos_nexi(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'Quadro B standard' and t.testo ~ 'TOTALE GENERALE'
      and not exists (select 1 from public.pos_nexi_estratti e where e.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_pos_nexi(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('leggi-pos-nexi', '14-59/15 * * * *', $$select public.leggi_pos_nexi(100)$$);
