-- Mappa del gestionale nel database.
--  * mappa_snapshot: una riga con la mappa pagina→oggetti, scritta dallo script strumenti/genera_mappa_gestionale.js
--    e caricata dal pulsante in Sistema > Mappa (funzione mappa_pagine_scrivi).
--  * viste VIVE sul catalogo di Postgres: mappa_collegamenti (chiavi esterne), mappa_viste_dipendenze, mappa_funzioni_oggetti,
--    mappa_tabella_pagine (quali pagine arrivano a quale tabella e per che strada), mappa_tabelle (non mostrate / non collegate).
-- NOTA: mappa_pagine e mappa_pagine_oggetti sono due tabelle VUOTE create per errore e non usate: da eliminare (drop) appena possibile.
insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values
 ('mappa_snapshot', 'Sistema', 'sistema', 'Una sola riga: la mappa pagine→oggetti del database, scritta dallo script del repo tramite mappa_pagine_scrivi().'),
 ('mappa_pagine', 'Sistema', 'sistema', 'VUOTA, non usata: da eliminare.'),
 ('mappa_pagine_oggetti', 'Sistema', 'sistema', 'VUOTA, non usata: da eliminare.')
on conflict (tabella) do nothing;
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione) values ('mappa_pagine_oggetti', 'pagina', 'mappa_pagine', 'pagina', 'chiave esterna') on conflict do nothing;
create table if not exists public.mappa_pagine (pagina text primary key, sezione text not null, nome text not null, caricatore text, file text, vuota boolean not null default false, aggiornata_il timestamptz not null default now());
create table if not exists public.mappa_pagine_oggetti (pagina text not null references public.mappa_pagine(pagina) on delete cascade, oggetto text not null, uso text not null check (uso in ('legge','scrive','funzione','via_tabella','via_funzione')), primary key (pagina, oggetto, uso));
alter table public.mappa_pagine enable row level security;
alter table public.mappa_pagine_oggetti enable row level security;
create policy lettura_ammessi on public.mappa_pagine for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.mappa_pagine_oggetti for select to authenticated using (public.ammesso());
grant select on public.mappa_pagine, public.mappa_pagine_oggetti to authenticated;
create table if not exists public.mappa_snapshot (id boolean primary key default true check (id), dati jsonb not null, aggiornata_il timestamptz not null default now(), aggiornata_da text);
alter table public.mappa_snapshot enable row level security;
create policy lettura_ammessi on public.mappa_snapshot for select to authenticated using (public.ammesso());
grant select on public.mappa_snapshot to authenticated;
create or replace function public.mappa_pagine_scrivi(p jsonb) returns integer
language plpgsql security definer set search_path = '' as $f$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  insert into public.mappa_snapshot(id, dati, aggiornata_il, aggiornata_da) values (true, p, now(), auth.jwt()->>'email')
  on conflict (id) do update set dati = excluded.dati, aggiornata_il = now(), aggiornata_da = excluded.aggiornata_da;
  return jsonb_array_length(p);
end $f$;
grant execute on function public.mappa_pagine_scrivi(jsonb) to authenticated;
-- Viste vive sul catalogo
create or replace view public.mappa_collegamenti as
 select cl.relname::text as da_tabella, cf.relname::text as a_tabella, k.conname::text as vincolo
   from pg_constraint k join pg_class cl on cl.oid = k.conrelid join pg_class cf on cf.oid = k.confrelid join pg_namespace n on n.oid = cl.relnamespace
  where k.contype = 'f' and n.nspname = 'public' and public.ammesso();

create or replace view public.mappa_viste_dipendenze as
 select distinct v.relname::text as vista, t.relname::text as dipende_da, t.relkind::text as tipo
   from pg_rewrite r join pg_class v on v.oid = r.ev_class join pg_namespace nv on nv.oid = v.relnamespace
   join pg_depend d on d.objid = r.oid and d.classid = 'pg_rewrite'::regclass and d.refclassid = 'pg_class'::regclass
   join pg_class t on t.oid = d.refobjid join pg_namespace nt on nt.oid = t.relnamespace
  where v.relkind in ('v','m') and nv.nspname = 'public' and nt.nspname = 'public' and t.oid <> v.oid and t.relkind in ('r','p','v','m') and public.ammesso();

