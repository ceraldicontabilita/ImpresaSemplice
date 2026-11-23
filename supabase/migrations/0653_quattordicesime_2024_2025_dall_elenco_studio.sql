-- 0653: le 14ª di luglio-agosto 2025 (6 persone) e la 14ª 2024 di Taiano Luigi stavano nell'elenco «Lista buste paga» dello studio paghe
-- (documento già scaricato, foglio Excel, righe «Quattordicesima, 2025, emessa il 07-08-2025, netto …») ma non erano nel partitario:
-- il dovuto era più basso di 1.421 € (2025) e 1.376 € (2024) e i bonifici «luglio e 14esima» sembravano «pagato in più» (titolare 23/11/2026: «se leggi la fonte non mi fai la domanda»).
-- Si scrive la riga del cedolino nel partitario (come le 14ª storiche del 2022: cedolino_id vuoto, riferimento «quattordicesima 06/AAAA», data fine competenza) con il netto
-- letto dall'elenco e la nota con la fonte. Non si crea nessuna riga in `cedolini` (punterebbe al foglio Excel con i netti di tutti, che il portale mostrerebbe a ogni dipendente).
-- Il PDF dei cedolini separati non è in archivio: resta da caricare se esiste.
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
