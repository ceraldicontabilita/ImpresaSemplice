-- 0503: fattura Mantovani 000528/26 del 19/02/2026 (101,05 €) collegata all'addebito SDD PayPal del 20/02/2026 (101,04 €, movimento 1436).
-- Risposta del titolare 20/11/2026: «Sì, collega». Differenza di 1 centesimo: stato risultante «pagata_differenza_minima».
insert into public.banca_collegamenti (fonte, movimento_id, data_pagamento, fattura_id, importo, esito, motivo)
select 'banca', 1436, date '2026-02-20', 'e2f3e119-9829-4dba-8258-5737a196baf6', 101.04, 'titolare',
  'risposta del titolare 20/11/2026: fattura Mantovani 000528/26 di 101,05 € pagata con addebito SDD PayPal di 101,04 € del 20/02/2026 (differenza 1 centesimo)'
where not exists (select 1 from public.banca_collegamenti b where b.annullato_il is null and (b.movimento_id = 1436 or b.fattura_id = 'e2f3e119-9829-4dba-8258-5737a196baf6'));
