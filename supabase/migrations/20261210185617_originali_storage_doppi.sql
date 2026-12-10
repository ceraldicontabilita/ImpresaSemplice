-- Copie doppie nell'archivio degli originali (titolare, 10/12/2026: eliminare i duplicati certi byte per byte).
-- Elenca gli oggetti del bucket archivio-originali che hanno una gemella identica (stesso SHA-256 nel nome,
-- stesso eTag MD5 e stessa dimensione) registrata e verificata in documenti_originali_storage, e che non sono
-- citati da nessuna tabella. Solo lettura: l'eliminazione la fa la funzione originali-doppi-storage con l'API di Storage.
-- Esito del 10/12/2026: 45 copie tolte (43 corrispettivi XML, 2 fatture XML, 106.777 byte); 0 doppi rimasti,
-- 32.192 oggetti nel bucket, nessun percorso in indice senza file.
create or replace function public.originali_storage_doppi()
 returns table(percorso text, dimensione bigint, gemella text)
 language sql
 stable security definer
 set search_path to ''
as $function$
  with o as (
    select name, substring(name from '([0-9a-f]{64})') as sha, metadata->>'eTag' as etag, (metadata->>'size')::bigint as size
    from storage.objects where bucket_id = 'archivio-originali'
  ), tenute as (
    select o.* from o
    where exists (select 1 from public.documenti_originali_storage d where d.percorso = o.name and d.stato = 'verificato')
  )
  select o.name, o.size, t.name
  from o join tenute t on t.sha = o.sha and t.name <> o.name and t.etag = o.etag and t.size = o.size
  where o.sha is not null and o.etag !~ '-'
    and not exists (select 1 from public.documenti_originali_storage a where a.percorso = o.name)
    and not exists (select 1 from public.posta_allegati a where a.percorso_storage = o.name)
    and not exists (select 1 from public.posta_storage_inbox a where a.percorso = o.name)
    and not exists (select 1 from public.hr_tirocini_allegati a where a.percorso = o.name)
    and not exists (select 1 from public.reg_pagamenti a where a.ricevuta_path = o.name)
  order by o.name;
$function$;
revoke all on function public.originali_storage_doppi() from public, anon, authenticated;
grant execute on function public.originali_storage_doppi() to service_role;
