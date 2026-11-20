-- 0532: riepiloghi mensili PayPal da marzo a novembre 2026, fatti con i dati delle API PayPal (richiesta del titolare 20/11/2026: «PayPal hai le API come per SumUp, scarica tu»).
-- Gli estratti PDF ufficiali di PayPal arrivano solo fino a febbraio 2026 (si scaricano dal portale, non dalle API). Questi PDF sono riepiloghi del gestionale,
-- scritti nel nome «riepilogo da API», messi su Drive in 03 Banca e pagamenti/Estratti PayPal e collegati qui. Le 90 righe coincidono con i movimenti API già nel database (controllo con le API PayPal il 20/11/2026).
with n(sha, nome, dim, dal, al, nmov, drive) as (values
  ('bef34d00d4b13f6b577cddce16a29a21619c09174a08639185228b3d4a2b064e', 'ESTRATTO PAYPAL - riepilogo da API - 2026-03 - dal 01-03-2026 al 31-03-2026.pdf', 3734, date '2026-03-01', date '2026-03-31', 10, '1O7te3qf75SlXBOPB1Z8hKtXmqyGqG9fe'),
  ('b965a62810f261a4e23fbb1888ae70658ac6931e8117687354e40c63add0047f', 'ESTRATTO PAYPAL - riepilogo da API - 2026-04 - dal 01-04-2026 al 30-04-2026.pdf', 3713, date '2026-04-01', date '2026-04-30', 10, '1wMYkJ6oIwBTtYGWDr6C6Ivl1IXJB4FuS'),
  ('263b215cb6575388875c3433f2fcb588346e3b3f7c89dc14470d052920175c63', 'ESTRATTO PAYPAL - riepilogo da API - 2026-05 - dal 01-05-2026 al 31-05-2026.pdf', 3562, date '2026-05-01', date '2026-05-31', 8, '1hh66RpudXCPtsjPjsqFX7B9phLEhQTx7'),
  ('644e79e96fc48accaf7e852ea35cb8e242c3b1102fe16f444ce45196fb6c176e', 'ESTRATTO PAYPAL - riepilogo da API - 2026-06 - dal 01-06-2026 al 30-06-2026.pdf', 3969, date '2026-06-01', date '2026-06-30', 12, '1DWxzLcUZZgg8tstasSt5AgAlllXXqupu'),
  ('f5d4ba64470ed9be9e1ea6189926727a96ad592d50cb3677b95474e605a10f91', 'ESTRATTO PAYPAL - riepilogo da API - 2026-07 - dal 01-07-2026 al 31-07-2026.pdf', 4245, date '2026-07-01', date '2026-07-31', 16, '1ETF4vmIuOpKyqh19qVm8DOglZKTLO0_u'),
  ('229be650f095bacf6f0cf15787f5fede6a9b2289b474c04feb2221885cee763c', 'ESTRATTO PAYPAL - riepilogo da API - 2026-08 - dal 01-08-2026 al 31-08-2026.pdf', 5377, date '2026-08-01', date '2026-08-31', 22, '1f_WpZh0Ww8UHk5cOcajnw0cEHTNeYn3O'),
  ('99c64b4bcb205ed4b7f54263f2fadae4c239abbec307e82f595b56a1e4bd9a11', 'ESTRATTO PAYPAL - riepilogo da API - 2026-09 - dal 01-09-2026 al 30-09-2026.pdf', 3137, date '2026-09-01', date '2026-09-30', 4, '1ugBGb2iTqtJScKgiIjnc8FK-APRBirS8'),
  ('db63097472df93e0d7f1450840822ff30dbc05bdf95227e8a449af31c2de4a0a', 'ESTRATTO PAYPAL - riepilogo da API - 2026-10 - dal 01-10-2026 al 31-10-2026.pdf', 3150, date '2026-10-01', date '2026-10-31', 4, '1YGKrXrihbzUTCE2b6fVuVDAhw3XODe08'),
  ('81ef825f8d264466dd58a880d2089039ff91a167cba3358a67c7aa0f8a4d5b1c', 'ESTRATTO PAYPAL - riepilogo da API - 2026-11 - dal 01-11-2026 al 20-11-2026.pdf', 3137, date '2026-11-01', date '2026-11-20', 4, '1Mjo3UJpHw9AmXClo0QggSjE6pHdEsfbu')
), d as (
  insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria, anno_riferimento)
  select sha, 'da_classificare', nome, 'application/pdf', dim, now(), 'conservato', 'riepilogo mensile PayPal da API, 20/11/2026', 'PayPal - estratti', 2026 from n
  where not exists (select 1 from public.documenti x where x.sha256 = n.sha)
  returning id, sha256
), e as (
  insert into public.paypal_estratti (documento_id, dal, al, saldo_iniziale, saldo_finale, movimenti)
  select d.id, n.dal, n.al, null, null, n.nmov from d join n on n.sha = d.sha256
  returning documento_id
)
insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
select d.id, n.drive, '1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR', now() from d join n on n.sha = d.sha256;

-- vista Estratti: per i riepiloghi PayPal senza saldi mostra il numero dei movimenti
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
         case when x.saldo_iniziale is null then 'Riepilogo da API PayPal (non è il PDF ufficiale)' else 'Estratto PayPal' end,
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
from e join public.documenti d on d.id = e.documento_id;

alter view public.estratti_documenti set (security_invoker = true);
