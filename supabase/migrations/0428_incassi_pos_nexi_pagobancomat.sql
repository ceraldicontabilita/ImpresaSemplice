-- 0428: incassi POS di Nexi e Pagobancomat (gen. 2023 – nov. 2024) nel confronto giornaliero (19/11/2026).
-- Le righe Nexi e Pagobancomat stanno nella tabella nuova `incassi_pos_storici` (la regola della tabella vecchia ammette solo SUMUP e NUMIA).
-- Errore trovato: `ricalcola_incassi_pos()` leggeva solo gli accrediti NUMIA (dal 20/11/2024) e SumUp: per tutto il 2023 e fino al 19/11/2024
-- il POS risultava «assente» e 647 giorni erano segnati «Elettronico nell'XML senza accrediti POS», mentre in banca gli accrediti ci sono
-- (righe «NEXI (EX-CAR DEL gg/mm/aa PDV …» e «PAGOBANCOMAT DEL gg/mm/aa PDV …»: la data dopo DEL è il giorno di vendita).
create table if not exists public.incassi_pos_storici (
  data date not null, circuito text not null check (circuito in ('NEXI','PAGOBANCOMAT')),
  importo numeric not null, operazioni integer not null, aggiornato_il timestamptz not null default now(),
  primary key (data, circuito));
alter table public.incassi_pos_storici enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='incassi_pos_storici' and policyname='lettura_ammessi') then
    create policy lettura_ammessi on public.incassi_pos_storici for select using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.ricalcola_incassi_pos()
returns integer language plpgsql security definer set search_path to '' as $function$
declare
  n integer := 0;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  with numia as (
    select (regexp_match(m.descrizione, 'DEL\s+(\d{2})/(\d{2})/(\d{2})', 'i')) as x, m.importo
    from public.movimenti_banca m
    where m.descrizione ~* 'NUMIA\s*-\s*(AMEX|INTER|BNCMT|PGBNT)'
  ),
  numia_giorni as (
    select to_date(x[1] || '/' || x[2] || '/20' || x[3], 'DD/MM/YYYY') as data,
           'NUMIA'::text as circuito,
           round(sum(importo), 2) as importo,
           count(*)::integer as operazioni,
           0::numeric(12,2) as rimborsi
    from numia
    where x is not null
    group by 1
  ),
  nexi as (
    select case when m.descrizione ~ '^NEXI \(EX-CAR' then 'NEXI' else 'PAGOBANCOMAT' end as circuito,
           (regexp_match(m.descrizione, 'DEL\s+(\d{2})/(\d{2})/(\d{2})')) as x, m.importo
    from public.movimenti_banca m
    where m.descrizione ~ '^(NEXI \(EX-CAR|PAGOBANCOMAT) DEL\s+\d{2}/\d{2}/\d{2}'
  ),
  nexi_giorni as (
    select to_date(x[1] || '/' || x[2] || '/20' || x[3], 'DD/MM/YYYY') as data,
           circuito,
           round(sum(importo), 2) as importo,
           count(*)::integer as operazioni
    from nexi
    where x is not null
    group by 1, 2
  ),
  sumup_righe as (
    select (t.data at time zone 'Europe/Rome')::date as data, t.tipo, t.importo
    from public.sumup_transazioni t
    where (t.tipo = 'PAYMENT' and t.stato = 'SUCCESSFUL')
       or (t.tipo = 'REFUND' and t.stato not in ('FAILED', 'CANCELLED', 'PENDING'))
  ),
  sumup_giorni as (
    select data,
           'SUMUP'::text as circuito,
           round(sum(case when tipo = 'PAYMENT' then importo else -abs(importo) end), 2) as importo,
           count(*) filter (where tipo = 'PAYMENT')::integer as operazioni,
           round(sum(case when tipo = 'REFUND' then abs(importo) else 0 end), 2) as rimborsi
    from sumup_righe
    group by data
  ),
  calcolo as (
    select * from numia_giorni
    union all
    select * from sumup_giorni
  ),
  storici as (
    insert into public.incassi_pos_storici (data, circuito, importo, operazioni, aggiornato_il)
    select data, circuito, importo, operazioni, now() from nexi_giorni
    on conflict (data, circuito) do update set
      importo = excluded.importo, operazioni = excluded.operazioni, aggiornato_il = excluded.aggiornato_il
    returning 1
  ),
  scritti as (
    insert into public.incassi_pos_giornalieri (data, circuito, importo, operazioni, rimborsi, aggiornato_il)
    select data, circuito, importo, operazioni, rimborsi, now() from calcolo
    on conflict (data, circuito) do update set
      importo = excluded.importo,
      operazioni = excluded.operazioni,
      rimborsi = excluded.rimborsi,
      aggiornato_il = excluded.aggiornato_il
    returning 1
  )
  select (select count(*) from scritti) + (select count(*) from storici) into n;
  return n;
end;
$function$;

