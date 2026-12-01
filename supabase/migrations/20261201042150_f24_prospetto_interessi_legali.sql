-- Interessi legali per l'intero ritardo del tributo. La data di perfezionamento
-- determina la riduzione della sanzione e non prolunga il ritardo del capitale.
-- Art. 13-bis del D.Lgs. 472/1997 e art. 15 del D.Lgs. 173/2024.
create or replace function public.f24_interessi_legali_periodi(
  p_capitale numeric,
  p_scadenza date,
  p_versamento date
)
returns table(dal date, al date, giorni integer, tasso_percentuale numeric, interessi numeric)
language sql
stable
set search_path to ''
as $periodi$
  with periodi as (
    select greatest(p_scadenza + 1, make_date(y, 1, 1)) as dal,
      least(p_versamento, make_date(y, 12, 31)) as al,
      t.tasso_perc
    from generate_series(extract(year from p_scadenza)::integer,
      extract(year from p_versamento)::integer) y
    left join public.f24_tassi_interessi t on t.anno = y
    where p_capitale > 0 and p_versamento > p_scadenza
  )
  select p.dal, p.al, p.al - p.dal + 1, p.tasso_perc,
    p_capitale * p.tasso_perc * (p.al - p.dal + 1) / 36500
  from periodi p
  where p.al >= p.dal
  order by p.dal;
$periodi$;

CREATE OR REPLACE FUNCTION public.f24_ravvedimento_verifica(p_capitale numeric, p_scadenza date, p_versamento date, p_perfezionamento date, p_termine date, p_termine_successivo date)
 RETURNS TABLE(fascia text, percentuale numeric, sanzione numeric, interessi numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with giorni as (
    select p_versamento-p_scadenza as ritardo, p_perfezionamento-p_scadenza as regolarizzazione,
      case when p_scadenza < date '2024-09-01' then 30::numeric else 25::numeric end base
    where p_capitale>0 and p_versamento>p_scadenza and p_perfezionamento>=p_versamento
      and p_scadenza>=date '2016-01-01'
  ), aliquota as (
    select
      case when regolarizzazione<=14 then 'Sprint (entro 14 giorni)'
        when regolarizzazione<=30 then 'Breve (entro 30 giorni)'
        when regolarizzazione<=90 then 'Entro 90 giorni'
        when p_perfezionamento<=p_termine then 'Entro la dichiarazione annuale'
        when p_termine is null then 'Termine dichiarativo da documentare'
        when base=25 then 'Oltre la dichiarazione annuale'
        when p_termine_successivo is null then 'Termine successivo da documentare'
        when p_perfezionamento<=p_termine_successivo then 'Entro la dichiarazione successiva'
        else 'Oltre la dichiarazione successiva' end fascia,
      (case when ritardo<=14 then base/2*ritardo/15
            when ritardo<=90 then base/2 else base end) /
      (case when regolarizzazione<=30 then 10 when regolarizzazione<=90 then 9
        when p_perfezionamento<=p_termine then 8
        when p_termine is null then null
        when base=25 or p_perfezionamento<=p_termine_successivo then 7
        when p_termine_successivo is not null then 6 end) perc
    from giorni
  )
  select a.fascia,round(a.perc,6),round(p_capitale*a.perc/100,2),
    (select case when count(p.tasso_percentuale) = count(*) then round(sum(p.interessi), 2) end
     from public.f24_interessi_legali_periodi(p_capitale, p_scadenza, p_versamento) p)
  from aliquota a
$function$;
