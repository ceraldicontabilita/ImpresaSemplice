-- 0228: (1) 7 pagamenti dell'Excel agganciati a movimenti di banca con data diversa dalla competenza; (2) movimenti di banca intestati ai dipendenti che non stanno nel foglio bonifici dell'Excel.

update public.partitario_stipendi set data = date '2022-06-01', movimento_id = 5899, riferimento = 'bonifico 01/06/2022',
  nota = regexp_replace(nota, 'Nessun movimento di banca trovato.*\(Excel riga', 'Agganciato al movimento di banca con nome e importo uguali, pagato in data diversa dalla competenza. (Excel riga')
 where storico and nota like '%(Excel riga 12)%' and movimento_id is null;
update public.bonifici_excel_abbinamenti set movimento_id = 5899, data_pagamento = date '2022-06-01', esito = 'nome_lontano' where id = 12;
update public.pagamenti_riferimenti set movimento_id = 5899, data = date '2022-06-01', riferimento = 'bonifico 01/06/2022',
  codice_banca = (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = 5899),
  fonti = 'Excel Prima Nota Salari (foglio bonifici) + estratto conto', certezza = 'da confermare'
 where partitario_id = (select partitario_id from public.bonifici_excel_abbinamenti where id = 12);
update public.partitario_stipendi set data = date '2021-06-01', movimento_id = 3344, riferimento = 'bonifico 01/06/2021',
  nota = regexp_replace(nota, 'Nessun movimento di banca trovato.*\(Excel riga', 'Agganciato al movimento di banca con nome e importo uguali, pagato in data diversa dalla competenza. (Excel riga')
 where storico and nota like '%(Excel riga 247)%' and movimento_id is null;
update public.bonifici_excel_abbinamenti set movimento_id = 3344, data_pagamento = date '2021-06-01', esito = 'nome_lontano' where id = 247;
update public.pagamenti_riferimenti set movimento_id = 3344, data = date '2021-06-01', riferimento = 'bonifico 01/06/2021',
  codice_banca = (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = 3344),
  fonti = 'Excel Prima Nota Salari (foglio bonifici) + estratto conto', certezza = 'da confermare'
 where partitario_id = (select partitario_id from public.bonifici_excel_abbinamenti where id = 247);
update public.partitario_stipendi set data = date '2022-01-31', movimento_id = 3159, riferimento = 'bonifico 31/01/2022',
  nota = regexp_replace(nota, 'Nessun movimento di banca trovato.*\(Excel riga', 'Agganciato al movimento di banca con nome e importo uguali, pagato in data diversa dalla competenza. (Excel riga')
 where storico and nota like '%(Excel riga 291)%' and movimento_id is null;
update public.bonifici_excel_abbinamenti set movimento_id = 3159, data_pagamento = date '2022-01-31', esito = 'nome_lontano' where id = 291;
update public.pagamenti_riferimenti set movimento_id = 3159, data = date '2022-01-31', riferimento = 'bonifico 31/01/2022',
  codice_banca = (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = 3159),
  fonti = 'Excel Prima Nota Salari (foglio bonifici) + estratto conto', certezza = 'da confermare'
 where partitario_id = (select partitario_id from public.bonifici_excel_abbinamenti where id = 291);
update public.partitario_stipendi set data = date '2022-05-02', movimento_id = 5836, riferimento = 'bonifico 02/05/2022',
  nota = regexp_replace(nota, 'Nessun movimento di banca trovato.*\(Excel riga', 'Agganciato al movimento di banca con nome e importo uguali, pagato in data diversa dalla competenza. (Excel riga')
 where storico and nota like '%(Excel riga 330)%' and movimento_id is null;
update public.bonifici_excel_abbinamenti set movimento_id = 5836, data_pagamento = date '2022-05-02', esito = 'nome_lontano' where id = 330;
update public.pagamenti_riferimenti set movimento_id = 5836, data = date '2022-05-02', riferimento = 'bonifico 02/05/2022',
  codice_banca = (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = 5836),
  fonti = 'Excel Prima Nota Salari (foglio bonifici) + estratto conto', certezza = 'da confermare'
 where partitario_id = (select partitario_id from public.bonifici_excel_abbinamenti where id = 330);
update public.partitario_stipendi set data = date '2022-05-11', movimento_id = 5853, riferimento = 'bonifico 11/05/2022',
  nota = regexp_replace(nota, 'Nessun movimento di banca trovato.*\(Excel riga', 'Agganciato al movimento di banca con nome e importo uguali, pagato in data diversa dalla competenza. (Excel riga')
 where storico and nota like '%(Excel riga 342)%' and movimento_id is null;
update public.bonifici_excel_abbinamenti set movimento_id = 5853, data_pagamento = date '2022-05-11', esito = 'nome_lontano' where id = 342;
update public.pagamenti_riferimenti set movimento_id = 5853, data = date '2022-05-11', riferimento = 'bonifico 11/05/2022',
  codice_banca = (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = 5853),
  fonti = 'Excel Prima Nota Salari (foglio bonifici) + estratto conto', certezza = 'da confermare'
 where partitario_id = (select partitario_id from public.bonifici_excel_abbinamenti where id = 342);
update public.partitario_stipendi set data = date '2022-06-10', movimento_id = 5944, riferimento = 'bonifico 10/06/2022',
  nota = regexp_replace(nota, 'Nessun movimento di banca trovato.*\(Excel riga', 'Agganciato al movimento di banca con nome e importo uguali, pagato in data diversa dalla competenza. (Excel riga')
 where storico and nota like '%(Excel riga 354)%' and movimento_id is null;
