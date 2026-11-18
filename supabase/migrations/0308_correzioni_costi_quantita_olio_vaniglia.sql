-- 0308: tre correzioni ai costi delle ricette (18/11/2026), trovate controllando i costi più alti.
-- 1) quantità assurde nelle ricette (250 kg di burro, 750 kg di zucchero, 300 kg di semola: errori di battitura, probabilmente grammi): con kg o l
--    oltre 30 lo stato è «quantità da controllare» e il costo non conta.
-- 2) prezzo corretto: la fattura dell'olio di semi dice «L.25» (bidone da 25 l) con prezzo 42 € per bidone, letto come 42 €/l.
--    Tabella nomi_nostri_prezzo_corretto: 42 / 25 = 1,68 €/l (ultima fattura). Vale al posto del prezzo di fattura letto male.
-- 3) vaniglia: «liquore alla vaniglia» non è vaniglia pura; aroma, essenza ed estratto di vaniglia vanno su «aroma vaniglia» (la vaniglia
--    pura costa 185 €/kg).
-- Nessuna parola di cancellazione.

create table if not exists public.nomi_nostri_prezzo_corretto (
  nome_nostro_id uuid primary key references public.nomi_nostri(id), prezzo numeric not null, unita text not null check (unita in ('€/kg', '€/l', '€/pz')),
  motivo text, creato_il timestamptz not null default now()
);
alter table public.nomi_nostri_prezzo_corretto enable row level security;
create policy lettura_ammessi on public.nomi_nostri_prezzo_corretto for select using ((select public.ammesso()));

insert into public.nomi_nostri_prezzo_corretto (nome_nostro_id, prezzo, unita, motivo)
select n.id, 1.68, '€/l', 'fattura «olio semi girasole L.25»: 42 € per bidone da 25 l letti come 42 €/l; 42 / 25 = 1,68 €/l'
from public.nomi_nostri n where lower(btrim(n.nome)) = 'olio di semi' order by n.creato_il limit 1
on conflict (nome_nostro_id) do nothing;

update public.ricette_ingredienti
   set nome_nostro_id = null
 where lower(btrim(testo)) like 'liquore alla vaniglia%'
   and nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'vaniglia' order by creato_il limit 1);

update public.ricette_ingredienti
   set nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'aroma vaniglia' order by creato_il limit 1)
 where lower(btrim(testo)) ~ '^(aroma di vaniglia|essenza di vaniglia|estratto di vaniglia|vaniglia estratto)'
   and nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'vaniglia' order by creato_il limit 1);

