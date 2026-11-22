-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114123916): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists iva_credito_catena (
  periodo_imposta int not null,
  identificativo text,
  progressivo text,
  data_invio date,
  stato text not null check (stato in ('valida','sostituita','non leggibile')),
  vl1_iva_debito numeric, vl2_iva_detraibile numeric, vl3_imposta_dovuta numeric,
  vl8_credito_anno_precedente numeric, vl9_credito_compensato_f24 numeric,
  vx1_iva_da_versare numeric, vx2_credito_risultante numeric,
  f24_6099_compensato numeric, differenza_f24_credito numeric,
  documenti uuid[] not null default '{}',
  nota text,
  creato_il timestamptz default now(),
  primary key (periodo_imposta, stato, identificativo)
);
insert into iva_credito_catena(periodo_imposta,identificativo,progressivo,data_invio,stato,vl1_iva_debito,vl2_iva_detraibile,vl3_imposta_dovuta,vl8_credito_anno_precedente,vl9_credito_compensato_f24,vx1_iva_da_versare,vx2_credito_risultante,nota) values
(2016,'12245150580','0000003','2017-02-24','valida',85891,32877,53014,0,0,6832,0,'Terza trasmissione dello stesso identificativo (le precedenti non sono in archivio). La dichiarazione del 2015 non è in archivio: credito di partenza 0 come da rigo VL8 vuoto.'),
(2017,'17565234959','0000018','2018-04-24','sostituita',50926,37632,13294,0,0,0,3923,'Prima dichiarazione 2017: credito 3.923. Sostituita dopo due mesi.'),
(2017,'19400551128','0000001','2018-06-26','valida',52039,37632,14407,0,0,0,3363,'Dichiarazione valida: credito 3.363 (560 in meno della prima).'),
(2018,'12503559828','0000001','2019-04-29','valida',59711,45656,14055,3363,3363,0,2642,null),
(2019,'17465854945','0000013','2020-02-27','valida',66007,42689,23318,2642,2642,0,2400,null),
(2020,'17332828777','0000009','2021-04-26','valida',27400,18873,8527,2400,2400,0,0,'Credito azzerato. Il rigo VL41 riporta 2.974 e 124: differenza tra IVA periodica dovuta e versata, da controllare sul PDF.'),
(2021,'16475868926','0000001','2022-04-27','valida',37654,27978,9676,0,0,0,451,null),
(2022,'17253924271','0000002','2023-05-02','valida',72650,43522,29128,451,451,0,411,null),
(2023,'16232014575','0000002','2024-04-24','non leggibile',null,null,null,null,null,null,1462,'Il testo del PDF contiene solo l''informativa: i righi non sono leggibili. Il credito 1.462 si ricava dal rigo VL8 della dichiarazione 2024.'),
(2024,'10261843956','0000003','2025-04-18','valida',75876,76300,0,1462,null,0,7784,'Imposta a credito VL4 = 424.'),
(2025,'18402817671','0000001','2026-04-26','valida',85812,75869,9943,7784,null,0,4676,null)
on conflict do nothing;
update iva_credito_catena c set documenti = coalesce((select array_agg(distinct d.id) from documenti d join documenti_testo t on t.documento_id=d.id where regexp_replace(left(t.testo,600),'\s+',' ','g') like '%Identificativo dichiarazione: '||c.identificativo||' - %'),'{}');
update iva_credito_catena c set f24_6099_compensato = (select coalesce(sum(r.credito),0) from f24_righe_uniche r where r.codice='6099' and r.anno=c.periodo_imposta and r.credito>0) where c.stato <> 'sostituita';
update iva_credito_catena c set f24_6099_compensato = (select coalesce(sum(r.credito),0) from f24_righe_uniche r where r.codice='6099' and r.anno=2017 and r.credito>0) where c.stato='sostituita';
update iva_credito_catena set differenza_f24_credito = f24_6099_compensato - vx2_credito_risultante where vx2_credito_risultante is not null;