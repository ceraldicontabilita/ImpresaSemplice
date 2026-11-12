-- Fisco › Tributi: dovuto, pagato con quietanza, residuo e stato per codice tributo e periodo (Fase 1 del piano).
-- Sola lettura: due funzioni di calcolo e una vista. Nessuna tabella viene scritta.
--
-- Dovuto: dalla dichiarazione 770 (righi non sostituiti di controllo_770). Il modello F24 non è ancora una fonte
--   del dovuto in questa vista (le copie di sportello 2013–2023 non hanno protocollo e possono essere doppie).
-- Pagato: solo dalle quietanze dell'Agenzia delle Entrate (f24.fonte like 'quietanza%'). Due file con lo stesso
--   protocollo e le stesse righe sono la stessa quietanza e contano una volta.
-- Periodo: mese e anno di riferimento della riga F24. Per le addizionali (3802, 3803, 3845–3848) l'F24 riporta
--   l'anno d'imposta e la rata «00/MM»: il mese è la rata, l'anno è l'ultimo tra anno d'imposta e anno successivo
--   in cui quel mese viene prima del versamento (periodo_dedotto = true). Così coincide con il rigo del 770.
-- Scarto: solo codice 1040, pagato meno dovuto. Nel ravvedimento gli interessi si cumulano al tributo
--   (Ris. AdE 18/E del 28/04/2023): l'eccedenza è accettata solo se è uguale al centesimo agli interessi legali
--   dalla scadenza al versamento (decisione del titolare del 12/11/2026, nessuna tolleranza). Altrimenti resta scarto.
-- Sanzioni 8901–8953 e interessi 1989–1994, 1507–1512 hanno la loro riga (natura), non sono uno scarto.
-- Un importo che manca resta vuoto (null), mai zero.

-- Tasso legale per anno (fonte: GestionaleCloud app/services/scadenzario_tributi.py, TASSI_LEGALI).
-- Un anno non in elenco restituisce null: gli interessi non si stimano. Ogni gennaio va aggiunto l'anno nuovo.
create function public.tasso_legale(p_anno int) returns numeric
language sql immutable set search_path = '' as $$
  select case p_anno
    when 2010 then 1 when 2011 then 1.5 when 2012 then 2.5 when 2013 then 2.5 when 2014 then 1
    when 2015 then 0.5 when 2016 then 0.2 when 2017 then 0.1 when 2018 then 0.3 when 2019 then 0.8
    when 2020 then 0.05 when 2021 then 0.01 when 2022 then 1.25 when 2023 then 5 when 2024 then 2.5
    when 2025 then 2 when 2026 then 1.6 end
$$;

-- Interessi legali pro die, spezzati per anno solare su 365 giorni, arrotondati al centesimo.
create function public.interessi_legali(p_importo numeric, p_dal date, p_al date) returns numeric
language sql immutable set search_path = '' as $$
  select case
    when p_importo is null or p_dal is null or p_al is null then null
    when p_al <= p_dal or p_importo <= 0 then 0
    else (select case when bool_or(public.tasso_legale(y) is null) then null
                      else round(sum(p_importo * public.tasso_legale(y) / 100
                                     * (least(p_al, make_date(y + 1, 1, 1)) - greatest(p_dal, make_date(y, 1, 1))) / 365), 2) end
          from generate_series(extract(year from p_dal)::int, extract(year from p_al)::int) y
          where least(p_al, make_date(y + 1, 1, 1)) > greatest(p_dal, make_date(y, 1, 1)))
  end
$$;

