-- Esclusioni dal partitario stipendi (Valerio e Vincenzo).
-- Non si cancella nulla: la riga resta, marcata escluso = true con il motivo.
-- Escluso: bonifico 25/07/2023 (12.950 €), probabile distribuzione utili, stesso importo dei bonifici del 07/08/2023 per distribuzione.
-- Esclusi: bonifici di dicembre 2022 (movimenti 8004, 8014, 8018), coprono somme di novembre 2022, fuori dal partitario che parte da dicembre 2022.

alter table public.partitario_stipendi add column if not exists escluso boolean not null default false;
alter table public.partitario_stipendi add column if not exists motivo_esclusione text;

update public.partitario_stipendi set escluso = true, motivo_esclusione = 'probabile distribuzione utili (stesso importo dei bonifici di distribuzione del 07/08/2023)'
where movimento_id = 53;

update public.partitario_stipendi set escluso = true, motivo_esclusione = 'bonifico di dicembre 2022: copre somme di novembre 2022'
where movimento_id in (8004, 8014, 8018);

create or replace view public.partitario_stipendi_saldo as
select
  p.id,
  p.dipendente,
  p.data,
  p.tipo,
  p.riferimento,
  case when p.tipo = 'cedolino' then p.importo else 0 end as dare,
  case when p.tipo = 'acconto' then p.importo else 0 end as avere,
  sum(case when p.tipo = 'cedolino' then p.importo else -p.importo end)
    over (partition by p.dipendente order by p.data, case when p.tipo = 'cedolino' then 0 else 1 end, p.id) as saldo_progressivo,
  p.nota
from public.partitario_stipendi p
where not p.escluso;
