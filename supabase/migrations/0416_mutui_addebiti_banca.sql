-- 0416: addebiti delle rate dall'estratto conto («MUTUO N.1788 <numero> RATA gg/mm/aaaa»), dati del mutuo 7629783 dagli accrediti in banca,
-- e domande per il titolare sui mutui (19/11/2026).
create or replace view public.mutui_addebiti_banca with (security_invoker = true) as
select right(x.g[1],7) as chiave, to_date(x.g[2],'DD/MM/YYYY') as scadenza,
       mb.id as banca_id, mb.data_contabile as banca_data, -mb.importo as banca_importo,
       q.documento_id as quietanza_id, q.rata_n, q.capitale, q.interessi, q.spese, q.debito_residuo,
       (select pp.drive_id from public.documenti_posizioni pp where pp.documento_id = q.documento_id order by pp.id limit 1) as drive_id
from public.movimenti_banca mb
cross join lateral (select regexp_match(mb.descrizione,'^MUTUO N\.1788 (\d+) RATA (\d\d/\d\d/\d{4})') as g) x
left join lateral (
  select * from public.mutui_pagamenti q2
  where q2.chiave = right(x.g[1],7) and q2.scadenza between to_date(x.g[2],'DD/MM/YYYY') - 3 and to_date(x.g[2],'DD/MM/YYYY') + 3
  order by abs(q2.scadenza - to_date(x.g[2],'DD/MM/YYYY')) limit 1) q on true
where x.g is not null;

-- mutuo 7629783: importo erogato e data dall'accredito in banca (movimento 9349, «importo nominale erogato»)
update public.mutui_finanziamenti f set
  importo_accordato = coalesce(f.importo_accordato, (select mb.importo from public.movimenti_banca mb where mb.id = 9349 and mb.descrizione like 'MUTUO N. 07629783 IMPORTO NOMINALE EROGATO%')),
  nota = 'Importo = accredito in banca del 25/07/2024 «importo nominale erogato». Lo stesso giorno: commissioni di istruttoria 1.000,00 e imposta sostitutiva 125,00. Non c''è né il contratto né il piano nei documenti: le rate mensili (dal 25/08/2024) si vedono solo nell''estratto conto e c''è una sola quietanza (rata 18 del 25/01/2026). Se le rate sono 24, l''ultima è quella del 25/07/2026: da confermare.'
where f.chiave = '7629783';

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
  (select count(*) from public.mutui_rendiconti x where x.chiave = f.chiave) as n_rendiconti,
  (select count(*) from public.mutui_rate_elenco r where r.chiave = f.chiave and r.fase = 'ammortamento' and r.scadenza <= current_date and r.quietanza_id is null and r.banca_id is null) as rate_scadute_senza_addebito,
  (select count(*) from public.mutui_addebiti_banca a where a.chiave = f.chiave) as n_addebiti_banca,
  (select sum(a.banca_importo) from public.mutui_addebiti_banca a where a.chiave = f.chiave) as totale_addebiti_banca,
  (select max(a.banca_data) from public.mutui_addebiti_banca a where a.chiave = f.chiave) as ultimo_addebito_banca
from public.mutui_finanziamenti f;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Mutui: cosa manca nei documenti (19/11/2026)',
$t$Ho letto piani, quietanze e rendiconti dei mutui (pagina «Mutui e finanziamenti»). Cosa non torna o manca:
1) Mutuo 7629783 (agevolato, 50.000 € erogati il 25/07/2024): non c'è né il contratto né il piano. In banca ci sono 24 rate mensili da 25/08/2024 a 25/07/2026 (circa 2.18x € l'una, 52.502,55 € in tutto) ma una sola quietanza (rata 18). Ti risulta finito con la rata di luglio 2026? Se serve il piano, va chiesto alla banca.
2) Mutuo 5217466 (273.506,08 €, tasso 2,2 %, 60 rate): la rata 60 del 24/02/2026 (4.571,82 €) e le rate 1 e 2 del 2021 sono in banca ma manca la quietanza. Dopo la rata 60 non risulta più nulla da pagare: confermi che è chiuso?
3) Mutuo 4851906 (30.000 €, tasso 0,95 %, fine 24/09/2027): mancano le quietanze di dicembre 2023, settembre e ottobre 2026 (gli addebiti ci sono in banca).
4) Mutuo BNL (700.000 €, stipulato il 17/07/2014, estinto il 26/02/2021): il mutuo 5217466 è una «surroga» del 24/02/2021. È la sostituzione del mutuo BNL? Le rate del piano BNL non le ho caricate.
5) Cespiti: nessun documento letto li elenca, quindi la pagina non c'è.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Mutui: cosa manca nei documenti%');
