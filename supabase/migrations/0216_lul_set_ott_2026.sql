-- Settembre e ottobre 2026: netti letti dalle LUL di controllo ricevute via Gmail.
-- LUL Controllo del 06/10/2026 = settembre 2026 (13 dipendenti).
-- LUL Controllo del 04/11/2026 = ottobre 2026 (13 dipendenti; Russo compare due volte nel PDF, usato il blocco con il netto).
-- Stampe di controllo: stampa_provvisoria = true. Il netto è quello stampato sulla LUL.
-- Agosto 2026 (LUL del 07/09/2026) già presente in voci_mese_certificate: netti verificati uguali.

insert into public.voci_mese_certificate
  (codice_fiscale, nominativo, anno, mese, netto, recupero_acconto, acconto_erogato, altre_trattenute,
   documento_fonte, documento_nome, tipo_documento, timbro_inail, stampa_provvisoria, nota)
values
  ('TNALGU95L10F839Y', 'TAIANO LUIGI', 2026, 9, 1396.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('PRSNTN80R12F839X', 'PARISI ANTONIO', 2026, 9, 1370.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('VSPVCN67T26F839P', 'VESPA VINCENZO', 2026, 9, 1343.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('CRLVLR88H14F839O', 'CERALDI VALERIO', 2026, 9, 3757.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, 'netto da verificare: importo alto'),
  ('CRLVCN74L15F839W', 'CERALDI VINCENZO', 2026, 9, 2073.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('CRTNNL96P52F839M', 'CAROTENUTO ANTONELLA', 2026, 9, 1256.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('CRLNNT75M55F352C', 'CERALDI ANTONIETTA', 2026, 9, 1680.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('CPZLSN86D02F839I', 'CAPEZZUTO ALESSANDRO', 2026, 9, 1313.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('GRNGLN92L06F839J', 'GUARINO GIULIANO', 2026, 9, 537.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, 'netto basso rispetto alla retribuzione: verificare'),
  ('LSNNGL96H58F839P', 'LESINA ANGELA', 2026, 9, 1135.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('MRLMRA04M20F839D', 'MUROLO MARIO', 2026, 9, 617.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('RSSCMN96M02F839N', 'RUSSO CARMINE', 2026, 9, 821.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('ZZTFNC07A05F839D', 'IAZZETTA FRANCESCO', 2026, 9, 1374.00, 0, 0, 0, 'gmail LUL controllo 2026-10-06', 'LUL Controllo - 2026-10-06T143621.960.pdf', 'LUL', false, true, null),
  ('TNALGU95L10F839Y', 'TAIANO LUIGI', 2026, 10, 1243.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('PRSNTN80R12F839X', 'PARISI ANTONIO', 2026, 10, 1297.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('VSPVCN67T26F839P', 'VESPA VINCENZO', 2026, 10, 1419.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('CRLVLR88H14F839O', 'CERALDI VALERIO', 2026, 10, 2120.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, 'netto da verificare: importo alto'),
  ('CRLVCN74L15F839W', 'CERALDI VINCENZO', 2026, 10, 2078.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('CRTNNL96P52F839M', 'CAROTENUTO ANTONELLA', 2026, 10, 1126.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('CRLNNT75M55F352C', 'CERALDI ANTONIETTA', 2026, 10, 1732.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('CPZLSN86D02F839I', 'CAPEZZUTO ALESSANDRO', 2026, 10, 1203.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('GRNGLN92L06F839J', 'GUARINO GIULIANO', 2026, 10, 1048.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('LSNNGL96H58F839P', 'LESINA ANGELA', 2026, 10, 937.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('MRLMRA04M20F839D', 'MUROLO MARIO', 2026, 10, 700.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('RSSCMN96M02F839N', 'RUSSO CARMINE', 2026, 10, 692.17, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null),
  ('ZZTFNC07A05F839D', 'IAZZETTA FRANCESCO', 2026, 10, 1420.00, 0, 0, 0, 'gmail LUL controllo 2026-11-04', 'LUL Controllo - 2026-11-04T174307.954.pdf', 'LUL', false, true, null)
on conflict (codice_fiscale, anno, mese, documento_fonte) do nothing;
