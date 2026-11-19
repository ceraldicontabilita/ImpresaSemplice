-- Mappa precisa per «Riscossione e cartelle» (19/11/2026). Sul database: 0394_censimento_cartelle_riscossione.
-- L'anno della cartella viene dalla lettura dell'atto (anno dell'atto letto; se manca, anno della data dell'atto;
-- se manca, anno della notifica), non più «senza anno» per tutti.
create or replace view public.censimento_cartelle_riscossione_proposta with (security_invoker = true) as
select c.documento_id, c.cartella cartella_prima,
       '04 Tributi e contributi/Riscossione e cartelle/' ||
       coalesce((select coalesce(max(l.anno), extract(year from max(l.data_atto))::int, extract(year from max(l.data_notifica))::int)
                 from public.letture_riscossione l where l.documento_id = d.id)::text, 'senza anno') cartella_giusta
from public.censimento_contenuto c
join public.documenti d on d.id = c.documento_id
where d.categoria = 'Riscossione e cartelle' and d.esito_lettura = 'conservato' and d.tipo = 'da_classificare';

create or replace function public.censimento_cartelle_riscossione() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set cartella = p.cartella_giusta, approvato_il = null
  from public.censimento_cartelle_riscossione_proposta p
  where p.documento_id = c.documento_id and p.cartella_giusta is distinct from c.cartella
    and p.cartella_giusta ~ '/(senza anno|19[9]\d|20[0-2]\d)$';
  get diagnostics n = row_count; return n;
end $function$;

-- un solo giro per il censimento: prima il censimento, poi le mappe precise, poi i nomi
create or replace function public.censimento_giro(p_limite integer default 1500) returns jsonb language plpgsql security definer set search_path to '' as $function$
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  return jsonb_build_object(
    'censiti', public.censisci_contenuto(p_limite),
    'cartelle_f24', public.censimento_cartelle_f24(),
    'cartelle_riscossione', public.censimento_cartelle_riscossione(),
    'nomi_ricchi', public.censimento_nomi_ricchi(),
    'nomi_cu', public.censimento_nomi_cu());
end $function$;

select cron.schedule('censimento-contenuto', '* * * * *', $$select public.censimento_giro(1500)$$);

-- spostamenti approvati a mano il 19/11/2026 (dentro la stessa famiglia di cartelle, contenuto confermato)
update public.censimento_contenuto c set approvato_il = now()
from public.censimento_confronto v
where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa' and c.coerente is true
  and c.documento_id in (select documento_id from public.censimento_cartelle_riscossione_proposta)
  and v.cartella_attuale like '04 Tributi e contributi/Riscossione e cartelle%'
  and c.cartella like '04 Tributi e contributi/Riscossione e cartelle/%';
