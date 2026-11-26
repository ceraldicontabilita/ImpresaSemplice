insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, nota)
select upper(d.nominativo), v.data, 'cedolino', 'quattordicesima ' || to_char(v.data, 'MM/YYYY'), v.netto,
       '[0653] netto letto dall''elenco «Lista buste paga» dello studio (quattordicesima emessa il ' || to_char(v.emissione, 'DD/MM/YYYY') || '); cedolino separato non in archivio'
from (values
  ('TNALGU95L10F839Y', date '2024-06-30', date '2024-08-31', 1376::numeric),
  ('CRTNNL96P52F839M', date '2025-06-30', date '2025-08-07', 188::numeric),
  ('DSMMRN80A02F839T', date '2025-06-30', date '2025-08-07', 47::numeric),
  ('GRNGLN92L06F839J', date '2025-06-30', date '2025-08-07', 380::numeric),
  ('LSNNGL96H58F839P', date '2025-06-30', date '2025-08-07', 136::numeric),
  ('RSSCMN96M02F839N', date '2025-06-30', date '2025-08-07', 607::numeric),
  ('SNKJNY74H48Z209K', date '2025-06-30', date '2025-08-07', 63::numeric)
) as v(cf, data, emissione, netto)
join public.dipendenti d on upper(d.codice_fiscale) = v.cf
where not exists (select 1 from public.partitario_stipendi p where p.dipendente_id = d.id and p.tipo = 'cedolino' and p.riferimento = 'quattordicesima ' || to_char(v.data, 'MM/YYYY'));
