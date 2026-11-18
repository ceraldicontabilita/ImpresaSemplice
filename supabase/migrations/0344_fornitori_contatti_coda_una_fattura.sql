-- 0344: coda dei contatti: una sola fattura riuscita per fornitore (le fatture dello stesso fornitore portano gli stessi contatti),
-- al massimo due tentativi se la prima va in errore; un documento già provato non si riprova.
create or replace view public.fornitori_contatti_da_leggere with (security_invoker = true) as
select a.soggetto_id, x.documento_id, x.drive_id, x.data
from public.fornitori_anagrafica a
cross join lateral (
  select f.documento_id, max(f.data) as data,
         (select dp.drive_id from public.documenti_posizioni dp where dp.documento_id = f.documento_id
           order by dp.visto_il desc nulls last, dp.id desc limit 1) as drive_id
  from public.fatture f
  where f.soggetto_id = a.soggetto_id and f.verso = 'ricevuta'
    and not exists (select 1 from public.fornitori_contatti_letti l where l.documento_id = f.documento_id)
    and exists (select 1 from public.documenti_posizioni dp where dp.documento_id = f.documento_id)
  group by f.documento_id
  order by max(f.data) desc
  limit 1) x
where a.soggetto_id is not null
  and (nullif(btrim(coalesce(a.telefono, '')), '') is null or nullif(btrim(coalesce(a.email, '')), '') is null
       or nullif(btrim(coalesce(a.iban, '')), '') is null)
  and (select count(*) from public.fornitori_contatti_letti l where l.soggetto_id = a.soggetto_id and l.esito not like 'errore%') < 1
  and (select count(*) from public.fornitori_contatti_letti l where l.soggetto_id = a.soggetto_id) < 2;
