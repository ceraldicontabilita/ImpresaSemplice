-- Gli utenti ammessi vedono solo il percorso degli originali verificati.
-- Tentativi, errori e provenienze restano alla coda interna.
create policy originali_storage_percorsi_verificati
  on public.documenti_originali_storage for select to authenticated
  using (stato = 'verificato' and (select public.ammesso()));

grant select (documento_id, percorso, stato) on public.documenti_originali_storage to authenticated;
