-- Riepilogo mensile Satispay Business (titolare, regola 17): si tengono i totali del mese (lordo, rimborsi,
-- commissioni, netto, numero transazioni), mai il dettaglio.
-- Quadratura, tutto o niente: lordo − rimborsi − commissioni = netto, al centesimo.
-- Doppi: lo stesso mese già letto da un altro file → «Estratti POS doppi».

create table public.satispay_mesi (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  periodo_inizio date not null,
  periodo_fine date not null,
  transazioni integer not null,
  lordo numeric not null,
  rimborsi numeric not null,
  commissioni numeric not null,
  netto numeric not null,
  letto_il timestamptz not null default now()
);
create index on public.satispay_mesi (periodo_inizio);

do $$ declare t text; begin
  foreach t in array array['satispay_mesi'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Data in italiano «01 mar 2024» → date.
create or replace function public.data_satispay(t text) returns date
language sql immutable set search_path = '' as $$
  select case when t is null then null else to_date(
    lpad(split_part(t, ' ', 1), 2, '0') || '/' ||
    lpad((array_position(array['gen','feb','mar','apr','mag','giu','lug','ago','set','ott','nov','dic'], lower(split_part(t, ' ', 2))))::text, 2, '0')
    || '/' || split_part(t, ' ', 3), 'DD/MM/YYYY') end
$$;

-- Legge il riepilogo mensile e dice se quadra.
create or replace function public.analizza_satispay(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  t text := replace(p_testo, E'\n', ' '); m text[]; inizio date; fine date;
  lordo numeric; rimb numeric; comm numeric; netto numeric; n int; ok boolean;
begin
  m := regexp_match(t, 'Dal (\d{2} \w{3} \d{4}) Al (\d{2} \w{3} \d{4})');
  inizio := public.data_satispay(m[1]);
  fine := public.data_satispay(m[2]);
  lordo := public.importo_carta((regexp_match(t, 'Totale lordo (-?[\d.]+,\d{2}) €'))[1]);
  rimb := public.importo_carta((regexp_match(t, 'Rimborsi (-?[\d.]+,\d{2}) €'))[1]);
  comm := public.importo_carta((regexp_match(t, 'Commissioni \* (-?[\d.]+,\d{2}) €'))[1]);
  netto := public.importo_carta((regexp_match(t, 'Totale Netto (-?[\d.]+,\d{2}) €'))[1]);
  n := (regexp_match(t, 'Numero transazioni (\d+)'))[1]::int;
  ok := coalesce(inizio is not null and fine is not null and lordo is not null and rimb is not null
    and comm is not null and netto is not null and n is not null
    and lordo - rimb - comm = netto, false);
  return jsonb_build_object('ok', ok, 'periodo_inizio', inizio, 'periodo_fine', fine, 'transazioni', n,
    'lordo', lordo, 'rimborsi', rimb, 'commissioni', comm, 'netto', netto);
end $$;

create or replace function public.carica_satispay(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare t text; a jsonb;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_satispay(t);
  if not coalesce((a->>'ok')::boolean, false) then
    update public.documenti set motivo = 'non quadra: riepilogo Satispay, lordo ' || coalesce(a->>'lordo', '?')
      || ' meno rimborsi ' || coalesce(a->>'rimborsi', '?') || ' meno commissioni ' || coalesce(a->>'commissioni', '?')
      || ' non dà netto ' || coalesce(a->>'netto', '?')
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.satispay_mesi s where s.periodo_inizio = (a->>'periodo_inizio')::date
             and s.periodo_fine = (a->>'periodo_fine')::date and s.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti POS doppi',
      motivo = 'riepilogo Satispay dello stesso mese già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  insert into public.satispay_mesi (documento_id, periodo_inizio, periodo_fine, transazioni, lordo, rimborsi, commissioni, netto)
  values (p_documento, (a->>'periodo_inizio')::date, (a->>'periodo_fine')::date, (a->>'transazioni')::int,
    (a->>'lordo')::numeric, (a->>'rimborsi')::numeric, (a->>'commissioni')::numeric, (a->>'netto')::numeric)
  on conflict (documento_id) do nothing;
  update public.documenti set categoria = 'POS e pagamenti elettronici',
    anno_riferimento = extract(year from (a->>'periodo_fine')::date)::int,
    motivo = 'riepilogo Satispay letto: ' || (a->>'transazioni') || ' transazioni'
  where id = p_documento;
  return 'letto';
end $$;

create or replace function public.leggi_satispay(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'Satispay Business' and t.testo ~ 'Periodo di riferimento' and t.testo ~ 'Totale netto'
      and not exists (select 1 from public.satispay_mesi s where s.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_satispay(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('leggi-satispay', '16-59/15 * * * *', $$select public.leggi_satispay(100)$$);
