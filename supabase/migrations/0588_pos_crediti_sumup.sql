-- 0588: credito verso il gestore POS, parte SumUp (voce 4 dell'ordine di costruzione: «chiusura POS serale e credito verso il gestore»), su richiesta del titolare (21/11/2026).
-- Il POS SumUp arriva dalle API (incassi_pos_giornalieri) e SumUp accredita il giorno dopo (movimenti_sumup, «SUMUP PID…»), meno la commissione (nel 2026 circa lo 0,86 %).
-- Credito aperto = incassato SumUp non ancora accreditato. Stati: accreditato / in_attesa (il resoconto SumUp non arriva ancora a quel giorno) / mancante (il resoconto copre il giorno ma non c'è l'accredito).
-- La chiusura POS serale scritta a mano e il versamento a mano NON si costruiscono: nel nuovo i dati arrivano da soli (API SumUp, estratto BPM: il versamento in banca esce dalla cassa da sé, vedi prima_nota_cassa_libro) e Inserisci non accetta più corrispettivi né versamenti (0575).
create or replace view public.pos_crediti_sumup with (security_invoker = true) as
with u as (select max(data) as ultimo from public.movimenti_sumup where importo > 0),
v as (select i.data, i.importo as vendite from public.incassi_pos_giornalieri i where i.circuito = 'SUMUP')
select v.data, v.vendite, (v.data + 1) as atteso_il,
       p.importo as accreditato, p.data as accreditato_il,
       case when p.importo is not null then round(v.vendite - p.importo, 2) end as commissione,
       case when p.importo is not null then round((v.vendite - p.importo) / nullif(v.vendite, 0) * 100, 2) end as commissione_perc,
       case when p.importo is not null then 'accreditato' when v.data + 1 <= u.ultimo then 'mancante' else 'in_attesa' end as stato,
       case when p.importo is null then v.vendite else 0 end as credito_aperto
from v cross join u
left join lateral (select sum(m.importo) as importo, min(m.data) as data from public.movimenti_sumup m where m.importo > 0 and m.data = v.data + 1) p on true;
alter view public.pos_crediti_sumup set (security_invoker = true);
grant select on public.pos_crediti_sumup to authenticated;
