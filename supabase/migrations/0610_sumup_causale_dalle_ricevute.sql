-- 0610 (già applicata come 0609 il 22/11/2026; rinumerata perché 0609 era usata anche da liste_modifiche): ricevute SumUp «bonifico inviato»: la causale scritta nella ricevuta (documento) va nel riferimento del pagamento del partitario (sì del titolare, 22/11/2026)
-- I 21 pagamenti del partitario con stesso importo, stesso nome e data entro 7 giorni erano già collegati (pagamenti_riferimenti, stesso documento) ma con la causale vuota.
-- La natura (stipendio, acconto, TFR…) la ricava la vista partitario_pagamenti_natura dalla causale del documento: non si scrive nulla a mano.
-- La causale generica «Inviato da SumUp» non dice nulla e non viene copiata.
update public.pagamenti_riferimenti r
   set causale = s.causale
  from (select distinct on (documento_id) documento_id, nullif(btrim(causale), '') causale from public.sumup_bonifici_inviati order by documento_id, data_ricevuta) s
 where r.documento_id = s.documento_id and coalesce(btrim(r.causale), '') = ''
   and s.causale is not null and s.causale !~* '^inviato da sumup$';
