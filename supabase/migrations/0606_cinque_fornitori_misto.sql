-- 0606: i 5 fornitori con metodo diverso tra anagrafica e rapporto del titolare: decisione del titolare 22/11/2026 «misto»
-- (BIG FOOD SRL, Cromo SRL, DIVISE & DIVISE SRL, GTO srl, VITALE GROUP SRL). Misto = si decide fattura per fattura (Provvisori).
update public.fornitori_anagrafica
   set metodo = 'misto', aggiornato_il = now(), aggiornato_da = 'decisione del titolare 22/11/2026'
 where partita_iva in ('06356400637', '11325140967', '09432401215', '12256430963', '06467201213') and metodo is distinct from 'misto';
update public.fornitori_metodi_pagamento
   set metodo = 'misto', fonte = 'decisione del titolare (22/11/2026): misto', deciso_il = now()
 where partita_iva in ('06356400637', '11325140967', '09432401215', '12256430963', '06467201213') and metodo is distinct from 'misto';
