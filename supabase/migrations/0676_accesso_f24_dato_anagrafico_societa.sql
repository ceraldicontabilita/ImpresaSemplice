-- Il client legge unicamente il dato anagrafico necessario alla riconciliazione.
create or replace function public.f24_partita_iva_societa() returns text
language sql stable security definer set search_path = ''
as $$ select valore from public.impostazioni where chiave='partita_iva_societa' $$;
revoke all on function public.f24_partita_iva_societa() from public, anon;
grant execute on function public.f24_partita_iva_societa() to authenticated, service_role;

-- La quietanza può comprendere più moduli addebitati insieme.
create or replace view public.f24_banca_collegati with (security_invoker=true) as
with quietanze as (
  select f.protocollo, f.data_versamento, f.codice_fiscale, f.abi, f.cab,
         array_agg(f.id order by f.modello) ids, sum(f.saldo) importo
  from public.f24_unici f
  where f.fonte='quietanza Agenzia delle Entrate' and f.protocollo ~ '^[0-9]+/[0-9]+$'
  group by f.protocollo,f.data_versamento,f.codice_fiscale,f.abi,f.cab
  having count(*)=count(distinct f.modello) and min(f.saldo)>=0 and sum(f.saldo)>0
), addebiti as materialized (
  select m.id,m.data_contabile,m.data_valuta,m.descrizione,abs(m.importo) importo,
         coalesce(to_date(substring(upper(m.descrizione) from 'DATA INCASSO ([0-9]{2}/[0-9]{2}/[0-9]{4})'),'DD/MM/YYYY'),m.data_valuta,m.data_contabile) incasso,
         substr(c.iban,6,5) abi,substr(c.iban,11,5) cab
  from public.movimenti_banca m join public.conti c on c.id=m.conto_id
  where m.importo<0 and (m.descrizione ilike 'I24 AGENZIA%' or m.descrizione ilike 'F24 TELEMATICO%')
), candidati as (
  select q.*,m.id movimento_id,m.data_contabile,m.data_valuta,m.descrizione,
         count(*) over(partition by m.id) n_quietanze,
         count(*) over(partition by q.protocollo,q.data_versamento,q.codice_fiscale,q.abi,q.cab) n_addebiti
  from quietanze q join addebiti m on m.importo=q.importo and m.incasso=q.data_versamento and m.abi=q.abi and m.cab=q.cab
  where q.codice_fiscale=(select public.f24_partita_iva_societa())
), accertati as (
  select * from candidati c where n_quietanze=1 and n_addebiti=1
    and not exists (select 1 from public.f24_movimenti h where h.movimento_id=c.movimento_id or h.f24_id=any(c.ids))
) 
select fm.f24_id, fm.movimento_id, fm.certezza, fm.fonte, m.data_contabile, m.data_valuta,
       abs(m.importo) as importo, m.descrizione, false as documentale, null::numeric as quota
from public.f24_movimenti fm join public.movimenti_banca m on m.id=fm.movimento_id
where fm.attivo
union all
select f.id, c.movimento_id, 'alta', 'Quietanza AdE ' || c.protocollo, c.data_contabile, c.data_valuta,
       c.importo, c.descrizione, true, f.saldo
from accertati c cross join lateral unnest(c.ids) as modulo(id)
join public.f24 f on f.id=modulo.id;
