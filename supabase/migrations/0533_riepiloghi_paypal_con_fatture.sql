-- 0533: i 9 riepiloghi PayPal da API rifatti CON le fatture pagate associate (richiesta del titolare 20/11/2026).
-- I 9 PDF della versione precedente sono spostati su Drive in «99 Copie da eliminare/Estratti PayPal doppi» e qui segnati «Da eliminare» (non cancellati); la vista Estratti non li mostra più.
update public.documenti set categoria = 'Da eliminare - Estratti PayPal doppi', motivo = 'sostituito dalla versione con le fatture associate, 20/11/2026'
where nome_file like 'ESTRATTO PAYPAL - riepilogo da API - 2026-%';
update public.documenti_posizioni set percorso = '1w3oqZom-0QQYslzhS2Vw9mxAt8sZ6dyj'
where documento_id in (select id from public.documenti where nome_file like 'ESTRATTO PAYPAL - riepilogo da API - 2026-%');

with n(sha, nome, dim, dal, al, nmov, drive) as (values
  ('922f90687b806d2edfefa2eba6be0f9425c335f3a18ade2f2fbd2325801e0bbf', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-03 - dal 01-03-2026 al 31-03-2026.pdf', 5669, date '2026-03-01', date '2026-03-31', 10, '160htfANOK0tm5WGSJRh49AW6df9kqrXs'),
  ('6db7e37b1f5fec23ce38d88c036585579c3d94e8979e19537a7a4de86b6daf7a', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-04 - dal 01-04-2026 al 30-04-2026.pdf', 4604, date '2026-04-01', date '2026-04-30', 10, '1f5LR7CBDBUh_IjavctAcE3IyuF4kk4Ta'),
  ('4a9581a0e5fd60be4ef62ecb68eb4272b57680ea50d40c818b4008a31e480dd6', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-05 - dal 01-05-2026 al 31-05-2026.pdf', 4595, date '2026-05-01', date '2026-05-31', 8, '1981llGry4N4b05gU3l7WnIKAzxr_szet'),
  ('59659980f6fb4cea571f27919cb6d2cf1f2bbbd3b5132e36eec073d009a792d9', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-06 - dal 01-06-2026 al 30-06-2026.pdf', 6034, date '2026-06-01', date '2026-06-30', 12, '17tPgAxCWFWIYs2OMWVEEWoWFzXDn5z5-'),
  ('1f5b66b1707f7d8a9a8cf5af3204e812884c9b4ceaae61ad3ee41cfac025e35b', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-07 - dal 01-07-2026 al 31-07-2026.pdf', 6964, date '2026-07-01', date '2026-07-31', 16, '1mi_2XKqUGestMNyJXi4qFV0Or0S7rr8Q'),
  ('59c6d11e067feecbd1cb66431800f99ea4e245c653d4c6bab618fc57cec09a24', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-08 - dal 01-08-2026 al 31-08-2026.pdf', 7907, date '2026-08-01', date '2026-08-31', 22, '1qosRnUhvwvvB0Z-bMiqZ5I38tNFJ8Rmf'),
  ('6b82cd70b8f48d57e790282fa156e93abc926e1541935d35cc45d54be432f57b', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-09 - dal 01-09-2026 al 30-09-2026.pdf', 3952, date '2026-09-01', date '2026-09-30', 4, '1uIWakadXgDRYMRpsCMivOCNrjDPJ8Oux'),
  ('d260db1ebccbddd25536774af6af18196281023f4bc89201508fafcdc2e81f95', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-10 - dal 01-10-2026 al 31-10-2026.pdf', 3975, date '2026-10-01', date '2026-10-31', 4, '1DZD55qC8v68TZ3bf0IRAVpq4i-m0Rpjs'),
  ('ebbb90c1fb9644df419686f2c88da1a0356cc87dedab845ee5358e6f969d1baa', 'ESTRATTO PAYPAL - riepilogo da API con fatture - 2026-11 - dal 01-11-2026 al 20-11-2026.pdf', 3745, date '2026-11-01', date '2026-11-20', 4, '1oBfYsNQM8uV6Db1q4Nkp1S_r3COZyKJv')
), d as (
  insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria, anno_riferimento)
  select sha, 'da_classificare', nome, 'application/pdf', dim, now(), 'conservato', 'riepilogo mensile PayPal da API con fatture associate, 20/11/2026', 'PayPal - estratti', 2026 from n
  where not exists (select 1 from public.documenti x where x.sha256 = n.sha)
  returning id, sha256
), e as (
  insert into public.paypal_estratti (documento_id, dal, al, saldo_iniziale, saldo_finale, movimenti)
  select d.id, n.dal, n.al, null, null, n.nmov from d join n on n.sha = d.sha256
  returning documento_id
)
insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
select d.id, n.drive, '1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR', now() from d join n on n.sha = d.sha256;

create or replace view public.estratti_documenti with (security_invoker = true) as
with e as (
  select 'Banco BPM / BNL (conti correnti)'::text as gruppo, c.banca::text as societa, ('conto ' || c.iban)::text as conto, 'Estratto conto'::text as tipo,
         x.documento_id, x.data_inizio as dal, x.data_fine as al,
         ('saldo iniziale ' || x.saldo_iniziale || ' · saldo finale ' || x.saldo_finale)::text as dettaglio
  from public.estratti x join public.conti c on c.id = x.conto_id
  union all
  select 'Carte di credito', 'Nexi', 'carta finale ' || x.carta, 'Estratto carta di credito',
         x.documento_id, x.chiusura - 30, x.chiusura,
         'spese ' || x.spese || ' · addebito in banca ' || x.addebito
  from public.carte_estratti x
  union all
  select 'Carte di credito', 'BNL', 'carta ' || x.posizione, 'Estratto carta di credito',
         x.documento_id, x.data_estratto - 30, x.data_estratto,
         'spese ' || x.spese || ' · saldo ' || x.saldo_attuale
  from public.carte_bnl_estratti x
  union all
  select 'PayPal', 'PayPal', 'conto PayPal',
         case when x.saldo_iniziale is null then 'Riepilogo da API PayPal con fatture (non è il PDF ufficiale)' else 'Estratto PayPal' end,
         x.documento_id, x.dal, x.al,
         case when x.saldo_iniziale is null then x.movimenti || ' movimenti' else 'saldo iniziale ' || x.saldo_iniziale || ' · saldo finale ' || x.saldo_finale end
  from public.paypal_estratti x
  union all
  select 'SumUp', 'SumUp', 'conto SumUp', case when x.tipo = 'mese' then 'Resoconto del mese' else 'Resoconto del giorno' end,
         x.documento_id, x.periodo_inizio, x.periodo_fine, 'lordo ' || x.lordo || ' · commissioni ' || x.commissioni || ' · depositato ' || x.depositato
  from public.sumup_rendiconti x
  union all
  select 'POS', 'Nexi POS', 'incassi POS', 'Estratto POS',
         x.documento_id, x.periodo_inizio, x.periodo_fine, 'lordo ' || x.lordo || ' · commissioni ' || x.commissioni || ' · netto ' || x.netto
  from public.pos_nexi_estratti x
  union all
  select 'POS', 'POS esercente ' || x.esercente, 'incassi POS', 'Estratto POS',
         x.documento_id, x.periodo - 30, x.periodo, 'incassi ' || x.importo || ' · commissioni ' || x.commissioni
  from public.pos_estratti x
)
select e.gruppo, e.societa, e.conto, e.tipo, date_trunc('month', e.al)::date as mese, e.dal, e.al, e.dettaglio,
       e.documento_id, d.nome_file,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = e.documento_id order by p.id limit 1) as drive_id
from e join public.documenti d on d.id = e.documento_id
where coalesce(d.categoria, '') not like 'Da eliminare%';

alter view public.estratti_documenti set (security_invoker = true);
