-- 0307: acqua di rubinetto senza costo, tuorli e albumi con il prezzo di fattura (18/11/2026).
-- 1) tabella nomi_nostri_senza_costo: i nomi nostri che nelle ricette non hanno costo (oggi solo «Acqua», acqua di rubinetto). La vista
--    ricette_ingredienti_costo li segna «ok» con costo 0 e fonte «senza costo» (se l'unità è misurabile; «q.b.» resta non valorizzabile).
--    L'acqua minerale, di rose e di fiori d'arancio NON sono «Acqua» (regole di 0306). Da confermare con il titolare (promemoria 59).
-- 2) i tuorli di ricetta puntano al nome «Tuorlo» (prezzo di fattura per kg, 20 g a tuorlo) e le fatture dei tuorli e degli albumi pastorizzati
--    sono sotto «Tuorlo» e «Albumi» (prima erano in «Uova pastorizzate»); un albume = 33 g.
-- Nessuna parola di cancellazione.

create table if not exists public.nomi_nostri_senza_costo (
  nome_nostro_id uuid primary key references public.nomi_nostri(id), nota text, creato_il timestamptz not null default now()
);
alter table public.nomi_nostri_senza_costo enable row level security;
create policy lettura_ammessi on public.nomi_nostri_senza_costo for select using ((select public.ammesso()));

insert into public.nomi_nostri_senza_costo (nome_nostro_id, nota)
select n.id, 'acqua di rubinetto: costo trascurabile'
from public.nomi_nostri n where lower(btrim(n.nome)) = 'acqua' order by n.creato_il limit 1
on conflict (nome_nostro_id) do nothing;

create or replace view public.ricette_ingredienti_costo as
with prezzo as (
  select distinct on (nome_nostro_id) nome_nostro_id, prezzo_confronto, unita_confronto, data_fattura
  from public.ordini_prezzi_ultimi
  where nome_nostro_id is not null and prezzo_confronto is not null and unita_confronto is not null
  order by nome_nostro_id, data_fattura desc nulls last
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
    when x.sc_id is not null and x.unita_base is not null then 'ok'
    when x.p_id is null and x.l_id is null then 'senza prezzo'
    when x.unita_base is null then 'unità non misurabile'
    when x.p_id is not null and x.unita_base <> x.pu and x.qta_conv is null then 'unità incompatibile'
    when x.p_id is null and x.l_id is not null and x.unita_base <> x.l_unita then 'unità incompatibile'
    when x.p_id is null then 'ok da listino'
    else 'ok'
  end as stato,
  case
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

-- tuorli e albumi
update public.articoli_fornitore a
   set nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'albumi' order by creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (albume pastorizzato)'
 where a.descrizione ~* '^eurovo albume';

update public.articoli_fornitore a
   set nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'tuorlo' order by creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (tuorlo pastorizzato)'
 where a.descrizione ~* '^tuorlo (plus|d.uovo pastorizzato)|^elite tuorlo da allevamento';

update public.ricette_ingredienti i
   set nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'tuorlo' order by creato_il limit 1)
 where i.nome_nostro_id in (select id from public.nomi_nostri where lower(btrim(nome)) in ('tuorli d''uovo', 'tuorlo d uovo', 'tuorlo da allevamento'));

insert into public.nomi_nostri_conversioni (nome_nostro_id, g_per_pezzo, nota)
select n.id, 33, 'un albume: circa 33 g'
from public.nomi_nostri n where lower(btrim(n.nome)) = 'albumi' order by n.creato_il limit 1
on conflict (nome_nostro_id) do nothing;
