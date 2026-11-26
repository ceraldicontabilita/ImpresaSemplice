-- Evita che ordini_prezzi_ultimi venga rieseguita una volta per ogni nome nostro.
-- Stessa proiezione e stessi calcoli; la CTE materializzata conserva security_invoker
-- della vista esterna e le policy RLS delle tabelle sottostanti.
create or replace view public.prodotti_acquistati_costi
with (security_invoker = true) as
with prezzi as materialized (
  select nome_nostro_id, prezzo_confronto, data_fattura
  from public.ordini_prezzi_ultimi
  where unita_confronto = '€/kg'
)
select
  n.id as nome_nostro_id,
  n.nome as nome_nostro,
  nullif(replace((regexp_match(n.nome, '([0-9]+(?:[.,][0-9]+)?) g$'))[1], ',', '.'), '')::numeric as grammi_pezzo,
  u.prezzo_confronto as prezzo_kg,
  u.data_fattura as prezzo_del,
  round(nullif(replace((regexp_match(n.nome, '([0-9]+(?:[.,][0-9]+)?) g$'))[1], ',', '.'), '')::numeric / 1000.0 * u.prezzo_confronto, 3) as costo_pezzo,
  p.id as prodotto_id,
  p.nome as prodotto,
  p.prezzo_banco,
  case
    when p.prezzo_banco > 0::numeric then round(p.prezzo_banco - nullif(replace((regexp_match(n.nome, '([0-9]+(?:[.,][0-9]+)?) g$'))[1], ',', '.'), '')::numeric / 1000.0 * u.prezzo_confronto, 2)
    else null::numeric
  end as margine_eur,
  case
    when p.prezzo_banco > 0::numeric then round((p.prezzo_banco - nullif(replace((regexp_match(n.nome, '([0-9]+(?:[.,][0-9]+)?) g$'))[1], ',', '.'), '')::numeric / 1000.0 * u.prezzo_confronto) / p.prezzo_banco * 100::numeric, 1)
    else null::numeric
  end as margine_pct,
  u.prezzo_confronto is not null and u.prezzo_confronto < 2::numeric as prezzo_da_controllare,
  l.prodotto_id is not null as collegato_al_banco
from public.nomi_nostri n
left join prezzi u on u.nome_nostro_id = n.id
left join public.prodotti_nome_nostro l on l.nome_nostro_id = n.id
left join public.prodotti p on p.id = l.prodotto_id
where n.creato_da like 'assistente 17/11/2026 (nomi del catalogo%';
