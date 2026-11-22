-- 0608: F24 TARI del Comune di Napoli (2014–2018): tolte due ipotesi scritte come fatti (controllo del registro, 22/11/2026)
-- «del 2019» veniva dal nome del file (la scadenza dei 5 modelli è vuota) e «residuo dopo l'autotutela» non ha nessun documento che lo provi.
-- La PEC del Comune del 29/04/2025 dice che le annualità precedenti al 2024 sono regolari ma non nomina questi F24.
update public.f24_modelli
   set non_da_pagare = regexp_replace(non_da_pagare, ': F24 del Comune di Napoli del 2019 \(residuo dopo l''autotutela\)\.', ': F24 del Comune di Napoli.')
       || ' [Controllo 22/11/2026: la data «2019» veniva dal nome del file e la scadenza non è letta; la PEC non nomina questi F24; nessun documento prova «residuo dopo l''autotutela».]'
 where non_da_pagare like '%residuo dopo l''autotutela%';
