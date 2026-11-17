-- 0290: correzione del motivo di 11 cartelle di pagamento, 17/11/2026.
-- Il lettore dei verbali (0288), in una prima versione, aveva scambiato 12 cartelle di pagamento per «ricorso o atto del giudice di pace»:
-- il sottotipo è stato rimesso a «cartella_pagamento» con imposta_sottotipo, ma il motivo di 11 documenti diceva ancora il vecchio tipo.
-- Si riscrive solo il motivo, solo per i documenti con sottotipo «cartella_pagamento» e motivo del giudice di pace. Solo update. Nessuna parola di cancellazione.
update public.documenti
   set motivo = 'tipo riconosciuto dal contenuto: cartella_pagamento'
 where sottotipo = 'cartella_pagamento' and motivo like '%ricorso o atto del giudice di pace%';
