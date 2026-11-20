-- 0513: controllo delle fatture «da collegare alla banca» con il backup dell'app Fatture Ceraldi (20/11/2026).
--  • Ciervo Fabiana FPR 8/26 (2.369,00): compensata dalla nota di credito FPR 10/26 (stesso importo e stessa data); FPR 11/26 è pagata con bonifico (nota dell'app: «Nota di credito FPR 10/26 applicata»).
--  • Pratiche.it 26B0048986 (24,16): pagata con PayPal il 06/10/2026 (ordine «Report Azienda»), addebito PayPal in banca del 07/10 (movimento 13365), come nell'app.
-- Le altre fatture «da collegare» sono addebiti diretti (ALD, Fastweb, Leasys) non ancora scaduti o pagamenti ancora da fare: restano così. Nessun drop, nessuna cancellazione.
insert into public.fatture_compensate (fattura_id, nota_credito_id, importo, motivo, valido)
select '3a9a2420-d89b-4272-bca4-e82567e3df52', 'fed3dd8c-666b-4183-84a9-d39353e6b7a9', 2369.00,
  'Ciervo Fabiana: fattura FPR 8/26 compensata dalla nota di credito FPR 10/26 dello stesso importo e della stessa data; FPR 11/26 (2.369,00) pagata con bonifico (controllo del 20/11/2026, backup app Fatture Ceraldi)', true
where not exists (select 1 from public.fatture_compensate c where c.fattura_id='3a9a2420-d89b-4272-bca4-e82567e3df52' and c.valido);

insert into public.banca_collegamenti (fonte, movimento_id, data_pagamento, fattura_id, importo, esito, motivo)
select 'banca', 13365, date '2026-10-07', f.id, 24.16, 'automatico',
  'Pratiche.it 26B0048986 (24,16 €): pagata con PayPal il 06/10/2026 (ordine «Report Azienda», transazione 2RE00693RS8834541), coperta dall''addebito PayPal in banca del 07/10/2026 di 24,16 €; la riconciliazione coincide con quella dell''app Fatture Ceraldi (backup del 20/11/2026)'
from public.fatture f join public.soggetti s on s.id=f.soggetto_id
where f.numero='26B0048986' and s.partita_iva='05531130960'
  and not exists (select 1 from public.banca_collegamenti b where b.annullato_il is null and (b.movimento_id=13365 or b.fattura_id=f.id));
