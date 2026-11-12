-- Giro dei versamenti SumUp: la variabile del ciclo si chiamava «r», come l'alias della subquery, e PL/pgSQL
-- la confondeva con la variabile. La variabile del ciclo è ora «rec».

create or replace function public.leggi_sumup_versamenti(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare rec record; n int := 0;
begin
  for rec in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'Resoconto versamenti' and t.testo ~ 'SumUp' and t.testo ~ 'SUMUP Conto'
      and not exists (select 1 from public.sumup_versamenti_resoconti v where v.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_sumup_versamenti(rec.id);
    n := n + 1;
  end loop;
  return n;
end $$;
