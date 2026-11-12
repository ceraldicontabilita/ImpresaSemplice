-- Il controllo del pagamento delle fatture ricevute usa prima l'anagrafica fornitori del vecchio gestionale
-- (fornitori_anagrafica, esportazione del 12/11/2026) e, dove manca, il file di settembre (fornitori_metodi_pagamento).
-- Nuovo stato: non_da_pagare (metodo «non si paga», per esempio TIM e Manzoni). Il resto è come nella 0079.

create or replace view public.fatture_pagamento_controllo with (security_invoker = true) as
with m as (
  select partita_iva, public.chiave_nome(nome) as nome_chiave, metodo, 1 as priorita
  from public.fornitori_anagrafica
  where metodo is not null
  union all
  select partita_iva, public.chiave_nome(nome), metodo, 2
  from public.fornitori_metodi_pagamento
),
f as (
  select f.id, f.numero, f.data, f.soggetto_id, s.denominazione, s.partita_iva, f.totale,
         coalesce(f.netto_da_pagare, f.totale) as dovuto,
         coalesce((select sum(b.importo) from public.banca_collegamenti b
                    where b.fattura_id = f.id and b.annullato_il is null), 0) as collegato
  from public.fatture f
  join public.soggetti s on s.id = f.soggetto_id
  where f.verso = 'ricevuta' and f.data >= date '2026-01-01' and not coalesce(f.nota_credito, false)
),
x as (
  select f.*, coalesce(mp.metodo, mn.metodo) as metodo
  from f
  left join lateral (select metodo from m where m.partita_iva = f.partita_iva order by priorita limit 1) mp on true
  left join lateral (select metodo from m where m.partita_iva is null
                      and m.nome_chiave = public.chiave_nome(f.denominazione) order by priorita limit 1) mn on true
)
select x.id, x.numero, x.data, x.soggetto_id, x.denominazione, x.partita_iva, x.totale, x.dovuto,
       x.collegato, x.metodo,
       case
         when x.collegato >= x.dovuto - 0.005 then 'pagata_in_banca'
         when x.collegato > 0 then 'pagata_in_parte'
         when x.metodo = 'non si paga' then 'non_da_pagare'
         when x.metodo = 'cassa' then 'cassa_dichiarata'
         when x.metodo is null then 'senza_metodo'
         when x.metodo = 'misto' then 'misto_da_decidere'
         else 'banca_da_collegare'
       end as stato
from x;

revoke all on public.fatture_pagamento_controllo from anon;
grant select on public.fatture_pagamento_controllo to authenticated;
