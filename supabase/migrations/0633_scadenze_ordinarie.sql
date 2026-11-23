-- 0633: scadenze fiscali ordinarie dell'anno (voce 4.3.1 dell'ordine di costruzione, docs/PAGINE_DA_REALIZZARE.md)
-- Il calendario nasceva solo dai documenti: una scadenza futura senza modello F24 non compariva.
-- Qui si aggiungono le scadenze che la legge fissa ogni anno, scritte come regole (tabella scadenze_regole),
-- con la data spostata come per i versamenti: dal 1 al 20 agosto vale il 20 agosto; sabato, domenica e festivi
-- scivolano al primo giorno lavorativo (verificato sui versamenti 2025-2026: 17/02, 17/03, 17/11, 20/08).
-- Regole: le generate sono solo FUTURE; il passato resta deciso dalle quietanze (tributi_dovuto_versato).
-- Mai «omesso» né «non pagato» da una regola: la generata dice solo che la scadenza esiste.

-- 1. Date --------------------------------------------------------------------------------------------------
create or replace function public.pasqua(y int) returns date
language sql immutable set search_path = '' as $f$
  select make_date(y, ((h + l - 7*m + 114) / 31), (((h + l - 7*m + 114) % 31) + 1))
  from (select a, h, l, (a + 11*h + 22*l) / 451 as m from (
          select a, h, (32 + 2*(b % 4) + 2*(c / 4) - h - (c % 4)) % 7 as l from (
            select y % 19 as a, y / 100 as b, y % 100 as c,
                   (19*(y % 19) + y/100 - (y/100)/4 - ((y/100) - ((y/100)+8)/25 + 1)/3 + 15) % 30 as h) q) q2) q3
$f$;

create or replace function public.giorno_festivo(d date) returns boolean
language sql immutable set search_path = '' as $f$
  select extract(isodow from d) in (6, 7)
      or (extract(month from d)::int, extract(day from d)::int) in
         ((1,1),(1,6),(4,25),(5,1),(6,2),(8,15),(11,1),(12,8),(12,25),(12,26))
      or d = public.pasqua(extract(year from d)::int) + 1
$f$;

create or replace function public.scadenza_effettiva(d date) returns date
language plpgsql immutable set search_path = '' as $f$
declare x date := d;
begin
  if extract(month from x) = 8 and extract(day from x) <= 20 then x := make_date(extract(year from x)::int, 8, 20); end if;
  while public.giorno_festivo(x) loop x := x + 1; end loop;
  return x;
end $f$;

comment on function public.scadenza_effettiva(date) is
  'Data di versamento effettiva: dal 1 al 20 agosto vale il 20 agosto; sabato, domenica e festivi nazionali passano al primo giorno lavorativo.';

-- 2. Regole ------------------------------------------------------------------------------------------------
insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values
  ('scadenze_regole', 'Fisco e tributi', 'regole', 'Scadenze fiscali ordinarie dell''anno (giorno, mesi, codici coperti); da qui nasce la vista scadenze_generate')
on conflict (tabella) do nothing;

create table if not exists public.scadenze_regole (
  chiave        text primary key,
  titolo        text not null,
  ente          text not null,
  periodicita   text not null check (periodicita in ('mensile', 'annuale')),
  mesi          int[] not null,                 -- mese in cui cade la scadenza (per le mensili: tutti i 12)
  giorno        int not null check (giorno between 1 and 31),
  codici        text[] not null default '{}',   -- codici tributo coperti; servono a non ripetere una scadenza già in elenco dai documenti
  mese_dopo     boolean not null default false, -- vero: per le mensili la scadenza cade nel mese dopo il periodo (titolo sul periodo)
  attiva        boolean not null default true,
  da_confermare boolean not null default true,  -- vero finché il commercialista non conferma la regola
  fonte         text not null,
  nota          text
);
alter table public.scadenze_regole enable row level security;
drop policy if exists lettura_ammessi on public.scadenze_regole;
create policy lettura_ammessi on public.scadenze_regole for select to authenticated using ((select public.ammesso()));
revoke all on public.scadenze_regole from anon, public;
grant select on public.scadenze_regole to authenticated;


