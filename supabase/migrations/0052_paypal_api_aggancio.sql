-- Dopo ogni scaricamento dall'API PayPal (funzione paypal-sync): finanziamento dei pagamenti, aggancio alla banca,
-- aggancio alle fatture estere e avvisi. Il finanziamento è il movimento positivo dello stesso giorno, stessa valuta e
-- stesso importo che segue il pagamento (come negli estratti PDF), scelto solo se è uno.
create or replace function public.dopo_paypal_api() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  with c as (
    select p.transaction_id, (array_agg(q.transaction_id order by q.transaction_id))[1] fin, (array_agg(q.tipo))[1] tipo_fin, count(*) quanti
    from public.paypal_movimenti p
    join public.paypal_movimenti q on q.data = p.data and q.valuta = p.valuta and q.netto = -p.netto and q.transaction_id <> p.transaction_id
      and q.tipo in ('Versamento generico con carta', 'Bonifico bancario sul conto PayPal', 'Conversione di valuta generica', 'Accredito di trasferimento')
      and not exists (select 1 from public.paypal_movimenti r where r.finanziamento_id = q.transaction_id)
    where p.finanziamento is null and p.netto < 0
    group by p.transaction_id
  )
  update public.paypal_movimenti p set finanziamento_id = c.fin,
    finanziamento = case c.tipo_fin when 'Versamento generico con carta' then 'carta' when 'Conversione di valuta generica' then 'conversione' else 'conto' end
  from c where c.transaction_id = p.transaction_id and c.quanti = 1;
  get diagnostics n = row_count;
  perform public.aggancia_paypal_banca();
  perform public.aggancia_fatture_estere();
  perform public.avvisi_fatture_estere();
  return n;
end $$;
revoke execute on function public.dopo_paypal_api() from public, anon, authenticated;
grant execute on function public.dopo_paypal_api() to service_role;
