-- 0266: Valerio e Vincenzo senza busta paga da gennaio ad aprile 2026: promemoria, 17/11/2026.
-- Controllato il 17/11/2026: nelle email dello studio paghe (PAGHE GENNAIO 2026, PAGHE 02/2026 + CU, paghe aprile 2026, PAGHE MAGGIO 2026) e nei dati già letti
-- (cedolini e voci dei libri unici) per gennaio-aprile 2026 ci sono 12-13 persone e nessuna è Valerio o Vincenzo; le loro buste ricompaiono da maggio 2026.
-- Per i due soci (co.co.co. dal 01/01/2024) in quei 4 mesi ci sono invece bonifici (acconti) nel partitario. Non è un cedolino da cercare: è una domanda.
-- Solo insert ... where not exists. Nessuna parola di cancellazione.

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-23',
  'Valerio e Vincenzo: nessuna busta paga da gennaio ad aprile 2026',
  'Per Valerio e Vincenzo non trovo buste paga da gennaio ad aprile 2026: nelle email dello studio paghe di quei mesi (Libro unico, CU, riepilogo) ci sono 12-13 persone e loro due non compaiono; le buste ricompaiono da maggio 2026. '
  || 'In quei quattro mesi però ci sono bonifici a loro nome (nel partitario sono segnati come acconti). Erano senza busta paga (compenso da co.co.co. non elaborato dallo studio)? Se la busta esiste, mandami il PDF o dimmi di chiederlo allo studio; se non c''è, dimmi come vanno contati quei mesi (compenso, prelievo, altro).',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Valerio e Vincenzo: nessuna busta paga da gennaio ad aprile 2026%');