insert into public.scadenze_regole(chiave, titolo, ente, periodicita, mesi, giorno, codici, mese_dopo, da_confermare, fonte, nota) values
  ('f24_iva_mensile', 'IVA del mese: versamento', 'Agenzia delle Entrate', 'mensile', '{1,2,3,4,5,6,7,8,9,10,11,12}', 16,
     '{6001,6002,6003,6004,6005,6006,6007,6008,6009,6010,6011,6012}', true, false,
     'Versamenti 2025-2026 nei dati: IVA mensile con codici 6001-6011 il 16 del mese dopo (17/02, 17/11 e 20/08 quando il 16 è festivo)',
     'Il dicembre si versa il 16 gennaio. Credito: nessun versamento, ma la scadenza resta.'),
  ('f24_ritenute_dipendenti', 'Ritenute sui dipendenti e addizionali del mese', 'Agenzia delle Entrate', 'mensile', '{1,2,3,4,5,6,7,8,9,10,11,12}', 16,
     '{1001,3802,3847,3848}', true, false,
     'Nei dati: 1001, 3802, 3847, 3848 versati ogni mese il 16 del mese dopo (19-20 mesi su 20)', null),
  ('f24_ritenute_autonomi', 'Ritenute sui lavoratori autonomi del mese', 'Agenzia delle Entrate', 'mensile', '{1,2,3,4,5,6,7,8,9,10,11,12}', 16,
     '{1040}', true, false, 'Nei dati: codice 1040 versato nei mesi con compensi a professionisti', 'Solo nei mesi in cui ci sono compensi: la scadenza esiste sempre, il dovuto no.'),
  ('inps_dm10', 'Contributi INPS (DM10) del mese', 'INPS', 'mensile', '{1,2,3,4,5,6,7,8,9,10,11,12}', 16,
     '{DM10}', true, false, 'Nei dati: DM10 versato il 16 del mese dopo (13 mesi su 20)', null),
  ('imu_acconto', 'IMU: acconto', 'Comune', 'annuale', '{6}', 16, '{3918}', false, true,
     'Nei dati: codice 3918 versato il 16/06/2025 e il 16/06/2026', 'Regola di legge, da confermare dal commercialista.'),
  ('imu_saldo', 'IMU: saldo', 'Comune', 'annuale', '{12}', 16, '{3918}', false, true, 'Regola di legge (16 dicembre)', 'Da confermare dal commercialista.'),
  ('lipe_i', 'LIPE: comunicazione del 1° trimestre', 'Agenzia delle Entrate', 'annuale', '{5}', 31, '{}', false, true, 'Regola di legge', 'Invio, non versamento.'),
  ('lipe_ii', 'LIPE: comunicazione del 2° trimestre', 'Agenzia delle Entrate', 'annuale', '{9}', 16, '{}', false, true, 'Regola di legge', 'Invio, non versamento.'),
  ('lipe_iii', 'LIPE: comunicazione del 3° trimestre', 'Agenzia delle Entrate', 'annuale', '{11}', 30, '{}', false, true, 'Regola di legge', 'Invio, non versamento.'),
  ('lipe_iv', 'LIPE: comunicazione del 4° trimestre', 'Agenzia delle Entrate', 'annuale', '{2}', 28, '{}', false, true, 'Regola di legge (ultimo giorno di febbraio)', 'Febbraio 28 o 29: la vista usa l''ultimo giorno del mese. Invio, non versamento.'),
  ('dichiarazione_iva', 'Dichiarazione IVA annuale', 'Agenzia delle Entrate', 'annuale', '{4}', 30, '{}', false, true, 'Regola di legge', 'Invio.'),
  ('mod_770', 'Modello 770: invio', 'Agenzia delle Entrate', 'annuale', '{10}', 31, '{}', false, true, 'Regola di legge', 'Invio. Il controllo con le quietanze è nella pagina 770.'),
  ('saldo_imposte', 'Saldo imposte e primo acconto (IRES, IRAP)', 'Agenzia delle Entrate', 'annuale', '{6}', 30, '{2001,2003,2002,3800,3812,3813}', false, true,
     'Nei dati: 2002 e 3813 versati il 20/10/2025 e il 21/10/2026 (secondo acconto, con proroga)', 'Regola di legge, termini e proroghe da confermare dal commercialista.'),
  ('secondo_acconto', 'Secondo acconto (IRES, IRAP)', 'Agenzia delle Entrate', 'annuale', '{11}', 30, '{2002,3813}', false, true,
     'Regola di legge (30 novembre)', 'Nei dati il versamento è avvenuto il 20/10/2025 e il 21/10/2026: da confermare.')
on conflict (chiave) do nothing;

