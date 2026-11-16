-- 0215: voci mensili 2023 da LUL (cartella paghe2023_1, PAGHE_2023_1.zip).
-- Inserisce SOLO le coppie (codice_fiscale, mese) mancanti. Le coppie gia presenti non sono state toccate.
-- Nessuna cancellazione. Idempotente grazie a ON CONFLICT.
insert into public.voci_mese_certificate
  (codice_fiscale, nominativo, anno, mese, netto, recupero_acconto, documento_fonte, documento_nome, tipo_documento, timbro_inail, stampa_provvisoria)
values
  ('DSIMTH82R04Z209K', 'DIAS MAHATHELGE KRIS', 2023, 12, 1216.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CRLVCN74L15F839W', 'CERALDI VINCENZO', 2023, 12, 2642.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CRLVLR88H14F839O', 'CERALDI VALERIO', 2023, 12, 2629.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('TNALGU95L10F839Y', 'TAIANO LUIGI', 2023, 12, 1470.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('PRSNTN80R12F839X', 'PARISI ANTONIO', 2023, 12, 1685.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('VSPVCN67T26F839P', 'VESPA VINCENZO', 2023, 12, 1525.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('DLMVCN59E09F839T', 'D''ALMA VINCENZO', 2023, 12, 890.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('SLLVCN01M08F839X', 'SOLLA VINCENZO', 2023, 12, 796.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CHKBLL83A11Z330M', 'CHAKIR ABDELILAH', 2023, 12, 1122.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('SGRFBA83B22F839E', 'SEGRETO FABIO', 2023, 12, 12.89, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('GRNGLN92L06F839J', 'GUARINO GIULIANO', 2023, 12, 745.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('DSIMTH82R04Z209K', 'DIAS MAHATHELGE KRIS', 2023, 3, 7.0, 800.0, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CRLVCN74L15F839W', 'CERALDI VINCENZO', 2023, 3, 2130.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CRLVLR88H14F839O', 'CERALDI VALERIO', 2023, 3, 1167.0, 1000.0, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CRTNNL96P52F839M', 'CAROTENUTO ANTONELLA', 2023, 3, 412.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CPZLSN86D02F839I', 'CAPEZZUTO ALESSANDRO', 2023, 3, 358.0, 1000.0, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('RNTMCL97E53F839E', 'ARIANTE MARCELLA', 2023, 3, 406.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('TNALGU95L10F839Y', 'TAIANO LUIGI', 2023, 3, 111.0, 1000.0, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('LZZMRN75L47F839Y', 'LIUZZA MARINA', 2023, 3, 14.0, 1000.0, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('SLLVCN01M08F839X', 'SOLLA VINCENZO', 2023, 3, 303.0, 800.0, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('VSPVCN67T26F839P', 'VESPA VINCENZO', 2023, 3, 220.0, 1000.0, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('DSIMTH82R04Z209K', 'DIAS MAHATHELGE KRIS', 2023, 11, 1125.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CRLVCN74L15F839W', 'CERALDI VINCENZO', 2023, 11, 2370.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CRLVLR88H14F839O', 'CERALDI VALERIO', 2023, 11, 2362.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('TNALGU95L10F839Y', 'TAIANO LUIGI', 2023, 11, 1218.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('VSPVCN67T26F839P', 'VESPA VINCENZO', 2023, 11, 1267.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('CHKBLL83A11Z330M', 'CHAKIR ABDELILAH', 2023, 11, 216.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('SGRFBA83B22F839E', 'SEGRETO FABIO', 2023, 11, 144.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false),
  ('GRNGLN92L06F839J', 'GUARINO GIULIANO', 2023, 11, 144.0, NULL, 'paghe2023_1/Libro unico.pdf', 'Libro unico.pdf', 'LUL', true, false)
on conflict (codice_fiscale, anno, mese, documento_fonte) do nothing;
