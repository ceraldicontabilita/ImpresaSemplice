-- 0294: conversioni di unità per il costo delle ricette (17/11/2026).
-- Problema: 165 ingredienti di ricetta avevano il «nome nostro» e un prezzo, ma la ricetta usa un'unità diversa
-- (ricetta in grammi, prezzo al litro o a pezzo; ricetta a pezzi, prezzo al chilo).
-- Soluzione: tabella nomi_nostri_conversioni con peso di un pezzo e peso di un litro, SOLO per i casi chiari.
-- Sono valori medi di riferimento, tutti «da confermare» dal titolare. La vista li usa solo con il prezzo di fattura.
-- Non convertiti di proposito (prezzo o unità da sistemare prima): aglio e mirtilli (prezzo al litro assurdo),
-- olio di semi (prezzo di un bidone da 25 l letto come prezzo al litro), bucatini e pasta mista (prezzo a pacco senza peso),
-- gocce di cioccolato (prezzo di un altro prodotto), insalata (cespo contro vaschetta), cocco, vaniglia, succo di limone,
-- sciroppo di zucchero, ananas, peperoncino, sedano.
-- La vista mantiene le stesse colonne; in fondo si aggiungono «convertito» e «conversione_nota».
-- Nessuna parola di cancellazione.

create table if not exists public.nomi_nostri_conversioni (
  nome_nostro_id uuid primary key references public.nomi_nostri(id),
  g_per_pezzo numeric check (g_per_pezzo > 0),
  g_per_litro numeric check (g_per_litro > 0),
  nota text,
  stato text not null default 'da confermare' check (stato in ('da confermare', 'confermato')),
  creato_il timestamptz not null default now()
);
alter table public.nomi_nostri_conversioni enable row level security;
create policy lettura_ammessi on public.nomi_nostri_conversioni for select using ((select public.ammesso()));

with v(nome, gp, gl, nota) as (values
  ('Panna', null::numeric, 1000::numeric,'panna da cucina: circa 1 kg per litro'),
  ('Olio extravergine', null, 915, 'olio di oliva: circa 0,915 kg per litro'),
  ('Passata di pomodoro', null, 1050, 'passata: circa 1,05 kg per litro'),
  ('Maionese', null, 950, 'maionese: circa 0,95 kg per litro'),
  ('Margarina', null, 920, 'margarina: circa 0,92 kg per litro'),
  ('Uova', 55, null, 'un uovo medio-grande sgusciato: circa 55 g'),
  ('Tuorlo', 20, null, 'un tuorlo: circa 20 g'),
  ('Limoni', 120, null, 'un limone: circa 120 g (solo i pezzi, non il succo)'),
  ('Carote', 80, null, 'una carota media: circa 80 g'),
  ('Cipolla', 150, null, 'una cipolla media: circa 150 g'),
  ('Peperoni', 200, null, 'un peperone medio: circa 200 g'),
  ('Lime', 70, null, 'un lime: circa 70 g'),
  ('Ciliegia candita', 5, null, 'una ciliegia candita calibro 18/20: circa 5 g'),
  ('Vanillina', 0.5, null, 'una bustina di vanillina: circa 0,5 g')
), scelti as (
  select distinct on (v.nome) n.id, v.gp, v.gl, v.nota
  from v join public.nomi_nostri n on n.nome = v.nome
  order by v.nome, n.id
)
insert into public.nomi_nostri_conversioni (nome_nostro_id, g_per_pezzo, g_per_litro, nota)
select id, gp, gl, nota from scelti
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
    cv.nota as cv_nota
  from conv c
  left join prezzo p on p.nome_nostro_id = c.nome_nostro_id
  left join listino l on l.nome_nostro_id = c.nome_nostro_id and l.unita_base = c.unita_base
  left join public.nomi_nostri_conversioni cv on cv.nome_nostro_id = c.nome_nostro_id
)
select x.ricetta_id, x.ordine, x.testo, x.nome_nostro_id, x.quantita, x.unita,
  coalesce(x.p_prezzo, x.l_prezzo) as prezzo_confronto,
  coalesce(x.p_unita, '€/' || x.l_unita) as unita_confronto,
  x.p_data as prezzo_del,
  case
    when x.nome_nostro_id is null then 'senza nome nostro'
    when x.quantita is null or lower(coalesce(x.unita, '')) in ('', 'q.b', 'q.b.', 'qb', 'pizzico') then 'quantità non valorizzabile'
    when x.p_id is null and x.l_id is null then 'senza prezzo'
    when x.unita_base is null then 'unità non misurabile'
    when x.p_id is not null and x.unita_base <> x.pu and x.qta_conv is null then 'unità incompatibile'
    when x.p_id is null and x.l_id is not null and x.unita_base <> x.l_unita then 'unità incompatibile'
    when x.p_id is null then 'ok da listino'
    else 'ok'
  end as stato,
  case
    when x.nome_nostro_id is not null and x.quantita is not null and x.unita_base is not null and x.p_id is not null and x.unita_base = x.pu
      then round(x.quantita_base * x.p_prezzo, 4)
    when x.nome_nostro_id is not null and x.quantita is not null and x.unita_base is not null and x.p_id is not null and x.qta_conv is not null
      then round(x.qta_conv * x.p_prezzo, 4)
    when x.nome_nostro_id is not null and x.quantita is not null and x.unita_base is not null and x.p_id is null and x.l_id is not null and x.unita_base = x.l_unita
      then round(x.quantita_base * x.l_prezzo, 4)
    else null
  end as costo,
  case when x.p_id is not null then 'fattura' when x.l_id is not null then 'listino' else null end as fonte_prezzo,
  (x.p_id is not null and x.qta_conv is not null) as convertito,
  case when x.p_id is not null and x.qta_conv is not null then x.cv_nota || ' (' || x.cv_stato || ')' else null end as conversione_nota
from x;
