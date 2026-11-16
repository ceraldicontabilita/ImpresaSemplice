-- 0223: saldo di ogni dipendente a una data qualsiasi (apertura: movimenti con data precedente alla data chiesta).
--   select * from public.saldo_dipendente_al(null, date '2023-01-01');                 -- tutti i dipendenti al 1 gennaio 2023
--   select * from public.saldo_dipendente_al('PARISI ANTONIO', date '2022-01-01');     -- uno solo
-- Saldo = pagato − dovuto. Positivo: ha ricevuto più del dovuto. Negativo: deve ancora ricevere.
-- Dovuto = netto del cedolino + acconto trattenuto in busta (voce 000306).
-- Fonti: fino al 31/12/2022 la Prima Nota Salari (Excel del titolare, valori originali, non letti sui PDF; pagamenti per mese di competenza);
--        dal 01/01/2023 il partitario (cedolini letti sui PDF, bonifici con data). Un mese intero conta solo se è finito prima della data chiesta.
-- Solo create. Nessun dato modificato.
create or replace function public.saldo_dipendente_al(p_dip text default null, p_data date default current_date)
returns table (dipendente text, dovuto numeric, pagato numeric, saldo numeric, dovuto_excel numeric, pagato_excel numeric, dovuto_partitario numeric, pagato_partitario numeric)
language sql
stable
as $$
  with lim as (select date_trunc('month', p_data)::date as primo),
  ex as (
    select e.dipendente, sum(e.busta) dov, sum(e.pagamento) pag
    from public.prima_nota_excel_mensile e, lim
    where e.anno < 2023 and make_date(e.anno, e.mese, 1) < lim.primo and (p_dip is null or e.dipendente = p_dip)
    group by e.dipendente
  ),
  ced as (
    select p.dipendente,
      coalesce(p.importo_firmato, p.importo) + coalesce(r.importo, 0) as dov
    from public.partitario_stipendi p
    join public.cedolini c on c.id = p.cedolino_id
    left join public.recuperi_acconto_cedolino r on r.dipendente = p.dipendente and r.anno = c.anno and r.mese = c.mese
    cross join lim
    where p.tipo = 'cedolino' and not p.escluso and c.anno >= 2023
      and make_date(c.anno, c.mese, 1) < lim.primo and (p_dip is null or p.dipendente = p_dip)
  ),
  pt as (
    select dipendente, sum(dov) dov from ced group by dipendente
  ),
  pb as (
    select p.dipendente, sum(p.importo) pag
    from public.partitario_stipendi p, lim
    where p.tipo = 'acconto' and not p.escluso and p.data >= date '2023-01-01' and p.data < p_data
      and (p_dip is null or p.dipendente = p_dip)
    group by p.dipendente
  ),
  nomi as (select dipendente from ex union select dipendente from pt union select dipendente from pb)
  select n.dipendente,
    coalesce(ex.dov, 0) + coalesce(pt.dov, 0),
    coalesce(ex.pag, 0) + coalesce(pb.pag, 0),
    coalesce(ex.pag, 0) + coalesce(pb.pag, 0) - coalesce(ex.dov, 0) - coalesce(pt.dov, 0),
    coalesce(ex.dov, 0), coalesce(ex.pag, 0), coalesce(pt.dov, 0), coalesce(pb.pag, 0)
  from nomi n
  left join ex on ex.dipendente = n.dipendente
  left join pt on pt.dipendente = n.dipendente
  left join pb on pb.dipendente = n.dipendente
  order by n.dipendente;
$$;
