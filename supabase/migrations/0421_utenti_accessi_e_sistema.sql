-- 0421: viste di lettura per le pagine «Utenti e accessi» e «Sistema» (19/11/2026).
-- Nessun PIN, nessun hash e nessun comando delle operazioni pianificate viene esposto: solo chi è ammesso legge, e solo stati e conteggi.

-- chi è ammesso e i tentativi di PIN sbagliato (solo date e ore)
do $$ declare t text; begin
  foreach t in array array['utenti_ammessi','portale_pin_errori','magazzino_pin_errori'] loop
    if not exists (select 1 from pg_policies where schemaname='public' and tablename=t and policyname='lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop; end $$;

create or replace view public.accessi_pin_errori_giorno with (security_invoker = true) as
select (il at time zone 'Europe/Rome')::date as giorno, 'portale collaboratori' as fonte, count(*) as n from public.portale_pin_errori group by 1
union all
select (il at time zone 'Europe/Rome')::date, 'magazzino', count(*) from public.magazzino_pin_errori group by 1;

-- PIN dei collaboratori: solo se è impostato e quando (mai il valore)
create or replace view public.accessi_pin_collaboratori with (security_invoker = true) as
select id, nominativo, ruolo, attivo, pin_impostato, pin_impostato_il from public.anagrafica_collaboratori;

-- operazioni pianificate: nome, orario, attivo, ultima esecuzione e fallimenti nelle ultime 24 ore (mai il comando)
create or replace view public.sistema_operazioni as
select j.jobid, j.jobname, j.schedule, j.active,
       (select d.status from cron.job_run_details d where d.jobid = j.jobid order by d.start_time desc limit 1) as ultimo_stato,
       (select d.start_time from cron.job_run_details d where d.jobid = j.jobid order by d.start_time desc limit 1) as ultima_esecuzione,
       (select count(*) from cron.job_run_details d where d.jobid = j.jobid and d.status = 'failed' and d.start_time > now() - interval '24 hours') as fallite_24h
from cron.job j where (select public.ammesso());

-- tabelle più grandi del database
create or replace view public.sistema_tabelle as
select s.relname as tabella, s.n_live_tup as righe_stimate, pg_total_relation_size(s.relid) as byte
from pg_stat_user_tables s where s.schemaname = 'public' and (select public.ammesso());

-- riepilogo del database
create or replace view public.sistema_database as
select (select count(*) from information_schema.tables where table_schema = 'public' and table_type = 'BASE TABLE') as tabelle,
       (select count(*) from information_schema.views where table_schema = 'public') as viste,
       (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public') as funzioni,
       pg_database_size(current_database()) as byte
where (select public.ammesso());

-- letture dei documenti per tipo
create or replace view public.sistema_letture with (security_invoker = true) as
select tipo_documento, count(*) as n,
       count(*) filter (where sottotipo is not null) as con_dettaglio,
       count(*) filter (where esito_lettura = 'letto') as letti,
       count(*) filter (where esito_lettura = 'conservato') as conservati,
       count(*) filter (where esito_lettura = 'scartato') as scartati
from public.archivio_elenco group by 1;

-- controlli sullo stato dei dati (quelli del passaggio di consegne, con il valore atteso)
create or replace view public.sistema_stato_dati as
select * from (
  select 'coda_drive' as codice, 'Coda degli spostamenti su Drive' as controllo, 0::bigint as atteso, (select count(*) from public.drive_da_spostare) as trovato, 'Deve essere vuota: ogni spostamento è già stato fatto.' as nota
  union all select 'da_classificare', 'File conservati senza tipo da classificare', 0, (select count(*) from public.documenti where esito_lettura = 'conservato' and categoria is null and tipo = 'da_classificare'),
         'File arrivati dopo l''ultima classificazione: restano dove sono finché il contenuto non è letto.'
  union all select 'codici_tributo', 'Codici tributo nel dizionario', 136, (select count(*) from public.codici_tributo), 'Dizionario dei codici dei modelli F24.'
  union all select 'f24_fasce', 'Fasce del ravvedimento F24', 15, (select count(*) from public.f24_ravvedimento_fasce), 'Regole per sanzioni e interessi.'
  union all select 'f24_deleghe', 'Deleghe F24 di regole', 1, (select count(*) from public.f24_deleghe), 'Delega caricata con le regole.'
  union all select 'tributi_locali', 'Righe F24 di tributi locali con codice anomalo', 0, (select count(*) from public.f24_righe where sezione = 'TRIB.LOCALI' and codice !~ '^(\d{4}|[A-Z]{4})$'), 'Il codice dei tributi locali ha 4 cifre o 4 lettere.'
  union all select 'acconti_senza_riferimento', 'Bonifici di acconto stipendi senza riferimento', 0, (select count(*) from public.partitario_stipendi p where p.tipo = 'acconto' and not exists (select 1 from public.pagamenti_riferimenti r where r.partitario_id = p.id)), 'Ogni acconto deve essere legato a una persona o a un pagamento.'
  union all select 'distinte_senza_dipendente', 'Distinte «beneficiari vari» dal 2023 senza dipendente', 0, (select count(*) from public.movimenti_banca m where m.data_contabile >= '2023-01-01' and m.importo < -1 and m.descrizione ilike '%BENEFICIARI VARI%' and not exists (select 1 from public.pagamenti_riferimenti r where r.movimento_id = m.id)), 'Ogni distinta deve avere le persone pagate.'
) x where (select public.ammesso());
