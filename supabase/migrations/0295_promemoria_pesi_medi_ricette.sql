-- 0295: domanda per il titolare sui pesi medi usati per convertire le unità delle ricette (17/11/2026). Vedi 0294.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-24', 'Ricette: pesi medi per convertire grammi, pezzi e litri',
  'Per calcolare il costo delle ricette ho usato pesi medi: uovo 55 g, tuorlo 20 g, limone 120 g, carota 80 g, cipolla 150 g, peperone 200 g, lime 70 g, ciliegia candita 5 g, bustina di vanillina 0,5 g; panna 1 kg al litro, olio extravergine 0,915, passata 1,05, maionese 0,95, margarina 0,92. Sono nella tabella nomi_nostri_conversioni, segnati da confermare. Confermi o dai i tuoi pesi? Da sistemare prima anche: aglio, mirtilli e olio di semi (prezzo in fattura sbagliato), bucatini e pasta mista (prezzo a pacco senza peso), gocce di cioccolato (prezzo di un altro prodotto).',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento = 'Ricette: pesi medi per convertire grammi, pezzi e litri');
