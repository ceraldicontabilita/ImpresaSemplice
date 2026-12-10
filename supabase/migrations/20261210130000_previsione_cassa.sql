-- Previsione di cassa (logica «operazioni previste» di Dolibarr): tutte le uscite note con la loro scadenza.
create or replace view public.previsione_cassa with (security_invoker = true) as
select s.scadenza, 'Fattura fornitore'::text as origine,
       (coalesce(p.fornitore, '') || ' · fatt. ' || coalesce(p.numero, ''))::text as titolo,
       s.importo::numeric as importo, 'fattura'::text as tipo, p.id::text as riferimento
from public.fatture_scadenze s
join public.fatture_da_pagare p on p.id = s.fattura_id
where p.stato not in ('storico_pagata_da_verificare', 'saldo_cumulativo_documentato')
union all
select c.scadenza, c.origine::text, c.titolo::text, c.importo::numeric,
       case c.origine when 'Mutui' then 'mutui' when 'Tributi' then 'tributi' else 'altro' end, null::text
from public.calendario_scadenze c
where c.importo is not null and c.importo <> 0 and c.origine in ('Mutui', 'Tributi');
grant select on public.previsione_cassa to authenticated;
