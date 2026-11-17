-- 0291: vista per la pagina «Costi acquistati» (17/11/2026): tutti i nomi nostri del catalogo Acquaviva/Vandemoortele (0277) con costo a pezzo
-- (ultimo prezzo di fattura €/kg × grammi del pezzo, grammi presi dalla fine del nome, es. «… 95 g»), e dove c'è il prodotto del banco collegato (0287) prezzo e margine.
-- Un prezzo sotto 2 €/kg è segnato «da controllare» (errore di scrittura in fattura, come «494KG» al posto di 4,94 kg). Il margine non è l'utile netto.
create or replace view public.prodotti_acquistati_costi with (security_invoker = true) as
select n.id as nome_nostro_id, n.nome as nome_nostro,
       nullif(replace((regexp_match(n.nome, '(\d+(?:[.,]\d+)?) g$'))[1], ',', '.'), '')::numeric as grammi_pezzo,
       u.prezzo_confronto as prezzo_kg, u.data_fattura as prezzo_del,
       round(nullif(replace((regexp_match(n.nome, '(\d+(?:[.,]\d+)?) g$'))[1], ',', '.'), '')::numeric / 1000.0 * u.prezzo_confronto, 3) as costo_pezzo,
       p.id as prodotto_id, p.nome as prodotto, p.prezzo_banco,
       case when p.prezzo_banco > 0 then round(p.prezzo_banco - nullif(replace((regexp_match(n.nome, '(\d+(?:[.,]\d+)?) g$'))[1], ',', '.'), '')::numeric / 1000.0 * u.prezzo_confronto, 2) end as margine_eur,
       case when p.prezzo_banco > 0 then round((p.prezzo_banco - nullif(replace((regexp_match(n.nome, '(\d+(?:[.,]\d+)?) g$'))[1], ',', '.'), '')::numeric / 1000.0 * u.prezzo_confronto) / p.prezzo_banco * 100, 1) end as margine_pct,
       (u.prezzo_confronto is not null and u.prezzo_confronto < 2) as prezzo_da_controllare,
       (l.prodotto_id is not null) as collegato_al_banco
  from public.nomi_nostri n
  left join public.ordini_prezzi_ultimi u on u.nome_nostro_id = n.id and u.unita_confronto = '€/kg'
  left join public.prodotti_nome_nostro l on l.nome_nostro_id = n.id
  left join public.prodotti p on p.id = l.prodotto_id
 where n.creato_da like 'assistente 17/11/2026 (nomi del catalogo%';
comment on view public.prodotti_acquistati_costi is 'Costo a pezzo dei prodotti Acquaviva/Vandemoortele acquistati (da fattura) e, dove collegato, prezzo al banco e margine. Il margine non è l''utile netto.';
