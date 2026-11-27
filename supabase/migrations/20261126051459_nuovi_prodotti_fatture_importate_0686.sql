-- Le fatture importate dal titolare vengono identificate con la stessa impronta dell'importatore.
create or replace function public.lotti_pendenti_import(p_impronte text[])
returns uuid[] language sql stable security invoker set search_path='' as $sql$
 select coalesce(array_agg(distinct a.id),'{}'::uuid[])
 from public.documenti d join public.fatture f on f.documento_id=d.id
 join public.fatture_righe r on r.fattura_id=f.id
 join public.lotti_fornitori lf on lf.soggetto_id=f.soggetto_id and lf.stato='merce'
 join public.articoli_fornitore a on a.soggetto_id=f.soggetto_id and a.chiave=public.lotti_chiave(r.descrizione)
 where public.ammesso() and d.sha256=any(p_impronte) and f.verso='ricevuta'
 and coalesce(r.prezzo_totale,0)<>0 and a.stato='da_associare';
$sql$;
