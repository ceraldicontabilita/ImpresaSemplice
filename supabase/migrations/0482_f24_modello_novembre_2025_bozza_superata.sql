-- INPS novembre 2025, 20,00 di differenza (titolare, 20/11/2026)
-- Il modello con scadenza 16/12/2025 (saldo 5.640,09) è una bozza superata: la delega pagata lo stesso
-- giorno (saldo 5.611,71) ha DM10 5.708,00 invece di 5.728,00, CXX 560,00 invece di 560,48 e non ha
-- la riga 3847 da 7,90. Il 10/01/2026 l'INPS ha segnalato la denuncia 11/2025 «squadrata»; il consulente
-- ha mandato la denuncia rettificata il 21/01/2026. Il modello non conta più come dovuto.
update public.f24_modelli
   set non_da_pagare = 'bozza superata: la delega pagata il 16/12/2025 (protocollo 25121537524755039/000001, saldo 5.611,71) ha DM10 5.708,00 invece di 5.728,00, CXX 560,00 invece di 560,48 e non ha la riga 3847 da 7,90; denuncia INPS 11/2025 rettificata dal consulente il 21/01/2026 (20/11/2026)'
 where id = '8f202266-0950-4f9e-993e-09e50d9b3f19' and non_da_pagare is null;
