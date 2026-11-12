-- Resoconti dei versamenti SumUp sul conto (titolare, regola 17): ogni riga è un versamento alla banca (un totale
-- di giornata o di mese), non il dettaglio delle transazioni. Quadratura, tutto o niente:
--   * ogni riga: importo − commissioni − detrazioni = netto versato, al centesimo;
--   * le righe sommano alla testata: importi = lordo − in attesa; commissioni, detrazioni e netto = testata.
-- Doppi: lo stesso tipo e periodo già letti da un altro file → «Estratti POS doppi».
-- Le colonne della testata sono quelle dei rapporti di pagamento: lordo, commissioni, detrazioni, depositato, in attesa.

create table public.sumup_versamenti_resoconti (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  tipo text not null check (tipo in ('giorno', 'mese')),
  periodo_inizio date not null,
  periodo_fine date not null,
  versamenti integer not null,
  importo numeric not null,
  commissioni numeric not null,
  detrazioni numeric not null,
  netto numeric not null,
  letto_il timestamptz not null default now()
);
create index on public.sumup_versamenti_resoconti (periodo_inizio, periodo_fine);

create table public.sumup_versamenti_righe (
  documento_id uuid not null references public.documenti(id) on delete cascade,
  ordine integer not null,
  data date not null,
  pagamenti integer not null,
  importo numeric not null,
  commissioni numeric not null,
  detrazioni numeric not null,
  netto numeric not null,
  primary key (documento_id, ordine)
);
create index on public.sumup_versamenti_righe (data);

do $$ declare t text; begin
  foreach t in array array['sumup_versamenti_resoconti', 'sumup_versamenti_righe'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Legge un resoconto dei versamenti: testata (cinque importi), righe di versamento, e dice se quadra.
create or replace function public.analizza_sumup_versamenti(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  t text := replace(replace(p_testo, E'\n', ' '), E'\r', ' '); h text[]; m text[];
  lordo numeric; comm_t numeric; detr_t numeric; dep_t numeric; att_t numeric;
  righe jsonb := '[]'; ord int := 0; bad int := 0; n_dati int := 0;
  s_imp numeric := 0; s_comm numeric := 0; s_detr numeric := 0; s_net numeric := 0;
  d date; dmin date; dmax date; ok boolean; tipo text;
begin
  h := regexp_match(t, '€([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2})');
  if h is null then
    return jsonb_build_object('ok', false, 'motivo', 'testata con importi non letta');
  end if;
  lordo := replace(h[1], ',', '')::numeric; comm_t := replace(h[2], ',', '')::numeric;
  detr_t := replace(h[3], ',', '')::numeric; dep_t := replace(h[4], ',', '')::numeric; att_t := replace(h[5], ',', '')::numeric;
  for m in select regexp_matches(t, '(\d{2}/\d{2}/\d{4}) (\d+) SUMUP Conto €([\d,]+\.\d{2}) €([\d,]+\.\d{2})(?: €([\d,]+\.\d{2}))? €([\d,]+\.\d{2})', 'g') loop
    n_dati := n_dati + 1;
    d := to_date(m[1], 'DD/MM/YYYY');
    ord := ord + 1;
    if replace(m[3], ',', '')::numeric - replace(m[4], ',', '')::numeric - coalesce(replace(m[5], ',', '')::numeric, 0)
       <> replace(m[6], ',', '')::numeric then
      bad := bad + 1;
    end if;
    s_imp := s_imp + replace(m[3], ',', '')::numeric;
    s_comm := s_comm + replace(m[4], ',', '')::numeric;
    s_detr := s_detr + coalesce(replace(m[5], ',', '')::numeric, 0);
    s_net := s_net + replace(m[6], ',', '')::numeric;
    righe := righe || jsonb_build_object('ordine', ord, 'data', d, 'pagamenti', m[2]::int,
      'importo', replace(m[3], ',', '')::numeric, 'commissioni', replace(m[4], ',', '')::numeric,
      'detrazioni', coalesce(replace(m[5], ',', '')::numeric, 0), 'netto', replace(m[6], ',', '')::numeric);
    if dmin is null or d < dmin then dmin := d; end if;
    if dmax is null or d > dmax then dmax := d; end if;
  end loop;
  tipo := case when dmin = dmax then 'giorno' else 'mese' end;
  ok := coalesce(n_dati > 0 and bad = 0
    and s_imp = lordo - att_t and s_comm = comm_t and s_detr = detr_t and s_net = dep_t, false);
  return jsonb_build_object('ok', ok, 'tipo', tipo, 'periodo_inizio', dmin, 'periodo_fine', dmax,
    'versamenti', n_dati, 'importo', s_imp, 'commissioni', s_comm, 'detrazioni', s_detr, 'netto', s_net,
    'testata', jsonb_build_object('lordo', lordo, 'commissioni', comm_t, 'detrazioni', detr_t, 'depositato', dep_t, 'in_attesa', att_t),
    'righe_non_quadrano', bad, 'righe', righe);
end $$;

create or replace function public.carica_sumup_versamenti(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare t text; a jsonb;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_sumup_versamenti(t);
  if not coalesce((a->>'ok')::boolean, false) then
    update public.documenti set motivo = 'non quadra: versamenti SumUp, righe ' || coalesce(a->>'versamenti', '0')
      || ', importo ' || coalesce(a->>'importo', '?') || ' contro lordo meno attesa, netto ' || coalesce(a->>'netto', '?')
      || ' contro depositato ' || coalesce(a->'testata'->>'depositato', '?')
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.sumup_versamenti_resoconti r
             where r.tipo = a->>'tipo' and r.periodo_inizio = (a->>'periodo_inizio')::date
               and r.periodo_fine = (a->>'periodo_fine')::date and r.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti POS doppi',
      motivo = 'resoconto versamenti SumUp dello stesso periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  insert into public.sumup_versamenti_resoconti (documento_id, tipo, periodo_inizio, periodo_fine, versamenti,
    importo, commissioni, detrazioni, netto)
  values (p_documento, a->>'tipo', (a->>'periodo_inizio')::date, (a->>'periodo_fine')::date, (a->>'versamenti')::int,
    (a->>'importo')::numeric, (a->>'commissioni')::numeric, (a->>'detrazioni')::numeric, (a->>'netto')::numeric)
  on conflict (documento_id) do nothing;
  insert into public.sumup_versamenti_righe (documento_id, ordine, data, pagamenti, importo, commissioni, detrazioni, netto)
  select p_documento, (x->>'ordine')::int, (x->>'data')::date, (x->>'pagamenti')::int, (x->>'importo')::numeric,
    (x->>'commissioni')::numeric, (x->>'detrazioni')::numeric, (x->>'netto')::numeric
  from jsonb_array_elements(a->'righe') x
  on conflict (documento_id, ordine) do nothing;
  update public.documenti set categoria = 'POS e pagamenti elettronici',
    anno_riferimento = extract(year from (a->>'periodo_fine')::date)::int,
    motivo = 'resoconto versamenti SumUp letto: ' || (a->>'versamenti') || ' versamenti'
  where id = p_documento;
  return 'letto';
end $$;

create or replace function public.leggi_sumup_versamenti(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'Resoconto versamenti' and t.testo ~ 'SumUp' and t.testo ~ 'SUMUP Conto'
      and not exists (select 1 from public.sumup_versamenti_resoconti r where r.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_sumup_versamenti(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('leggi-sumup-versamenti', '17-59/15 * * * *', $$select public.leggi_sumup_versamenti(100)$$);