create or replace view public.ricette_ingredienti_costo as
with prezzo_f as (
  select distinct on (nome_nostro_id) nome_nostro_id, prezzo_confronto, unita_confronto, data_fattura
  from public.ordini_prezzi_ultimi
  where nome_nostro_id is not null and prezzo_confronto is not null and unita_confronto is not null
  order by nome_nostro_id, data_fattura desc nulls last
), prezzo as (
  select nome_nostro_id, prezzo_confronto, unita_confronto, data_fattura from prezzo_f
  where nome_nostro_id not in (select nome_nostro_id from public.nomi_nostri_prezzo_corretto)
  union all
  select nome_nostro_id, prezzo, unita, null::date from public.nomi_nostri_prezzo_corretto
), listino as (
  select nome_nostro_id, unita_base, round(avg(prezzo_base), 4) as prezzo_base
  from public.listini_righe
  where nome_nostro_id is not null and prezzo_base is not null and unita_base is not null
  group by nome_nostro_id, unita_base
), conv as (
  select i.ricetta_id, i.ordine, i.testo, i.nome_nostro_id, i.quantita, i.unita,
    case lower(coalesce(i.unita, ''))
      when 'g' then 'kg' when 'kg' then 'kg' when 'ml' then 'l' when 'l' then 'l' when 'pz' then 'pz'
      else null end as unita_base,
    case lower(coalesce(i.unita, ''))
      when 'g' then i.quantita / 1000.0 when 'kg' then i.quantita
      when 'ml' then i.quantita / 1000.0 when 'l' then i.quantita
      when 'pz' then i.quantita
      else null end as quantita_base
  from public.ricette_ingredienti i
), x as (
  select c.*, p.nome_nostro_id as p_id, p.prezzo_confronto as p_prezzo, p.unita_confronto as p_unita, p.data_fattura as p_data,
    l.nome_nostro_id as l_id, l.prezzo_base as l_prezzo, l.unita_base as l_unita,
    replace(p.unita_confronto, '€/', '') as pu,
    cv.stato as cv_stato,
    case
      when p.nome_nostro_id is null or c.unita_base is null or c.quantita_base is null then null
      when c.unita_base = replace(p.unita_confronto, '€/', '') then null
      when c.unita_base = 'kg' and replace(p.unita_confronto, '€/', '') = 'l'  and cv.g_per_litro is not null then c.quantita_base * 1000.0 / cv.g_per_litro
      when c.unita_base = 'l'  and replace(p.unita_confronto, '€/', '') = 'kg' and cv.g_per_litro is not null then c.quantita_base * cv.g_per_litro / 1000.0
      when c.unita_base = 'pz' and replace(p.unita_confronto, '€/', '') = 'kg' and cv.g_per_pezzo is not null then c.quantita_base * cv.g_per_pezzo / 1000.0
      when c.unita_base = 'kg' and replace(p.unita_confronto, '€/', '') = 'pz' and cv.g_per_pezzo is not null then c.quantita_base * 1000.0 / cv.g_per_pezzo
      else null end as qta_conv,
    cv.nota as cv_nota,
    sc.nome_nostro_id as sc_id
  from conv c
  left join prezzo p on p.nome_nostro_id = c.nome_nostro_id
  left join listino l on l.nome_nostro_id = c.nome_nostro_id and l.unita_base = c.unita_base
  left join public.nomi_nostri_conversioni cv on cv.nome_nostro_id = c.nome_nostro_id
  left join public.nomi_nostri_senza_costo sc on sc.nome_nostro_id = c.nome_nostro_id
)
select x.ricetta_id, x.ordine, x.testo, x.nome_nostro_id, x.quantita, x.unita,
  coalesce(x.p_prezzo, x.l_prezzo, case when x.sc_id is not null then 0 end) as prezzo_confronto,
  coalesce(x.p_unita, '€/' || x.l_unita, case when x.sc_id is not null then '€/l' end) as unita_confronto,
  x.p_data as prezzo_del,
  case
    when x.nome_nostro_id is null then 'senza nome nostro'
    when x.quantita is null or lower(coalesce(x.unita, '')) in ('', 'q.b', 'q.b.', 'qb', 'pizzico') then 'quantità non valorizzabile'
    when lower(coalesce(x.unita, '')) in ('kg', 'l') and x.quantita > 30 then 'quantità da controllare'
    when x.sc_id is not null and x.unita_base is not null then 'ok'
    when x.p_id is null and x.l_id is null then 'senza prezzo'
    when x.unita_base is null then 'unità non misurabile'
    when x.p_id is not null and x.unita_base <> x.pu and x.qta_conv is null then 'unità incompatibile'
    when x.p_id is null and x.l_id is not null and x.unita_base <> x.l_unita then 'unità incompatibile'
    when x.p_id is null then 'ok da listino'
    else 'ok'
  end as stato,
  case
    when lower(coalesce(x.unita, '')) in ('kg', 'l') and x.quantita > 30 then null
    when x.sc_id is not null and x.quantita is not null and x.unita_base is not null then 0
    when x.nome_nostro_id is not null and x.quantita is not null and x.unita_base is not null and x.p_id is not null and x.unita_base = x.pu
      then round(x.quantita_base * x.p_prezzo, 4)
    when x.nome_nostro_id is not null and x.quantita is not null and x.unita_base is not null and x.p_id is not null and x.qta_conv is not null
      then round(x.qta_conv * x.p_prezzo, 4)
    when x.nome_nostro_id is not null and x.quantita is not null and x.unita_base is not null and x.p_id is null and x.l_id is not null and x.unita_base = x.l_unita
      then round(x.quantita_base * x.l_prezzo, 4)
    else null
  end as costo,
  case when x.sc_id is not null and x.unita_base is not null then 'senza costo' when x.p_id is not null then 'fattura' when x.l_id is not null then 'listino' else null end as fonte_prezzo,
  (x.p_id is not null and x.qta_conv is not null) as convertito,
  case when x.p_id is not null and x.qta_conv is not null then x.cv_nota || ' (' || x.cv_stato || ')' else null end as conversione_nota
from x;
