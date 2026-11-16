-- 0243: tabella delle fasce di ravvedimento PER PERIODO DELLA VIOLAZIONE (la scadenza non pagata), vecchio e nuovo regime.
-- Fonti: art. 13 D.Lgs. 472/1997 come modificato dal D.Lgs. 87/2024 (si applica alle violazioni commesse dal 01/09/2024; la violazione è commessa alla SCADENZA, non alla data del pagamento).
-- Tabelle di sintesi consultate: https://fiscomania.com/omessi-versamenti-imposte-sanzione e https://informaimpresa.it/item/il-nuovo-ravvedimento-operoso
create table if not exists public.f24_ravvedimento_fasce (
  id serial primary key,
  regime text not null,
  violazione_dal date not null,
  violazione_al date not null,
  ordine integer not null,
  lettera text not null,
  fascia text not null check (fascia in ('giorni','termine_dichiarazione','termine_dichiarazione_successiva','oltre','dopo_notifica')),
  giorni_da integer,
  giorni_a integer,
  sanzione_base numeric(6,2) not null,
  riduzione text not null,
  perc_sanzione numeric(7,4),
  perc_per_giorno numeric(7,4),
  descrizione text not null,
  calcolo_automatico boolean not null default true
);
alter table public.f24_ravvedimento_fasce enable row level security;
create policy lettura_ammessi on public.f24_ravvedimento_fasce for select using ((select public.ammesso()));

insert into public.f24_ravvedimento_fasce (regime, violazione_dal, violazione_al, ordine, lettera, fascia, giorni_da, giorni_a, sanzione_base, riduzione, perc_sanzione, perc_per_giorno, descrizione, calcolo_automatico) values
 ('fino al 31/08/2024', date '1900-01-01', date '2024-08-31', 1, 'a)', 'giorni', 1, 14, 15, '1/15 per giorno x 1/10', null, 0.1000, 'entro 14 giorni: 0,1% per ogni giorno di ritardo', true),
 ('fino al 31/08/2024', date '1900-01-01', date '2024-08-31', 2, 'a)', 'giorni', 15, 30, 15, '1/10', 1.5000, null, 'dal 15° al 30° giorno: 1,5%', true),
 ('fino al 31/08/2024', date '1900-01-01', date '2024-08-31', 3, 'a-bis)', 'giorni', 31, 90, 15, '1/9', 1.6700, null, 'dal 31° al 90° giorno: 1,67%', true),
 ('fino al 31/08/2024', date '1900-01-01', date '2024-08-31', 4, 'b)', 'termine_dichiarazione', 91, null, 30, '1/8', 3.7500, null, 'dal 91° giorno fino al termine della dichiarazione dell''anno della violazione: 3,75%', true),
 ('fino al 31/08/2024', date '1900-01-01', date '2024-08-31', 5, 'b-bis)', 'termine_dichiarazione_successiva', null, null, 30, '1/7', 4.2900, null, 'entro il termine della dichiarazione dell''anno successivo: 4,29%', true),
 ('fino al 31/08/2024', date '1900-01-01', date '2024-08-31', 6, 'b-ter)', 'oltre', null, null, 30, '1/6', 5.0000, null, 'oltre il termine della dichiarazione dell''anno successivo: 5%', true),
 ('fino al 31/08/2024', date '1900-01-01', date '2024-08-31', 7, 'b-quater)', 'dopo_notifica', null, null, 30, '1/5', 6.0000, null, 'dopo la notifica del PVC: 6%, da controllare a mano', false),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 1, 'a)', 'giorni', 1, 14, 12.5, '1/15 per giorno x 1/10', null, 0.0833, 'entro 14 giorni: circa 0,0833% per ogni giorno di ritardo (da 0,08% a 1,17%)', true),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 2, 'a)', 'giorni', 15, 30, 12.5, '1/10', 1.2500, null, 'dal 15° al 30° giorno: 1,25%', true),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 3, 'a-bis)', 'giorni', 31, 90, 12.5, '1/9', 1.3900, null, 'dal 31° al 90° giorno: 1,39%', true),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 4, 'b)', 'termine_dichiarazione', 91, null, 25, '1/8', 3.1300, null, 'dal 91° giorno fino al termine della dichiarazione dell''anno della violazione: 3,13%', true),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 5, 'b-bis)', 'oltre', null, null, 25, '1/7', 3.5700, null, 'oltre il termine della dichiarazione dell''anno della violazione: 3,57%', true),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 6, 'b-quater)', 'dopo_notifica', null, null, 25, '1/6', 4.1600, null, 'schema di atto non preceduto da PVC (solo tributi AdE): 4,16%, da controllare a mano', false),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 7, 'b-quater)', 'dopo_notifica', null, null, 25, '1/5', 5.0000, null, 'dopo il PVC e prima dello schema di atto (solo tributi AdE): 5%, da controllare a mano', false),
 ('dal 01/09/2024', date '2024-09-01', date '9999-12-31', 8, 'b-quater)', 'dopo_notifica', null, null, 25, '1/4', 6.2500, null, 'schema di atto preceduto da PVC (solo tributi AdE): 6,25%, da controllare a mano', false);

