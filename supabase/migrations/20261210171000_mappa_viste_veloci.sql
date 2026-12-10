-- Le viste della mappa erano troppo lente (timeout): prefiltro con strpos prima della regex e una sola passata per tabella.
create or replace view public.mappa_funzioni_oggetti as
 select p.proname::text as funzione, c.relname::text as oggetto, c.relkind::text as tipo
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   join pg_class c on c.relkind in ('r','p','v','m') and c.relnamespace = n.oid and case when strpos(p.prosrc, c.relname::text) > 0 then p.prosrc ~ ('\m' || c.relname || '\M') else false end
  where n.nspname = 'public' and p.prokind = 'f' and public.ammesso();

create or replace view public.mappa_tabella_pagine as
 with recursive vd as (select vista, dipende_da from public.mappa_viste_dipendenze),
 chiusura(radice, oggetto) as (select vista, dipende_da from vd union select c.radice, vd.dipende_da from chiusura c join vd on vd.vista = c.oggetto),
 po as (select pagina, oggetto, uso from public.mappa_pagine_oggetti_elenco),
 diretti as (
   select pagina, oggetto, oggetto as origine, 'diretta'::text as via from po where uso in ('legge','scrive','via_tabella')
   union all
   select o.pagina, c.relname::text, o.oggetto, 'funzione'::text
     from po o join pg_proc p on p.proname = o.oggetto and p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
     join pg_class c on c.relnamespace = 'public'::regnamespace and c.relkind in ('r','p','v','m') and case when strpos(p.prosrc, c.relname::text) > 0 then p.prosrc ~ ('\m' || c.relname || '\M') else false end
    where o.uso in ('funzione','via_funzione')),
 espansi as (
   select pagina, oggetto, origine, via from diretti
   union all
   select d.pagina, c.oggetto, d.origine, case when d.via = 'diretta' then 'vista' else 'funzione e vista' end from diretti d join chiusura c on c.radice = d.oggetto)
 select distinct e.oggetto as tabella, e.pagina, e.via, e.origine
   from espansi e join pg_class t on t.relname = e.oggetto and t.relkind in ('r','p') and t.relnamespace = 'public'::regnamespace
  where public.ammesso();

create or replace view public.mappa_tabelle as
 with tp as (select tabella, count(distinct pagina)::int as n from public.mappa_tabella_pagine group by tabella),
 fu as (select da_tabella as t, count(*)::int as n from public.mappa_collegamenti group by da_tabella),
 fe as (select a_tabella as t, count(*)::int as n from public.mappa_collegamenti group by a_tabella)
 select a.tabella::text, a.ramo::text, a.ruolo::text,
   coalesce(tp.n, 0) as pagine, coalesce(fu.n, 0) as collegamenti_in_uscita, coalesce(fe.n, 0) as collegamenti_in_entrata,
   case when tp.n is not null then 'mostrata' else 'nessuna pagina la mostra' end as stato_pagine,
   case when fu.n is not null or fe.n is not null then 'collegata' else 'nessun collegamento' end as stato_collegamenti
   from public.albero_tabelle a left join tp on tp.tabella = a.tabella left join fu on fu.t = a.tabella left join fe on fe.t = a.tabella
  where public.ammesso();
