-- 0662: la vista unica della pagina Tributi si scrive nella fonte «f24» di fonti_dati (la pagina Tributi legge solo tributi_pagina).
update public.fonti_dati
   set viste = viste || ', tributi_pagina (unica vista letta dalla pagina Tributi: fascicolo, cartella abbinata e descrizione del codice già uniti)'
 where chiave = 'f24' and viste not like '%tributi_pagina%';
