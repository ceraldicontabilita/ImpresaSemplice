-- Rapporti SumUp (titolare, regola 17): si tengono i totali del giorno (e del mese), mai il dettaglio delle
-- transazioni. Il rapporto ha una testata con cinque importi: lordo, commissioni, rimborsi e detrazioni,
-- depositato sul conto, in attesa di elaborazione. Quadratura, tutto o niente:
--   lordo − commissioni − rimborsi/detrazioni − in attesa = depositato, al centesimo.
-- Il dettaglio delle transazioni non si usa per la quadratura: nello stesso rapporto la stessa transazione
-- compare più volte (sezioni «Versati» e «Da versare»).
-- Doppi: lo stesso periodo già letto da un altro file (es. «payments» e «payout» dello stesso giorno) → «Estratti POS doppi».

create table public.sumup_rendiconti (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  tipo text not null check (tipo in ('giorno', 'mese')),
  periodo_inizio date not null,
  periodo_fine date not null,
  lordo numeric not null,
  commissioni numeric not null,
  rimborsi_detrazioni numeric not null,
  depositato numeric not null,
  in_attesa numeric not null,
  letto_il timestamptz not null default now()
);
create index on public.sumup_rendiconti (periodo_inizio, periodo_fine);

do $$ declare t text; begin
  foreach t in array array['sumup_rendiconti'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Legge la testata di un rapporto SumUp: periodo e cinque importi (nell'ordine della testata).
create or replace function public.analizza_sumup(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  t text := replace(p_testo, E'\n', ' '); m text[]; v numeric[]; inizio date; fine date; ok boolean;
begin
  m := regexp_match(t, 'Periodo resoconto: *(\d{2}/\d{2}/\d{4}),? *\d{4} *(\d{2}/\d{2}/\d{4})');
  if m is null then
    return jsonb_build_object('ok', false, 'motivo', 'periodo non letto');
  end if;
  inizio := to_date(m[1], 'DD/MM/YYYY');
  fine := to_date(m[2], 'DD/MM/YYYY');
  m := regexp_match(t, '€([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2})');
  if m is null then
    return jsonb_build_object('ok', false, 'motivo', 'testata con importi non letta');
  end if;
  v := array[
    replace(m[1], ',', '')::numeric, replace(m[2], ',', '')::numeric, replace(m[3], ',', '')::numeric,
    replace(m[4], ',', '')::numeric, replace(m[5], ',', '')::numeric];
  ok := v[1] - v[2] - v[3] - v[5] = v[4];
  return jsonb_build_object('ok', ok, 'tipo', case when inizio = fine then 'giorno' else 'mese' end,
    'periodo_inizio', inizio, 'periodo_fine', fine,
    'lordo', v[1], 'commissioni', v[2], 'rimborsi_detrazioni', v[3], 'depositato', v[4], 'in_attesa', v[5]);
end $$;

-- Carica un rapporto: tutto o niente. Doppio se lo stesso tipo e periodo sono già letti da un altro file.
create or replace function public.carica_sumup(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare t text; a jsonb;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_sumup(t);
  if not coalesce((a->>'ok')::boolean, false) then
    update public.documenti set motivo = 'non quadra: rapporto SumUp, ' || coalesce(a->>'motivo',
      'lordo ' || (a->>'lordo') || ' meno commissioni ' || (a->>'commissioni') || ', rimborsi ' || (a->>'rimborsi_detrazioni')
      || ', in attesa ' || (a->>'in_attesa') || ' non dà depositato ' || (a->>'depositato'))
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.sumup_rendiconti s
             where s.tipo = a->>'tipo' and s.periodo_inizio = (a->>'periodo_inizio')::date
               and s.periodo_fine = (a->>'periodo_fine')::date and s.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti POS doppi',
      motivo = 'rapporto SumUp dello stesso periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  insert into public.sumup_rendiconti (documento_id, tipo, periodo_inizio, periodo_fine, lordo, commissioni,
    rimborsi_detrazioni, depositato, in_attesa)
  values (p_documento, a->>'tipo', (a->>'periodo_inizio')::date, (a->>'periodo_fine')::date, (a->>'lordo')::numeric,
    (a->>'commissioni')::numeric, (a->>'rimborsi_detrazioni')::numeric, (a->>'depositato')::numeric, (a->>'in_attesa')::numeric)
  on conflict (documento_id) do nothing;
  update public.documenti set categoria = 'POS e pagamenti elettronici',
    anno_riferimento = extract(year from (a->>'periodo_fine')::date)::int,
    motivo = 'rapporto SumUp letto: ' || (a->>'tipo')
  where id = p_documento;
  return 'letto';
end $$;

-- Giro: prende i rapporti SumUp (giornalieri e mensili) non ancora letti.
create or replace function public.leggi_sumup(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'Periodo resoconto' and t.testo ~ 'Pagamenti con carta processati|Totale di tutti i pagamenti lordi'
      and t.testo ~ 'SumUp'
      and not exists (select 1 from public.sumup_rendiconti s where s.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_sumup(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('leggi-sumup', '15-59/15 * * * *', $$select public.leggi_sumup(100)$$);
