-- Segno del saldo progressivo (decisione del titolare sul partitario):
-- positivo = pagato in più (anticipo); negativo = il dipendente deve ancora avere.
-- Quindi saldo = acconti pagati - cedolini dovuti (fino a questa migrazione era il contrario).
-- Nessun dato cancellato: cambia solo la vista di saldo.

create or replace view public.partitario_stipendi_saldo as
select
  p.id,
  p.dipendente,
  p.data,
  p.tipo,
  p.riferimento,
  case when p.tipo = 'cedolino' then p.importo else 0 end as dare,
  case when p.tipo = 'acconto' then p.importo else 0 end as avere,
  sum(case when p.tipo = 'acconto' then p.importo else -p.importo end)
    over (partition by p.dipendente order by p.data, case when p.tipo = 'cedolino' then 0 else 1 end, p.id) as saldo_progressivo,
  p.nota
from public.partitario_stipendi p
where not p.escluso;
