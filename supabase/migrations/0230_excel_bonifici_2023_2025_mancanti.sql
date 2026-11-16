-- 0230: pagamenti dell'Excel (foglio bonifici) 2023-2025 che il titolare conferma come fatti e che non hanno un corrispondente nel partitario certificato (22; gli altri 58 ci sono già con la data vera di banca). Esclusi due dubbi: Parisi 1.450 e Taiano 1.350 di agosto 2023, stessi importi dei bonifici dell'8/8/2023 già assegnati dal titolare a Moscato e Dias.
with src(dipendente, data, importo, anno_c, mese_c, fonte_data) as (values
('TAIANO LUIGI','2023-05-31',110.00,2023,5,'data = ultimo giorno del mese di competenza'),
('D''ALMA VINCENZO','2023-06-30',4.88,2023,6,'data = ultimo giorno del mese di competenza'),
('CAROTENUTO ANTONELLA','2023-07-31',251.00,2023,7,'data = ultimo giorno del mese di competenza'),
('SOLLA VINCENZO','2023-10-31',1300.00,2023,10,'data = ultimo giorno del mese di competenza'),
('CHAKIR ABDELILAH','2023-12-31',1338.00,2023,12,'data = ultimo giorno del mese di competenza'),
('GUARINO GIULIANO','2024-02-05',889.00,2023,12,'data 05/02/2024 dalla tabella incollata'),
('MOSCATO EMANUELE','2024-02-05',57.00,2023,12,'data 05/02/2024 dalla tabella incollata'),
('PARISI ANTONIO','2024-02-05',477.00,2023,12,'data 05/02/2024 dalla tabella incollata'),
('SEGRETO FABIO','2023-12-31',156.89,2023,12,'data = ultimo giorno del mese di competenza'),
('SOLLA VINCENZO','2024-02-05',795.76,2023,12,'data 05/02/2024 dalla tabella incollata'),
('VESPA VINCENZO','2023-12-31',11.60,2023,12,'data = ultimo giorno del mese di competenza'),
('CERALDI VALERIO','2024-02-29',1835.00,2024,2,'data = ultimo giorno del mese di competenza'),
('CHAKIR ABDELILAH','2024-02-29',1237.00,2024,2,'data = ultimo giorno del mese di competenza'),
('POSLIGUA OROSCO WILLIAM MANUEL','2024-03-31',126.34,2024,3,'data = ultimo giorno del mese di competenza'),
('SOLLA VINCENZO','2024-05-31',731.00,2024,5,'data = ultimo giorno del mese di competenza'),
('PARISI ANTONIO','2024-06-30',1263.00,2024,6,'data = ultimo giorno del mese di competenza'),
('SOLLA VINCENZO','2024-06-30',984.97,2024,6,'data = ultimo giorno del mese di competenza'),
('VESPA VINCENZO','2024-06-30',1388.00,2024,6,'data = ultimo giorno del mese di competenza'),
('CERALDI VALERIO','2024-09-30',954.29,2024,9,'data = ultimo giorno del mese di competenza'),
('ARIANTE MARCELLA','2025-02-28',1.00,2025,2,'data = ultimo giorno del mese di competenza')),
ins as (
 insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, nota, escluso, storico)
 select dipendente, data::date, 'acconto', 'Excel bonifici '||lpad(mese_c::text,2,'0')||'/'||anno_c, importo,
  '[0230] Excel Prima Nota Salari, foglio bonifici, competenza '||lpad(mese_c::text,2,'0')||'/'||anno_c||'. Il titolare dice che sono bonifici fatti. Nessun movimento di banca trovato (cassa o conto senza estratti); '||fonte_data||'.',
  false, false
 from src returning id, dipendente, data, importo, riferimento)
insert into public.pagamenti_riferimenti (partitario_id, dipendente, data, importo, fonti, certezza, nota, riferimento)
select id, dipendente, data, importo, 'Excel Prima Nota Salari (foglio bonifici), confermato dal titolare come bonifico fatto', 'da confermare',
 '[0230] senza movimento di banca', riferimento
from ins;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato) values
 (date '2026-11-23', 'Excel agosto 2023: Parisi 1.450 e Taiano 1.350',
  'Nel foglio bonifici ci sono Parisi 1.450 e Taiano 1.350 per agosto 2023, ma i bonifici dell''8/8/2023 con questi importi sono stati assegnati da te a Moscato e Dias. Sono pagamenti in più o un errore del foglio? Non li ho inseriti.', 'aperto');
