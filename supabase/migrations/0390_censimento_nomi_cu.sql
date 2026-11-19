-- Nome della persona nelle CU (19/11/2026). Sul database: 0389_censimento_nomi_cu.
-- Il nome viene dalla CU stessa; se nella pagina manca, dal codice fiscale letto (altra CU o anagrafica dei dipendenti).
create or replace view public.censimento_nomi_cu_proposta with (security_invoker = true) as
with p as (
  select cu.documento_id, cu.cf_percipiente, cu.anno_cu, cu.anno_imposta,
         coalesce(nullif(btrim(cu.nome), ''),
                  (select max(btrim(q.nome)) from public.cu_percipienti q where q.cf_percipiente = cu.cf_percipiente and btrim(coalesce(q.nome, '')) <> ''),
                  (select max(d.nominativo) from public.dipendenti d where d.codice_fiscale = cu.cf_percipiente),
                  'CF ' || cu.cf_percipiente) persona
  from public.cu_percipienti cu
), g as (
  select documento_id, min(anno_cu) anno_cu, min(anno_imposta) anno_imposta, count(distinct cf_percipiente) persone, min(persona) persona
  from p group by documento_id
)
select c.documento_id, c.nome_nuovo nome_prima,
       public.nome_pulito('Certificazione unica' || coalesce(' CU ' || g.anno_cu, '') || coalesce(' (redditi ' || g.anno_imposta || ')', '')
                          || ' - ' || case when g.persone > 1 then g.persone || ' percipienti' else coalesce(g.persona, 'percipiente non letto') end)
       || substring(c.nome_nuovo from ' \[[0-9a-f]{6}\][^\]]*$') nome_cu
from public.censimento_contenuto c join g on g.documento_id = c.documento_id
where c.nome_nuovo ~ ' \[[0-9a-f]{6}\][^\]]*$';

create or replace function public.censimento_nomi_cu() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set nome_nuovo = p.nome_cu
  from public.censimento_nomi_cu_proposta p
  where p.documento_id = c.documento_id and p.nome_cu is distinct from c.nome_nuovo;
  get diagnostics n = row_count; return n;
end $function$;

select cron.schedule('censimento-contenuto', '* * * * *', $$select public.censisci_contenuto(1500), public.censimento_nomi_ricchi(), public.censimento_nomi_cu()$$);
