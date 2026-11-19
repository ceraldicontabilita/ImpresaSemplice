-- 0415: rate dei mutui collegate anche al movimento di banca (la descrizione scrive «MUTUO N.1788 <numero> RATA gg/mm/aaaa»).
create or replace view public.mutui_rate_elenco with (security_invoker = true) as
with ultimo as (
  select distinct on (chiave, fase) chiave, fase, documento_id from public.mutui_piano
  order by chiave, fase, creato_il desc nulls last, documento_id
)
select r.chiave, r.fase, r.rata_n, r.scadenza, r.importo, r.capitale, r.interessi, r.stato as stato_nel_piano,
       q.documento_id as quietanza_id, q.data_contabile as data_addebito, q.totale as totale_addebitato,
       q.spese, (q.totale - r.importo) as differenza, q.debito_residuo, q.movimento_id,
       (select pp.drive_id from public.documenti_posizioni pp where pp.documento_id = q.documento_id order by pp.id limit 1) as drive_id,
       b.id as banca_id, b.data_contabile as banca_data, -b.importo as banca_importo
from public.mutui_piano r
join ultimo u on u.documento_id = r.documento_id and u.chiave = r.chiave
left join lateral (
  select * from public.mutui_pagamenti q2
  where q2.chiave = r.chiave and q2.scadenza between r.scadenza - 3 and r.scadenza + 3
  order by abs(q2.scadenza - r.scadenza), q2.data_contabile limit 1) q on true
left join lateral (
  select mb.id, mb.data_contabile, mb.importo from public.movimenti_banca mb
  where mb.descrizione like 'MUTUO N.1788 ' || r.chiave || ' RATA ' || to_char(r.scadenza,'DD/MM/YYYY') || '%'
  order by mb.data_contabile limit 1) b on true;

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
  (select count(*) from public.mutui_rate_elenco r where r.chiave = f.chiave and r.fase = 'ammortamento' and r.scadenza <= current_date and r.quietanza_id is null and r.banca_id is null) as rate_scadute_senza_addebito
from public.mutui_finanziamenti f;