-- 3. Scadenze generate (solo future, fino a 12 mesi) -------------------------------------------------------
create or replace view public.scadenze_generate with (security_invoker = true) as
with periodi as (
  select r.*, y.anno, m.mese,
         case when r.periodicita = 'mensile' then
                make_date(y.anno + (m.mese = 12)::int, m.mese % 12 + 1, least(r.giorno, 28))
              else
                make_date(y.anno, m.mese, least(r.giorno, extract(day from (date_trunc('month', make_date(y.anno, m.mese, 1)) + interval '1 month - 1 day'))::int))
         end as nominale
  from public.scadenze_regole r
  cross join lateral generate_series(extract(year from current_date)::int - 1, extract(year from current_date)::int + 1) as y(anno)
  cross join lateral unnest(case when r.periodicita = 'mensile' then array[1,2,3,4,5,6,7,8,9,10,11,12] else r.mesi end) as m(mese)
  where r.attiva
), eff as (
  select p.*, public.scadenza_effettiva(p.nominale) as scadenza from periodi p
)
select 'Calendario fiscale'::text as origine,
       e.scadenza,
       case when e.periodicita = 'mensile'
            then e.titolo || ' (' || lpad(e.mese::text, 2, '0') || '/' || e.anno || ')'
            else e.titolo || ' ' || e.anno end as titolo,
       null::numeric(14,2) as importo,
       case when e.da_confermare then 'Scadenza ordinaria: regola da confermare dal commercialista. ' else 'Scadenza ordinaria. ' end
         || 'Non dice se è pagata: lo dicono le quietanze nella pagina Tributi.'
         || coalesce(' ' || e.nota, '') as dettaglio,
       'in arrivo'::text as stato,
       e.scadenza - current_date as giorni,
       'tributi'::text as pagina
from eff e
where e.scadenza >= current_date and e.scadenza <= current_date + interval '12 months'
  and not exists (   -- già in elenco dai documenti: stessa scadenza, codice coperto dalla regola
        select 1 from public.tributi_dovuto_versato t
        where t.natura = 'tributo' and t.scadenza = e.scadenza and t.codice = any (e.codici));

-- 4. Il calendario unico legge anche le generate ---------------------------------------------------------
create or replace view public.calendario_scadenze with (security_invoker = true) as
 SELECT 'Tributi'::text AS origine, t.scadenza,
    (((('Tributo '::text || t.codice) ||
        CASE WHEN t.mese IS NOT NULL THEN ((' '::text || lpad(t.mese::text, 2, '0'::text)) || '/'::text) || t.anno ELSE ' '::text || t.anno END) || ' ('::text) || t.sezione) || ')'::text AS titolo,
    COALESCE(t.residuo, t.dovuto)::numeric(14,2) AS importo,
    t.stato AS dettaglio,
    CASE WHEN t.scadenza < CURRENT_DATE THEN 'scaduta'::text ELSE 'in arrivo'::text END AS stato,
    t.scadenza - CURRENT_DATE AS giorni,
    'tributi'::text AS pagina
   FROM tributi_dovuto_versato t
  WHERE t.natura = 'tributo'::text AND t.scadenza IS NOT NULL AND (t.stato = ANY (ARRAY['Da pagare'::text, 'Scaduto da verificare'::text]))
UNION ALL
 SELECT 'Mutui'::text, m.scadenza, ('Rata '::text || m.rata_n) || ' del mutuo'::text, m.importo::numeric(14,2), COALESCE(m.stato_nel_piano, ''::text),
    CASE WHEN m.scadenza < CURRENT_DATE THEN 'scaduta'::text ELSE 'in arrivo'::text END, m.scadenza - CURRENT_DATE, 'mutui'::text
   FROM mutui_rate_elenco m
  WHERE m.quietanza_id IS NULL AND m.banca_id IS NULL AND m.data_addebito IS NULL AND m.scadenza IS NOT NULL
UNION ALL
 SELECT 'INPS'::text, r.scadenza, (('Rata '::text || r.n) || ' della dilazione '::text) || r.protocollo, r.totale::numeric(14,2), COALESCE(r.nota, ''::text),
    CASE WHEN r.scadenza < CURRENT_DATE THEN 'scaduta'::text ELSE 'in arrivo'::text END, r.scadenza - CURRENT_DATE, 'inps'::text
   FROM inps_dilazioni_rate_stato r
  WHERE r.pagata_il IS NULL AND r.scadenza IS NOT NULL
UNION ALL
 SELECT 'Avvisi'::text, a.scadenza, "left"(a.testo, 160), NULL::numeric(14,2), (('per '::text || a.per) || ' · '::text) || a.tipo,
    CASE WHEN a.scadenza < CURRENT_DATE THEN 'scaduta'::text ELSE 'in arrivo'::text END, a.scadenza - CURRENT_DATE, 'cartelle'::text
   FROM avvisi a
  WHERE a.stato = 'aperto'::text AND a.scadenza IS NOT NULL
UNION ALL
 SELECT g.origine, g.scadenza, g.titolo, g.importo, g.dettaglio, g.stato, g.giorni, g.pagina FROM public.scadenze_generate g;

grant select on public.scadenze_generate to authenticated;
