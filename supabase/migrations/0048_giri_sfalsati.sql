-- I giri che scrivono su documenti e drive_pdf partivano tutti allo stesso minuto (:00, :05, …) e si bloccavano a
-- vicenda: dalle 08:00 del 12/11/2026 il riconoscimento finiva con «deadlock detected» e non riconosceva più niente.
-- Ora partono in minuti diversi, e il riconoscimento lavora a blocchi più piccoli (1.000 documenti invece di 3.000).
select cron.schedule('leggi-f24-modelli', '1-59/5 * * * *', $$select public.leggi_f24_modelli(500)$$);
select cron.schedule('riconosci-documenti', '2-59/5 * * * *', $$select public.riconosci_documenti(1000)$$);
select cron.schedule('riconosci-cortesia', '4-59/5 * * * *', $$select public.riconosci_cortesia()$$);
