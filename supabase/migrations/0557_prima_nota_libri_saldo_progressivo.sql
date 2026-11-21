-- 0557: Prima nota «come la vecchia» (richiesta del titolare, 21/11/2026): righe dalla più recente, colonne Entrate / Uscite / Saldo progressivo, corrispettivi
-- nella cassa, testi corti. Tre viste (security invoker, il saldo si calcola sommando le righe in ordine di data):
--  prima_nota_cassa_libro: corrispettivi contanti (entrata), pagamenti in contanti dichiarati (prima_nota registro cassa), versamenti in banca (uscita dalla cassa).
--    Saldo = riporto 2026 (cassa_riporti) + somme: coincide con cassa_saldo_giornaliero a fine giornata.
--  prima_nota_banca_libro: tutti i movimenti del conto Banco BPM 5462 con fornitore e fatture collegate (banca_collegamenti).
--    Saldo = saldo iniziale del primo estratto (20.316,00 al 30/09/2020) + somme: a fine estratto coincide con il saldo ufficiale (1.000,09 al 18/11/2026).
--  prima_nota_sumup_libro: registro del conto SumUp (movimenti_sumup, resoconto del 16/11/2026): versamenti SumUp, giroconti verso BPM, bonifici con causale o fattura.
--    Saldo = somma dei movimenti (al 16/11/2026: 5.191,99).
-- Dentro lo stesso giorno l'ordine è: entrate, poi uscite; il saldo di fine giornata è esatto, quelli intermedi seguono l'ordine mostrato.
create or replace view public.prima_nota_cassa_libro with (security_invoker = true) as
with ap as (select coalesce((select r.importo from public.cassa_riporti r where r.anno = 2026 and r.annullato_il is null), 0) as v),
r as (
  select c.data, 1 as ordine, 'corrispettivi'::text as tipo, null::text as fornitore, 'Corrispettivi contanti'::text as dettaglio,
         sum(c.pagato_contanti)::numeric as importo, 0::bigint as chiave, null::text as nota, null::text as esito
  from public.corrispettivi c where c.data >= date '2026-01-01' group by c.data having sum(c.pagato_contanti) <> 0
  union all
  select p.data, 2, 'pagamento', s.denominazione, 'Fattura ' || coalesce(f.numero, '–') || coalesce(' · ' || p.metodo, ''), p.importo, p.id, p.nota, p.esito
  from public.prima_nota p left join public.fatture f on f.id = p.fattura_id left join public.soggetti s on s.id = f.soggetto_id
  where p.registro = 'cassa' and p.annullato_il is null and p.data >= date '2026-01-01'
  union all
  select m.data_contabile, 3, 'versamento', null, 'Versamento in banca', -m.importo, m.id, left(m.descrizione, 160), null
  from public.movimenti_banca m
  where m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738' and m.descrizione ilike '%vers%contanti%' and m.data_contabile >= date '2026-01-01'
)
select row_number() over (order by r.data, r.ordine, r.chiave) as seq, r.data, r.tipo, r.fornitore, r.dettaglio,
       greatest(r.importo, 0) as entrata, greatest(-r.importo, 0) as uscita,
       ((select v from ap) + sum(r.importo) over (order by r.data, r.ordine, r.chiave rows between unbounded preceding and current row))::numeric(14,2) as saldo,
       r.nota, r.esito
from r;

create or replace view public.prima_nota_banca_libro with (security_invoker = true) as
with ap as (select e.saldo_iniziale as v from public.estratti e where e.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738' order by e.data_inizio limit 1),
m as (
  select mb.id, mb.data_contabile as data, mb.importo, mb.descrizione, e.data_inizio, mb.riga
  from public.movimenti_banca mb join public.estratti e on e.id = mb.estratto_id
  where mb.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'
)
select row_number() over (order by m.data, m.data_inizio, m.riga, m.id) as seq, m.id as movimento_id, m.data,
       left(m.descrizione, 160) as descrizione,
       (select string_agg(distinct s.denominazione, ' / ') from public.banca_collegamenti b join public.fatture f on f.id = b.fattura_id
         join public.soggetti s on s.id = f.soggetto_id where b.movimento_id = m.id and b.annullato_il is null) as fornitore,
       (select string_agg(distinct f.numero, ', ') from public.banca_collegamenti b join public.fatture f on f.id = b.fattura_id
         where b.movimento_id = m.id and b.annullato_il is null) as fatture,
       greatest(m.importo, 0) as entrata, greatest(-m.importo, 0) as uscita,
       ((select v from ap) + sum(m.importo) over (order by m.data, m.data_inizio, m.riga, m.id rows between unbounded preceding and current row))::numeric(14,2) as saldo
from m;

create or replace view public.prima_nota_sumup_libro with (security_invoker = true) as
select row_number() over (order by m.data, (m.importo < 0), m.codice) as seq, m.codice, m.data,
       case when m.importo > 0 and (m.riferimento ilike '%payout%' or m.riferimento ilike 'sumup pid%') then 'Versamento SumUp'
            when m.importo > 0 then 'Altra entrata'
            when m.riferimento ilike 'ceraldi group srl%' then 'Giroconto verso Banco BPM'
            else regexp_replace(m.riferimento, '\s+IT[0-9]{2}[A-Z0-9]{11,30}\s*$', '') end as descrizione,
       case when m.importo < 0 and m.riferimento not ilike 'ceraldi group srl%'
            then coalesce((select string_agg('Fattura ' || coalesce(f.numero, '–'), ', ') from public.prima_nota p join public.fatture f on f.id = p.fattura_id
                           where p.registro = 'sumup' and p.annullato_il is null and p.data = m.data and p.importo = m.importo),
                          (select b.causale from public.sumup_bonifici_inviati b where b.data_pagamento = m.data and b.importo = -m.importo order by b.beneficiario limit 1)) end as dettaglio,
       greatest(m.importo, 0) as entrata, greatest(-m.importo, 0) as uscita,
       sum(m.importo) over (order by m.data, (m.importo < 0), m.codice rows between unbounded preceding and current row)::numeric(14,2) as saldo
from public.movimenti_sumup m;

alter view public.prima_nota_cassa_libro set (security_invoker = true);
alter view public.prima_nota_banca_libro set (security_invoker = true);
alter view public.prima_nota_sumup_libro set (security_invoker = true);
grant select on public.prima_nota_cassa_libro, public.prima_nota_banca_libro, public.prima_nota_sumup_libro to authenticated;
