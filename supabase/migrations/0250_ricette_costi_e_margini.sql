-- 0250: costo delle ricette e margine (motore unico). Idea dal pacchetto «Lotti, ricette e prezzi» del vecchio gestionale (13/11/2026):
-- costo teorico = dosi × ultimo prezzo di acquisto del «nome nostro»; costo a pezzo; margine sul prezzo al banco.
-- Regole (decise qui, senza copiare dati dal vecchio gestionale):
--  * il costo si calcola solo per gli ingredienti che hanno un «nome nostro», un prezzo di acquisto e un'unità compatibile (g/kg con €/kg, ml/l con €/l, pz con €/pz);
--  * gli altri ingredienti NON valgono zero: restano fuori e la ricetta è segnata «parziale»; il margine di una ricetta parziale è sovrastimato e va letto con questo avviso;
--  * «q.b.», pizzico, bustina, spicchio ecc. non sono valorizzabili;
--  * variante (extra per pezzo): costo = costo della dose della base ÷ pezzi + ingredienti della variante;
--  * la bagna (g per pezzo) non è ancora conteggiata: la ricetta resta «parziale» e c'è il flag;
--  * il margine non è l'utile netto: sono solo i costi delle materie prime.
-- Nessuna parola di cancellazione: solo create or replace.

create or replace view public.ricette_ingredienti_costo with (security_invoker = true) as
with prezzo as (
  select distinct on (nome_nostro_id)
         nome_nostro_id, prezzo_confronto, unita_confronto, data_fattura
    from public.ordini_prezzi_ultimi
   where nome_nostro_id is not null and prezzo_confronto is not null and unita_confronto is not null
   order by nome_nostro_id, data_fattura desc nulls last
), conv as (
  select i.ricetta_id, i.ordine, i.testo, i.nome_nostro_id, i.quantita, i.unita,
         case lower(coalesce(i.unita, ''))
           when 'g' then 'kg' when 'kg' then 'kg'
           when 'ml' then 'l'  when 'l' then 'l'
           when 'pz' then 'pz'
         end as unita_base,
         case lower(coalesce(i.unita, ''))
           when 'g' then i.quantita / 1000.0 when 'kg' then i.quantita
           when 'ml' then i.quantita / 1000.0 when 'l' then i.quantita
           when 'pz' then i.quantita
         end as quantita_base
    from public.ricette_ingredienti i
)
select c.ricetta_id, c.ordine, c.testo, c.nome_nostro_id, c.quantita, c.unita,
       p.prezzo_confronto, p.unita_confronto, p.data_fattura as prezzo_del,
       case
         when c.nome_nostro_id is null then 'senza nome nostro'
         when c.quantita is null or lower(coalesce(c.unita, '')) in ('', 'q.b', 'q.b.', 'qb', 'pizzico') then 'quantità non valorizzabile'
         when p.nome_nostro_id is null then 'senza prezzo'
         when c.unita_base is null then 'unità non misurabile'
         when c.unita_base <> replace(p.unita_confronto, '€/', '') then 'unità incompatibile'
         else 'ok'
       end as stato,
       case
         when c.nome_nostro_id is not null and c.quantita is not null and c.unita_base is not null
              and p.nome_nostro_id is not null and c.unita_base = replace(p.unita_confronto, '€/', '')
           then round(c.quantita_base * p.prezzo_confronto, 4)
       end as costo
  from conv c
  left join prezzo p on p.nome_nostro_id = c.nome_nostro_id;

comment on view public.ricette_ingredienti_costo is
  'Costo di ogni ingrediente di ricetta (per una dose): ultimo prezzo di acquisto del nome nostro; stato «ok» oppure il motivo per cui non è valorizzato.';