create view public.tributi_dovuto_versato with (security_invoker = true) as
with uniche as (
  select x.id, x.protocollo, x.data_versamento
  from (select f.id, f.protocollo, f.data_versamento,
               row_number() over (partition by f.protocollo, s.firma order by f.modello, f.id) as copia
        from public.f24 f
        cross join lateral (
          select coalesce(string_agg(concat_ws('|', r.sezione, r.ente, r.codice, r.riferimento, r.debito::text, r.credito::text), ';' order by r.riga), '') as firma
          from public.f24_righe r where r.f24_id = f.id) s
        where f.fonte like 'quietanza%') x
  where x.copia = 1
), righe as (
  select u.protocollo, u.data_versamento, r.sezione, r.codice, r.debito, r.credito,
         r.mese as mese_f24, r.anno as anno_f24,
         case when r.codice in ('3802', '3803', '3845', '3846', '3847', '3848')
              then (regexp_match(r.riferimento, '(\d{2})/(\d{2}) \d{4}$'))[2]::int end as rata
  from uniche u join public.f24_righe r on r.f24_id = u.id
), periodi as (
  select g.*,
         case when g.rata between 1 and 12 then g.rata else g.mese_f24 end as mese,
         case when g.rata between 1 and 12 and make_date(g.anno_f24 + 1, g.rata, 1) < date_trunc('month', g.data_versamento)::date
              then g.anno_f24 + 1 else g.anno_f24 end as anno,
         coalesce(g.rata between 1 and 12, false) as periodo_dedotto
  from righe g
), vers as (
  select codice, anno, mese, min(sezione) as sezione,
         sum(debito) filter (where debito > 0) as pagato,
         sum(credito) filter (where credito > 0) as compensato,
         count(distinct protocollo) filter (where debito > 0) as quietanze,
         min(data_versamento) filter (where debito > 0) as primo_versamento,
         max(data_versamento) filter (where debito > 0) as ultimo_versamento,
         count(distinct data_versamento) filter (where debito > 0) as giorni_versamento,
         array_agg(distinct protocollo) filter (where debito > 0) as protocolli,
         bool_or(periodo_dedotto) as periodo_dedotto
  from periodi group by codice, anno, mese
), ammesse(tributo, sanzione, storico) as (
  -- fonte: GestionaleCloud app/constants/codici_ravvedimento.py (Ris. AdE 18/E del 28/04/2023, dal 03/07/2023)
  values ('1001', '8947', false), ('1002', '8947', false), ('1004', '8947', false), ('1012', '8947', false),
         ('1701', '8947', false), ('1712', '8947', false), ('1713', '8947', false),
         ('1038', '8948', false), ('1040', '8948', false), ('1030', '8949', false), ('1031', '8949', false),
         ('3802', '8950', false), ('3802', '8951', false),
         ('3847', '8952', false), ('3847', '8953', false), ('3848', '8952', false), ('3848', '8953', false),
         ('1001', '8906', true), ('1002', '8906', true), ('1004', '8906', true), ('1012', '8906', true),
         ('1701', '8906', true), ('1712', '8906', true), ('1713', '8906', true), ('1038', '8906', true),
         ('1040', '8906', true), ('1030', '8906', true), ('1031', '8906', true),
         ('3802', '8906', true), ('3802', '8902', true),
         ('3847', '8906', true), ('3847', '8926', true), ('3848', '8906', true), ('3848', '8926', true)
), sanz as (
  -- sanzione di ravvedimento ammessa per quel tributo, nella stessa delega e per lo stesso periodo
  select t.codice, t.anno, t.mese, sum(s.debito) as sanzione, string_agg(distinct s.codice, ', ') as codici_sanzione
  from (select distinct protocollo, data_versamento, codice, anno, mese, anno_f24, mese_f24 from periodi where debito > 0) t
  join ammesse a on a.tributo = t.codice and (not a.storico or t.data_versamento < date '2023-07-03')
  join periodi s on s.protocollo = t.protocollo and s.codice = a.sanzione and s.debito > 0
                and s.anno_f24 = t.anno_f24 and (s.mese_f24 is null or s.mese_f24 = t.mese_f24)
  group by t.codice, t.anno, t.mese
), dov as (
  select tributo as codice, anno, mese,
         sum(coalesce(ritenute, versato - coalesce(interessi, 0))) as dovuto,
         bool_or(ritenute is null and versato is not null) as dovuto_da_versato,
         sum(versato) as versato_dichiarato,
         sum(interessi) as interessi_dichiarati,
         bool_or(ravvedimento) as ravvedimento_dichiarato,
         min(scadenza) as scadenza,
         max(data_versamento) as data_dichiarata,
         count(*) as righi_770,
         string_agg(distinct '770/' || (anno_imposta + 1) || ' n. ' || identificativo, ', ') as dichiarazioni
  from public.controllo_770
  where not sostituito and tributo is not null
  group by tributo, anno, mese
), unite as (
  select coalesce(v.codice, d.codice) as codice, coalesce(v.anno, d.anno) as anno, coalesce(v.mese, d.mese) as mese,
         coalesce(v.sezione, case when d.codice in ('3802', '3803') then 'REGIONI' when d.codice ~ '^38' then 'TRIB.LOCALI' else 'ERARIO' end) as sezione,
         d.dovuto, d.dovuto_da_versato, d.versato_dichiarato, d.interessi_dichiarati, d.data_dichiarata, d.righi_770, d.dichiarazioni,
         coalesce(d.ravvedimento_dichiarato, false) as ravvedimento_770,
         v.pagato, v.compensato, v.quietanze, v.primo_versamento, v.ultimo_versamento, v.giorni_versamento, v.protocolli,
         coalesce(v.periodo_dedotto, false) as periodo_dedotto,
         exists (select 1 from dov d2 where d2.codice = coalesce(v.codice, d.codice)) as codice_770,
         exists (select 1 from public.dichiarazioni_770 x where x.anno_imposta = coalesce(v.anno, d.anno)) as anno_con_770
  from vers v full join dov d on d.codice = v.codice and d.anno = v.anno and d.mese = v.mese
), base as (
  select u.*, z.sanzione, z.codici_sanzione,
         case when u.codice ~ '^89(0[1-9]|[1-4][0-9]|5[0-3])$' then 'sanzione'
              when u.codice ~ '^(1989|199[0-4]|150[7-9]|151[0-2])$' then 'interessi'
              else 'tributo' end as natura,
         (u.ravvedimento_770 or z.sanzione is not null) as ravvedimento,
         case when u.codice_770 and u.mese is not null and u.anno is not null then public.scadenza_ritenuta(u.mese, u.anno, u.codice) end as scadenza
  from unite u left join sanz z on z.codice = u.codice and z.anno = u.anno and z.mese = u.mese
), calcolo as (
  select b.*,
         case when b.codice = '1040' and b.ravvedimento and b.giorni_versamento = 1 and b.ultimo_versamento > b.scadenza
              then public.interessi_legali(b.dovuto, b.scadenza, b.ultimo_versamento) end as interessi_calcolati
  from base b
), esito as (
  select c.*,
         case when c.codice = '1040' and c.pagato - c.dovuto > 0 and c.pagato - c.dovuto = c.interessi_calcolati
              then c.pagato - c.dovuto end as interessi_cumulati
  from calcolo c
)
select e.sezione, e.codice, e.natura, e.anno, e.mese, e.periodo_dedotto, e.scadenza,
       e.dovuto,
       case when e.dovuto is null then null
            when e.dovuto_da_versato then e.dichiarazioni || ' (importo versato dichiarato: ritenute non lette)'
            else e.dichiarazioni end as fonte_dovuto,
       case when e.dovuto is not null or e.natura <> 'tributo' then null
            when e.codice_770 and e.anno_con_770 then 'rigo assente nel 770/' || (e.anno + 1)
            when e.codice_770 then 'manca la dichiarazione 770/' || (e.anno + 1)
            else 'serve il modello F24 o la dichiarazione del tributo' end as dovuto_mancante,
       e.righi_770, e.versato_dichiarato, e.interessi_dichiarati, e.data_dichiarata,
       e.pagato, e.compensato, e.quietanze, e.protocolli, e.primo_versamento, e.ultimo_versamento,
       -- quanto del dovuto non è coperto da una quietanza in archivio (per «Non trovato in archivio» è da cercare, non un omesso)
       case when e.dovuto is not null then greatest(0, e.dovuto - coalesce(e.pagato, 0)) end as residuo,
       e.ravvedimento,
       case when e.ravvedimento_770 and e.sanzione is not null then '770 e sanzione in quietanza'
            when e.ravvedimento_770 then '770' when e.sanzione is not null then 'sanzione in quietanza' end as ravvedimento_fonte,
       e.sanzione, e.codici_sanzione,
       e.interessi_calcolati, e.interessi_cumulati,
       case when e.codice = '1040' and e.dovuto is not null and e.pagato is not null
            then case when e.interessi_cumulati is not null then 0 else e.pagato - e.dovuto end end as scarto,
       case when e.pagato is null and e.dovuto is null then 'Credito in compensazione'
            -- il 770 dichiara un versamento che le quietanze in archivio non coprono: manca il documento, non il pagamento
            when e.dovuto is not null and coalesce(e.pagato, 0) < e.dovuto and coalesce(e.versato_dichiarato, 0) > coalesce(e.pagato, 0) then 'Non trovato in archivio'
            when e.dovuto is not null and coalesce(e.pagato, 0) < e.dovuto then case when e.scadenza < current_date then 'Scaduto da verificare' else 'Da pagare' end
            -- senza quietanza non si scrive mai «pagato»
            when e.pagato is null then case when e.scadenza < current_date then 'Scaduto da verificare' else 'Da pagare' end
            when e.natura <> 'tributo' then 'Pagato (quietanza)'
            when e.ravvedimento then 'Pagato con ravvedimento'
            when e.ultimo_versamento > e.scadenza then 'Pagato in ritardo'
            else 'Pagato (quietanza)' end as stato,
       case when e.codice = '1040' and e.dovuto is not null and e.pagato is not null and e.pagato <> e.dovuto and e.interessi_cumulati is null
            then case when e.ravvedimento and e.pagato > e.dovuto then 'Ravvedimento con eccedenza diversa dagli interessi legali'
                      else 'Scarto tra pagato e dovuto' end
            when e.natura = 'tributo' and e.dovuto is null and e.pagato is not null and e.codice_770 and e.anno_con_770
            then 'Quietanza senza rigo nel 770' end as anomalia
from esito e
;
grant select on public.tributi_dovuto_versato to authenticated;
