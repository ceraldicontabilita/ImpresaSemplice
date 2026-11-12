-- Tributi: il dovuto provvisorio dai modelli F24 del commercialista (regola del 12/11/2026, docs/AGENT_RULES.md).
-- Stessa vista della 0033, con in più:
--  - dovuto = 770 se c'è; altrimenti il modello F24 letto (f24_modelli), con l'etichetta «provvisorio»;
--  - più modelli per lo stesso codice e periodo: vale la somma se la quietanza la paga, altrimenti il modello che
--    la quietanza paga al centesimo, altrimenti l'importo comune; se discordano il dovuto resta vuoto e si segnala;
--  - modello e 770 diversi: colonna modello_diverso_dal_770 (il dovuto resta quello del 770);
--  - quietanze e modelli di altri contribuenti (codice fiscale diverso dall'azienda) restano fuori.
-- Il modello dichiara ma non prova: senza quietanza lo stato non è mai «pagato». Nessuna tabella viene scritta.

create or replace view public.tributi_dovuto_versato with (security_invoker = true) as
with azienda as (
  -- il contribuente dell'azienda: il codice fiscale più frequente nelle quietanze
  select codice_fiscale as cf from public.f24 where fonte like 'quietanza%' and codice_fiscale is not null
  group by codice_fiscale order by count(*) desc limit 1
), uniche as (
  select x.id, x.protocollo, x.data_versamento
  from (select f.id, f.protocollo, f.data_versamento,
               row_number() over (partition by f.protocollo, s.firma order by f.modello, f.id) as copia
        from public.f24 f
        cross join lateral (
          select coalesce(string_agg(concat_ws('|', r.sezione, r.ente, r.codice, r.riferimento, r.debito::text, r.credito::text), ';' order by r.riga), '') as firma
          from public.f24_righe r where r.f24_id = f.id) s
        where f.fonte like 'quietanza%'
          and (f.codice_fiscale is null or f.codice_fiscale = (select cf from azienda))) x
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
), mrighe as (
  -- modelli F24 del commercialista (dovuto provvisorio): solo quelli dell'azienda, righe a debito
  select mo.id, mo.scadenza, r.sezione, r.codice, r.debito, r.mese as mese_f24, r.anno as anno_f24,
         case when r.codice in ('3802', '3803', '3845', '3846', '3847', '3848')
              then (regexp_match(r.riferimento, '(\d{2})/(\d{2}) \d{4}$'))[2]::int end as rata
  from public.f24_modelli mo join public.f24_modelli_righe r on r.modello_id = mo.id
  where mo.codice_fiscale = (select cf from azienda) and r.debito > 0
), mperiodi as (
  -- addizionali: il mese è la rata; l'anno è quello della ritenuta dello stesso mese nello stesso modello,
  -- altrimenti si ricava dalla scadenza come per le quietanze; se non si ricava la riga resta fuori
  select g.id, g.scadenza, g.sezione, g.codice, g.debito,
         case when g.rata between 1 and 12 then g.rata else g.mese_f24 end as mese,
         case when g.rata between 1 and 12 then coalesce(
                (select max(k.anno) from public.f24_modelli_righe k
                 where k.modello_id = g.id and k.sezione in ('ERARIO', 'INPS') and k.mese = g.rata and k.anno between g.anno_f24 and g.anno_f24 + 1),
                case when g.scadenza is not null then
                  case when make_date(g.anno_f24 + 1, g.rata, 1) < date_trunc('month', g.scadenza)::date then g.anno_f24 + 1 else g.anno_f24 end end)
              else g.anno_f24 end as anno
  from mrighe g
), mkey as (
  select id, codice, anno, mese, min(sezione) as sezione, min(scadenza) as scadenza, sum(debito) as importo
  from mperiodi where anno is not null group by id, codice, anno, mese
), modk as (
  select codice, anno, mese, min(sezione) as sezione, count(*) as modelli, array_agg(importo order by importo) as importi,
         sum(importo) as somma, min(importo) as minimo, max(importo) as massimo, min(scadenza) as scadenza_modello
  from mkey group by codice, anno, mese
), chiavi as (
  select codice, anno, mese from vers union select codice, anno, mese from dov union select codice, anno, mese from modk
), unite as (
  select k.codice, k.anno, k.mese,
         coalesce(v.sezione, mk.sezione, case when k.codice in ('3802', '3803') then 'REGIONI' when k.codice ~ '^38' then 'TRIB.LOCALI' else 'ERARIO' end) as sezione,
         d.dovuto as dovuto_770,
         -- tra più modelli dello stesso periodo vale la somma se la quietanza la paga, altrimenti il modello che la
         -- quietanza paga al centesimo, altrimenti l'importo comune; se discordano il dovuto resta vuoto
         case when mk.modelli = 1 then mk.somma when v.pagato = mk.somma then mk.somma when v.pagato = any (mk.importi) then v.pagato
              when mk.minimo = mk.massimo then mk.minimo end as dovuto_modello,
         mk.modelli, mk.importi, mk.scadenza_modello,
         d.dovuto_da_versato, d.versato_dichiarato, d.interessi_dichiarati, d.data_dichiarata, d.righi_770, d.dichiarazioni,
         coalesce(d.ravvedimento_dichiarato, false) as ravvedimento_770,
         v.pagato, v.compensato, v.quietanze, v.primo_versamento, v.ultimo_versamento, v.giorni_versamento, v.protocolli,
         coalesce(v.periodo_dedotto, false) as periodo_dedotto,
         exists (select 1 from dov d2 where d2.codice = k.codice) as codice_770,
         exists (select 1 from public.dichiarazioni_770 x where x.anno_imposta = k.anno) as anno_con_770
  from chiavi k
  left join vers v on v.codice is not distinct from k.codice and v.anno is not distinct from k.anno and v.mese is not distinct from k.mese
  left join dov d on d.codice = k.codice and d.anno = k.anno and d.mese = k.mese
  left join modk mk on mk.codice = k.codice and mk.anno = k.anno and mk.mese is not distinct from k.mese
), base as (
  select u.*, coalesce(u.dovuto_770, u.dovuto_modello) as dovuto, z.sanzione, z.codici_sanzione,
         case when u.codice ~ '^89(0[1-9]|[1-4][0-9]|5[0-3])$' then 'sanzione'
              when u.codice ~ '^(1989|199[0-4]|150[7-9]|151[0-2])$' then 'interessi'
              else 'tributo' end as natura,
         (u.ravvedimento_770 or z.sanzione is not null) as ravvedimento,
         coalesce(case when u.codice_770 and u.mese is not null and u.anno is not null then public.scadenza_ritenuta(u.mese, u.anno, u.codice) end, u.scadenza_modello) as scadenza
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
            when e.dovuto_770 is null then 'modello F24 del commercialista' || case when e.modelli > 1 then ' (' || e.modelli || ' modelli)' else '' end || ': provvisorio, in attesa della dichiarazione'
            when e.dovuto_da_versato then e.dichiarazioni || ' (importo versato dichiarato: ritenute non lette)'
            else e.dichiarazioni end as fonte_dovuto,
       case when e.dovuto is not null or e.natura <> 'tributo' then null
            when e.modelli > 1 then 'modelli F24 discordanti: ' || array_to_string(e.importi, ' · ')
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
       case when e.pagato is null and e.dovuto is null and e.modelli is null then 'Credito in compensazione'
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
            when e.natura = 'tributo' and e.dovuto is null and e.modelli > 1 then 'Modelli F24 discordanti'
            when e.natura = 'tributo' and e.dovuto_770 is null and e.pagato is not null and e.codice_770 and e.anno_con_770
            then 'Quietanza senza rigo nel 770' end as anomalia,
       (e.dovuto_770 is null and e.dovuto is not null) as dovuto_provvisorio,
       e.modelli, e.importi as modello_importi, e.dovuto_modello,
       (e.dovuto_770 is not null and e.dovuto_modello is not null and e.dovuto_770 <> e.dovuto_modello) as modello_diverso_dal_770
from esito e
;
grant select on public.tributi_dovuto_versato to authenticated;
