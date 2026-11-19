-- 0407: riconciliazione pagamenti Leasys <-> fatture della targa HB411GV (titolare, 19/11/2026).
-- Fonti lette dal contenuto:
--  * bonifici 09/03, 17/04, 17/07/2026 e addebito SDD 02/11/2026 (movimenti_banca) con le causali delle ricevute;
--  * scheda contabile Leasys 2026 (documento ec1471d7-...), che elenca le fatture e il pagamento del 09/03;
--  * fatture XML Leasys (canone 1.119,48 = 917,61 + IVA, HB411GV) non importate in `fatture`;
--  * estratto conto fornitore Leasys del 06/03/2026 e diffida del 23/06/2026.
-- Nulla viene cancellato: le fatture XML restano dove sono (categoria non toccata).

-- 1) pagamenti: causale, fatture citate, quota attribuibile alla targa
alter table public.noleggi_pagamenti
  add column if not exists causale text,
  add column if not exists fatture_citate text[],
  add column if not exists quota_targa numeric;

update public.noleggi_pagamenti set
  causale = 'saldo fatture fino a fattura 202610150904',
  fatture_citate = array['0000202610077057','0000202610138911'],  -- le fatture della targa pagate qui secondo la scheda contabile
  quota_targa = 1131.68,
  nota = 'Secondo la scheda contabile Leasys questo bonifico paga: saldo iniziale 2.219,73 (fatture nov/dic 2025), canone gennaio 1.119,48, multe 36,60 e penale 500,00. Per la targa HB411GV restano 1.131,68 (canone gennaio 1.119,48 + 12,20 della fattura multe); gli altri 2.744,13 pagano fatture precedenti e della Stelvio GG782PN.'
where movimento_id = 1495 and targa = 'HB411GV';

update public.noleggi_pagamenti set
  causale = 'Contratto n. 1203652735 SALDO FINO ALLA FATTURA 0000202610615118',
  fatture_citate = array['0000202610615118'],
  quota_targa = importo,
  nota = 'Pagamento parziale: la causale arriva fino alla fattura del canone di aprile (1.119,48).'
where movimento_id = 8472 and targa = 'HB411GV';

update public.noleggi_pagamenti set
  causale = 'contr 1203652735 fatture 202610239916 202610430648 202610458640 202610512037 202610615118 202610793262 202610944382 202610971627 202611025701',
  fatture_citate = array['0000202610239916','0000202610430648','0000202610458640','0000202610512037','0000202610615118','0000202610793262','0000202610944382','0000202610971627','0000202611025701'],
  quota_targa = importo,
  nota = 'Le 9 fatture citate valgono 5.906,60; con i 360,03 del 17/04 sono stati pagati 5.905,70: mancano 0,90.'
where movimento_id = 4347 and targa = 'HB411GV';

-- addebito SDD del 02/11/2026 (Leasys, stesso codice cliente): registrato ma NON attribuito a una fattura
insert into public.noleggi_pagamenti (movimento_id, targa, tipo, data_pagamento, importo, descrizione, nota, associato_da, causale, fatture_citate, quota_targa)
select m.id, 'HB411GV', 'addebito SDD', m.data_contabile, -m.importo, m.descrizione,
       'Importo = 1.119,48 (un canone) + 12,20 (fattura 202611517398 del 28/09): probabile, ma la banca non indica le fatture. Da confermare.',
       'titolare 19/11/2026', null, null, null
from public.movimenti_banca m
where m.id = 13409 and m.descrizione ilike '%LEASYS%'
on conflict do nothing;

-- 2) fatture della targa (quota della targa, IVA compresa)
create table if not exists public.noleggi_fatture_targa (
  targa text not null,
  numero text not null,
  data date not null,
  importo_targa numeric not null,
  importo_fattura numeric not null,
  tipo text not null check (tipo in ('canone','servizi','multe','altro')),
  descrizione text,
  fonte text not null,
  fattura_id uuid,
  documento_id uuid,
  nota text,
  primary key (targa, numero)
);
alter table public.noleggi_fatture_targa enable row level security;
drop policy if exists lettura_ammessi on public.noleggi_fatture_targa;
create policy lettura_ammessi on public.noleggi_fatture_targa for select using ((select public.ammesso()));

-- da `fatture` (righe con la targa)
insert into public.noleggi_fatture_targa (targa, numero, data, importo_targa, importo_fattura, tipo, descrizione, fonte, fattura_id, documento_id, nota)
select 'HB411GV', f.numero, f.data,
       round(sum(r.prezzo_totale * (1 + coalesce(r.aliquota_iva,0)/100)), 2), f.totale,
       case when f.numero = '0000202610138911' then 'multe' else 'servizi' end,
       'Fattura Leasys con righe della targa HB411GV', 'fatture (archivio)', f.id, f.documento_id,
       case when f.numero = '0000202610138911' then 'Fattura mista: solo la riga HB411GV (10,00 + IVA) è della targa; il resto è della Stelvio GG782PN.' end
from public.fatture f
join public.fatture_righe r on r.fattura_id = f.id and r.descrizione ilike '%HB411GV%'
where f.soggetto_id = '07e77998-6a45-42c2-ac74-841834455b64'
group by f.id, f.numero, f.data, f.totale, f.documento_id
on conflict do nothing;