-- il confronto giornaliero somma anche Nexi e Pagobancomat (colonne nuove in fondo: nexi, pagobancomat)
create or replace view public.coerenza_pos_giornaliera with (security_invoker = true) as
WITH parametri AS (
  SELECT (SELECT max(data_contabile) FROM movimenti_banca) AS banca_fino, 0.50 AS tolleranza
), xml AS (
  SELECT c.data, round(sum(c.pagato_elettronico), 2) AS xml_elettronico, round(sum(c.venduto), 2) AS venduto
  FROM corrispettivi c GROUP BY c.data
), pos AS (
  SELECT i.data,
         round(sum(CASE WHEN i.circuito = 'NUMIA' THEN i.importo ELSE 0::numeric END), 2) AS numia,
         round(sum(CASE WHEN i.circuito = 'SUMUP' THEN i.importo ELSE 0::numeric END), 2) AS sumup,
         round(sum(CASE WHEN i.circuito = 'NEXI' THEN i.importo ELSE 0::numeric END), 2) AS nexi,
         round(sum(CASE WHEN i.circuito = 'PAGOBANCOMAT' THEN i.importo ELSE 0::numeric END), 2) AS pagobancomat
  FROM (SELECT data, circuito, importo FROM incassi_pos_giornalieri UNION ALL SELECT data, circuito, importo FROM incassi_pos_storici) i GROUP BY i.data
), giorni AS (
  SELECT xml.data FROM xml UNION SELECT pos.data FROM pos
), unito AS (
  SELECT g.data,
         COALESCE(x.xml_elettronico, 0::numeric) AS xml_elettronico,
         COALESCE(x.venduto, 0::numeric) AS venduto,
         COALESCE(p.numia, 0::numeric) AS numia,
         COALESCE(p.sumup, 0::numeric) AS sumup,
         COALESCE(p.nexi, 0::numeric) AS nexi,
         COALESCE(p.pagobancomat, 0::numeric) AS pagobancomat,
         round(COALESCE(p.numia, 0::numeric) + COALESCE(p.sumup, 0::numeric) + COALESCE(p.nexi, 0::numeric) + COALESCE(p.pagobancomat, 0::numeric), 2) AS pos_totale,
         (g.data <= pa.banca_fino) AS banca_letta,
         pa.tolleranza,
         (SELECT min(x2.data) FROM xml x2 WHERE x2.data > g.data AND x2.data <= (g.data + 2) AND x2.xml_elettronico > 0::numeric) AS chiusa_il
  FROM giorni g CROSS JOIN parametri pa LEFT JOIN xml x ON x.data = g.data LEFT JOIN pos p ON p.data = g.data
), esiti AS (
  SELECT u.data, u.xml_elettronico, u.venduto, u.numia, u.sumup, u.nexi, u.pagobancomat, u.pos_totale, u.banca_letta, u.tolleranza, u.chiusa_il,
         round(u.xml_elettronico - u.pos_totale, 2) AS differenza,
         CASE
           WHEN NOT u.banca_letta THEN 'fonte_bancaria_mancante'
           WHEN u.xml_elettronico = 0::numeric AND u.pos_totale > 0::numeric AND u.chiusa_il IS NOT NULL THEN 'chiusa_col_giorno_dopo'
           WHEN u.xml_elettronico = 0::numeric AND u.pos_totale > 0::numeric THEN 'pos_senza_xml'
           WHEN u.xml_elettronico > 0::numeric AND u.pos_totale = 0::numeric THEN 'da_verificare'
           WHEN abs(u.xml_elettronico - u.pos_totale) <= 0.05 THEN 'quadra'
           WHEN (u.xml_elettronico - u.pos_totale) >= (- u.tolleranza) THEN 'coerente_xml_sopra'
           ELSE 'da_verificare'
         END AS esito
  FROM unito u
)
SELECT data, xml_elettronico, venduto, numia, sumup, pos_totale, differenza, esito,
       CASE esito
         WHEN 'quadra' THEN 'XML e POS quadrano al centesimo'
         WHEN 'coerente_xml_sopra' THEN 'XML più alto del POS entro tolleranza: coerente'
         WHEN 'da_verificare' THEN
           CASE
             WHEN xml_elettronico = 0::numeric THEN 'POS presente ma nessun elettronico nell''XML'
             WHEN pos_totale = 0::numeric THEN 'Elettronico nell''XML senza accrediti POS'
             ELSE 'XML più basso del POS oltre tolleranza: pagamenti carta non coperti dallo scontrino'
           END
         WHEN 'pos_senza_xml' THEN 'POS del giorno, XML non ancora arrivato'
         WHEN 'chiusa_col_giorno_dopo' THEN 'POS coperto dalla chiusura RT del giorno successivo'
         WHEN 'fonte_bancaria_mancante' THEN 'Estratto bancario non ancora letto per questo giorno'
         ELSE NULL
       END AS motivo,
       nexi, pagobancomat
FROM esiti e;
