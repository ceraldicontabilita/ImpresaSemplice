-- Incassi POS giornalieri (regole del vecchio gestionale, sumup_sync.py e ricostruzione_pos_estratto_conto.py).
-- Due circuiti, un totale per giorno:
--  • SUMUP: vendite riuscite (PAYMENT SUCCESSFUL) meno rimborsi (REFUND non falliti), giorno = fuso Europe/Rome;
--  • NUMIA: accrediti dell'estratto conto con causale «NUMIA-AMEX/INTER/BNCMT/PGBNT DEL gg/mm/aa», sommati per giorno
--    operativo (la data nella causale, non la data di accredito). L'AMEX è già dentro: il totale è quello che entra in banca.
-- Il ricavo non nasce qui: il ricavo è il corrispettivo. Questa tabella è l'incasso POS del giorno, da confrontare con l'XML.
-- Ricalcolo idempotente: tutto il periodo è riscritto ogni volta; nessun dato viene cancellato a mano.

create table if not exists public.incassi_pos_giornalieri (
  data          date          not null,
  circuito      text          not null check (circuito in ('SUMUP', 'NUMIA')),
  importo       numeric(12,2) not null,
  operazioni    integer       not null default 0,
  rimborsi      numeric(12,2) not null default 0,
  aggiornato_il timestamptz   not null default now(),
  primary key (data, circuito)
);

alter table public.incassi_pos_giornalieri enable row level security;
drop policy if exists lettura_ammessi on public.incassi_pos_giornalieri;
create policy lettura_ammessi on public.incassi_pos_giornalieri
  for select to authenticated using (public.ammesso());
revoke all on public.incassi_pos_giornalieri from anon;
grant select on public.incassi_pos_giornalieri to authenticated;

create or replace function public.ricalcola_incassi_pos()
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  n integer := 0;
begin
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
  select count(*) into n from scritti;

  -- giorni che non hanno più accrediti o transazioni (per esempio dopo una correzione): tolti dalla tabella
  delete from public.incassi_pos_giornalieri i
  where not exists (
    select 1 from (
      select data, circuito from numia_giorni
      union all
      select data, circuito from sumup_giorni
    ) c
    where c.data = i.data and c.circuito = i.circuito
  );

  return n;
end;
$$;

-- Ogni ora, dopo il giro SumUp (:41) e PayPal (:11).
select cron.unschedule('incassi-pos') where exists (select 1 from cron.job where jobname = 'incassi-pos');
select cron.schedule('incassi-pos', '50 * * * *', $$select public.ricalcola_incassi_pos();$$);
