-- 0317: pulizia (18/11/2026, revisione del codice di questa sessione).
-- 1) La vista ricette_ingredienti_costo non ignora più i prezzi sotto 0,05 €/l: era una rete di sicurezza messa con la 0310 quando i codici di lotto
--    delle fatture della frutta venivano letti come litri; la causa è corretta alla radice (0311, 0312, 0313) e oggi nessun ingrediente con nome nostro
--    ha quel prezzo (restano 4 righe non alimentari). Tenerla nascondeva eventuali prezzi sbagliati futuri invece di mostrarli.
-- 2) Commenti sulle funzioni che tolgono il lotto, per non confonderle: nome_senza_lotto serve al NOME mostrato (taglia da «Lotto» o dal codice L.xxx
--    fino alla fine), descr_senza_lotto serve al CALCOLO del prezzo (toglie solo il codice, anche dentro la parola, per esempio «…-L8M»: 8 metri, non 8 litri).
--    Non sono doppioni: provato che togliere descr_senza_lotto da prezzo_confronto cambierebbe un prezzo (il nastro «-L8M»).
-- Nessuna parola di cancellazione o revoca.

comment on function public.nome_senza_lotto(text) is 'Nome dell''articolo senza lotto: toglie «// …», «LOTTO …» e i codici «L.xxx» dall''inizio del codice fino alla fine. Serve al nome mostrato e alla chiave dell''articolo (0313).';
comment on function public.lotto_da_descrizione(text) is 'Il lotto scritto nella descrizione della riga di fattura (dopo «LOTTO» o il codice «L.xxx»), oppure vuoto. Usata dalla vista fatture_righe_nome_lotto (0313).';
comment on function public.descr_senza_lotto(text) is 'Descrizione senza il solo codice di lotto (anche dentro la parola, per esempio «-L8M»), usata da prezzo_confronto() per non leggere i codici come litri (0311, 0312). Diversa da nome_senza_lotto: non taglia il resto della descrizione.';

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

alter view public.ricette_ingredienti_costo set (security_invoker = true);
