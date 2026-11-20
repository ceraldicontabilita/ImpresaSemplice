-- Pagina Tributi: collegare le cartelle esattoriali ai tributi senza quietanza (titolare, 20/11/2026)
-- 1) cartelle_righe: righe del dettaglio degli addebiti lette dal testo delle cartelle (anno, codice del ruolo, importo);
--    le scrive cartelle_righe_leggi(), lanciata ogni ora dal cron «cartelle-righe» (prima lettura: 528 righe, 34 cartelle).
-- 2) cartelle_stato: una riga per cartella; pagata = c'è la ricevuta o il portale dice residuo zero; ha_ricevuta = c'è la ricevuta.
-- 3) cartelle_righe_tributi: righe con il codice F24 corrispondente (1001 e 905A → 1001; 914A → 3802; 9361 → 3848/3847;
--    1012 → 1012; 937C → 1713/1712) e lo stato della cartella.
-- La pagina (public/index.html) abbina le righe ai tributi con residuo per anno, codice e importo uguale.
-- La vista tributi_dovuto_versato non è stata toccata (ne dipendono altre due viste).
-- Già applicato sul database (migrazioni cartelle_righe_e_tributi e cartelle_stato_ha_ricevuta).

create table if not exists public.cartelle_righe (
  documento_id uuid not null references public.documenti(id),
  riga integer not null,
  numero_cartella text not null,
  anno integer not null,
  codice text not null,
  descrizione text,
  importo numeric not null,
  creato_il timestamptz not null default now(),
  primary key (documento_id, riga)
);
comment on table public.cartelle_righe is 'Righe del dettaglio degli addebiti lette dal testo delle cartelle di pagamento (anno, codice del ruolo, importo). Le scrive cartelle_righe_leggi().';
create index if not exists cartelle_righe_numero_idx on public.cartelle_righe (numero_cartella);
alter table public.cartelle_righe enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'cartelle_righe' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.cartelle_righe for select to authenticated using ((select public.ammesso()));
  end if;
end $p$;

create or replace function public.cartelle_righe_leggi()
returns integer
language plpgsql
security definer
set search_path to ''
as $function$
declare v_n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  with c as (
    select l.documento_id, l.numero_atto, regexp_replace(t.testo, '\s+', ' ', 'g') as x
      from public.letture_riscossione l
      join public.documenti_testo t on t.documento_id = l.documento_id
     where l.sottotipo = 'cartella_pagamento' and l.numero_atto is not null
       and not exists (select 1 from public.cartelle_righe r where r.documento_id = l.documento_id)
  ), r as (
    select c.documento_id, c.numero_atto, m.m, m.o
      from c, regexp_matches(c.x, '\m(\d{1,2}?) ((?:19|20)\d{2}) ([0-9][0-9A-Z]{3}) ([^|]{3,160}?) (\d[\d.]*?,\d{2})(?= |$)', 'g') with ordinality as m(m, o)
  ), ins as (
    insert into public.cartelle_righe (documento_id, riga, numero_cartella, anno, codice, descrizione, importo)
    select r.documento_id, r.o::int, r.numero_atto, (r.m)[2]::int, (r.m)[3], btrim((r.m)[4]), public.importo_it((r.m)[5])
      from r where public.importo_it((r.m)[5]) is not null
    on conflict do nothing
    returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $function$;

-- Stato di ogni cartella: pagata se c'è la ricevuta di pagamento o se una lettura dice residuo zero.
create or replace view public.cartelle_stato with (security_invoker = true) as
select l.numero_atto as numero_cartella,
       max(l.ente_creditore) filter (where l.sottotipo = 'cartella_pagamento') as ente_creditore,
       max(l.importo_totale) filter (where l.sottotipo = 'cartella_pagamento') as importo_cartella,
       max(l.data_notifica) as data_notifica,
       (bool_or(l.sottotipo = 'ricevuta_pagamento_ader') or bool_or(l.importo_residuo = 0)) as pagata,
       max(l.data_atto) filter (where l.sottotipo = 'ricevuta_pagamento_ader') as data_pagamento,
       max(l.importo_totale) filter (where l.sottotipo = 'ricevuta_pagamento_ader') as importo_pagato,
       (array_agg(l.documento_id order by (l.sottotipo = 'cartella_pagamento') desc, l.documento_id))[1] as documento_id,
       bool_or(l.sottotipo = 'ricevuta_pagamento_ader') as ha_ricevuta
  from public.letture_riscossione l
 where l.numero_atto is not null
 group by l.numero_atto
having bool_or(l.sottotipo = 'cartella_pagamento');
comment on view public.cartelle_stato is 'Una riga per cartella. pagata = chiusa: c''è la ricevuta di pagamento oppure una lettura del portale dice residuo zero (può essere pagata o annullata). ha_ricevuta = c''è la ricevuta di pagamento in archivio.';

create or replace view public.cartelle_righe_tributi with (security_invoker = true) as
with una as (
  select distinct on (r.numero_cartella) r.numero_cartella, r.documento_id
    from public.cartelle_righe r order by r.numero_cartella, r.documento_id
)
select r.numero_cartella, r.riga, r.anno, r.codice as codice_ruolo, r.descrizione, r.importo,
       case r.codice
         when '1001' then array['1001'] when '905A' then array['1001']
         when '914A' then array['3802']
         when '9361' then array['3848', '3847']
         when '1012' then array['1012']
         when '937C' then array['1713', '1712']
         else null end as codici_f24,
       s.ente_creditore, s.importo_cartella, s.data_notifica, s.pagata, s.data_pagamento, s.importo_pagato,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = r.documento_id order by x.id limit 1) as drive_id,
       s.ha_ricevuta
  from public.cartelle_righe r
  join una u on u.numero_cartella = r.numero_cartella and u.documento_id = r.documento_id
  join public.cartelle_stato s on s.numero_cartella = r.numero_cartella;
comment on view public.cartelle_righe_tributi is 'Righe delle cartelle con il codice tributo F24 corrispondente (codici_f24) e lo stato della cartella. La pagina Tributi le abbina ai tributi senza quietanza per anno, codice e importo.';

grant select on public.cartelle_righe, public.cartelle_stato, public.cartelle_righe_tributi to authenticated;

select public.cartelle_righe_leggi();
select cron.schedule('cartelle-righe', '17 * * * *', $c$select public.cartelle_righe_leggi()$c$);
