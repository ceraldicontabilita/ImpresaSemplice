-- LUL Ceraldi Group SRL (P.IVA 04523831214): caricamento agosto-dicembre 2025 in public.voci_mese_certificate.
-- Eseguito a blocchi con mcp__Supabase__execute_sql (project qswbzkfyphpzivjogthe). Solo INSERT ... ON CONFLICT DO NOTHING.
-- Escluse copie identiche (agosto: 1xMoRxy8ySgETkwKwc34Jv0ygoMb8w_TK; settembre: 1hiSGIO195hEwlRZC6UX5OOzfMNNdYV35), stessi netti del definitivo.

INSERT INTO public.voci_mese_certificate (codice_fiscale,nominativo,anno,mese,netto,recupero_acconto,acconto_erogato,altre_trattenute,documento_fonte,documento_nome,tipo_documento,timbro_inail,stampa_provvisoria,nota)
WITH t(fid,title) AS (VALUES
('1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc','LIBRO UNICO DEL LAVORO - 2025 AGOSTO - RECUPERO ACCONTO 1.000,00 EURO - NETTO BUSTA 437,00 EURO - DOC B26952AC.pdf'),
('1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe','LIBRO UNICO DEL LAVORO - 2025 SETTEMBRE - NETTO BUSTA 1.354,00 EURO - DOC 2E08AD21.pdf')
), v(cf,nome,anno,mese,netto,rec,fid,prov,nota) AS (VALUES
('TNALGU95L10F839Y','TAIANO LUIGI',2025,8,437.00,1000.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 1.000,00'),
('PRSNTN80R12F839X','PARISI ANTONIO',2025,8,505.00,1000.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 1.000,00'),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2025,8,598.00,1000.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 1.000,00'),
('VSPVCN67T26F839P','VESPA VINCENZO',2025,8,537.00,1000.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 1.000,00'),
('CRLVLR88H14F839O','CERALDI VALERIO',2025,8,2991.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'netto alto, da verificare'),
('CRLVCN74L15F839W','CERALDI VINCENZO',2025,8,2994.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'netto alto, da verificare'),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2025,8,348.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2025,8,1632.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2025,8,439.00,1000.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 1.000,00'),
('RSSCMN96M02F839N','RUSSO CARMINE',2025,8,50.00,1000.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 1.000,00'),
('MRLMRA04M20F839D','MUROLO MARIO',2025,8,781.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2025,8,131.00,800.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 800,00'),
('LZZMRN75L47F839Y','LIUZZA MARINA',2025,8,1292.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,null),
('PCCSVT69P30F839G','POCCI SALVATORE',2025,8,1179.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2025,8,81.00,994.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 994,00'),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2025,8,951.00,null::numeric,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,null),
('DSMMRN80A02F839T','DE SIMONE MARIANO',2025,8,348.00,426.0,'1KN6RnlWjcmTUR3xZqU5VgMN-TQDYx9Sc',false,'recupero acconto 426,00'),
('TNALGU95L10F839Y','TAIANO LUIGI',2025,9,1354.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2025,9,1538.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2025,9,1412.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('VSPVCN67T26F839P','VESPA VINCENZO',2025,9,649.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('CRLVLR88H14F839O','CERALDI VALERIO',2025,9,1424.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('CRLVCN74L15F839W','CERALDI VINCENZO',2025,9,440.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2025,9,346.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2025,9,984.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2025,9,1541.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('RSSCMN96M02F839N','RUSSO CARMINE',2025,9,1146.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2025,9,775.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2025,9,936.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('LZZMRN75L47F839Y','LIUZZA MARINA',2025,9,137.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('PCCSVT69P30F839G','POCCI SALVATORE',2025,9,1066.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2025,9,1070.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2025,9,859.00,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null),
('DSMMRN80A02F839T','DE SIMONE MARIANO',2025,9,770.38,null::numeric,'1OSAOlvJq67vEBHnO2hKhUnsJUFq_MCLe',false,null)
)
SELECT v.cf, v.nome, v.anno, v.mese, v.netto, v.rec, NULL, NULL, v.fid, t.title, 'LUL', true, v.prov, v.nota
FROM v JOIN t ON t.fid = v.fid
ON CONFLICT (codice_fiscale, anno, mese, documento_fonte) DO NOTHING;

INSERT INTO public.voci_mese_certificate (codice_fiscale,nominativo,anno,mese,netto,recupero_acconto,acconto_erogato,altre_trattenute,documento_fonte,documento_nome,tipo_documento,timbro_inail,stampa_provvisoria,nota)
WITH t(fid,title) AS (VALUES
('1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu','LIBRO UNICO DEL LAVORO - 2025 OTTOBRE - NETTO BUSTA 1.636,00 EURO.pdf'),
('1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb','LIBRO UNICO DEL LAVORO - 2025 OTTOBRE - NETTO BUSTA 1.467,00 EURO.pdf')
), v(cf,nome,anno,mese,netto,rec,fid,prov,nota) AS (VALUES
('TNALGU95L10F839Y','TAIANO LUIGI',2025,10,1636.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2025,10,1535.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2025,10,1586.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('VSPVCN67T26F839P','VESPA VINCENZO',2025,10,1624.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('CRLVLR88H14F839O','CERALDI VALERIO',2025,10,1633.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('CRLVCN74L15F839W','CERALDI VINCENZO',2025,10,1528.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2025,10,1433.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2025,10,null,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,'netto non leggibile nel testo'),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2025,10,1228.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('RSSCMN96M02F839N','RUSSO CARMINE',2025,10,968.28,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2025,10,780.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2025,10,956.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('LZZMRN75L47F839Y','LIUZZA MARINA',2025,10,1.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,'netto molto basso, da verificare sul PDF'),
('PCCSVT69P30F839G','POCCI SALVATORE',2025,10,929.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2025,10,1106.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2025,10,1039.00,null::numeric,'1iVW5j92SIlbMKjJT5LJkqVWkEmf2rjYu',false,null),
('TNALGU95L10F839Y','TAIANO LUIGI',2025,10,1467.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('PRSNTN80R12F839X','PARISI ANTONIO',2025,10,1535.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2025,10,1586.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('VSPVCN67T26F839P','VESPA VINCENZO',2025,10,1624.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('CRLVLR88H14F839O','CERALDI VALERIO',2025,10,1633.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('CRLVCN74L15F839W','CERALDI VINCENZO',2025,10,1528.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2025,10,1433.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2025,10,1633.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2025,10,1519.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('RSSCMN96M02F839N','RUSSO CARMINE',2025,10,968.28,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('MRLMRA04M20F839D','MUROLO MARIO',2025,10,780.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('GRNGLN92L06F839J','GUARINO GIULIANO',2025,10,956.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('LZZMRN75L47F839Y','LIUZZA MARINA',2025,10,1116.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('PCCSVT69P30F839G','POCCI SALVATORE',2025,10,1280.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('LSNNGL96H58F839P','LESINA ANGELA',2025,10,1106.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)'),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2025,10,1039.00,null::numeric,'1ymKKCmfCE84xLXVNZkKyZ98dc4IrywHb',true,'stampa di controllo (provvisoria)')
)
SELECT v.cf, v.nome, v.anno, v.mese, v.netto, v.rec, NULL, NULL, v.fid, t.title, 'LUL', true, v.prov, v.nota
FROM v JOIN t ON t.fid = v.fid
ON CONFLICT (codice_fiscale, anno, mese, documento_fonte) DO NOTHING;

INSERT INTO public.voci_mese_certificate (codice_fiscale,nominativo,anno,mese,netto,recupero_acconto,acconto_erogato,altre_trattenute,documento_fonte,documento_nome,tipo_documento,timbro_inail,stampa_provvisoria,nota)
WITH t(fid,title) AS (VALUES
('1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF','2025-11__Libro_unico_24__f8a63e48.pdf'),
('1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg','LIBRO UNICO DEL LAVORO - 2025-12 - 16 DIPENDENTI - NETTO BUSTA 1.678,00 EURO.pdf')
), v(cf,nome,anno,mese,netto,rec,fid,prov,nota) AS (VALUES
('TNALGU95L10F839Y','TAIANO LUIGI',2025,11,1506.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2025,11,998.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2025,11,1362.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('VSPVCN67T26F839P','VESPA VINCENZO',2025,11,1063.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('CRLVLR88H14F839O','CERALDI VALERIO',2025,11,2271.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('CRLVCN74L15F839W','CERALDI VINCENZO',2025,11,528.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2025,11,1282.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2025,11,1682.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2025,11,1518.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2025,11,345.17,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,'piu importi euro nella sezione: 345,17, 121,00 (primo usato)'),
('GRNGLN92L06F839J','GUARINO GIULIANO',2025,11,925.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('LZZMRN75L47F839Y','LIUZZA MARINA',2025,11,743.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('PCCSVT69P30F839G','POCCI SALVATORE',2025,11,780.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2025,11,1039.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2025,11,1007.00,null::numeric,'1FghiM87ZTlEN6wBDqWDICpeyEXW7bExF',false,null),
('TNALGU95L10F839Y','TAIANO LUIGI',2025,12,1678.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2025,12,806.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2025,12,1761.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('VSPVCN67T26F839P','VESPA VINCENZO',2025,12,457.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('CRLVLR88H14F839O','CERALDI VALERIO',2025,12,1833.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('CRLVCN74L15F839W','CERALDI VINCENZO',2025,12,1321.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2025,12,1408.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2025,12,1540.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2025,12,1190.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2025,12,996.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('LZZMRN75L47F839Y','LIUZZA MARINA',2025,12,2583.90,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,'netto alto, da verificare'),
('PCCSVT69P30F839G','POCCI SALVATORE',2025,12,1018.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2025,12,1106.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2025,12,1039.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2025,12,1993.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null),
('RSSCMN96M02F839N','RUSSO CARMINE',2025,12,743.00,null::numeric,'1gIs0XnkA-p9SsmTTEEJOmbOYIMnkVxQg',false,null)
)
SELECT v.cf, v.nome, v.anno, v.mese, v.netto, v.rec, NULL, NULL, v.fid, t.title, 'LUL', true, v.prov, v.nota
FROM v JOIN t ON t.fid = v.fid
ON CONFLICT (codice_fiscale, anno, mese, documento_fonte) DO NOTHING;

INSERT INTO public.voci_mese_certificate (codice_fiscale,nominativo,anno,mese,netto,recupero_acconto,acconto_erogato,altre_trattenute,documento_fonte,documento_nome,tipo_documento,timbro_inail,stampa_provvisoria,nota)
WITH t(fid,title) AS (VALUES
('1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS','LIBRO UNICO DEL LAVORO - 2025 DICEMBRE - NETTO BUSTA 1.678,00 EURO.pdf')
), v(cf,nome,anno,mese,netto,rec,fid,prov,nota) AS (VALUES
('TNALGU95L10F839Y','TAIANO LUIGI',2025,12,1678.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('PRSNTN80R12F839X','PARISI ANTONIO',2025,12,806.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2025,12,1761.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('VSPVCN67T26F839P','VESPA VINCENZO',2025,12,457.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2025,12,1408.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2025,12,1441.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2025,12,1190.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('GRNGLN92L06F839J','GUARINO GIULIANO',2025,12,996.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('LZZMRN75L47F839Y','LIUZZA MARINA',2025,12,2583.90,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'netto alto, da verificare; stampa di controllo (provvisoria)'),
('PCCSVT69P30F839G','POCCI SALVATORE',2025,12,1018.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('LSNNGL96H58F839P','LESINA ANGELA',2025,12,1106.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2025,12,1039.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('MRLMRA04M20F839D','MUROLO MARIO',2025,12,1993.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)'),
('RSSCMN96M02F839N','RUSSO CARMINE',2025,12,743.00,null::numeric,'1Zx9XV9JxNAZFNaVFDIdvF9ksbODvcuzS',true,'stampa di controllo (provvisoria)')
)
SELECT v.cf, v.nome, v.anno, v.mese, v.netto, v.rec, NULL, NULL, v.fid, t.title, 'LUL', true, v.prov, v.nota
FROM v JOIN t ON t.fid = v.fid
ON CONFLICT (codice_fiscale, anno, mese, documento_fonte) DO NOTHING;
