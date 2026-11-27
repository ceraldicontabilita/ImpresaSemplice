insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('archivio-originali', 'archivio-originali', false, 20000000,
  array['application/pdf', 'application/xml', 'application/octet-stream', 'application/zip',
        'image/jpeg', 'image/png', 'image/webp', 'text/plain', 'text/csv',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'])
on conflict (id) do nothing;

create policy archivio_originali_lettura on storage.objects
  for select to authenticated
  using (bucket_id = 'archivio-originali' and (select public.ammesso()));

create policy archivio_originali_inserimento on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'archivio-originali' and (select public.ammesso())
    and name ~ '^(fatture|certificazioni|altri)/[0-9a-f]{64}\.(pdf|xml|p7m|zip|jpe?g|png|webp|txt|csv|docx|xlsx)$'
    and (split_part(name, '/', 1) <> 'certificazioni' or (
      name ~ '\.(pdf|p7m)$' and exists (
        select 1 from public.soggetti s where s.id::text = user_metadata->>'fornitore'
      )
    ))
  );

create view public.archivio_originali with (security_invoker = true) as
select o.name as percorso, split_part(o.name, '/', 1) as categoria,
       coalesce(nullif(o.user_metadata->>'nome', ''), split_part(o.name, '/', 2)) as nome,
       o.created_at as caricato_il, s.id as fornitore, s.denominazione as denominazione_fornitore
from storage.objects o
left join public.soggetti s on s.id::text = o.user_metadata->>'fornitore'
where o.bucket_id = 'archivio-originali' and (select public.ammesso());

grant select on public.archivio_originali to authenticated;

insert into public.fonti_dati (chiave, gruppo, dato, arriva_da, si_legge_da, lavori, tabelle, viste, pagine, associazione)
values ('archivio_originali', 'Documenti', 'Originali caricati in ImpresaSemplice',
        'Caricamento diretto dal gestionale', 'Supabase Storage, area privata archivio-originali',
        array[]::text[], 'storage.objects', 'archivio_originali', 'Archivio originali',
        'Impronta SHA-256 del contenuto, categoria di archivio e soggetto già censito per le certificazioni')
on conflict (chiave) do nothing;
