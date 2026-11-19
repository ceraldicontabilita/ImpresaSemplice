-- 0421 - Foglio presenze: quando ci sono due fogli nello stesso mese vale il rapporto in corso (titolare, 19/11/2026)
-- Caso: una persona cessata il 18/11/2023 (6,40 ore al giorno) e riassunta il 25/11/2023 (4,00 ore al giorno)
-- ha due fogli del Libro unico per novembre 2023. Non è un errore: è cambiato il contratto.
-- Le date «Assunto il» e «Cessato il» sono scritte in testa al foglio: si leggono e si salvano sulle righe.
-- Ordine nella vista presenze_consulente_ultimo: 1) foglio del rapporto in corso quel giorno;
-- 2) riga senza la sigla AH (fuori dal rapporto); 3) Libro unico; 4) documento più recente.
-- Dopo la migrazione: select public.presenze_consulente_rapporto();  (2.098 righe con le date)

alter table public.presenze_consulente add column if not exists assunto_il date;
alter table public.presenze_consulente add column if not exists cessato_il date;
comment on column public.presenze_consulente.assunto_il is 'Data «Assunto il» scritta in testa al foglio (rapporto iniziato nel mese)';
comment on column public.presenze_consulente.cessato_il is 'Data «Cessato il» scritta in testa al foglio (rapporto finito nel mese)';

create or replace function public.presenze_consulente_rapporto()
returns integer
language plpgsql
security definer
set search_path to ''
as $function$
declare v_n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  with fogli as (
    select t.documento_id,
           (regexp_match(t.testo, 'Assunto\s+il:\s*([0-9]{2}-[0-9]{2}-[0-9]{4})'))[1] as a,
           (regexp_match(t.testo, 'Cessato\s+il:\s*([0-9]{2}-[0-9]{2}-[0-9]{4})'))[1] as c
      from public.documenti_testo t
     where t.documento_id in (select pc.documento_id from public.presenze_consulente pc where pc.assunto_il is null and pc.cessato_il is null)
       and t.testo ~ '(Assunto|Cessato)\s+il:\s*[0-9]{2}-[0-9]{2}-[0-9]{4}'
  ), u as (
    update public.presenze_consulente pc
       set assunto_il = to_date(f.a, 'DD-MM-YYYY'), cessato_il = to_date(f.c, 'DD-MM-YYYY')
      from fogli f
     where f.documento_id = pc.documento_id and pc.assunto_il is null and pc.cessato_il is null
    returning 1)
  select count(*) into v_n from u;
  return v_n;
end $function$;

do $do$
declare v_def text;
begin
  select pg_get_functiondef(p.oid) into v_def
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'presenze_consulente_leggi';
  if v_def like '%presenze_consulente_rapporto%' then return; end if;
  if v_def not like '%  return v_n;%' then raise exception 'presenze_consulente_leggi: testo atteso non trovato'; end if;
  v_def := replace(v_def, '  return v_n;', '  perform public.presenze_consulente_rapporto();' || chr(10) || '  return v_n;');
  execute v_def;
end
$do$;

create or replace view public.presenze_consulente_ultimo with (security_invoker = true) as
 select distinct on (pc.dipendente_id, pc.data) pc.dipendente_id,
    pc.data,
    pc.codice,
    pc.ore,
    pc.ore2,
    pc.riga,
    pc.documento_id,
    ( select x.drive_id
           from public.documenti_posizioni x
          where x.documento_id = pc.documento_id
          order by x.id
         limit 1) as drive_id
   from public.presenze_consulente pc
     join public.documenti d on d.id = pc.documento_id
  order by pc.dipendente_id, pc.data,
           ((pc.assunto_il is null or pc.data >= pc.assunto_il) and (pc.cessato_il is null or pc.data <= pc.cessato_il)) desc,
           (pc.codice is distinct from 'AH') desc,
           (d.sottotipo like 'presenze: foglio del Libro unico%') desc nulls last,
           d.creato_il desc;