update public.bonifici_excel_abbinamenti set movimento_id = 5944, data_pagamento = date '2022-06-10', esito = 'nome_lontano' where id = 354;
update public.pagamenti_riferimenti set movimento_id = 5944, data = date '2022-06-10', riferimento = 'bonifico 10/06/2022',
  codice_banca = (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = 5944),
  fonti = 'Excel Prima Nota Salari (foglio bonifici) + estratto conto', certezza = 'da confermare'
 where partitario_id = (select partitario_id from public.bonifici_excel_abbinamenti where id = 354);
update public.partitario_stipendi set data = date '2022-06-10', movimento_id = 5952, riferimento = 'bonifico 10/06/2022',
  nota = regexp_replace(nota, 'Nessun movimento di banca trovato.*\(Excel riga', 'Agganciato al movimento di banca con nome e importo uguali, pagato in data diversa dalla competenza. (Excel riga')
 where storico and nota like '%(Excel riga 490)%' and movimento_id is null;
update public.bonifici_excel_abbinamenti set movimento_id = 5952, data_pagamento = date '2022-06-10', esito = 'nome_lontano' where id = 490;
update public.pagamenti_riferimenti set movimento_id = 5952, data = date '2022-06-10', riferimento = 'bonifico 10/06/2022',
  codice_banca = (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = 5952),
  fonti = 'Excel Prima Nota Salari (foglio bonifici) + estratto conto', certezza = 'da confermare'
 where partitario_id = (select partitario_id from public.bonifici_excel_abbinamenti where id = 490);

with src0(movimento_id, dipendente, data, importo, conto, grande) as (values
(1731,'CERALDI VALERIO','2019-04-15',51.00,'BNL c/c 4500/52380',false),
(1751,'CERALDI VALERIO','2019-05-20',3001.00,'BNL c/c 4500/52380',false),
(2067,'CERALDI VALERIO','2019-12-23',3501.00,'BNL c/c 4500/52380',false),
(5263,'CAROTENUTO ANTONELLA','2020-03-16',744.75,'BNL',false),
(3108,'PARISI ANTONIO','2021-03-18',500.00,'BPM conto principale',false),
(13274,'DIAS MAHATHELGE KRIS','2021-12-16',853.00,'BPM conto principale',false),
(13275,'POCCI SALVATORE','2021-12-16',846.00,'BPM conto principale',false),
(13276,'DIAS MAHATHELGE KRIS','2021-12-16',449.00,'BPM conto principale',false),
(13315,'DIAS MAHATHELGE KRIS','2021-12-22',718.00,'BPM conto principale',false),
(3192,'CERALDI VINCENZO','2022-02-15',250.00,'BPM conto principale',false),
(5898,'MOSCATO EMANUELE','2022-06-01',951.00,'BPM conto principale',false),
(5929,'DIAS MAHATHELGE KRIS','2022-06-08',692.00,'BPM conto principale',false),
(5420,'LUBRANO DI DIEGO CRISTIAN','2022-09-05',500.00,'BPM conto principale',false),
(5454,'LUBRANO DI DIEGO CRISTIAN','2022-09-08',388.00,'BPM conto principale',false),
(7771,'CERALDI VINCENZO','2022-10-12',11934.00,'BPM secondo conto',true),
(7796,'CERALDI VALERIO','2022-10-20',5000.00,'BPM secondo conto',true),
(7850,'DIAS MAHATHELGE KRIS','2022-11-04',533.00,'BPM secondo conto',false),
(7887,'CERALDI VINCENZO','2022-11-14',18434.07,'BPM secondo conto',true),
(7902,'CERALDI VALERIO','2022-11-18',10000.00,'BPM secondo conto',true),
(7923,'CERALDI VALERIO','2022-11-25',8000.00,'BPM secondo conto',true),
(7196,'DIAS MAHATHELGE KRIS','2022-12-05',1167.00,'BPM conto principale',false),
(7245,'DIAS MAHATHELGE KRIS','2022-12-12',101.00,'BPM conto principale',false),
(8019,'CERALDI ANTONIETTA','2022-12-28',4579.71,'BPM secondo conto',true),
(8025,'CERALDI ANTONIETTA','2022-12-29',16500.00,'BPM secondo conto',true)),
src as (select movimento_id, dipendente, data::date as data, importo, conto, grande from src0),
ins as (
 insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota, escluso, motivo_esclusione, storico)
 select dipendente, data, 'acconto', 'bonifico '||to_char(data,'DD/MM/YYYY'), importo, movimento_id,
  '[0228] Movimento di banca ('||conto||') con il nome del dipendente, non presente nel foglio bonifici dell''Excel.',
  grande, case when grande then 'Importo grande non presente nell''Excel: probabile prestito o utili, da confermare con il titolare' end, true
 from src returning id, movimento_id)
insert into public.pagamenti_riferimenti (partitario_id, dipendente, data, importo, movimento_id, codice_banca, fonti, certezza, nota, riferimento)
select i.id, s.dipendente, s.data, s.importo, s.movimento_id,
 (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = s.movimento_id),
 'estratto conto ('||s.conto||')', case when s.grande then 'da confermare' else 'certo' end,
 '[0228] storico prima del 2023, solo in banca', 'bonifico '||to_char(s.data,'DD/MM/YYYY')
from ins i join src s on s.movimento_id = i.movimento_id;
