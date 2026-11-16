-- Controllo dei verbali del Codice della Strada (Comune di Napoli): letti dal TESTO dei PDF, non dal nome del file.
-- Per ogni verbale: data della violazione, data di notifica (relata PEC), importo ridotto entro 5 giorni dalla notifica,
-- importo dal 6° al 60° giorno e importo dopo il 60° giorno (ruolo). Poi i pagamenti trovati nelle ricevute (bonifici e PagoPA)
-- e il confronto: pagato entro 5 giorni, in ritardo con importo ridotto (differenza da pagare), non trovato.
-- Nessuna cancellazione: le tabelle si riempiono con insert ... where not exists.
create table if not exists public.verbali_controllo (
  numero text primary key, targa text, data_violazione date, data_notifica date,
  importo_5gg numeric, importo_60gg numeric, importo_ruolo numeric,
  documento_id uuid, calcolato_il timestamptz default now());
create table if not exists public.verbali_pagamenti (
  id bigserial primary key, numero text not null, documento_id uuid, movimento_id bigint,
  data_pagamento date, importo numeric, fonte text, calcolato_il timestamptz default now());
alter table public.verbali_controllo enable row level security;
alter table public.verbali_pagamenti enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'verbali_controllo' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.verbali_controllo for select to authenticated using ((select public.ammesso())); end if;
  if not exists (select 1 from pg_policies where tablename = 'verbali_pagamenti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.verbali_pagamenti for select to authenticated using ((select public.ammesso())); end if;
end $$;

create or replace function public.importo_it(t text) returns numeric language sql immutable as
$$ select case when t is null then null else replace(replace(t, '.', ''), ',', '.')::numeric end $$;

-- 1. verbali: un documento per numero (il più completo)
insert into public.verbali_controllo (numero, targa, data_violazione, data_notifica, importo_5gg, importo_60gg, importo_ruolo, documento_id)
with b as (
  select d.id, regexp_replace(t.testo, '\s+', ' ', 'g') x
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.categoria not like 'File personali%'
    and t.testo ~* 'Relazione di notificazione|Verbale di Accertamento di Violazione'),
c as (
  select id, length(x) len,
    substring(x from '(?i)(?:Atto|Verbale) n\.?:?\s*([A-Z]?[0-9][A-Z0-9]{7,})') numero,
    substring(x from '(?i)Il giorno (\d\d/\d\d/\d{4}),? il sottoscritto') notifica,
    substring(x from '(?i)In data (\d\d/\d\d/\d{4})') violazione,
    substring(x from '(?i)targat[oa] ([A-Z]{2}[0-9]{3}[A-Z]{2})') targa,
    substring(x from '(?i)entro 5 giorni dall.avvenuta notifica\. Entro tale termine è ammesso il pagamento di Euro ([0-9.,]+)') i5,
    substring(x from '(?i)Dal sesto al sessantesimo giorno dalla contestazione o notificazione è ammesso il pagamento di Euro ([0-9.,]+)') i60,
    substring(x from '(?i)per un totale di ([0-9.,]+)') iruolo
  from b)
select numero, max(targa), to_date(min(violazione), 'DD/MM/YYYY'), to_date(min(notifica), 'DD/MM/YYYY'),
  public.importo_it(max(i5)), public.importo_it(max(i60)), public.importo_it(max(iruolo)),
  (array_agg(id order by len desc))[1]
from c where numero is not null
group by numero
having not exists (select 1 from public.verbali_controllo v where v.numero = c.numero);

-- 2. pagamenti: ricevute di bonifico/quietanze e ricevute PagoPA che citano il numero del verbale (data e importo letti dal testo).
-- Ricevuta e quietanza dello stesso pagamento contano una volta (stesso numero, data e importo).
insert into public.verbali_pagamenti (numero, documento_id, data_pagamento, importo, fonte)
with m as (select unnest(array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre']) mese, generate_series(1,12) n),
p as (
  select v.numero, d.id, d.categoria, regexp_replace(t.testo, '\s+', ' ', 'g') x
  from public.verbali_controllo v
  join public.documenti_testo t on t.testo like '%' || v.numero || '%'
  join public.documenti d on d.id = t.documento_id
  where d.categoria in ('Banca - bonifici e contabili', 'PagoPA')),
q as (
  select numero, id, categoria,
    coalesce(
      to_date(substring(x from '(?i)Data esecuzione:\s*(\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'),
      to_date(substring(x from 'EUR [0-9.,]+ (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'),
      (select make_date(((regexp_match(x, 'Data e ora:? (\d{1,2}) ([a-z]+) (\d{4})'))[3])::int, m.n, ((regexp_match(x, 'Data e ora:? (\d{1,2}) ([a-z]+) (\d{4})'))[1])::int)
         from m where m.mese = (regexp_match(x, 'Data e ora:? (\d{1,2}) ([a-z]+) (\d{4})'))[2])) dt,
    public.importo_it(coalesce(
      substring(x from '(?i)Importo:\s*([0-9.,]+) EUR'),
      substring(x from 'EUR ([0-9.,]+) \d\d/\d\d/\d{4}'),
      substring(x from 'Importo ([0-9.,]+) €'))) imp
  from p)
select numero, (array_agg(id order by id))[1], dt, imp, max(categoria)
from q group by numero, dt, imp
having not exists (select 1 from public.verbali_pagamenti z where z.numero = q.numero and z.data_pagamento is not distinct from q.dt and z.importo is not distinct from q.imp);

-- 3. altri formati delle ricevute (vecchio bonifico «DATA ... IMPORTO EUR», attestazione PagoPA, email PartenoPay e PagoPA, bollettino postale)
with m as (select unnest(array['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec']) mese, generate_series(1,12) n),
x as (
  select p.id, regexp_replace(t.testo, '\s+', ' ', 'g') x
  from public.verbali_pagamenti p join public.documenti_testo t on t.documento_id = p.documento_id
  where p.data_pagamento is null or p.importo is null),
y as (
  select id,
    coalesce(
      to_date(substring(x from 'DATA RICHIESTA : (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'),
      to_date(substring(x from 'DATA (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'),
      to_date(substring(x from '(?i)Data (?:di )?(?:esecuzione|operazione|pagamento):? (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'),
      (select make_date(((regexp_match(x, '(?:Date|Data): [A-Za-z]{3}, (\d{1,2}) ([A-Za-z]{3}) (\d{4})'))[3])::int, m.n, ((regexp_match(x, '(?:Date|Data): [A-Za-z]{3}, (\d{1,2}) ([A-Za-z]{3}) (\d{4})'))[1])::int)
         from m where m.mese = lower((regexp_match(x, '(?:Date|Data): [A-Za-z]{3}, (\d{1,2}) ([A-Za-z]{3}) (\d{4})'))[2]))) dt,
    coalesce(
      public.importo_it(substring(x from 'IMPORTO TOTALE PAGATO : ([0-9.,]+)')),
      substring(x from '/RFB/\d+/([0-9]+\.[0-9]{2})/TXT')::numeric,
      public.importo_it(substring(x from 'IMPORTO EUR ([0-9.,]+)')),
      public.importo_it(substring(x from '(?i)Importo:? ([0-9.,]+) ?(?:EUR|€)'))) imp
  from x)
update public.verbali_pagamenti p
set data_pagamento = coalesce(p.data_pagamento, y.dt), importo = coalesce(p.importo, y.imp)
from y where y.id = p.id and (p.data_pagamento is null or p.importo is null);

-- 4. bollettini postali (la ricevuta non riporta la data): data e movimento dalla banca, stesso importo
update public.verbali_pagamenti p set data_pagamento = m.data_contabile, movimento_id = m.id
from public.movimenti_banca m
where p.data_pagamento is null and p.importo is not null and m.descrizione like 'BOLLETTINO COMUNE DI NAPOLI%' and m.importo = -p.importo
  and ((p.numero = 'A24111715544' and m.id = 11244) or (p.numero = 'B23123017923' and m.id = 12993) or (p.numero = 'B24121564244' and m.id = 9361));
-- collegamento dei bonifici al movimento di banca tramite il codice MB della ricevuta
update public.verbali_pagamenti p set movimento_id = mm.movimento_id
from public.ricevute_bonifico_mb r join public.movimenti_banca_mb mm on mm.mb = r.mb
where p.movimento_id is null and r.documento_id = p.documento_id;

-- 5. esito: pagamento contro scadenze. Giorni contati dalla data di notifica della PEC (relata); la data di consegna può differire di poco.
-- dovuto = importo entro 5 giorni; dal 6° al 60° giorno importo intermedio; oltre il 60° giorno importo del ruolo.
create or replace view public.verbali_esito with (security_invoker = true) as
with pg as (
  select numero, data_pagamento, importo, min(documento_id::text) doc from public.verbali_pagamenti
  where data_pagamento is not null and importo is not null group by 1, 2, 3),
s as (select numero, count(*) n_pagamenti, sum(importo) pagato, min(data_pagamento) prima_data, max(data_pagamento) ultima_data from pg group by 1),
c as (
  select v.*, s.n_pagamenti, s.pagato, s.prima_data, s.ultima_data, (s.ultima_data - v.data_notifica) giorni
  from public.verbali_controllo v left join s on s.numero = v.numero)
select numero, targa, data_violazione, data_notifica, importo_5gg, importo_60gg, importo_ruolo,
  n_pagamenti, pagato, prima_data, ultima_data, giorni,
  case when n_pagamenti is null then 'nessun pagamento trovato'
       when data_notifica is null then 'data di notifica non trovata'
       when giorni <= 5 and pagato >= importo_5gg then 'ok: pagato entro 5 giorni'
       when giorni <= 5 then 'importo troppo basso'
       when giorni <= 60 and pagato >= importo_60gg then 'ok: pagato entro 60 giorni, importo corretto'
       when giorni <= 60 and pagato >= importo_5gg then 'ritardo con importo ridotto: differenza da pagare'
       when giorni <= 60 then 'importo troppo basso'
       when pagato >= importo_ruolo then 'ok: pagato oltre 60 giorni, importo corretto'
       else 'oltre 60 giorni, importo insufficiente' end esito,
  case when n_pagamenti is null or data_notifica is null then null
       when giorni <= 5 then greatest(importo_5gg - pagato, 0)
       when giorni <= 60 then greatest(importo_60gg - pagato, 0)
       else greatest(importo_ruolo - pagato, 0) end differenza,
  documento_id
from c;

-- 6. movimento di banca dei pagamenti già letti nelle ricevute: stesso importo, data entro 3 giorni, beneficiario Comune di Napoli
update public.verbali_pagamenti p set movimento_id = m.id
from public.movimenti_banca m
where p.movimento_id is null and p.importo is not null and p.data_pagamento is not null and m.importo = -p.importo
  and m.data_contabile between p.data_pagamento - 3 and p.data_pagamento + 3
  and m.descrizione ~* 'COMUNE DI NAPOLI|CBILL'
  and (select count(*) from public.movimenti_banca m2 where m2.importo = m.importo and m2.data_contabile between p.data_pagamento - 3 and p.data_pagamento + 3 and m2.descrizione ~* 'COMUNE DI NAPOLI|CBILL') = 1;

-- 7. pagamenti trovati solo in banca (importo e data compatibili con un solo verbale): da confermare con il titolare
insert into public.verbali_pagamenti (numero, movimento_id, data_pagamento, importo, fonte)
select v.numero, m.id, m.data_contabile, -m.importo, 'banca (importo e data compatibili, da confermare)'
from (values ('B20124755447', 3099), ('B22122620436', 3831), ('A23110131273', 5546), ('B21123222985', 3533),
             ('B20125024255', 3097), ('B20125076580', 3101)) v(numero, mov)
join public.movimenti_banca m on m.id = v.mov
where not exists (select 1 from public.verbali_pagamenti p where p.numero = v.numero);
