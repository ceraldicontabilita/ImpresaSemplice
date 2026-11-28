
-- Prospetti Agenzia delle Entrate verificati sulle scansioni, codice atto e importi confrontati con gli F24.
insert into public.documenti
  (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, categoria, anno_riferimento, sottotipo)
values
  ('6ebe7baf33647ffe28713ba89572887130efff20f02516a012525e2c6a8ad848', 'da_classificare', 'Dilazione avviso bonario IVA 2012.pdf', 'application/pdf', 8376925, now(), 'conservato', 'Avvisi bonari e comunicazioni AdE', 2012, 'comunicazione_irregolarita'),
  ('5fe1ff6eb0a6f0896f32274894d88a66e3e0c658604fbd0abb31cf8279db229a', 'da_classificare', 'Dilazione avviso bonario IVA 2013.pdf', 'application/pdf', 11007641, now(), 'conservato', 'Avvisi bonari e comunicazioni AdE', 2013, 'piano_rate_f24')
on conflict (sha256) do nothing;

insert into public.documenti_posizioni (documento_id, drive_id, percorso)
select d.id, v.drive_id, v.percorso
from (values
  ('6ebe7baf33647ffe28713ba89572887130efff20f02516a012525e2c6a8ad848','1rqXhsdVV6mgusE3XHIuNW6O8L3Aysy3g','1PfZLyr2pXTOGiZBVwUj7Uuh9HOAxIyQz'),
  ('5fe1ff6eb0a6f0896f32274894d88a66e3e0c658604fbd0abb31cf8279db229a','13H8AWoGwapC7075NhfD0e4SdsIPRkf6d','19dfwxxjhKvv8-5K_St1hoTCsEAdZdEg5')
) v(impronta, drive_id, percorso)
join public.documenti d on d.sha256 = v.impronta
where not exists (select 1 from public.documenti_posizioni p where p.drive_id = v.drive_id)
on conflict do nothing;

insert into public.letture_riscossione (
  documento_id, sottotipo, ente_emittente, numero_atto, ente_creditore, anno, importo_totale,
  data_atto, numero_rate, intestatario, codice_fiscale, note_lettura, campi_mancanti, completo
)
select d.id, v.sottotipo, 'Agenzia delle Entrate', v.codice, 'Agenzia delle Entrate', v.anno, v.importo,
  v.data_atto, 20, 'CERALDI GROUP SRL', '04523831214', v.nota, array[]::text[], true
from (values
  ('6ebe7baf33647ffe28713ba89572887130efff20f02516a012525e2c6a8ad848','comunicazione_irregolarita','08139101326',2012,30564.65,date '2015-06-04',
   'Il fascicolo contiene la stampa della comunicazione di irregolarità e il prospetto dell’Agenzia delle Entrate.'),
  ('5fe1ff6eb0a6f0896f32274894d88a66e3e0c658604fbd0abb31cf8279db229a','piano_rate_f24','07346511426',2013,17749.40,date '2016-05-31',
   'Prospetto delle scadenze e modelli F24 numerati. La comunicazione d’origine è ancora da trovare.')
) v(impronta, sottotipo, codice, anno, importo, data_atto, nota)
join public.documenti d on d.sha256 = v.impronta
on conflict (documento_id) do nothing;

