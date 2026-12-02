-- Gli originali storici XLS ed EML entrano con il formato originale.
-- Il caso aggiuntivo richiede l'impronta di un documento già censito.
create policy archivio_originali_recupero_formati_storici
on storage.objects for insert to authenticated
with check (
  bucket_id = 'archivio-originali' and (select public.ammesso())
  and name ~ '^altri/[0-9a-f]{64}\.(eml|xls)$'
  and exists (
    select 1 from public.documenti d
    where d.sha256 = split_part(split_part(name,'/',2),'.',1)
      and ((name like '%.eml' and d.mime = 'message/rfc822')
           or (name like '%.xls' and d.mime = 'application/vnd.ms-excel'))
  )
);
