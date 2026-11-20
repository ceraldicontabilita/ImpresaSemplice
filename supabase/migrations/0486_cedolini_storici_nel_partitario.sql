-- 0486: tutti i cedolini storici nel partitario degli stipendi (20/11/2026, cambio regola del titolare:
-- «inserisci tutto con possibilità di un filtro della regola del 6 novembre 2026»).
-- Fonte: cedolini_storici_drive (netti 2011-2022 letti dai cedolini e dal Libro unico; un record per dipendente/mese/tipo, i doppioni tolti).
-- Prima del 12/2022 = storico (storico = true, fuori dalla regola del 06/11/2026); da dicembre 2022 in poi = dentro il perimetro (storico = false): erano i cedolini
-- di dicembre 2022 (mensile e tredicesima) mancanti per 13 dipendenti. Prova fatta prima: 971 righe, di cui 24 da dicembre 2022. Nessun drop, nessuna cancellazione.
alter table public.partitario_stipendi add column if not exists storici_drive_id bigint;

with s as (
  select distinct on (dipendente, anno, mese, tipo) *
  from public.cedolini_storici_drive where netto is not null
  order by dipendente, anno, mese, tipo, id
)
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, nota, storico, storici_drive_id)
select s.dipendente, (make_date(s.anno, s.mese, 1) + interval '1 month - 1 day')::date, 'cedolino',
       s.tipo || ' ' || lpad(s.mese::text, 2, '0') || '/' || s.anno, s.netto,
       '[0486] da cedolini_storici_drive (id ' || s.id || ', confronto: ' || coalesce(s.stato_confronto, 'n.d.') || ')' || case when s.netto = 0 then ' - netto zero' else '' end,
       (s.anno * 100 + s.mese) < 202212, s.id
from s
where not exists (select 1 from public.partitario_stipendi p where p.dipendente = s.dipendente and p.tipo = 'cedolino' and p.riferimento = s.tipo || ' ' || lpad(s.mese::text, 2, '0') || '/' || s.anno);