create or replace view public.riscossione_scadenze_f24_operativo
with (security_invoker = true) as
with scadenze(codice_atto, n, scadenza, capitale, interessi) as (
  values ('48229860910', 1, date '2011-07-13', 1666.03, 0.00),
         ('48229860910', 2, date '2011-10-31', 1665.98, 24.44),
         ('48229860910', 3, date '2012-01-31', 1665.98, 39.14),
         ('48229860910', 4, date '2012-04-30', 1665.98, 53.52),
         ('48229860910', 5, date '2012-07-31', 1665.98, 68.21),
         ('48229860910', 6, date '2012-10-31', 1665.98, 82.91),
         ('48229860910', 7, date '2013-01-31', 1665.98, 97.61),
         ('08139101326', 1, date '2015-07-06', 1528.28, 0.00),
         ('08139101326', 2, date '2015-11-02', 1528.23, 13.48),
         ('08139101326', 3, date '2016-02-01', 1528.23, 26.96),
         ('08139101326', 4, date '2016-05-02', 1528.23, 40.15),
         ('08139101326', 5, date '2016-08-22', 1528.23, 53.63),
         ('08139101326', 6, date '2016-10-31', 1528.23, 67.12),
         ('08139101326', 7, date '2017-01-31', 1528.23, 80.60),
         ('08139101326', 8, date '2017-05-02', 1528.23, 93.64),
         ('08139101326', 9, date '2017-07-31', 1528.23, 107.12),
         ('08139101326', 10, date '2017-10-31', 1528.23, 120.60),
         ('08139101326', 11, date '2018-01-31', 1528.23, 134.09),
         ('08139101326', 12, date '2018-04-30', 1528.23, 147.13),
         ('08139101326', 13, date '2018-07-31', 1528.23, 160.61),
         ('08139101326', 14, date '2018-10-31', 1528.23, 174.09),
         ('08139101326', 15, date '2019-01-31', 1528.23, 187.57),
         ('08139101326', 16, date '2019-04-30', 1528.23, 200.62),
         ('08139101326', 17, date '2019-07-31', 1528.23, 214.10),
         ('08139101326', 18, date '2019-10-31', 1528.23, 227.58),
         ('08139101326', 19, date '2020-01-31', 1528.23, 241.06),
         ('08139101326', 20, date '2020-04-30', 1528.23, 254.25),
         ('07346511426', 1, date '2016-06-30', 887.47, 0.00),
         ('07346511426', 2, date '2016-09-30', 887.47, 7.83),
         ('07346511426', 3, date '2017-01-02', 887.47, 15.66),
         ('07346511426', 4, date '2017-03-31', 887.47, 23.32),
         ('07346511426', 5, date '2017-06-30', 887.47, 31.06),
         ('07346511426', 6, date '2017-10-02', 887.47, 38.89),
         ('07346511426', 7, date '2018-01-02', 887.47, 46.72),
         ('07346511426', 8, date '2018-04-03', 887.47, 54.38),
         ('07346511426', 9, date '2018-07-02', 887.47, 62.12),
         ('07346511426', 10, date '2018-10-01', 887.47, 69.95),
         ('07346511426', 11, date '2018-12-31', 887.47, 77.78),
         ('07346511426', 12, date '2019-04-01', 887.47, 85.44),
         ('07346511426', 13, date '2019-07-01', 887.47, 93.18),
         ('07346511426', 14, date '2019-09-30', 887.47, 101.01),
         ('07346511426', 15, date '2019-12-31', 887.47, 108.84),
         ('07346511426', 16, date '2020-03-31', 887.47, 116.59),
         ('07346511426', 17, date '2020-06-30', 887.47, 124.33),
         ('07346511426', 18, date '2020-09-30', 887.47, 132.16),
         ('07346511426', 19, date '2020-12-31', 887.47, 139.99),
         ('07346511426', 20, date '2021-03-31', 887.47, 147.65)
), fonti(codice_atto, sha256) as (
  values ('48229860910','b1bc98abbe8a6009f105d1b05d2d521c8465493ae8c0d6d83ee76880bf6343fc'),
         ('08139101326','6ebe7baf33647ffe28713ba89572887130efff20f02516a012525e2c6a8ad848'),
         ('07346511426','5fe1ff6eb0a6f0896f32274894d88a66e3e0c658604fbd0abb31cf8279db229a')
)
select a.numero_atto as codice_atto, r.n, r.scadenza, r.capitale, r.interessi,
  v.data_versamento, v.fonte, v.drive_id, p.drive_id as piano_drive_id
from public.letture_riscossione a
join public.documenti d on d.id = a.documento_id
join fonti f on f.sha256 = d.sha256 and f.codice_atto = a.numero_atto
join scadenze r on r.codice_atto = a.numero_atto
left join lateral (
  select dp.drive_id from public.documenti_posizioni dp where dp.documento_id = d.id order by dp.id limit 1
) p on true
left join lateral (
  select case when count(distinct f24.data_versamento) = 1 then min(f24.data_versamento) end data_versamento,
    case when count(distinct f24.data_versamento) = 1 then
      (array_agg(f24.fonte order by (f24.fonte ilike 'quietanza%') desc, (f24.drive_id is not null) desc, f24.documento_id))[1] end fonte,
    case when count(distinct f24.data_versamento) = 1 then
      (array_agg(f24.drive_id order by (f24.fonte ilike 'quietanza%') desc, (f24.drive_id is not null) desc, f24.documento_id))[1] end drive_id
  from public.riscossione_versamenti_operativo f24
  where f24.codice_atto = r.codice_atto and f24.imposta_9001 = r.capitale
    and coalesce(f24.sanzioni_9002, 0) = r.interessi
    and f24.data_versamento between r.scadenza - 31 and r.scadenza + 31
) v on true;
