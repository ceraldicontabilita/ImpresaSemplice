-- 0400: dilazioni INPS lette dai PDF (19/11/2026, richiesta del titolare: «parti con PagoPA, Dilazioni INPS e Noleggi»).
-- Già applicato sul database il 19/11/2026 (migrazioni inps_dilazioni e inps_dilazioni_abbinamento_rate_f24); questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- Una lettura vale solo se la somma delle rate del piano coincide con il totale del debito (±1 euro). Risultato: 7 dilazioni (5 accolte con piano che quadra, 1 revocata il 27/12/2021, 2 con la sola domanda 2012 e 2016).
-- Ogni rata si abbina a UN solo F24 (sezione INPS, causale RC01, stesso importo, da 40 giorni prima a 90 dopo la scadenza): «non trovato» non vuol dire non pagata.
create table if not exists public.inps_dilazioni (
  protocollo text primary key,
  data_domanda date, data_delibera date, matricola text,
  rate_dichiarate integer, rate_nel_piano integer,
  contributi numeric, sanzioni_civili numeric, interessi numeric, arrotondamento numeric, totale_debito numeric, tasso numeric,
  importo_domanda numeric, rate_richieste integer,
  esito text not null default 'domanda' check (esito in ('domanda', 'accolta', 'revocata')),
  data_revoca date, quadra boolean,
  doc_domanda_id uuid references public.documenti(id), doc_accoglimento_id uuid references public.documenti(id), doc_revoca_id uuid references public.documenti(id),
  note text, letto_il timestamptz not null default now()
);
create table if not exists public.inps_dilazioni_rate (
  protocollo text not null references public.inps_dilazioni(protocollo),
  n integer not null, quota_capitale numeric, quota_interessi numeric, totale numeric not null, scadenza date not null,
  f24_id uuid references public.f24(id), pagata_il date,
  primary key (protocollo, n)
);
alter table public.inps_dilazioni enable row level security;
alter table public.inps_dilazioni_rate enable row level security;
do $p$ declare t text; begin
  foreach t in array array['inps_dilazioni', 'inps_dilazioni_rate'] loop
    if not exists (select 1 from pg_policy where polrelid = ('public.' || t)::regclass and polname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $p$;
-- NB: le funzioni inps_importo, inps_dilazioni_leggi, inps_dilazioni_abbina e le viste inps_dilazioni_elenco / inps_dilazioni_rate_stato sono nel database (migrazioni inps_dilazioni e inps_dilazioni_abbinamento_rate_f24); testo completo qui sotto.

create or replace function public.inps_importo(t text) returns numeric language sql immutable set search_path = '' as
$$ select case when t is null then null else replace(replace(t, '.', ''), ',', '.')::numeric end $$;

create or replace function public.inps_dilazioni_leggi() returns integer language plpgsql security definer set search_path = '' as $f$
declare d record; v_n integer := 0; v_dd date; v_tot numeric; v_somma numeric; v_ok boolean; v_righe integer;
begin
  if not public.ammesso() and auth.role() <> 'service_role' then raise exception 'accesso non consentito'; end if;
  -- 1) domande
  for d in select distinct on ((regexp_match(t.testo, 'Protocollo domanda: (INPS\.\d+\.\d{2}/\d{2}/\d{4}\.\d+)'))[1]) doc.id, t.testo,
              (regexp_match(t.testo, 'Protocollo domanda: (INPS\.\d+\.\d{2}/\d{2}/\d{4}\.\d+)'))[1] prot
            from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.categoria = 'INPS - dilazioni' and t.testo ~ 'Protocollo domanda: INPS\.' and t.testo ~* 'ATTO DI IMPEGNO'
           order by (regexp_match(t.testo, 'Protocollo domanda: (INPS\.\d+\.\d{2}/\d{2}/\d{4}\.\d+)'))[1], doc.id loop
    v_dd := to_date((regexp_match(d.prot, '\.(\d{2}/\d{2}/\d{4})\.'))[1], 'DD/MM/YYYY');
    insert into public.inps_dilazioni (protocollo, data_domanda, matricola, importo_domanda, rate_richieste, doc_domanda_id)
    values (d.prot, v_dd, (regexp_match(d.testo, 'MATRICOLA: (\d+)'))[1], public.inps_importo((regexp_match(d.testo, 'IMPORTO COMPLESSIVO DI € ([\d.,]+)'))[1]), (regexp_match(d.testo, 'FINO A \d+: (\d+)'))[1]::int, d.id)
    on conflict (protocollo) do update set data_domanda = excluded.data_domanda, matricola = excluded.matricola, importo_domanda = excluded.importo_domanda, rate_richieste = excluded.rate_richieste, doc_domanda_id = excluded.doc_domanda_id, letto_il = now();
  end loop;
  -- 2) lettere di accoglimento con piano di ammortamento
  for d in select distinct on ((regexp_match(t.testo, 'Rif: (INPS\.\d+\.\d{2}/\d{2}/\d{4}\.\d+)'))[1]) doc.id, t.testo,
              (regexp_match(t.testo, 'Rif: (INPS\.\d+\.\d{2}/\d{2}/\d{4}\.\d+)'))[1] prot
            from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.categoria = 'INPS - dilazioni' and t.testo ~ 'Oggetto: Accoglimento richiesta rateazione'
           order by (regexp_match(t.testo, 'Rif: (INPS\.\d+\.\d{2}/\d{2}/\d{4}\.\d+)'))[1], doc.id loop
    v_tot := public.inps_importo((regexp_match(d.testo, 'TOTALE DEL DEBITO € ([\d.,]+)'))[1]);
    select coalesce(sum(public.inps_importo(m[4])), 0), count(*) into v_somma, v_righe from regexp_matches(d.testo, E'\\n(\\d+) ([\\d.]+,\\d{2}) ([\\d.]+,\\d{2}) ([\\d.]+,\\d{2}) (\\d{2}/\\d{2}/\\d{4})', 'g') m;
    v_ok := v_tot is not null and v_righe > 0 and abs(v_somma - v_tot) <= 1;
    insert into public.inps_dilazioni (protocollo, data_domanda, data_delibera, matricola, rate_dichiarate, rate_nel_piano, contributi, sanzioni_civili, interessi, arrotondamento, totale_debito, tasso, esito, quadra, doc_accoglimento_id, note)
    values (d.prot, to_date((regexp_match(d.testo, 'Data della domanda di dilazione: (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'),
            to_date((regexp_match(d.testo, 'Data delibera di accoglimento (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'),
            (regexp_match(d.testo, 'Matricola (\d+)'))[1], (regexp_match(d.testo, 'in (\d+) rate mensili'))[1]::int, v_righe,
            public.inps_importo((regexp_match(d.testo, 'Debito per contributi: € ([\d.,]+)'))[1]), public.inps_importo((regexp_match(d.testo, 'Sanzioni civili € ([\d.,]+)'))[1]),
            public.inps_importo((regexp_match(d.testo, 'Interessi di dilazione € ([\d.,]+)'))[1]), public.inps_importo((regexp_match(d.testo, 'Arrotondamento € ([\d.,]+)'))[1]), v_tot,
            public.inps_importo((regexp_match(d.testo, 'applicato ([\d,]+)'))[1]), 'accolta', v_ok, d.id,
            case when v_ok then 'piano letto: la somma delle rate coincide con il totale del debito' else 'piano non quadra: rate lette ' || v_righe || ', somma ' || v_somma || ', totale debito ' || coalesce(v_tot::text, '?') end)
    on conflict (protocollo) do update set data_domanda = excluded.data_domanda, data_delibera = excluded.data_delibera, matricola = excluded.matricola, rate_dichiarate = excluded.rate_dichiarate, rate_nel_piano = excluded.rate_nel_piano,
      contributi = excluded.contributi, sanzioni_civili = excluded.sanzioni_civili, interessi = excluded.interessi, arrotondamento = excluded.arrotondamento, totale_debito = excluded.totale_debito, tasso = excluded.tasso,
      esito = case when public.inps_dilazioni.esito = 'revocata' then 'revocata' else 'accolta' end, quadra = excluded.quadra, doc_accoglimento_id = excluded.doc_accoglimento_id, note = excluded.note, letto_il = now();
    if v_ok then
      insert into public.inps_dilazioni_rate (protocollo, n, quota_capitale, quota_interessi, totale, scadenza)
      select d.prot, m[1]::int, public.inps_importo(m[2]), public.inps_importo(m[3]), public.inps_importo(m[4]), to_date(m[5], 'DD/MM/YYYY')
        from regexp_matches(d.testo, E'\\n(\\d+) ([\\d.]+,\\d{2}) ([\\d.]+,\\d{2}) ([\\d.]+,\\d{2}) (\\d{2}/\\d{2}/\\d{4})', 'g') m
      on conflict (protocollo, n) do update set quota_capitale = excluded.quota_capitale, quota_interessi = excluded.quota_interessi, totale = excluded.totale, scadenza = excluded.scadenza;
      v_n := v_n + 1;
    end if;
  end loop;
  -- 3) revoche: si riconoscono dalla data della domanda revocata
  for d in select doc.id, t.testo from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.categoria = 'INPS - dilazioni' and t.testo ~ 'Oggetto: Revoca rateazione' loop
    update public.inps_dilazioni set esito = 'revocata', data_revoca = to_date((regexp_match(d.testo, 'Data (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'), doc_revoca_id = d.id
     where data_domanda = to_date((regexp_match(d.testo, 'Data della domanda di dilazione: (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY') and doc_accoglimento_id is not null;
  end loop;
  return v_n;
end $f$;

create or replace function public.inps_dilazioni_abbina() returns integer language plpgsql security definer set search_path = '' as $f$
declare r record; v_f uuid; v_d date; v_n integer := 0;
begin
  if not public.ammesso() and auth.role() <> 'service_role' then raise exception 'accesso non consentito'; end if;
  for r in select protocollo, n, totale, scadenza from public.inps_dilazioni_rate where f24_id is null order by scadenza, n loop
    select f2.id, f2.data_versamento into v_f, v_d from public.f24 f2 join public.f24_righe fr on fr.f24_id = f2.id
     where not f2.personale and fr.sezione = 'INPS' and fr.codice = 'RC01' and fr.debito = r.totale
       and f2.data_versamento between r.scadenza - 40 and r.scadenza + 90
       and not exists (select 1 from public.inps_dilazioni_rate x where x.f24_id = f2.id)
     order by abs(f2.data_versamento - r.scadenza), f2.data_versamento limit 1;
    if v_f is not null then update public.inps_dilazioni_rate set f24_id = v_f, pagata_il = v_d where protocollo = r.protocollo and n = r.n; v_n := v_n + 1; end if;
    v_f := null; v_d := null;
  end loop;
  return v_n;
end $f$;

create or replace view public.inps_dilazioni_elenco with (security_invoker = true) as
select z.*,
  (select p.drive_id from public.documenti_posizioni p where p.documento_id = z.doc_accoglimento_id order by p.id limit 1) as drive_accoglimento,
  (select p.drive_id from public.documenti_posizioni p where p.documento_id = z.doc_domanda_id order by p.id limit 1) as drive_domanda,
  (select p.drive_id from public.documenti_posizioni p where p.documento_id = z.doc_revoca_id order by p.id limit 1) as drive_revoca
  from public.inps_dilazioni z;
create or replace view public.inps_dilazioni_rate_stato with (security_invoker = true) as
select protocollo, n, quota_capitale, quota_interessi, totale, scadenza, f24_id, pagata_il from public.inps_dilazioni_rate;
