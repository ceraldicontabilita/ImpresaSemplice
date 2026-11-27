-- Ritenute: scadenza con fonte e versamenti documentati dalle quietanze 1040.
create or replace view public.ritenute_mese
with (security_invoker = true) as
with mesi as (
  select anno_pagamento as anno, mese_pagamento as mese,
         count(*)::integer as n_fatture, sum(ritenuta)::numeric(12,2) as ritenute_fatture,
         string_agg(fornitore || ' ' || numero, '; ' order by pagata_il, fattura_id) as fatture
  from public.ritenute_fatture
  where pagata_il is not null
  group by anno_pagamento, mese_pagamento
), riscontro as (
  select m.*, t.dovuto as dovuto_f24, t.pagato, t.ultimo_versamento, t.stato as stato_f24,
         t.ravvedimento, coalesce(t.quietanze, 0) as n_quietanze, t.protocolli,
         coalesce(t.scadenza, public.scadenza_ritenuta(m.mese, m.anno, '1040')) as scadenza,
         case when t.scadenza is null then 'Regola del gestionale per il 1040'
              else 'Prospetto Tributi 1040' end as fonte_scadenza
  from mesi m
  left join public.tributi_dovuto_versato t
    on t.codice = '1040' and t.anno = m.anno and t.mese = m.mese
), prove as (
  select r.*, case when n_quietanze > 0 then pagato end as versato_f24
  from riscontro r
)
select anno, mese, n_fatture, ritenute_fatture, fatture, dovuto_f24, versato_f24,
       scadenza, ultimo_versamento, stato_f24, ravvedimento,
       case when versato_f24 is null then 'Versamento da verificare'
            when abs(versato_f24 - ritenute_fatture) <= 0.01 then 'Versato, torna'
            when ravvedimento and versato_f24 > ritenute_fatture
                 and versato_f24 - ritenute_fatture <= ritenute_fatture * 0.1 then 'Versato con ravvedimento'
            else 'Versato, importo diverso' end as esito,
       (versato_f24 - ritenute_fatture)::numeric(12,2) as differenza,
       fonte_scadenza, n_quietanze, protocolli
from prove;
