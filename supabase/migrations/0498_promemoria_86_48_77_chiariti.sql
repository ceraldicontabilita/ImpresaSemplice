-- 0498: promemoria 86, cartella 2026 (071 2026 00472218 30): i 48,77 € che non tornavano sono chiariti dal «Dettaglio cartella» prodotto il 16/10/2026 (20/11/2026).
-- Residuo 6.528,86 = tributi, sanzioni e interessi 6.480,09 (4.583,42 crediti non riconosciuti + 1.896,67 da pagare o rateizzare) + 5,88 diritti di notifica + 42,89 interessi di mora e somme aggiuntive.
-- Solo testo del promemoria. Nessun drop, nessuna cancellazione.
update public.promemoria_titolare
set dettaglio = dettaglio || E'\n\nCHIARITO il 20/11/2026: i 48,77 euro che non tornavano non sono un errore. Dal «Dettaglio cartella» del portale prodotto il 16/10/2026 (documento b5c2a026-373c-40e0-8fbf-ec48e725e7b3): residuo 6.528,86 = 6.480,09 (4.583,42 crediti non riconosciuti + 1.896,67 da pagare o rateizzare) + 5,88 di oneri e diritti di notifica + 42,89 di interessi di mora e somme aggiuntive. 6.480,09 + 5,88 + 42,89 = 6.528,86.'
where id = 86 and dettaglio not like '%CHIARITO il 20/11/2026: i 48,77 euro%';
