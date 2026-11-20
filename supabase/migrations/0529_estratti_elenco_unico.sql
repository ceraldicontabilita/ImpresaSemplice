-- 0529: elenco unico di tutti gli estratti (banca, carte Nexi e BNL, PayPal, SumUp, POS) con il PDF su Drive.
-- Richiesta del titolare 20/11/2026: quando chiede gli estratti si danno sempre i PDF o i link al Drive; sezione «Estratti» nel gestionale,
-- ordinata per società e per mese crescente, con pulsante per scaricare.
-- Il PDF è quello registrato in documenti_posizioni (drive_id); se manca la colonna drive_id è vuota.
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
  select 'PayPal', 'PayPal', 'conto PayPal', 'Estratto PayPal',
         x.documento_id, x.dal, x.al, 'saldo iniziale ' || x.saldo_iniziale || ' · saldo finale ' || x.saldo_finale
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
