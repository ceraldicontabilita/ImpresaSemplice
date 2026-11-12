-- Tributi pagati: solo le quietanze (fonte «quietanza Agenzia delle Entrate»). Le copie di sportello e i modelli non provano il pagamento.
-- Applicata sul database il 12/11/2026.
create view public.tributi_quietanze_per_codice with (security_invoker = true) as
select r.codice, r.anno as anno_riferimento, r.sezione,
       count(distinct f.id) as quietanze,
       count(*) as righe,
       sum(r.debito) as versato,
       sum(r.credito) as compensato
from public.f24 f join public.f24_righe r on r.f24_id = f.id
where f.fonte like 'quietanza%'
group by r.codice, r.anno, r.sezione;
grant select on public.tributi_quietanze_per_codice to authenticated;
