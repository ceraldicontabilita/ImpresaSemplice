-- INPS aprile 2023, 620,00 di differenza (titolare, 20/11/2026)
-- Il modello «di controllo» con scadenza 16/05/2023 (saldo 7.033,74) è una bozza superata:
-- la delega pagata lo stesso giorno (saldo 6.790,21) ha DM10 4.441,00 e 1001 1.701,52
-- invece di 5.061,00 e 2.042,05, e il 770/2024 conferma 1.701,52. Il modello non conta più come dovuto.
update public.f24_modelli
   set non_da_pagare = 'bozza superata: la delega pagata il 16/05/2023 (protocollo 23051612362132402/000001, saldo 6.790,21) ha DM10 4.441,00 e 1001 1.701,52 invece di 5.061,00 e 2.042,05; il 770/2024 conferma 1.701,52 (20/11/2026)'
 where id = '7ee60b4e-4c87-4e33-9238-dbf5a861bfeb' and non_da_pagare is null;
