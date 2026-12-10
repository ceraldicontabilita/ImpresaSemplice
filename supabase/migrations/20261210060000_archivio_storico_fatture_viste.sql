-- Archivio storico delle fatture ricevute prima del 2026 (titolare 10/12/2026): solo consultazione.
-- Non entra in da pagare, riconciliazione, pagamenti, prima nota, IVA: serve per andamento prezzi e volume d'affari per fornitore.
create or replace view public.fatture_archivio with (security_invoker = true) as
select c.sdi_id as id, c.data_emissione as data, extract(year from c.data_emissione)::int as anno,
       c.numero, c.fornitore, c.piva_fornitore, c.tipo_documento,
       (c.tipo_documento = 'Nota di credito') as nota_credito,
       c.imponibile, c.imposta,
       case when c.tipo_documento = 'Nota di credito' then -abs(coalesce(c.imponibile,0)+coalesce(c.imposta,0))
            else coalesce(c.imponibile,0)+coalesce(c.imposta,0) end as totale,
       c.xml_documento_id,
       (select count(*) from public.prezzi_acquisto_storico p where p.documento_id = c.xml_documento_id) as righe
from public.cassetto_fatture_ricevute c
where c.data_emissione < date '2026-01-01';

create or replace view public.fatture_archivio_mesi with (security_invoker = true) as
select to_char(data, 'YYYY-MM') as mese, count(*) as fatture, sum(totale) as totale, sum(imponibile) as imponibile, sum(imposta) as imposta
from public.fatture_archivio group by 1;

create or replace view public.fornitori_volume_anni with (security_invoker = true) as
select c.piva_fornitore, max(c.fornitore) as fornitore, extract(year from c.data_emissione)::int as anno,
       count(*) as fatture,
       sum(case when c.tipo_documento = 'Nota di credito' then -abs(coalesce(c.imponibile,0)+coalesce(c.imposta,0))
                else coalesce(c.imponibile,0)+coalesce(c.imposta,0) end) as totale
from public.cassetto_fatture_ricevute c
group by c.piva_fornitore, extract(year from c.data_emissione);

grant select on public.fatture_archivio, public.fatture_archivio_mesi, public.fornitori_volume_anni to authenticated;
