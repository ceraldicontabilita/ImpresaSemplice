-- Ricevute di bonifico per beneficiario (BPM) del 2025 caricate nel Drive, causale stipendio/acconto,
-- non presenti nei movimenti del database (estratti 2025 mancanti). Registrate come acconti.
-- Escluse: ricevute con causale "rimborso finanziamento infruttifero" (es. 26/10/2026, 1.500 € a Vincenzo): finanziamento soci, non stipendio.
-- Nessuna riga cancellata.

insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, nota)
values
  ('CERALDI VINCENZO', date '2025-02-03', 'acconto', 'ricevuta bonifico 03/02/2025 MB0B27913381', 1700.00, 'ricevuta BPM per beneficiario, causale stipendio; non negli estratti del database'),
  ('CERALDI VALERIO', date '2025-02-03', 'acconto', 'ricevuta bonifico 03/02/2025', 1200.00, 'ricevuta BPM per beneficiario, causale stipendio; non negli estratti del database'),
  ('CERALDI VALERIO', date '2025-02-07', 'acconto', 'ricevuta bonifico 07/02/2025', 1000.00, 'ricevuta BPM per beneficiario, causale stipendio; non negli estratti del database'),
  ('CERALDI VINCENZO', date '2025-03-03', 'acconto', 'ricevuta bonifico 03/03/2025 MB0B42628302', 1500.00, 'ricevuta BPM per beneficiario, causale stipendio; non negli estratti del database'),
  ('CERALDI VALERIO', date '2025-03-03', 'acconto', 'prova bancaria 03/03/2025 MB0B42628398', 1200.00, 'prova bancaria caricata nel Drive; non negli estratti del database'),
  ('CERALDI VINCENZO', date '2025-04-01', 'acconto', 'ricevuta bonifico 01/04/2025 MB0B58019405', 1600.00, 'ricevuta BPM per beneficiario, causale stipendio; non negli estratti del database'),
  ('CERALDI VALERIO', date '2025-07-14', 'acconto', 'prova bancaria 14/07/2025 MB0B12167276', 1000.00, 'prova bancaria caricata nel Drive; non negli estratti del database'),
  ('CERALDI VINCENZO', date '2025-07-14', 'acconto', 'ricevuta bonifico 14/07/2025 MB0B12175620', 1000.00, 'ricevuta BPM per beneficiario, causale stipendio; non negli estratti del database');
