-- 0371: voci dei cedolini lette dai PDF (formato Zucchetti 2023) per 13ª e 14ª, TFR e Calcola F24 (19/11/2026).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire (la lettura è idempotente). Nessuna parola di cancellazione.
-- Ogni valore è preso dal testo del cedolino, mai dal titolo del file. Dove la lettura è ambigua il campo resta vuoto e il testo letto va in tfr_grezzo.
--  - Blocco T.F.R. (verificato guardando il PDF): F.do 31/12 · Rivalutaz. · Imp.rival. · Quota anno · TFR a fondi · Anticipi.
--    Con 4 numeri sono i primi quattro; con 5 numeri il quinto è «Anticipi» (confermato sul cedolino di settembre 2026 di Capezzuto: 1.800,00 sotto «Anticipi»).
--    Con meno di 4 numeri (nuovi assunti) le colonne vuote non si distinguono dal testo: restano nel campo tfr_grezzo, nessun valore inventato.
--  - Voci Z50000 «13ma Mensilita'» e Z50022 «14ma Mensilita'»: importi scritti nei cedolini (competenze), così come stampati.
--  - Ritenute e addizionali (F03020, F06020, F09110, F09130, F09140, F03325), contributo IVS e FIS: importo del mese.

create or replace function public.it_numero(t text) returns numeric language sql immutable set search_path to '' as
$$ select nullif(replace(replace(btrim(t), '.', ''), ',', '.'), '')::numeric $$;

