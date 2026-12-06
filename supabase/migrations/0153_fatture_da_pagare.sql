-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: vista fatture_da_pagare = fatture ricevute 2026 senza pagamento in prima nota né in un collegamento bancario;
-- stato: nuova (45, 11.430 €), non_pagata_nel_rapporto (35, 20.902 €), da_verificare (2, 701 €).
-- Pagine: Oggi › Da fare («Cosa devo fare oggi», ogni voce porta alla sua scheda) e Banca e pagamenti › Da pagare (per fornitore, con età della fattura).
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113085438) ──
-- Fatture ricevute del 2026 senza nessun pagamento registrato (né in prima nota né in un collegamento bancario). Lo stato dice cosa sa il rapporto del titolare:
-- «non_pagata_nel_rapporto» (il rapporto la dà non pagata), «nuova» (non è ancora nel rapporto), «da_verificare» (il rapporto la dà pagata ma manca la riga).
create or replace view public.fatture_da_pagare with (security_invoker = true) as
select f.id, f.numero, f.data, s.denominazione as fornitore, f.soggetto_id, coalesce(f.netto_da_pagare, f.totale) as importo,
       (current_date - f.data) as giorni,
       case when r.id is null then 'nuova' when r.pagato <> 0 and r.stato <> 'D' then 'da_verificare' else 'non_pagata_nel_rapporto' end as stato
from public.fatture f join public.soggetti s on s.id = f.soggetto_id
left join lateral (select rr.id, rr.pagato, rr.stato from public.report_fatture_2026 rr where rr.numero = f.numero and rr.data = f.data limit 1) r on true
where f.verso = 'ricevuta' and not coalesce(f.nota_credito, false) and f.data >= date '2026-01-01'
  and not exists (select 1 from public.prima_nota p where p.fattura_id = f.id and p.annullato_il is null)
  and not exists (select 1 from public.banca_collegamenti c where c.fattura_id = f.id and c.annullato_il is null);
grant select on public.fatture_da_pagare to authenticated;
revoke all on public.fatture_da_pagare from anon;
