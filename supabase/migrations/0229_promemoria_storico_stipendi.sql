-- 0229: domande per il titolare dopo l'inserimento dello storico 2018-2022 (migrazioni 0227-0228) e la verifica con le CU.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato) values
 (date '2026-11-23', 'Storico pagamenti 2018-2022: da confermare',
  'Ho inserito nel partitario (come storico, dal 2018) i 523 pagamenti del foglio bonifici dell''Excel: 161 con bonifico di banca certo (nome e importo uguali), 31 pagati mesi dopo la competenza, 77 agganciati solo per importo (assegni o distinte senza nome, da confermare), 27 con data dall''elenco certificato ma senza movimento, 227 senza movimento (data = fine mese di competenza). Per il 2018 e fino a settembre 2019 non ci sono estratti conto: ti risulta che ci fossero contanti o assegni?', 'aperto'),
 (date '2026-11-23', 'Movimenti di banca grandi intestati a Valerio, Vincenzo, Antonietta (ott-dic 2022)',
  'Sette bonifici grandi dal 12/10/2022 al 29/12/2022 (11.934, 5.000, 18.434, 10.000, 8.000, 4.580, 16.500 euro) hanno il nome del dipendente ma non sono nel foglio Excel. Li ho messi nello storico come ESCLUSI (probabili prestiti o utili). Sono stipendi, prestiti o utili?', 'aperto'),
 (date '2026-11-23', 'Foglio bonifici Excel 2023-2025: 80 pagamenti senza bonifico nel partitario',
  'Dal 2023 il partitario è certo (banca + elenco). Nell''Excel restano 80 pagamenti che non trovo (alcuni sono doppioni del foglio, per esempio le righe di luglio 2025 uguali a dicembre 2024). Non li ho inseriti per non alterare il certificato. Li vuoi inserire lo stesso? Elenco nel file excel_2023_2025_non_trovati.csv consegnato il 16/11/2026.', 'aperto'),
 (date '2026-11-23', 'D''Alma 2022: due elaborazioni delle buste marzo-agosto',
  'Per marzo-agosto 2022 ci sono due versioni di ogni busta di D''Alma (la CU torna con la prima). Quale è quella pagata? Serve per chiudere la differenza di 8 euro di imponibile e 5,47 di contributi con la CU 2023.', 'aperto'),
 (date '2026-11-23', 'Estratti conto: periodi che mancano davvero',
  'BNL 3192: mancano 04/2018-09/2019, 04/2020-06/2021 e tutto dal 2024. BNL 2380 (conto di Valerio): ho solo aprile-settembre 2019. BPM 5627: ho 07/2021-12/2023 (chiuso?). BPM 5462: completo fino a settembre 2026. Hai gli altri estratti o l''elenco movimenti dal sito della banca?', 'aperto');