-- Ultimo numero con la virgola nel testo (per esempio l'importo in fondo a una riga con «Residuo 44,43 22,22»).
create or replace function public.ultimo_numero_it(t text) returns numeric language sql immutable set search_path to '' as
$$ select public.it_numero(m[1]) from regexp_matches(t, '([0-9]{1,3}(?:\.[0-9]{3})*,[0-9]{2})', 'g') m offset greatest((select count(*) from regexp_matches(t, '([0-9]{1,3}(?:\.[0-9]{3})*,[0-9]{2})', 'g')) - 1, 0) limit 1 $$;

create table if not exists public.cedolini_voci (
  cedolino_id uuid primary key references public.cedolini(id),
  ritenute_irpef numeric, ritenute_tass_aut numeric, imposta_sost numeric,
  add_regionale numeric, add_comunale numeric, acconto_add_comunale numeric,
  contributo_ivs numeric, fis numeric,
  rateo_13 numeric, rateo_14 numeric,
  retr_utile_tfr numeric,
  tfr_fondo numeric, tfr_rivalutazione numeric, tfr_imp_rival numeric, tfr_quota_anno numeric, tfr_anticipi numeric, tfr_grezzo text,
  letto_il timestamptz not null default now()
);
alter table public.cedolini_voci enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.cedolini_voci'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.cedolini_voci for select using ((select public.ammesso()));
  end if;
end $p$;

create or replace function public.cedolini_voci_leggi()
returns integer language plpgsql security definer set search_path to '' as $f$
declare v_n integer;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  with doc as (
    select c.id, regexp_replace(t.testo, '\s+', ' ', 'g') as tt
      from public.cedolini c join public.documenti_testo t on t.documento_id = c.documento_id
     where c.formato = 'Zucchetti 2023'
  ), pz as (
    select id, tt,
      (regexp_match(tt, 'F09110 (.*?) (?=F0[0-9]{4} |Retribuzione utile|Imp\. INAIL|CONGUAGLIO|PROGRESSIVI)'))[1] as s110,
      (regexp_match(tt, 'F09130 (.*?) (?=F0[0-9]{4} |Retribuzione utile|Imp\. INAIL|CONGUAGLIO|PROGRESSIVI)'))[1] as s130,
      (regexp_match(tt, 'F09140 (.*?) (?=F0[0-9]{4} |Retribuzione utile|Imp\. INAIL|CONGUAGLIO|PROGRESSIVI)'))[1] as s140,
      (regexp_match(tt, 'T\.F\.R\. F\.do 31/12 Rivalutaz\. Imp\.rival\. Quota anno TFR a fondi Anticipi((?: [0-9]{1,3}(?:\.[0-9]{3})*,[0-9]{2})*)'))[1] as tfr
      from doc
  ), tf as (
    select id, tt, s110, s130, s140, tfr, array(select public.it_numero(m[1]) from regexp_matches(coalesce(tfr, ''), '([0-9]{1,3}(?:\.[0-9]{3})*,[0-9]{2})', 'g') m) as n from pz
  ), ins as (
    insert into public.cedolini_voci (cedolino_id, ritenute_irpef, ritenute_tass_aut, imposta_sost, add_regionale, add_comunale, acconto_add_comunale, contributo_ivs, fis, rateo_13, rateo_14, retr_utile_tfr,
                                      tfr_fondo, tfr_rivalutazione, tfr_imp_rival, tfr_quota_anno, tfr_anticipi, tfr_grezzo, letto_il)
    select id,
      public.it_numero((regexp_match(tt, 'F03020 Ritenute IRPEF ([0-9.]+,[0-9]{2})'))[1]),
      public.it_numero((regexp_match(tt, 'F06020 Ritenute IRPEF Tass\.aut\. ([0-9.]+,[0-9]{2})'))[1]),
      public.it_numero((regexp_match(tt, 'F03325 Imposta sostitutiva L\.199/25 c\.7 ([0-9.]+,[0-9]{2})'))[1]),
      case when s110 is not null then public.ultimo_numero_it(s110) end,
      case when s130 is not null then public.ultimo_numero_it(s130) end,
      case when s140 is not null then public.ultimo_numero_it(s140) end,
      public.it_numero((regexp_match(tt, 'Z00000 Contributo IVS [0-9.,]+ [0-9.,]+ % ([0-9.]+,[0-9]{2})'))[1]),
      public.it_numero((regexp_match(tt, 'Z00054 FIS D\.Lgs\.148/2015 fino 15 dip [0-9.,]+ [0-9.,]+ % ([0-9.]+,[0-9]{2})'))[1]),
      public.it_numero((regexp_match(tt, 'Z50000 13ma Mensilita'' [0-9.,]+ [0-9.,]+ [A-Z]{1,3} ([0-9.]+,[0-9]{2})'))[1]),
      public.it_numero((regexp_match(tt, 'Z50022 14ma Mensilita'' [0-9.,]+ [0-9.,]+ [A-Z]{1,3} ([0-9.]+,[0-9]{2})'))[1]),
      public.it_numero((regexp_match(tt, 'Retribuzione utile T\.F\.R\. ([0-9.]+,[0-9]{2})'))[1]),
      case when cardinality(n) >= 4 then n[1] end, case when cardinality(n) >= 4 then n[2] end, case when cardinality(n) >= 4 then n[3] end, case when cardinality(n) >= 4 then n[4] end,
      case when cardinality(n) = 5 then n[5] end,
      case when cardinality(n) between 1 and 3 then btrim(tfr) end,
      now()
      from tf
    on conflict (cedolino_id) do update set
      ritenute_irpef = excluded.ritenute_irpef, ritenute_tass_aut = excluded.ritenute_tass_aut, imposta_sost = excluded.imposta_sost, add_regionale = excluded.add_regionale,
      add_comunale = excluded.add_comunale, acconto_add_comunale = excluded.acconto_add_comunale, contributo_ivs = excluded.contributo_ivs, fis = excluded.fis,
      rateo_13 = excluded.rateo_13, rateo_14 = excluded.rateo_14, retr_utile_tfr = excluded.retr_utile_tfr, tfr_fondo = excluded.tfr_fondo, tfr_rivalutazione = excluded.tfr_rivalutazione,
      tfr_imp_rival = excluded.tfr_imp_rival, tfr_quota_anno = excluded.tfr_quota_anno, tfr_anticipi = excluded.tfr_anticipi, tfr_grezzo = excluded.tfr_grezzo, letto_il = now()
    returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $f$;

-- Una riga per cedolino con i dati della persona e del mese, per le pagine 13ª e 14ª, TFR e Calcola F24.
create or replace view public.cedolini_voci_elenco with (security_invoker = true) as
select v.*, c.codice_fiscale, c.nominativo, c.anno, c.mese, c.tipo, c.netto,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = c.documento_id order by x.id limit 1) as drive_id
  from public.cedolini_voci v join public.cedolini c on c.id = v.cedolino_id;
