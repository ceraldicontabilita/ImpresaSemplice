-- Titolare, 10/12/2026: eliminare il PDF IT01930570203_050yi.pdf, senza file in Storage.
-- È la copia di cortesia della fattura FoodNess 0002881/A3 del 12/10/2026, il cui XML originale è verificato in Storage.
delete from public.fatture_pdf_copie where pdf_id = '278e9971-18c6-4321-8f8b-c58d437e0bf4';
delete from public.documenti where id = '278e9971-18c6-4321-8f8b-c58d437e0bf4' and nome_file = 'IT01930570203_050yi.pdf';
