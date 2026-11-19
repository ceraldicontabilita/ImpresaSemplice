-- Modelli F24 senza scadenza scritta nel documento (19/11/2026). Sul database: 0404_censimento_nomi_f24_modelli_senza_scadenza.
-- Il nome non dice più «scadenza non letta» (sembrava un errore), ma riporta quello che nel modello c'è:
-- anni di riferimento, codici tributo, saldo e, se presente, la data di stampa in testa.
create or replace view public.censimento_nomi_f24_modelli_proposta with (security_invoker = true) as
with g as (
  select m.documento_id, count(*) deleghe, sum(m.saldo) saldo,
         (select min(r.anno) from public.f24_modelli_righe r join public.f24_modelli m2 on m2.id = r.modello_id where m2.documento_id = m.documento_id and r.anno between 1990 and 2100) anno_da,
         (select max(r.anno) from public.f24_modelli_righe r join public.f24_modelli m2 on m2.id = r.modello_id where m2.documento_id = m.documento_id and r.anno between 1990 and 2100) anno_a,
         (select string_agg(codice, ', ' order by codice) from (select distinct r.codice from public.f24_modelli_righe r join public.f24_modelli m2 on m2.id = r.modello_id where m2.documento_id = m.documento_id and r.codice is not null order by r.codice limit 5) z) codici,
         (select count(distinct r.codice) from public.f24_modelli_righe r join public.f24_modelli m2 on m2.id = r.modello_id where m2.documento_id = m.documento_id and r.codice is not null) n_codici
  from public.f24_modelli m
  group by m.documento_id
  having bool_and(m.scadenza is null)
)
select c.documento_id, c.nome_nuovo nome_prima,
       public.nome_pulito('F24 modello senza scadenza scritta'
         || coalesce(' - stampato il ' || (select to_date(x[1], 'DD/MM/YYYY')::text from regexp_match(regexp_replace(left(t.testo, 80), '\s+', ' ', 'g'), '^(\d\d/\d\d/\d{4}) M ?od') x), '')
         || coalesce(' - rif. ' || case when g.anno_da = g.anno_a then g.anno_da::text else g.anno_da || '-' || g.anno_a end, '')
         || coalesce(' - tributi ' || g.codici || case when g.n_codici > 5 then ' e altri' else '' end, '')
         || ' - saldo ' || coalesce(public.euro_testo(g.saldo), '?') || ' EUR'
         || case when g.deleghe > 1 then ' (' || g.deleghe || ' deleghe)' else '' end)
       || substring(c.nome_nuovo from ' \[[0-9a-f]{6}\][^\]]*$') nome_modello
from public.censimento_contenuto c
join g on g.documento_id = c.documento_id
join public.documenti d on d.id = c.documento_id
left join public.documenti_testo t on t.documento_id = c.documento_id
where d.tipo = 'f24' and d.categoria = 'F24 - modelli' and c.nome_nuovo ~ ' \[[0-9a-f]{6}\][^\]]*$';

create or replace function public.censimento_nomi_f24_modelli() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set nome_nuovo = p.nome_modello
  from public.censimento_nomi_f24_modelli_proposta p
  where p.documento_id = c.documento_id and p.nome_modello is distinct from c.nome_nuovo;
  get diagnostics n = row_count; return n;
end $function$;

create or replace function public.censimento_giro(p_limite integer default 1500) returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_riletti integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set categoria_vista = '(da ricensire)'
  where c.categoria_vista is distinct from '(da ricensire)'
    and (exists (select 1 from public.f24 f where f.documento_id = c.documento_id and f.creato_il > c.censito_il)
      or exists (select 1 from public.f24_modelli m where m.documento_id = c.documento_id and m.creato_il > c.censito_il));
  get diagnostics v_riletti = row_count;
  return jsonb_build_object(
    'f24_letti_dopo', v_riletti,
    'censiti', public.censisci_contenuto(p_limite),
    'cartelle_f24', public.censimento_cartelle_f24(),
    'cartelle_riscossione', public.censimento_cartelle_riscossione(),
    'nomi_ricchi', public.censimento_nomi_ricchi(),
    'nomi_cu', public.censimento_nomi_cu(),
    'nomi_f24_modelli', public.censimento_nomi_f24_modelli());
end $function$;