create or replace view public.ricette_costi with (security_invoker = true) as
with dir as (
  select ricetta_id, count(*) as n_tot, count(*) filter (where stato = 'ok') as n_ok,
         coalesce(sum(costo) filter (where stato = 'ok'), 0) as costo,
         count(*) filter (where stato = 'senza nome nostro') as n_senza_nome,
         count(*) filter (where stato = 'senza prezzo') as n_senza_prezzo,
         count(*) filter (where stato in ('unità incompatibile', 'unità non misurabile', 'quantità non valorizzabile')) as n_altro
    from public.ricette_ingredienti_costo group by ricetta_id
), comp as (
  select rb.ricetta_id,
         coalesce(sum(d.costo * rb.quantita) filter (where rb.unita = 'dose'), 0) as costo_dose,
         count(*) filter (where rb.unita <> 'dose' or d.n_tot is null or d.n_ok < d.n_tot) as n_non_ok
    from public.ricette_basi rb left join dir d on d.ricetta_id = rb.base_id
   group by rb.ricetta_id
)
select r.id as ricetta_id, r.nome, r.semilavorato, r.nascosta, b.nome as base_nome,
       coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0)) as pezzi_per_dose,
       r.peso_pezzo_g,
       coalesce(d.n_tot, 0) as ingredienti_totali, coalesce(d.n_ok, 0) as ingredienti_valorizzati,
       coalesce(d.n_senza_nome, 0) as senza_nome_nostro, coalesce(d.n_senza_prezzo, 0) as senza_prezzo, coalesce(d.n_altro, 0) as non_valorizzabili,
       (r.base_id is not null and r.extra_per = 'pezzo') as e_variante,
       round(case when r.base_id is not null and r.extra_per = 'pezzo' then coalesce(db.costo, 0)
                  else coalesce(d.costo, 0) + coalesce(c.costo_dose, 0) end, 4) as costo_dose,
       round(case
               when coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0)) is null then null
               when r.base_id is not null and r.extra_per = 'pezzo'
                 then coalesce(db.costo, 0) / coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0)) + coalesce(d.costo, 0)
               else (coalesce(d.costo, 0) + coalesce(c.costo_dose, 0)) / coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0))
             end, 4) as costo_pezzo,
       (coalesce(r.bagna_pezzo_g, b.bagna_pezzo_g) is not null) as bagna_non_conteggiata,
       (coalesce(d.n_tot, 0) + coalesce(db.n_tot, 0) > 0
        and coalesce(d.n_ok, 0) = coalesce(d.n_tot, 0)
        and (r.base_id is null or r.extra_per <> 'pezzo' or (db.n_tot > 0 and db.n_ok = db.n_tot))
        and coalesce(c.n_non_ok, 0) = 0
        and coalesce(r.bagna_pezzo_g, b.bagna_pezzo_g) is null) as completo,
       pr.id as prodotto_id, pr.nome as prodotto_nome, pr.prezzo_banco
  from public.ricette r
  left join public.ricette b on b.id = r.base_id
  left join dir d on d.ricetta_id = r.id
  left join dir db on db.ricetta_id = r.base_id
  left join comp c on c.ricetta_id = r.id
  left join lateral (select p.id, p.nome, p.prezzo_banco from public.prodotti p where p.ricetta_id = r.id order by p.id limit 1) pr on true;

comment on view public.ricette_costi is
  'Costo per dose e per pezzo di ogni ricetta, con avviso «completo» (tutti gli ingredienti valorizzati). Il margine non è l''utile netto.';

-- margine sul prezzo al banco (in una vista a parte, così il calcolo del costo resta uno solo)
create or replace view public.ricette_margini with (security_invoker = true) as
select c.*,
       case when c.prezzo_banco is not null and c.prezzo_banco > 0 and c.costo_pezzo is not null
            then round(c.prezzo_banco - c.costo_pezzo, 2) end as margine_eur,
       case when c.prezzo_banco is not null and c.prezzo_banco > 0 and c.costo_pezzo is not null
            then round((c.prezzo_banco - c.costo_pezzo) / c.prezzo_banco * 100, 1) end as margine_pct
  from public.ricette_costi c;

comment on view public.ricette_margini is
  'Margine sul prezzo al banco: (prezzo banco − costo a pezzo) ÷ prezzo banco. Se «completo» è falso il costo è parziale e il margine è sovrastimato. Non è l''utile netto.';
