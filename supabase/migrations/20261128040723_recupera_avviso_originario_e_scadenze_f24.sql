
-- Avviso originale riconosciuto dalla scansione, codice atto e codice fiscale in prima pagina.
insert into public.letture_riscossione (
  documento_id, sottotipo, ente_emittente, numero_atto, ente_creditore, anno, importo_totale,
  data_atto, numero_rate, intestatario, codice_fiscale, note_lettura, campi_mancanti, completo
)
select d.id, 'comunicazione_irregolarita', 'Agenzia delle Entrate', '48229860910',
  'Agenzia delle Entrate', 2008, 11661.91, date '2011-04-13', 7, 'CERALDI GROUP SRL', '04523831214',
  'Avviso Unico 2009 e prospetto delle 7 rate nella stessa scansione. Codice atto confermato dalla prima pagina.',
  array[]::text[], true
from public.documenti d
where d.id = '88ff65e1-33e0-4f2e-ac97-9df0ca067da0'
  and d.sha256 = 'b1bc98abbe8a6009f105d1b05d2d521c8465493ae8c0d6d83ee76880bf6343fc'
on conflict (documento_id) do nothing;

update public.documenti d set categoria = 'Avvisi bonari e comunicazioni AdE', sottotipo = 'comunicazione_irregolarita'
from public.letture_riscossione l
where l.documento_id = d.id and l.numero_atto = '48229860910' and l.sottotipo = 'comunicazione_irregolarita'
  and d.id = '88ff65e1-33e0-4f2e-ac97-9df0ca067da0' and d.categoria is null and d.sottotipo is null;

create or replace view public.riscossione_scadenze_f24_operativo
with (security_invoker = true) as
with scadenze(n, scadenza, capitale, interessi) as (
  values (1, date '2011-07-13', 1666.03, 0.00),
         (2, date '2011-10-31', 1665.98, 24.44),
         (3, date '2012-01-31', 1665.98, 39.14),
         (4, date '2012-04-30', 1665.98, 53.52),
         (5, date '2012-07-31', 1665.98, 68.21),
         (6, date '2012-10-31', 1665.98, 82.91),
         (7, date '2013-01-31', 1665.98, 97.61)
)
select a.numero_atto as codice_atto, r.n, r.scadenza, r.capitale, r.interessi,
  v.data_versamento, v.fonte, v.drive_id
from public.letture_riscossione a
cross join scadenze r
left join lateral (
  select case when count(distinct f.data_versamento) = 1 then min(f.data_versamento) end data_versamento,
    case when count(distinct f.data_versamento) = 1 then
      (array_agg(f.fonte order by (f.fonte ilike 'quietanza%') desc, (f.drive_id is not null) desc, f.documento_id))[1] end fonte,
    case when count(distinct f.data_versamento) = 1 then
      (array_agg(f.drive_id order by (f.fonte ilike 'quietanza%') desc, (f.drive_id is not null) desc, f.documento_id))[1] end drive_id
  from public.riscossione_versamenti_operativo f
  where f.codice_atto = a.numero_atto and f.imposta_9001 = r.capitale
    and coalesce(f.sanzioni_9002, 0) = r.interessi
    and f.data_versamento between r.scadenza - 7 and r.scadenza + 7
) v on true
where a.documento_id = '88ff65e1-33e0-4f2e-ac97-9df0ca067da0'
  and a.numero_atto = '48229860910' and a.sottotipo = 'comunicazione_irregolarita';

grant select on public.riscossione_scadenze_f24_operativo to authenticated;