insert into public.f24_tassi_interessi (anno, tasso_perc, nota) values (2026, 1.600, 'tasso legale, DM 10/12/2025 (GU n. 289 del 13/12/2025)')
 on conflict (anno) do nothing;

-- Calcolo del ravvedimento in base al periodo: il regime si sceglie con la SCADENZA non rispettata.
-- p_termine_dichiarazione: termine della dichiarazione dell'anno della violazione (se vuoto: 31 ottobre dell'anno successivo, Mod. 770 per le ritenute).
create or replace function public.f24_ravvedimento_calcola(p_importo numeric, p_scadenza date, p_pagamento date, p_termine_dichiarazione date)
returns table(giorni integer, regime text, lettera text, perc_sanzione numeric, sanzione numeric, interessi numeric, totale numeric, fascia text, calcolo_automatico boolean)
language sql stable as $$
  with p as (select greatest(p_pagamento - p_scadenza, 0) as gg,
                    coalesce(p_termine_dichiarazione, make_date(extract(year from p_scadenza)::int + 1, 10, 31)) as term),
  s as (
    select p.gg, p.term, f.* from p
    join lateral (
      select f.* from public.f24_ravvedimento_fasce f
      where p_scadenza between f.violazione_dal and f.violazione_al
        and ((f.fascia = 'giorni' and p.gg between f.giorni_da and f.giorni_a)
          or (f.fascia = 'termine_dichiarazione' and p.gg >= 91 and p_pagamento <= p.term)
          or (f.fascia = 'termine_dichiarazione_successiva' and p_pagamento > p.term and p_pagamento <= p.term + interval '1 year')
          or (f.fascia = 'oltre' and p_pagamento > case when f.regime = 'dal 01/09/2024' then p.term else p.term + interval '1 year' end))
      order by f.ordine limit 1) f on true),
  i as (
    select coalesce(sum(p_importo * t.tasso_perc / 100.0 *
      (least(p_pagamento, make_date(t.anno, 12, 31)) - greatest(p_scadenza, make_date(t.anno, 1, 1) - 1))::numeric
      / (case when (make_date(t.anno, 12, 31) - make_date(t.anno, 1, 1)) = 365 then 366 else 365 end)), 0) as v
    from public.f24_tassi_interessi t
    where t.anno between extract(year from p_scadenza)::int and extract(year from p_pagamento)::int
      and least(p_pagamento, make_date(t.anno, 12, 31)) > greatest(p_scadenza, make_date(t.anno, 1, 1) - 1))
  select s.gg::int, s.regime, s.lettera,
    case when s.perc_per_giorno is not null then round(s.perc_per_giorno * s.gg, 4) else s.perc_sanzione end,
    round(p_importo * case when s.perc_per_giorno is not null then s.perc_per_giorno * s.gg else s.perc_sanzione end / 100.0, 2),
    round(i.v, 2),
    round(p_importo * case when s.perc_per_giorno is not null then s.perc_per_giorno * s.gg else s.perc_sanzione end / 100.0, 2) + round(i.v, 2),
    s.descrizione, s.calcolo_automatico
  from s, i;
$$;

-- La funzione già usata dai controlli F24 ora sceglie il regime dalla scadenza.
create or replace function public.f24_ravvedimento_atteso(p_importo numeric, p_scadenza date, p_pagamento date)
returns table(giorni integer, perc_sanzione numeric, sanzione numeric, interessi numeric, totale numeric, fascia text)
language sql stable as $$
  select c.giorni, c.perc_sanzione, c.sanzione, c.interessi, c.totale, c.regime || ' ' || c.lettera || ' ' || c.fascia
  from public.f24_ravvedimento_calcola(p_importo, p_scadenza, p_pagamento, null) c;
$$;
