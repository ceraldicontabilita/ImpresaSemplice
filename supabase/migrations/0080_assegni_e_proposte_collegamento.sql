-- Gestione assegni e proposte di collegamento fattura ↔ movimento bancario (regole del vecchio AGENT_RULES, capitoli
-- «Assegni» e «Banca, pagamenti e riconciliazione»).
--  • Il numero assegno è testo: gli zeri iniziali contano.
--  • L'assegno è una pre-registrazione di un futuro movimento bancario; la banca scrive «VOSTRO ASSEGNO N. <numero>».
--  • Importo e vicinanza di date generano solo proposte: le conferma il titolare. Collegamento automatico solo con identità
--    (numero assegno uguale a quello registrato, stessa fattura, importo al centesimo).
--  • Niente cancellazioni: un assegno si annulla (stato), non si cancella; il collegamento si ritira con banca_scollega.

create table if not exists public.assegni (
  id             uuid          primary key default gen_random_uuid(),
  numero         text          not null unique,
  beneficiario   text,
  soggetto_id    uuid          references public.soggetti (id),
  importo        numeric(12,2),
  data_consegna  date,
  causale        text,
  stato          text          not null default 'emesso'
                 check (stato in ('compilato', 'emesso', 'incassato', 'annullato', 'stornato')),
  motivo_annullo text,
  nota           text,
  creato_il      timestamptz   not null default now()
);

create table if not exists public.assegni_fatture (
  assegno_id uuid          not null references public.assegni (id),
  fattura_id uuid          not null references public.fatture (id),
  importo    numeric(12,2) not null,
  primary key (assegno_id, fattura_id)
);

alter table public.assegni enable row level security;
alter table public.assegni_fatture enable row level security;
create policy lettura_ammessi on public.assegni for select to authenticated using (public.ammesso());
create policy inserimento_ammessi on public.assegni for insert to authenticated with check (public.ammesso());
create policy modifica_ammessi on public.assegni for update to authenticated using (public.ammesso()) with check (public.ammesso());
create policy lettura_ammessi on public.assegni_fatture for select to authenticated using (public.ammesso());
create policy inserimento_ammessi on public.assegni_fatture for insert to authenticated with check (public.ammesso());
create policy modifica_ammessi on public.assegni_fatture for update to authenticated using (public.ammesso()) with check (public.ammesso());
revoke all on public.assegni, public.assegni_fatture from anon;
grant select, insert, update on public.assegni, public.assegni_fatture to authenticated;

-- Movimenti bancari che sono assegni, con il numero letto dalla causale e lo stato di collegamento.
create or replace view public.assegni_banca with (security_invoker = true) as
with m as (
  select b.id as movimento_id, b.data_contabile as data, abs(b.importo) as importo, b.descrizione,
         (regexp_match(b.descrizione, 'ASSEGNO\s+N\.?\s*(\d+)', 'i'))[1] as numero
  from public.movimenti_banca b
  where b.importo < 0 and b.descrizione ~* 'ASSEGNO\s+N\.?\s*\d+'
),
c as (
  select m.*,
         (select count(*) from m m2 where m2.numero = m.numero)::integer as volte,
         coalesce((select sum(k.importo) from public.banca_collegamenti k
                    where k.movimento_id = m.movimento_id and k.annullato_il is null), 0) as collegato,
         (select string_agg(f.numero, ', ' order by f.data)
            from public.banca_collegamenti k join public.fatture f on f.id = k.fattura_id
           where k.movimento_id = m.movimento_id and k.annullato_il is null) as fatture
  from m
)
select c.movimento_id, c.data, c.numero, c.importo, c.descrizione, c.volte, c.collegato, c.fatture,
       a.id as assegno_id, a.beneficiario, a.importo as importo_registrato,
       case
         when c.volte > 1 then 'duplicato'
         when a.importo is not null and a.importo <> c.importo then 'importo_diverso'
         when c.collegato >= c.importo - 0.005 then 'riconciliato'
         when c.collegato > 0 then 'collegato_in_parte'
         when a.id is null then 'non_registrato'
         else 'registrato_da_collegare'
       end as stato
from c left join public.assegni a on a.numero = c.numero;

-- Numeri che mancano dentro una serie di assegni transitati (distanza fino a 30): emessi non ancora incassati o inutilizzati.
create or replace view public.assegni_numeri_mancanti with (security_invoker = true) as
with n as (
  select distinct numero::bigint as v from public.assegni_banca
),
s as (
  select v, lead(v) over (order by v) as dopo from n
)
select lpad(g::text, 10, '0') as numero
from s, generate_series(s.v + 1, s.dopo - 1) g
where s.dopo is not null and s.dopo - s.v between 2 and 30
  and not exists (select 1 from public.assegni a where a.numero = lpad(g::text, 10, '0') and a.stato in ('annullato', 'stornato'));

-- Assegni registrati dal titolare e non ancora transitati in banca (si segnalano dopo 7 giorni dalla consegna).
create or replace view public.assegni_non_transitati with (security_invoker = true) as
select a.id, a.numero, a.beneficiario, a.importo, a.data_consegna, a.causale, a.stato,
       (current_date - a.data_consegna) as giorni
from public.assegni a
where a.stato in ('compilato', 'emesso')
  and not exists (select 1 from public.assegni_banca b where b.numero = a.numero);

-- Proposte: per ogni fattura ancora da pagare, i movimenti bancari in uscita di importo uguale al centesimo nella finestra
-- di date (da 5 giorni prima a 90 dopo). «unico» = un solo candidato per la fattura e una sola fattura per il movimento.
create or replace view public.banca_proposte_collegamento with (security_invoker = true) as
with p as (
  select f.id as fattura_id, f.denominazione, f.numero as numero_fattura, f.data as data_fattura, f.dovuto,
         f.stato as stato_fattura, m.id as movimento_id, m.data_contabile as data_movimento, m.descrizione,
         (regexp_match(m.descrizione, 'ASSEGNO\s+N\.?\s*(\d+)', 'i'))[1] as numero_assegno
  from public.fatture_pagamento_controllo f
  join public.movimenti_banca m
    on m.importo < 0 and abs(m.importo) = f.dovuto
   and m.data_contabile between f.data - 5 and f.data + 90
  where f.stato in ('banca_da_collegare', 'misto_da_decidere', 'senza_metodo')
    and not exists (select 1 from public.banca_collegamenti k where k.movimento_id = m.id and k.annullato_il is null)
)
select p.*,
       count(*) over (partition by p.fattura_id)::integer as candidati_fattura,
       count(*) over (partition by p.movimento_id)::integer as fatture_movimento,
       case when count(*) over (partition by p.fattura_id) = 1 and count(*) over (partition by p.movimento_id) = 1
            then 'unico' else 'ambigua' end as forza
from p;

revoke all on public.assegni_banca, public.assegni_numeri_mancanti, public.assegni_non_transitati,
              public.banca_proposte_collegamento from anon;
grant select on public.assegni_banca, public.assegni_numeri_mancanti, public.assegni_non_transitati,
                public.banca_proposte_collegamento to authenticated;
