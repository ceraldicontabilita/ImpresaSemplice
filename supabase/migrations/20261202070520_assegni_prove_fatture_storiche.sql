create or replace view public.assegni_prove_storiche with (security_invoker=true) as
select c.da_id::bigint as movimento_id, c.relazione, c.nota, d.id as documento_id,
       d.nome_file, s.percorso
from public.collegamenti c
join public.documenti d on d.id::text = c.a_id
left join public.documenti_originali_storage s on s.documento_id = d.id and s.stato = 'verificato'
where c.da_tipo = 'movimento' and c.a_tipo = 'documento'
  and c.relazione in ('fattura storica di assegno', 'fattura storica con riparto da verificare');
revoke all on public.assegni_prove_storiche from public, anon;
grant select on public.assegni_prove_storiche to authenticated;
