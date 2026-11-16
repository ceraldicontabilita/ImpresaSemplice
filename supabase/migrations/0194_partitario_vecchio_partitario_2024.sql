-- Acconti 2024 dal vecchio partitario (partitario dipendenti.XLSX) senza bonifico nei movimenti del database
-- (estratti 2024 mancanti). Importo e data come da vecchio partitario.
-- Esclusi: 18/11/2024 2.000 € cumulativi, gia' coperti dalle due ricevute BPM del 17/11/2024 (migrazione 0193).
-- Bonifici 02/12/2024 gia' in movimenti_banca: non duplicati.
-- NON registrato: ricevuta BPM 26/10/2026 di 1.500 € a Vincenzo, causale "rimborso finanziamento infruttifero" (finanziamento soci, non stipendio).

insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, nota)
values
  ('CERALDI VINCENZO', date '2024-01-15', 'acconto', 'vecchio partitario 15/01/2024', 2000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-01-19', 'acconto', 'vecchio partitario 19/01/2024', 8000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-01-31', 'acconto', 'vecchio partitario 31/01/2024', 1700.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-02-14', 'acconto', 'vecchio partitario 14/02/2024', 1500.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-03-15', 'acconto', 'vecchio partitario 15/03/2024', 1000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-07-04', 'acconto', 'vecchio partitario 04/07/2024', 1000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-07-30', 'acconto', 'vecchio partitario 30/07/2024', 2000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-08-13', 'acconto', 'vecchio partitario 13/08/2024', 500.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-09-02', 'acconto', 'vecchio partitario 02/09/2024', 500.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-09-12', 'acconto', 'vecchio partitario 12/09/2024', 1000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VINCENZO', date '2024-09-30', 'acconto', 'vecchio partitario 30/09/2024', 2000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VALERIO', date '2024-04-02', 'acconto', 'vecchio partitario 02/04/2024', 1500.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VALERIO', date '2024-07-30', 'acconto', 'vecchio partitario 30/07/2024', 2000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VALERIO', date '2024-09-02', 'acconto', 'vecchio partitario 02/09/2024', 1000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database'),
  ('CERALDI VALERIO', date '2024-09-30', 'acconto', 'vecchio partitario 30/09/2024', 2000.00, 'vecchio partitario 2024: nessun bonifico nei movimenti del database');
