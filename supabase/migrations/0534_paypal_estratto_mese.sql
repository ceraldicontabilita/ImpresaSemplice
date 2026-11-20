-- 0534: «Genera estratto conto PayPal» del mese, dai dati contabili (richiesta del titolare 20/11/2026).
-- La funzione prende i movimenti PayPal del mese e associa a ogni pagamento: l'addebito sul conto BPM che ha caricato PayPal, la fattura pagata
-- (italiana dai collegamenti banca_collegamenti, estera da fatture_estere.paypal_id), i rimborsi, e per i pagamenti senza fattura il motivo.
-- Accoppiamento pagamento ↔ caricamento dal conto: stessa data, stessa valuta, stesso importo, in ordine di orario (così due addebiti uguali non si confondono).
-- La pagina Estratti del gestionale la usa per costruire il documento da stampare / salvare in PDF.

-- 1) i due caricamenti PayPal del 23/07/2026 (32,94 ×2) agganciati ai due addebiti SDD del 27/07 (mov. 4415 e 4417), in ordine di orario
update public.paypal_movimenti set movimento_banca_id = 4415 where transaction_id = '47P61776AN2647146' and movimento_banca_id is null;
update public.paypal_movimenti set movimento_banca_id = 4417 where transaction_id = '49F35089RG087763M' and movimento_banca_id is null;

create or replace function public.paypal_estratto_mese(p_anno integer, p_mese integer)
returns table (ora text, data date, tipo text, descrizione text, valuta text, importo numeric, transaction_id text,
               banca_mov bigint, banca_data date, banca_importo numeric, fatture jsonb, nota text, senza_fattura text)
language sql stable security invoker set search_path = ''
as $f$
with m as (
  select p.*,
         coalesce((p.dati_api->'transaction_info'->>'transaction_initiation_date')::timestamptz, p.data::timestamptz) as ts,
         case when p.tipo ilike 'Pagamento%' then 'P' when p.tipo ilike 'Bonifico bancario sul conto%' then 'C' else 'X' end as k
  from public.paypal_movimenti p
  where p.data >= make_date(p_anno, p_mese, 1) and p.data < (make_date(p_anno, p_mese, 1) + interval '1 month')::date
), r as (
  select m.*, row_number() over (partition by m.data, m.k, m.valuta, abs(m.lordo) order by m.ts, m.transaction_id) as rn from m
), acc as (
  select pg.transaction_id as pid, cr.movimento_banca_id as mov
  from r pg join r cr on pg.k = 'P' and cr.k = 'C' and cr.data = pg.data and cr.valuta = pg.valuta and abs(cr.lordo) = abs(pg.lordo) and cr.rn = pg.rn
)
select
  case when r.dati_api is not null then to_char(r.ts at time zone 'Europe/Rome', 'DD/MM/YYYY HH24:MI') else to_char(r.data, 'DD/MM/YYYY') end as ora,
  r.data, r.tipo,
  coalesce(nullif(r.controparte, ''), nullif(r.email, ''), '') as descrizione,
  r.valuta, r.lordo as importo, r.transaction_id,
  r.movimento_banca_id as banca_mov, mb.data_contabile as banca_data, mb.importo as banca_importo,
  case when r.k = 'P' then
    coalesce((select jsonb_agg(jsonb_build_object('fornitore', fe.fornitore, 'numero', fe.numero, 'data', fe.data, 'totale', fe.totale, 'valuta', fe.valuta, 'estera', true, 'iva', fe.id_iva))
              from public.fatture_estere fe where fe.paypal_id = r.transaction_id), '[]'::jsonb)
    || coalesce((select jsonb_agg(jsonb_build_object('fornitore', s.denominazione, 'numero', f.numero, 'data', f.data, 'totale', f.totale, 'valuta', 'EUR', 'estera', false, 'pagato', b.importo))
                 from acc join public.banca_collegamenti b on b.movimento_id = acc.mov and b.annullato_il is null
                 join public.fatture f on f.id = b.fattura_id join public.soggetti s on s.id = f.soggetto_id
                 where acc.pid = r.transaction_id), '[]'::jsonb)
  else '[]'::jsonb end as fatture,
  case
    when r.tipo ilike 'Rimborso%' or r.tipo ilike 'codice T0403%' then
      (select 'Collegato al pagamento del ' || to_char(o.data, 'DD/MM/YYYY') || ' a ' || coalesce(nullif(o.controparte, ''), '?') || ' (' || abs(o.lordo) || ' ' || o.valuta || ')'
       from public.paypal_movimenti o where o.transaction_id = r.dati_api->'transaction_info'->>'paypal_reference_id')
    when r.k = 'P' and exists (select 1 from public.paypal_movimenti x where x.dati_api->'transaction_info'->>'paypal_reference_id' = r.transaction_id and x.tipo ilike 'Rimborso%') then
      (select case when sum(x.lordo) >= abs(r.lordo) then 'RIMBORSATO per intero (' else 'Rimborsato in parte (' end || sum(x.lordo) || ' su ' || abs(r.lordo) || ' ' || r.valuta || '): verificare nota di credito o storno fattura'
       from public.paypal_movimenti x where x.dati_api->'transaction_info'->>'paypal_reference_id' = r.transaction_id and x.tipo ilike 'Rimborso%')
  end as nota,
  case when r.k = 'P'
        and not exists (select 1 from public.fatture_estere fe where fe.paypal_id = r.transaction_id)
        and not exists (select 1 from acc join public.banca_collegamenti b on b.movimento_id = acc.mov and b.annullato_il is null where acc.pid = r.transaction_id)
  then case
    when r.controparte ilike '%mongodb%' then 'fattura MongoDB non presente: né nell''app né nella posta della società'
    when r.controparte ilike '%openai%' then 'OpenAI non manda la fattura per email (fornitore irlandese: sarebbe fattura estera)'
    when r.controparte ilike '%spotify%' then 'abbonamento, nessuna fattura'
    when exists (select 1 from public.paypal_movimenti v where v.data = r.data and v.tipo ilike 'Versamento%carta%' and abs(v.lordo) = abs(r.lordo)) then 'pagato con la carta collegata a PayPal: non passa dalla banca'
    else 'nessuna fattura collegata' end
  end as senza_fattura
from r
left join public.movimenti_banca mb on mb.id = r.movimento_banca_id
order by r.ts, r.transaction_id;
$f$;
grant execute on function public.paypal_estratto_mese(integer, integer) to authenticated;
