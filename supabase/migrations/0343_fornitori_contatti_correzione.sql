-- 0343: correzione della 0342. Nel lettore dei contatti «v_presi || 'telefono'» era letto come un elenco scritto male
-- e la funzione si fermava proprio quando trovava un dato. Ora usa array_append. La coda riprova i documenti finiti in errore.
do $do$
declare v_def text; c text;
begin
  select pg_get_functiondef(p.oid) into strict v_def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'fornitore_contatti_da_xml';
  foreach c in array array['telefono', 'email', 'pec', 'iban'] loop
    v_def := replace(v_def, 'v_presi := v_presi || ''' || c || ''';', 'v_presi := array_append(v_presi, ''' || c || ''');');
  end loop;
  if position('v_presi ||' in v_def) > 0 then raise exception 'correzione non applicata del tutto'; end if;
  execute v_def;
end
$do$;

create or replace view public.fornitori_contatti_da_leggere with (security_invoker = true) as
select a.soggetto_id, x.documento_id, x.drive_id, x.data
from public.fornitori_anagrafica a
cross join lateral (
  select f.documento_id, max(f.data) as data,
         (select dp.drive_id from public.documenti_posizioni dp where dp.documento_id = f.documento_id
           order by dp.visto_il desc nulls last, dp.id desc limit 1) as drive_id
  from public.fatture f
  where f.soggetto_id = a.soggetto_id and f.verso = 'ricevuta'
    and not exists (select 1 from public.fornitori_contatti_letti l where l.documento_id = f.documento_id and l.esito not like 'errore%')
    and exists (select 1 from public.documenti_posizioni dp where dp.documento_id = f.documento_id)
  group by f.documento_id
  order by max(f.data) desc
  limit 1) x
where a.soggetto_id is not null
  and (nullif(btrim(coalesce(a.telefono, '')), '') is null or nullif(btrim(coalesce(a.email, '')), '') is null
       or nullif(btrim(coalesce(a.iban, '')), '') is null)
  and (select count(*) from public.fornitori_contatti_letti l where l.soggetto_id = a.soggetto_id and l.esito not like 'errore%') < 3;
