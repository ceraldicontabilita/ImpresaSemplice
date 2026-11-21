-- 0589: fatture emesse del giorno «già nel corrispettivo» o «in più» (richiesta del titolare, 21/11/2026; logica del vecchio gestionale, docs/logiche_vecchio/05 §6).
-- Regola (come il vecchio, ordine di precedenza): 1) dichiarazione del titolare; 2) scontrino scritto nella causale della fattura («scontrino fiscale numero 2586-0352 …»):
-- la prima parte del numero è il numero di chiusura dell'RT = corrispettivi.progressivo, quindi la fattura si aggancia a QUEL corrispettivo (anche se emessa giorni dopo);
-- 3) scontrino nella causale ma corrispettivo non trovato -> «da verificare»; 4) nessuno scontrino -> «da decidere» (proposta: in più del corrispettivo). Le autofatture per omaggi (cliente = la società) non c'entrano coi corrispettivi.
create table if not exists public.fatture_emesse_decisioni (
  fattura_id uuid primary key references public.fatture(id),
  esito text check (esito is null or esito in ('nel_corrispettivo', 'in_piu')),
  corrispettivo_id uuid references public.corrispettivi(id),
  nota text,
  deciso_il timestamptz not null default now()
);
alter table public.fatture_emesse_decisioni enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'fatture_emesse_decisioni' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.fatture_emesse_decisioni for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
grant select on public.fatture_emesse_decisioni to authenticated;

create or replace view public.fatture_emesse_corrispettivo with (security_invoker = true) as
with e as (
  select f.id as fattura_id, f.numero, f.data, f.totale, f.causale, s.denominazione as cliente,
         (select p.drive_id from public.documenti_posizioni p where p.documento_id = f.documento_id order by p.id limit 1) as drive_id,
         case when f.causale ~* '(scontr|scontin|corrispettiv)' then regexp_match(f.causale, '(\d{4})\s*-\s*(\d{3,4})') end as m
  from public.fatture f left join public.soggetti s on s.id = f.soggetto_id
  where f.verso = 'emessa' and not coalesce(f.nota_credito, false)
), x as (
  select e.*,
         (select c.id from public.corrispettivi c where e.m is not null and c.progressivo = (e.m)[1]::int order by c.data desc limit 1) as c_scontrino,
         (select c.id from public.corrispettivi c where c.data = e.data order by c.progressivo limit 1) as c_giorno,
         d.esito as esito_titolare, d.corrispettivo_id as c_titolare, d.nota as nota_titolare
  from e left join public.fatture_emesse_decisioni d on d.fattura_id = e.fattura_id
), y as (
  select x.*,
         case when x.esito_titolare is not null then x.esito_titolare
              when x.cliente ilike 'ceraldi group%' or x.causale ~* 'omaggi' then 'omaggio'
              when x.c_scontrino is not null then 'nel_corrispettivo'
              when x.m is not null then 'da_verificare'
              else 'da_decidere' end as esito_calc
  from x
)
select y.fattura_id, y.numero, y.data as data_fattura, y.cliente, y.totale, y.drive_id,
       case when y.m is not null then (y.m)[1] || '-' || (y.m)[2] end as scontrino,
       y.esito_calc as esito,
       case when y.esito_titolare is not null then 'dichiarato dal titolare'
            when y.esito_calc = 'omaggio' then 'autofattura per omaggi'
            when y.esito_calc = 'nel_corrispettivo' then 'scontrino scritto nella causale'
            when y.esito_calc = 'da_verificare' then 'scontrino nella causale, ma corrispettivo non trovato'
            else 'nessuno scontrino nella causale' end as fonte_esito,
       case when y.esito_calc = 'omaggio' then null
            when y.esito_calc = 'nel_corrispettivo' then coalesce(y.c_titolare, y.c_scontrino, y.c_giorno)
            else coalesce(y.c_titolare, y.c_giorno) end as corrispettivo_id,
       y.nota_titolare as nota
from y;
alter view public.fatture_emesse_corrispettivo set (security_invoker = true);
grant select on public.fatture_emesse_corrispettivo to authenticated;

-- Il titolare decide (o cambia) l'esito; «riproponi» toglie la sua decisione e torna la proposta del sistema. Niente si cancella.
create or replace function public.fattura_emessa_decidi(p_fattura uuid, p_esito text, p_nota text default null, p_corrispettivo uuid default null) returns text
 language plpgsql security definer set search_path to '' as $$
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_esito not in ('nel_corrispettivo', 'in_piu', 'riproponi') then raise exception 'esito non valido'; end if;
  if not exists (select 1 from public.fatture where id = p_fattura and verso = 'emessa') then return 'non_trovata'; end if;
  insert into public.fatture_emesse_decisioni (fattura_id, esito, corrispettivo_id, nota)
  values (p_fattura, case when p_esito = 'riproponi' then null else p_esito end, case when p_esito = 'riproponi' then null else p_corrispettivo end, nullif(btrim(coalesce(p_nota, '')), ''))
  on conflict (fattura_id) do update set esito = excluded.esito, corrispettivo_id = excluded.corrispettivo_id, nota = excluded.nota, deciso_il = now();
  return 'ok';
end $$;
grant execute on function public.fattura_emessa_decidi(uuid, text, text, uuid) to authenticated;
