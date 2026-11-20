-- 0540: riconciliazione PayPal 2025 con le fatture (richiesta del titolare 20/11/2026 «estrai dati anche da questi e riconcilia»).
-- Nel 2025 nessun pagamento PayPal risultava collegato a una fattura. Collegate le coppie SICURE: pagamento PayPal finanziato con un addebito SDD sul conto BPM
-- (caricamento già agganciato al movimento banca), importo della fattura uguale al centesimo, nome del beneficiario PayPal = nome del fornitore, fattura datata da 5 giorni prima a 30 dopo
-- il pagamento, una sola fattura possibile per quel pagamento e un solo pagamento possibile per quella fattura, fattura e movimento non ancora collegati, niente note di credito.
-- Il collegamento è sul movimento della banca (l'addebito SDD che ha caricato PayPal), come per i pagamenti PayPal del 2026.
-- 11 coppie: Stabium 279 e 489, R.T.A. 93/00, F.lli Casolaro 8/800601, MadBit 189987, InfoCert 1254410707 e 1254488338, ADR Mobility 0029072825, La Spillatura 1953, Novacqua 418/2025, Ristosubito 2593/E.
-- Restano senza fattura i pagamenti 2025 pagati con la carta collegata a PayPal (HP Italy, GMV, Tnx, Aruba, Register, Any Lamp…: si chiudono con l'estratto della carta) e quelli senza fattura nel database.
with m as (
  select p.*, coalesce((p.dati_api->'transaction_info'->>'transaction_initiation_date')::timestamptz, p.data::timestamptz) ts,
    case when p.tipo ilike 'Pagamento%' then 'P' when p.tipo ilike 'Bonifico bancario sul conto%' then 'C' else 'X' end k,
    coalesce(nullif(p.dati_api->'payer_info'->'payer_name'->>'alternate_full_name',''), nullif(p.controparte,''), '') nome
  from public.paypal_movimenti p where p.data between '2025-01-01' and '2026-12-31'),
r as (select m.*, row_number() over (partition by data,k,valuta,abs(lordo) order by ts, transaction_id) rn from m),
acc as (select pg.transaction_id pid, pg.data pdata, pg.nome, pg.lordo, cr.movimento_banca_id mov from r pg join r cr on pg.k='P' and cr.k='C' and cr.data=pg.data and cr.valuta=pg.valuta and abs(cr.lordo)=abs(pg.lordo) and cr.rn=pg.rn where pg.valuta='EUR' and cr.movimento_banca_id is not null),
cand as (
  select a.pid, a.pdata, a.nome, a.lordo, a.mov, f.id fid, s.denominazione, f.numero, f.totale
  from acc a join public.fatture f on abs(f.totale + a.lordo) < 0.005 and f.data between a.pdata - 5 and a.pdata + 30 and coalesce(f.nota_credito,false)=false
  join public.soggetti s on s.id=f.soggetto_id
  where exists (select 1 from regexp_split_to_table(lower(a.nome),'[^a-z0-9]+') w where length(w)>=3 and w not in ('srl','spa','sas','snc','srls','unipersonale','italia','the','del','dei') and regexp_replace(lower(s.denominazione),'[^a-z0-9]','','g') like '%'||w||'%')
    and not exists (select 1 from public.banca_collegamenti b where b.annullato_il is null and (b.fattura_id=f.id or b.movimento_id=a.mov))
), sicure as (
  select c.* from cand c where (select count(*) from cand c2 where c2.pid=c.pid)=1 and (select count(*) from cand c3 where c3.fid=c.fid)=1
)
insert into public.banca_collegamenti (fonte, movimento_id, data_pagamento, fattura_id, importo, esito, motivo)
select 'banca', s.mov, mb.data_contabile, s.fid, s.totale, 'automatico',
  'PayPal ' || s.pdata || ' a ' || s.nome || ' (' || s.pid || '), caricato con l''addebito SDD del conto BPM: importo e fornitore uguali alla fattura ' || s.numero || ' (riconciliazione estratti PayPal 20/11/2026)'
from sicure s join public.movimenti_banca mb on mb.id = s.mov;
