-- Anche i nomi di tabelle/viste scritti nel codice come testo (es. listaCopia({ tabella: "fatture_elenco" })) contano come «pagina → oggetto»,
-- con la strada «nome citato nel codice»; si tengono solo quelli che esistono davvero nel database.
create or replace view public.mappa_pagine_oggetti_elenco as
 select p->>'k' as pagina, o.oggetto, o.uso
   from public.mappa_snapshot s, jsonb_array_elements(s.dati) p,
   lateral (
     select jsonb_array_elements_text(coalesce(p->'legge','[]')) as oggetto, 'legge'::text as uso
     union all select jsonb_array_elements_text(coalesce(p->'scrive','[]')), 'scrive'
     union all select jsonb_array_elements_text(coalesce(p->'rpc','[]')), 'funzione'
     union all select jsonb_array_elements_text(coalesce(p#>'{altrove,tabelle}','[]')), 'via_tabella'
     union all select jsonb_array_elements_text(coalesce(p#>'{altrove,rpc}','[]')), 'via_funzione'
     union all select jsonb_array_elements_text(coalesce(p->'testo','[]')), 'nome_citato') o
  where public.ammesso();

create or replace view public.mappa_tabella_pagine as
 with recursive vd as (select vista, dipende_da from public.mappa_viste_dipendenze),
 chiusura(radice, oggetto) as (select vista, dipende_da from vd union select c.radice, vd.dipende_da from chiusura c join vd on vd.vista = c.oggetto),
 po as (select pagina, oggetto, uso from public.mappa_pagine_oggetti_elenco),
 diretti as (
   select pagina, oggetto, oggetto as origine, case when uso = 'nome_citato' then 'nome citato nel codice' else 'diretta' end as via from po where uso in ('legge','scrive','via_tabella','nome_citato')
   union all
   select o.pagina, c.relname::text, o.oggetto, 'funzione'::text
     from po o join pg_proc p on p.proname = o.oggetto and p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
     join pg_class c on c.relnamespace = 'public'::regnamespace and c.relkind in ('r','p','v','m') and case when strpos(p.prosrc, c.relname::text) > 0 then p.prosrc ~ ('\m' || c.relname || '\M') else false end
    where o.uso in ('funzione','via_funzione')),
 espansi as (
   select pagina, oggetto, origine, via from diretti
   union all
   select d.pagina, c.oggetto, d.origine, case when d.via = 'funzione' then 'funzione e vista' when d.via = 'diretta' then 'vista' else 'nome citato e vista' end from diretti d join chiusura c on c.radice = d.oggetto)
 select distinct e.oggetto as tabella, e.pagina, e.via, e.origine
   from espansi e join pg_class t on t.relname = e.oggetto and t.relkind in ('r','p') and t.relnamespace = 'public'::regnamespace
  where public.ammesso();
