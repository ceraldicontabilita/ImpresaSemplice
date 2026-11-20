-- 0502: Vandemoortele, fattura 8528001306 del 19/01/2026 (37,09) compensata dalla nota di credito 8528002056 del 24/01/2026 (37,09), stesso importo (20/11/2026).
-- Solo questa coppia esatta tra le note di credito 2026 dei fornitori «misto da decidere». Nota: la nota di credito Kimbo 0070037288 del 10/11/2026 (4.584,15 «E3,75/kg su acquisti da marzo a giugno 2026») è un credito a favore della società non collegato a una fattura sola.
-- Nessun drop, nessuna cancellazione.
insert into public.fatture_compensate (fattura_id, nota_credito_id, importo, motivo)
select f.id, n.id, f.totale, 'nota di credito dello stesso importo (controllo del 20/11/2026)'
from public.soggetti s
join public.fatture f on f.soggetto_id = s.id and f.numero = '8528001306' and f.verso = 'ricevuta'
join public.fatture n on n.soggetto_id = s.id and n.numero = '8528002056' and n.verso = 'ricevuta' and coalesce(n.nota_credito, false) and n.totale = f.totale
where s.denominazione ilike 'VANDEMOORTELE%'
  and not exists (select 1 from public.fatture_compensate c where c.fattura_id = f.id and c.nota_credito_id = n.id and c.valido);
