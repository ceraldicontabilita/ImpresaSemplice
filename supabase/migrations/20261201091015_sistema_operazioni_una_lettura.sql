-- Un solo passaggio sul registro di cron, invece di tre scansioni per ogni job.
create or replace view public.sistema_operazioni as
with permesso as materialized (
  select public.ammesso() as ammesso
), riepilogo as (
  select distinct on (d.jobid)
         d.jobid, d.status, d.start_time,
         count(*) filter (
           where d.status = 'failed' and d.start_time > now() - interval '24 hours'
         ) over (partition by d.jobid) as fallite_24h
  from cron.job_run_details d
  where (select ammesso from permesso)
  order by d.jobid, d.start_time desc, d.runid desc
)
select j.jobid, j.jobname, j.schedule, j.active,
       r.status as ultimo_stato, r.start_time as ultima_esecuzione,
       coalesce(r.fallite_24h, 0) as fallite_24h
from cron.job j
left join riepilogo r on r.jobid = j.jobid
where (select ammesso from permesso);
