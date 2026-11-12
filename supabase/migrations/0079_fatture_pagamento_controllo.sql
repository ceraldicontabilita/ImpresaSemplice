-- Controllo del pagamento di ogni fattura ricevuta dal 2026 (regole del vecchio gestionale, §3 «Banca, pagamenti e riconciliazione»).
-- Il metodo del fornitore (cassa, banca, misto) viene dall'anagrafica del titolare e non si deduce mai dalla fattura.
-- Stati:
--  • pagata_in_banca: i collegamenti attivi coprono il dovuto al centesimo;
--  • pagata_in_parte: collegamento parziale;
--  • cassa_dichiarata: fornitore pagato in contanti, dichiarazione del titolare (non c'è un movimento bancario da trovare);
--  • banca_da_collegare: fornitore «banca» e nessun movimento collegato ancora;
--  • misto_da_decidere: metodo «misto»: decide una persona, fattura per fattura;
--  • senza_metodo: fornitore senza metodo (cassa provvisoria, avviso FAT_MP_NON_DEFINITO).
-- Le note di credito non entrano. Il dovuto è il netto da pagare (ritenuta già tolta).

create or replace view public.fatture_pagamento_controllo with (security_invoker = true) as
with m as (
  select partita_iva, public.chiave_nome(nome) as nome_chiave, metodo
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
  left join lateral (select metodo from m where m.partita_iva = f.partita_iva limit 1) mp on true
  left join lateral (select metodo from m where m.partita_iva is null
                      and m.nome_chiave = public.chiave_nome(f.denominazione) limit 1) mn on true
)
select x.id, x.numero, x.data, x.soggetto_id, x.denominazione, x.partita_iva, x.totale, x.dovuto,
       x.collegato, x.metodo,
       case
         when x.collegato >= x.dovuto - 0.005 then 'pagata_in_banca'
         when x.collegato > 0 then 'pagata_in_parte'
         when x.metodo = 'cassa' then 'cassa_dichiarata'
         when x.metodo is null then 'senza_metodo'
         when x.metodo = 'misto' then 'misto_da_decidere'
         else 'banca_da_collegare'
       end as stato
from x;

revoke all on public.fatture_pagamento_controllo from anon;
grant select on public.fatture_pagamento_controllo to authenticated;
