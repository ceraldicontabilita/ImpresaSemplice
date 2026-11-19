-- 0412: mutuo BNL (letto dal piano BNL del 16/06/2021) e viste di lettura per la pagina Mutui (19/11/2026).

-- BNL: solo i dati scritti nel documento «piano d'ammortamento» della BNL (pratica 01 6112810).
insert into public.mutui_finanziamenti (chiave, numero, tipo, importo_accordato, tasso, data_stipula, data_scadenza, estinto_il, nota)
select 'BNL6112810', 'BNL pratica 01 6112810', 'Mutuo BNL (impiego Italia euro), tasso variabile',
       public.mutui_num((regexp_match(x.tx,'IMPORTO DEL FINANZIAMENTO : ([0-9.,]+)'))[1]),
       public.mutui_num(replace((regexp_match(x.tx,'NOMIN\. (\d) , (\d+)'))[1] || ',' || (regexp_match(x.tx,'NOMIN\. (\d) , (\d+)'))[2],' ','')) ,
       to_date((regexp_match(x.tx,'STIPULA DATA : (\d\d) / (\d\d) / (\d{4})'))[1] || '/' || (regexp_match(x.tx,'STIPULA DATA : (\d\d) / (\d\d) / (\d{4})'))[2] || '/' || (regexp_match(x.tx,'STIPULA DATA : (\d\d) / (\d\d) / (\d{4})'))[3], 'DD/MM/YYYY'),
       to_date((regexp_match(x.tx,'ULTIMA RATA : (\d\d) / (\d\d) / (\d{4})'))[1] || '/' || (regexp_match(x.tx,'ULTIMA RATA : (\d\d) / (\d\d) / (\d{4})'))[2] || '/' || (regexp_match(x.tx,'ULTIMA RATA : (\d\d) / (\d\d) / (\d{4})'))[3], 'DD/MM/YYYY'),
       to_date((regexp_match(x.tx,'ESTINZ\. : (\d\d) / (\d\d) / (\d{4})'))[1] || '/' || (regexp_match(x.tx,'ESTINZ\. : (\d\d) / (\d\d) / (\d{4})'))[2] || '/' || (regexp_match(x.tx,'ESTINZ\. : (\d\d) / (\d\d) / (\d{4})'))[3], 'DD/MM/YYYY'),
       'Dati dal piano BNL del 16/06/2021: tasso nominale al momento della stampa, ultima rata prevista (data_scadenza) e data di estinzione scritte nel documento. Le rate del piano BNL non sono state caricate. Il mutuo Banco BPM 5217466 è una «surroga» del 24/02/2021 (scritto nel suo rendiconto), due giorni prima dell''estinzione BNL: probabile sostituzione, da confermare.'
from (select regexp_replace(t.testo,'\s+',' ','g') as tx from public.documenti d join public.documenti_testo t on t.documento_id = d.id where d.sottotipo = 'BNL: documento di gestione (testo parziale)' limit 1) x
where x.tx ~ 'STIPULA DATA'
on conflict (chiave) do nothing;

-- documenti dei mutui (con l'originale su Drive)
create or replace view public.mutui_documenti_elenco with (security_invoker = true) as
select d.id as documento_id, d.nome_file, d.sottotipo, d.anno_riferimento,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = d.id order by p.id limit 1) as drive_id
from public.documenti d
where d.sottotipo like 'mutuo:%' or d.sottotipo = 'lettera alla BNL' or d.sottotipo like 'BNL: documento di gestione%';

-- quietanze di pagamento rata, con l'originale e il movimento di banca
create or replace view public.mutui_pagamenti_elenco with (security_invoker = true) as
select p.*, d.nome_file,
       (select pp.drive_id from public.documenti_posizioni pp where pp.documento_id = p.documento_id order by pp.id limit 1) as drive_id,
       mb.data_contabile as data_banca, mb.importo as importo_banca
from public.mutui_pagamenti p
join public.documenti d on d.id = p.documento_id
left join public.movimenti_banca mb on mb.id = p.movimento_id;

-- rata per rata: ultimo piano di ogni finanziamento e fase, con la quietanza trovata (stessa scadenza, tolleranza 3 giorni)
create or replace view public.mutui_rate_elenco with (security_invoker = true) as
with ultimo as (
  select distinct on (chiave, fase) chiave, fase, documento_id from public.mutui_piano
  order by chiave, fase, creato_il desc nulls last, documento_id
)
select r.chiave, r.fase, r.rata_n, r.scadenza, r.importo, r.capitale, r.interessi, r.stato as stato_nel_piano,
       q.documento_id as quietanza_id, q.data_contabile as data_addebito, q.totale as totale_addebitato,
       q.spese, (q.totale - r.importo) as differenza, q.debito_residuo, q.movimento_id,
       (select pp.drive_id from public.documenti_posizioni pp where pp.documento_id = q.documento_id order by pp.id limit 1) as drive_id
from public.mutui_piano r
join ultimo u on u.documento_id = r.documento_id and u.chiave = r.chiave
left join lateral (
  select * from public.mutui_pagamenti q2
  where q2.chiave = r.chiave and q2.scadenza between r.scadenza - 3 and r.scadenza + 3
  order by abs(q2.scadenza - r.scadenza), q2.data_contabile limit 1) q on true;

-- riepilogo per finanziamento
create or replace view public.mutui_elenco with (security_invoker = true) as
select f.*,
  (select count(*) from public.mutui_pagamenti p where p.chiave = f.chiave) as n_quietanze,
  (select sum(p.totale) from public.mutui_pagamenti p where p.chiave = f.chiave) as totale_pagato,
  (select sum(p.capitale) from public.mutui_pagamenti p where p.chiave = f.chiave) as capitale_pagato,
  (select sum(p.interessi) from public.mutui_pagamenti p where p.chiave = f.chiave) as interessi_pagati,
  (select sum(p.spese) from public.mutui_pagamenti p where p.chiave = f.chiave) as spese_pagate,
  (select p.debito_residuo from public.mutui_pagamenti p where p.chiave = f.chiave order by p.data_contabile desc limit 1) as debito_residuo,
  (select max(p.data_contabile) from public.mutui_pagamenti p where p.chiave = f.chiave) as ultimo_addebito,
  (select count(*) from public.mutui_rate_elenco r where r.chiave = f.chiave and r.fase = 'ammortamento') as rate_nel_piano,
  (select count(*) from public.mutui_rate_elenco r where r.chiave = f.chiave and r.fase = 'ammortamento' and r.scadenza <= current_date and r.quietanza_id is null) as rate_scadute_senza_quietanza,
  (select count(*) from public.mutui_rendiconti x where x.chiave = f.chiave) as n_rendiconti
from public.mutui_finanziamenti f;