create or replace view public.mappa_funzioni_oggetti as
 select p.proname::text as funzione, c.relname::text as oggetto, c.relkind::text as tipo
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   join pg_class c on c.relkind in ('r','p','v','m') and c.relnamespace = n.oid and p.prosrc ~ ('\m' || c.relname || '\M')
  where n.nspname = 'public' and p.prokind = 'f' and public.ammesso();

create or replace view public.mappa_pagine_elenco as
 select p->>'k' as pagina, p->>'sezione' as sezione, p->>'nome' as nome, p->>'caricatore' as caricatore, p->>'file' as file, coalesce((p->>'vuota')::boolean, false) as vuota, s.aggiornata_il
   from public.mappa_snapshot s, jsonb_array_elements(s.dati) p where public.ammesso();
create or replace view public.mappa_pagine_oggetti_elenco as
 select p->>'k' as pagina, o.oggetto, o.uso
   from public.mappa_snapshot s, jsonb_array_elements(s.dati) p,
   lateral (
     select jsonb_array_elements_text(coalesce(p->'legge','[]')) as oggetto, 'legge'::text as uso
     union all select jsonb_array_elements_text(coalesce(p->'scrive','[]')), 'scrive'
     union all select jsonb_array_elements_text(coalesce(p->'rpc','[]')), 'funzione'
     union all select jsonb_array_elements_text(coalesce(p#>'{altrove,tabelle}','[]')), 'via_tabella'
     union all select jsonb_array_elements_text(coalesce(p#>'{altrove,rpc}','[]')), 'via_funzione') o
  where public.ammesso();
create or replace view public.mappa_tabella_pagine as
 with recursive vd as (select vista, dipende_da from public.mappa_viste_dipendenze),
 chiusura(radice, oggetto) as (select vista, dipende_da from vd union select c.radice, vd.dipende_da from chiusura c join vd on vd.vista = c.oggetto),
 diretti as (
   select o.pagina, o.oggetto, o.oggetto as origine, 'diretta'::text as via from public.mappa_pagine_oggetti_elenco o where o.uso in ('legge','scrive','via_tabella')
   union all
   select o.pagina, f.oggetto, o.oggetto, 'funzione'::text from public.mappa_pagine_oggetti_elenco o join public.mappa_funzioni_oggetti f on f.funzione = o.oggetto where o.uso in ('funzione','via_funzione')),
 espansi as (
   select pagina, oggetto, origine, via from diretti
   union all
   select d.pagina, c.oggetto, d.origine, case when d.via = 'diretta' then 'vista' else 'funzione e vista' end from diretti d join chiusura c on c.radice = d.oggetto)
 select distinct e.oggetto as tabella, e.pagina, e.via, e.origine
   from espansi e join pg_class t on t.relname = e.oggetto and t.relkind in ('r','p') and t.relnamespace = 'public'::regnamespace
  where public.ammesso();
create or replace view public.mappa_tabelle as
 select a.tabella::text, a.ramo::text, a.ruolo::text,
   (select count(distinct tp.pagina) from public.mappa_tabella_pagine tp where tp.tabella = a.tabella)::int as pagine,
   (select count(*) from public.mappa_collegamenti c where c.da_tabella = a.tabella)::int as collegamenti_in_uscita,
   (select count(*) from public.mappa_collegamenti c where c.a_tabella = a.tabella)::int as collegamenti_in_entrata,
   case when exists (select 1 from public.mappa_tabella_pagine tp where tp.tabella = a.tabella) then 'mostrata' else 'nessuna pagina la mostra' end as stato_pagine,
   case when exists (select 1 from public.mappa_collegamenti c where c.da_tabella = a.tabella or c.a_tabella = a.tabella) then 'collegata' else 'nessun collegamento' end as stato_collegamenti
   from public.albero_tabelle a where public.ammesso();
grant select on public.mappa_collegamenti, public.mappa_viste_dipendenze, public.mappa_funzioni_oggetti, public.mappa_pagine_elenco, public.mappa_pagine_oggetti_elenco, public.mappa_tabella_pagine, public.mappa_tabelle to authenticated;