-- canoni mensili 1.119,48 (917,61 + IVA 22%): XML Leasys con descrizione «CANONE LOCAZIONE HB411GV»
insert into public.noleggi_fatture_targa (targa, numero, data, importo_targa, importo_fattura, tipo, descrizione, fonte, documento_id, nota)
select 'HB411GV', (regexp_match(t.testo,'<Numero>([^<]+)</Numero>'))[1], ((regexp_match(t.testo,'<Data>([^<]+)</Data>'))[1])::date,
       ((regexp_match(t.testo,'<ImportoTotaleDocumento>([^<]+)<'))[1])::numeric,
       ((regexp_match(t.testo,'<ImportoTotaleDocumento>([^<]+)<'))[1])::numeric,
       'canone', 'CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport', 'fattura XML Leasys (non importata in fatture)', d.id, null
from public.documenti d join public.documenti_testo t on t.documento_id = d.id
where d.nome_file in ('IT0526289001426100_LWVNK.xml','IT0526289001426188_AXY0P.xml','IT0526289001426220_HQ8RX.xml','IT0526289001426282_126NX.xml','IT0526289001426315_7VOP8.xml')
  and t.testo like '%CANONE LOCAZIONE HB411GV%'
on conflict do nothing;

-- canoni di gennaio-giugno senza XML nell'archivio: elencati nella scheda contabile Leasys 2026, stesso importo del canone
insert into public.noleggi_fatture_targa (targa, numero, data, importo_targa, importo_fattura, tipo, descrizione, fonte, documento_id, nota)
select 'HB411GV', v.numero, v.data::date, 1119.48, 1119.48, 'canone', 'Canone mensile (importo come da contratto: 917,61 + IVA)',
       'scheda contabile Leasys 2026', 'ec1471d7-afe6-43b4-9729-b438e9e0d1aa'::uuid,
       'La fattura non è nell''archivio: numero e importo letti dalla scheda contabile; assegnata alla targa dall''importo del canone.'
from (values ('0000202610077057','2026-01-09'),('0000202610239916','2026-02-09'),('0000202610430648','2026-03-09'),
             ('0000202610793262','2026-05-08'),('0000202610944382','2026-06-09')) v(numero, data)
on conflict do nothing;

-- l'XML del canone di aprile è già presente: aggiungo la scheda come seconda fonte nella nota
update public.noleggi_fatture_targa set nota = 'Presente anche nella scheda contabile Leasys 2026.' where targa = 'HB411GV' and numero = '0000202610615118';

-- 3) vista di riconciliazione per targa (stesse prime 11 colonne della versione precedente, poi le nuove)
create or replace view public.noleggi_riconciliazione_targa with (security_invoker = true) as
select c.targa, c.numero_contratto, c.diffida_data, c.diffida_importo,
       coalesce(f.n_fatture,0) as n_fatture,
       coalesce(f.totale_fatture,0) as totale_fatture,
       coalesce(p.n_pagamenti,0) as n_pagamenti,
       coalesce(p.totale_pagato,0) as totale_pagato,
       coalesce(p.totale_pagato,0) - coalesce(f.totale_fatture,0) as differenza_su_fatture,
       coalesce(p.pagato_dopo_diffida,0) as pagato_dopo_diffida,
       coalesce(p.pagato_dopo_diffida,0) - coalesce(c.diffida_importo,0) as differenza_su_diffida,
       coalesce(f.n_citate,0) as n_fatture_citate,
       coalesce(f.totale_citate,0) as totale_fatture_citate,
       coalesce(f.totale_fatture,0) - coalesce(f.totale_citate,0) as fatture_non_pagate,
       coalesce(p.totale_bonifici,0) as totale_bonifici,
       coalesce(p.totale_quota,0) as pagato_della_targa,
       coalesce(p.totale_con_quota,0) - coalesce(p.totale_quota,0) as pagato_altre_fatture,
       coalesce(p.totale_senza_quota,0) as pagato_non_attribuito,
       coalesce(f.totale_citate,0) - coalesce(p.totale_quota,0) as mancano_sulle_fatture_citate
from public.noleggi_contratti c
left join lateral (
  select count(*) as n_fatture, sum(x.importo_targa) as totale_fatture,
         count(*) filter (where exists (select 1 from public.noleggi_pagamenti y where y.targa = x.targa and x.numero = any(y.fatture_citate))) as n_citate,
         sum(x.importo_targa) filter (where exists (select 1 from public.noleggi_pagamenti y where y.targa = x.targa and x.numero = any(y.fatture_citate))) as totale_citate
  from public.noleggi_fatture_targa x where x.targa = c.targa) f on true
left join lateral (
  select count(*) as n_pagamenti, sum(y.importo) as totale_pagato,
         sum(y.importo) filter (where y.tipo = 'bonifico') as totale_bonifici,
         sum(y.quota_targa) as totale_quota,
         sum(y.importo) filter (where y.quota_targa is not null) as totale_con_quota,
         sum(y.importo) filter (where y.quota_targa is null) as totale_senza_quota,
         sum(y.importo) filter (where y.data_pagamento >= c.diffida_data and y.tipo = 'bonifico') as pagato_dopo_diffida
  from public.noleggi_pagamenti y where y.targa = c.targa) p on true;
