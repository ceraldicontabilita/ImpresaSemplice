-- Caricamento cedolini singoli gennaio-aprile 2026 (Ceraldi Group SRL, P.IVA 04523831214)
-- Nessun LUL trovato in Drive per questi mesi: i dati vengono dai cedolini singoli.
-- Solo INSERT con ON CONFLICT DO NOTHING. Nessuna modifica ad altre righe o tabelle.
-- Netti come letti nel testo del cedolino ("NETTO DEL MESE"). Stampe di controllo: nessuna.
-- Non caricati: varianti ("Variante 1/2") e copie "Nome - Mese 2026" di marzo e aprile (stesso mese/persona).

INSERT INTO public.voci_mese_certificate (codice_fiscale, nominativo, anno, mese, netto, recupero_acconto, acconto_erogato, altre_trattenute, documento_fonte, documento_nome, tipo_documento, timbro_inail, stampa_provvisoria, nota) VALUES
-- GENNAIO 2026
('VSPVCN67T26F839P','VESPA VINCENZO',2026,1,1406.00,null,null,null,'10H6Kr0Rmg-ZWJCzJ6f64SLobWNjExfFw','Vespa Vincenzo - Gennaio 2026.pdf','cedolino',true,false,null),
('RSSCMN96M02F839N','RUSSO CARMINE',2026,1,1122.00,null,null,null,'1CrOXGy4P8AMbE0szrrFveLlz5Vqt84cD','Russo Carmine - Gennaio 2026.pdf','cedolino',true,false,null),
('TNALGU95L10F839Y','TAIANO LUIGI',2026,1,1436.00,null,null,null,'1n6sEve5Iim9MVzxFdEibztAIbIzileXc','Taiano Luigi - Gennaio 2026.pdf','cedolino',true,false,null),
('PCCSVT69P30F839G','POCCI SALVATORE',2026,1,1067.00,null,null,null,'14QQUiUHlvgFpEmDDjumv4FQikKMe797i','Pocci Salvatore - Gennaio 2026.pdf','cedolino',true,false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2026,1,1458.00,null,null,null,'1WURHmtzD4UisPzjm_AO1D-gNOF2hMMNA','Parisi Antonio - Gennaio 2026.pdf','cedolino',true,false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2026,1,1580.00,null,null,null,'14w7W9WCJRHFs-IxlT6ahEF2Mh91NV6gl','Moscato Emanuele - Gennaio 2026.pdf','cedolino',true,false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2026,1,859.00,null,null,null,'16BKIr1YNmg2_T-XtL2v4qDWht8Pyfq_A','Murolo Mario - Gennaio 2026.pdf','cedolino',true,false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2026,1,1086.00,null,null,null,'1LHIdlITw63BaftBef25uj0_evvuUjQzD','Lesina Angela - Gennaio 2026.pdf','cedolino',true,false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2026,1,1477.00,null,null,null,'1JCNxeGekl0hrKUl6-yIQGQYsCNR4IVRz','Guarino Giuliano - Gennaio 2026.pdf','cedolino',true,false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2026,1,1506.00,null,null,null,'1BHEKgxOv_RTe5Nz9hKlLua_MYwApq2rP','Ceraldi Antonietta - Gennaio 2026.pdf','cedolino',true,false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2026,1,1091.00,null,null,null,'1cwkiMiD1Bb_TxbwdoBgp3nMwcy57Q6IQ','Carotenuto Antonella - Gennaio 2026.pdf','cedolino',true,false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2026,1,1430.00,null,null,null,'1J994_s6PdzTOOqMrSUcZjR5qIvkI3J0j','Capezzuto Alessandro - Gennaio 2026.pdf','cedolino',true,false,null),
-- FEBBRAIO 2026
('VSPVCN67T26F839P','VESPA VINCENZO',2026,2,890.00,null,null,null,'1Kop6FchMmUgQ0qrClVjpxcCY1kcMvhY7','Vespa Vincenzo - Febbraio 2026.pdf','cedolino',true,false,null),
('RSSCMN96M02F839N','RUSSO CARMINE',2026,2,464.00,null,null,null,'1X1lv-X-5Ymjz8-wsXvsQ63j75h0H6NAb','Russo Carmine - Febbraio 2026.pdf','cedolino',true,false,null),
('TNALGU95L10F839Y','TAIANO LUIGI',2026,2,802.00,null,null,null,'1xrECmV_pcR6w5WsHZN6FLXygezjVHb3-','Taiano Luigi - Febbraio 2026.pdf','cedolino',true,false,null),
('PCCSVT69P30F839G','POCCI SALVATORE',2026,2,579.00,null,null,null,'1icHkqUh_24Ae7GryJEFyFUjZstn6DxW1','Pocci Salvatore - Febbraio 2026.pdf','cedolino',true,false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2026,2,936.00,null,null,null,'1BcJONGY0cnfSHirg7RqCVyTrVzWtdK59','Parisi Antonio - Febbraio 2026.pdf','cedolino',true,false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2026,2,867.00,null,null,null,'1XZyreY0eQql0kU9YOV7Yrib3vlAWTO_B','Moscato Emanuele - Febbraio 2026.pdf','cedolino',true,false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2026,2,280.00,null,null,null,'1hi3Xn9HdEOhV0AlEoUXq77EydRmcFDmf','Murolo Mario - Febbraio 2026.pdf','cedolino',true,false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2026,2,520.00,null,null,null,'1jrUQndUsQaR_41sjKb239zxjdNkm6w5L','Lesina Angela - Febbraio 2026.pdf','cedolino',true,false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2026,2,1624.00,null,null,null,'1cVo1vJPCWv_1ZzwfcjCP8LFBAeonSfAw','Guarino Giuliano - Febbraio 2026.pdf','cedolino',true,false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2026,2,613.00,null,null,null,'1nUwQ9-kra5K9fhA7NGuIT5Y1sunHq1wk','Ceraldi Antonietta - Febbraio 2026.pdf','cedolino',true,false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2026,2,504.00,null,null,null,'1zlT3LfXSC2dx8mi_Vdwh_1Gc8464KkBo','Carotenuto Antonella - Febbraio 2026.pdf','cedolino',true,false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2026,2,801.00,null,null,null,'10ruUklY8KIFS9iDsfJ1FvsWs1xmI1RWD','Capezzuto Alessandro - Febbraio 2026.pdf','cedolino',true,false,null),
-- MARZO 2026
('RSSCMN96M02F839N','RUSSO CARMINE',2026,3,874.00,null,null,null,'1W_kv2WIFK4SopSBJ5bY0zOQT32ZFyK7C','2026-03 - RUSSO CARMINE - RSSCMN96M02F839N.pdf','cedolino',true,false,null),
('PCCSVT69P30F839G','POCCI SALVATORE',2026,3,930.00,null,null,null,'1-BGouEFp9QfLSh2S6VM0V9ItI9Xj1B9a','2026-03 - POCCI SALVATORE - PCCSVT69P30F839G.pdf','cedolino',true,false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2026,3,780.00,null,null,null,'1LEudN8IXWxH0vlvpKbk-VsaxSvGZNKnD','2026-03 - LESINA ANGELA - LSNNGL96H58F839P.pdf','cedolino',true,false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2026,3,1350.00,null,null,null,'1UKmMCHqO8ZCNScktmAYTPCHeCilZrxfg','2026-03 - PARISI ANTONIO - PRSNTN80R12F839X.pdf','cedolino',true,false,null),
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2026,3,318.00,null,null,null,'1bPoiTyV8q6RIZpHvVcSFxi7nxpot_u_F','2026-03 - CERALDI ANTONIETTA - CRLNNT75M55F352C.pdf','cedolino',true,false,null),
('TNALGU95L10F839Y','TAIANO LUIGI',2026,3,1074.00,null,null,null,'1ASzDyqEVGr_b-Xndyej8RXEKJqg5-dxN','2026-03 - TAIANO LUIGI - TNALGU95L10F839Y.pdf','cedolino',true,false,null),
('VSPVCN67T26F839P','VESPA VINCENZO',2026,3,1192.00,null,null,null,'1j5nDywkdWpHXrsKhWKfBUR46en_8Eu6F','2026-03 - VESPA VINCENZO - VSPVCN67T26F839P.pdf','cedolino',true,false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2026,3,1086.00,null,null,null,'1j5GdpNoItXr8UFt7W7jFlXGuHvY88d-L','2026-03 - GUARINO GIULIANO - GRNGLN92L06F839J.pdf','cedolino',true,false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2026,3,1072.00,null,null,null,'1Bd1ARsj4Arl_LaTfpkcF3zoDsqGrMSnB','2026-03 - CAPEZZUTO ALESSANDRO - CPZLSN86D02F839I.pdf','cedolino',true,false,null),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2026,3,964.00,null,null,null,'1WRfy2vwrbtoLzcTpq-th5Rs204wYD1Cn','2026-03 - SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA - SNKJNY74H48Z209K.pdf','cedolino',true,false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2026,3,1381.00,null,null,null,'1Z0wDDqxKXPhA_zdAukCeeVvI0ukSw-VD','2026-03 - MOSCATO EMANUELE - MSCMNL88R26F839C.pdf','cedolino',true,false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2026,3,1007.00,null,null,null,'1Cj5XqMmSWxqDSUBWGTavybvjAOCHtsSX','2026-03 - CAROTENUTO ANTONELLA - CRTNNL96P52F839M.pdf','cedolino',true,false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2026,3,658.00,null,null,null,'1PrDM7zC_uvsfI7wa-pHlCn7O0P-prfA8','2026-03 - MUROLO MARIO - MRLMRA04M20F839D.pdf','cedolino',true,false,null),
-- APRILE 2026
('CRLNNT75M55F352C','CERALDI ANTONIETTA',2026,4,502.00,null,null,null,'1BgG7lVv68OgUedUkS_GZFWeXjWLAsQED','2026-04 - CERALDI ANTONIETTA - CRLNNT75M55F352C.pdf','cedolino',true,false,null),
('LSNNGL96H58F839P','LESINA ANGELA',2026,4,904.00,null,null,null,'1MeqT2nAL8xzy5nzF1AMuejQStdb1xXpL','2026-04 - LESINA ANGELA - LSNNGL96H58F839P.pdf','cedolino',true,false,null),
('GRNGLN92L06F839J','GUARINO GIULIANO',2026,4,1704.00,null,null,null,'1t9gqIROBa82i6ghb1tfn179IAdg6c5FP','2026-04 - GUARINO GIULIANO - GRNGLN92L06F839J.pdf','cedolino',true,false,null),
('RSSCMN96M02F839N','RUSSO CARMINE',2026,4,900.00,null,null,null,'15GHi5SxaLQeQdl5s1e30ZUFovNAnW4eX','2026-04 - RUSSO CARMINE - RSSCMN96M02F839N.pdf','cedolino',true,false,null),
('TNALGU95L10F839Y','TAIANO LUIGI',2026,4,1111.00,null,null,null,'144sEwCFGTbW2y1TvoNJfMjJ-hIIPUBKX','2026-04 - TAIANO LUIGI - TNALGU95L10F839Y.pdf','cedolino',true,false,null),
('CPZLSN86D02F839I','CAPEZZUTO ALESSANDRO',2026,4,1109.00,null,null,null,'1oXFACcIb_3zX1oaay9Ywt2qxE8LEmrAk','2026-04 - CAPEZZUTO ALESSANDRO - CPZLSN86D02F839I.pdf','cedolino',true,false,null),
('MRLMRA04M20F839D','MUROLO MARIO',2026,4,604.00,null,null,null,'1ZQL8BVOkI7yJ_JWZQh_CfoISamFmxWwG','2026-04 - MUROLO MARIO - MRLMRA04M20F839D.pdf','cedolino',true,false,null),
('CRTNNL96P52F839M','CAROTENUTO ANTONELLA',2026,4,1047.00,null,null,null,'1O-RuVg0xiEFsLRSo0JRORPyNNuz7W_iN','2026-04 - CAROTENUTO ANTONELLA - CRTNNL96P52F839M.pdf','cedolino',true,false,null),
('PRSNTN80R12F839X','PARISI ANTONIO',2026,4,1267.00,null,null,null,'1Ev0Hp0eDpTfCODWbMFsiSwkxgi2R5MfM','2026-04 - PARISI ANTONIO - PRSNTN80R12F839X.pdf','cedolino',true,false,null),
('SNKJNY74H48Z209K','SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA',2026,4,794.00,null,null,null,'1SXNUYVxRDUbpntUgHg1fEod_HCh8ADOP','2026-04 - SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA - SNKJNY74H48Z209K.pdf','cedolino',true,false,null),
('VSPVCN67T26F839P','VESPA VINCENZO',2026,4,1461.00,null,null,null,'1IdU1ExGKLgIdmbFcagzV7odesKISs956','2026-04 - VESPA VINCENZO - VSPVCN67T26F839P.pdf','cedolino',true,false,null),
('MSCMNL88R26F839C','MOSCATO EMANUELE',2026,4,2656.00,null,null,null,'1W18D21r2AE4MGP-pBLSMO93japq8hLKx','2026-04 - MOSCATO EMANUELE - MSCMNL88R26F839C.pdf','cedolino',true,false,'netto alto da verificare; nel cedolino compare voce 000081 Anticipazione T.F.R. 1.500,00 (probabilmente gia nel netto)'),
('PCCSVT69P30F839G','POCCI SALVATORE',2026,4,530.00,null,null,null,'1e5ZG_IBgFt0r3F643TEDmCRd6FjRMZ-Z','2026-04 - POCCI SALVATORE - PCCSVT69P30F839G.pdf','cedolino',true,false,null)
ON CONFLICT (codice_fiscale, anno, mese, documento_fonte) DO NOTHING;
