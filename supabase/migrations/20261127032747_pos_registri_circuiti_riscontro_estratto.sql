create or replace view public.pos_registri_giorni with (security_invoker=true) as
with numia as (
 select to_date(substring(m.descrizione from '(?i)DEL\s+(\d{2}/\d{2}/\d{2})'),'DD/MM/YY') as data,m.importo
 from public.movimenti_banca m join public.estratti e on e.id=m.estratto_id and e.conto_id=m.conto_id
 where e.documento_id is not null and e.sostituito_il is null and not e.provvisorio
   and m.descrizione ~* 'NUMIA\s*-\s*(AMEX|INTER|BNCMT|PGBNT)' and m.descrizione ~* 'DEL\s+\d{2}/\d{2}/\d{2}'
), operazioni as (
 select data,'NUMIA'::text circuito, greatest(importo,0) lordo,greatest(-importo,0) rettifiche from numia
 union all
 select (t.data at time zone 'Europe/Rome')::date,'SUMUP',
   case when t.tipo='PAYMENT' then t.importo else 0 end,
   case when t.tipo='REFUND' then abs(t.importo) else 0 end
 from public.sumup_transazioni t where t.metodo='POS' and
 ((t.tipo='PAYMENT' and t.stato='SUCCESSFUL') or (t.tipo='REFUND' and t.stato in ('SUCCESSFUL','REFUNDED')))
)
select data,circuito, sum(lordo) lordo,sum(rettifiche) rettifiche,sum(lordo-rettifiche) importo,count(*) righe
from operazioni group by data,circuito;
grant select on public.pos_registri_giorni to authenticated;
revoke all on public.pos_registri_giorni from anon,public;

create or replace view public.coerenza_pos_giornaliera with (security_invoker=true) as
with xml as (
 select data,sum(pagato_elettronico) xml_elettronico,sum(venduto) venduto from public.corrispettivi group by data
), circuiti as (
 select data,circuito,importo from public.pos_registri_giorni
 union all select data,circuito,importo from public.incassi_pos_storici where circuito in ('NEXI','PAGOBANCOMAT')
), pos as (
 select data,sum(importo) pos_totale, sum(importo) filter(where circuito='NUMIA') numia,
 sum(importo) filter(where circuito='SUMUP') sumup,sum(importo) filter(where circuito='NEXI') nexi,
 sum(importo) filter(where circuito='PAGOBANCOMAT') pagobancomat from circuiti group by data
), confronto as (
 select coalesce(x.data,p.data) data,x.xml_elettronico,x.venduto,p.numia,p.sumup,p.nexi,p.pagobancomat,p.pos_totale,
 x.xml_elettronico-p.pos_totale differenza,
 case when x.data is null then 'senza_corrispettivo'
      when x.xml_elettronico is null then 'dato_insufficiente'
      when p.data is null then 'pos_non_disponibile'
      when x.xml_elettronico=p.pos_totale then 'quadra' else 'da_verificare' end esito
 from xml x full join pos p using(data)
)
select data,xml_elettronico,venduto,numia,sumup,pos_totale,differenza,esito,
 case esito when 'senza_corrispettivo' then 'POS documentato, XML assente'
 when 'dato_insufficiente' then 'Elettronico non disponibile nel documento'
 when 'pos_non_disponibile' then 'Nessun importo POS documentato per la data'
 when 'quadra' then 'XML e POS coincidono al centesimo'
 else 'Scarto tra XML e POS del giorno. Verificare anche le chiusure successive.' end motivo,
 nexi,pagobancomat,0::numeric pos_giorni_uniti,
 case when coalesce(xml_elettronico,0)=0 and pos_totale>0 then
 (select min(x.data) from xml x where x.data>confronto.data and x.xml_elettronico>0)
 end prossima_chiusura_positiva from confronto;

create or replace view public.pos_crediti_sumup with (security_invoker=true) as
with payout as (
 select v.codice_transazione,v.importo,v.commissione,substring(v.riferimento from '(?i)PID\s*([0-9]+)') pid
 from public.sumup_versamenti v where v.tipo='PAYOUT' and v.stato='SUCCESSFUL'
), totali as (
 select pid,sum(importo) totale from payout where pid is not null group by pid
), estratto as (
 select substring(riferimento from '(?i)PID\s*([0-9]+)') pid,min(data) data,sum(importo) importo
 from public.movimenti_sumup where importo>0 group by 1 having count(*)=1
), per_transazione as (
 select p.codice_transazione, sum(p.commissione) commissione, sum(p.importo) filter(where e.pid is not null) accreditato,
 max(e.data) ultima,bool_and(e.pid is not null) completa
 from payout p left join totali t using(pid)
 left join estratto e on e.pid=p.pid and e.importo=t.totale group by p.codice_transazione
), giorni as (
 select (v.data at time zone 'Europe/Rome')::date data,sum(v.importo) vendite,sum(p.accreditato) accreditato,
 max(p.ultima) accreditato_il,sum(p.commissione) commissione,count(*) vendite_pos,
 count(*) filter(where p.completa) riscontrate
 from public.sumup_transazioni v left join per_transazione p on p.codice_transazione=v.codice
 where v.metodo='POS' and v.tipo='PAYMENT' and v.stato='SUCCESSFUL' group by 1
)
select data,vendite::numeric(12,2) vendite,null::date atteso_il,accreditato,accreditato_il,commissione,
 case when riscontrate=vendite_pos then round(commissione*100/nullif(vendite,0),2) end commissione_perc,
 case when riscontrate=vendite_pos then 'accreditato' when accreditato is not null then 'parziale' else 'da_verificare' end stato,
 null::numeric credito_aperto,vendite_pos,riscontrate from giorni;
create or replace view public.controllo_mensile_mesi with (security_invoker=true) as
 WITH a AS (
         SELECT to_char(controllo_mensile_giorni.data::timestamp with time zone, 'YYYY-MM'::text) AS mese,
            count(*) FILTER (WHERE controllo_mensile_giorni.chiusure IS NOT NULL) AS giorni_con_corrispettivo,
            sum(controllo_mensile_giorni.venduto) AS venduto,
            sum(controllo_mensile_giorni.contanti) AS contanti,
            sum(controllo_mensile_giorni.elettronico_xml) AS elettronico_xml,
            sum(controllo_mensile_giorni.annulli) AS annulli,
            sum(controllo_mensile_giorni.non_riscosso) AS non_riscosso,
            sum(controllo_mensile_giorni.documenti) AS documenti,
            sum(controllo_mensile_giorni.numia) AS pos_numia,
            sum(controllo_mensile_giorni.sumup) AS pos_sumup,
            sum(controllo_mensile_giorni.pos_totale) AS pos_totale,
            sum(controllo_mensile_giorni.differenza_pos) FILTER (WHERE controllo_mensile_giorni.esito_pos <> ALL (ARRAY['chiusa_col_giorno_dopo'::text, 'senza_corrispettivo'::text, 'fonte_bancaria_mancante'::text])) AS differenza_pos,
            count(*) FILTER (WHERE (controllo_mensile_giorni.esito_pos in ('da_verificare','dato_insufficiente') or (controllo_mensile_giorni.esito_pos='pos_non_disponibile' and controllo_mensile_giorni.elettronico_xml>0))) AS giorni_da_verificare,
            count(*) FILTER (WHERE controllo_mensile_giorni.esito_pos = 'senza_corrispettivo'::text) AS giorni_senza_corrispettivo,
            count(*) FILTER (WHERE controllo_mensile_giorni.esito_pos = 'chiusa_col_giorno_dopo'::text) AS giorni_uniti,
            sum(controllo_mensile_giorni.versamento) AS versamenti,
            sum(controllo_mensile_giorni.sumup_incassato) AS sumup_incassato,
            sum(controllo_mensile_giorni.sumup_accreditato) AS sumup_accreditato,
            sum(controllo_mensile_giorni.sumup_commissione) AS sumup_commissioni,
            sum(controllo_mensile_giorni.sumup_credito_aperto) AS sumup_credito_aperto,
            count(*) FILTER (WHERE controllo_mensile_giorni.sumup_stato = 'mancante'::text) AS sumup_mancanti,
            count(*) FILTER (WHERE controllo_mensile_giorni.sumup_stato in ('in_attesa','parziale','da_verificare')) AS sumup_in_attesa
           FROM controllo_mensile_giorni
          GROUP BY (to_char(controllo_mensile_giorni.data::timestamp with time zone, 'YYYY-MM'::text))
        )
 SELECT mese,
    giorni_con_corrispettivo,
    venduto,
    contanti,
    elettronico_xml,
    annulli,
    non_riscosso,
    documenti,
    pos_numia,
    pos_sumup,
    pos_totale,
    differenza_pos,
    giorni_da_verificare,
    giorni_senza_corrispettivo,
    giorni_uniti,
    versamenti,
    sumup_incassato,
    sumup_accreditato,
    sumup_commissioni,
    sumup_credito_aperto,
    sumup_mancanti,
    sumup_in_attesa,
    ( SELECT cs.saldo
           FROM cassa_saldo_giornaliero cs
          WHERE cs.data = LEAST((((a.mese || '-01'::text)::date) + '1 mon -1 days'::interval)::date, CURRENT_DATE)) AS saldo_cassa_fine,
        CASE
            WHEN giorni_con_corrispettivo = 0 AND COALESCE(pos_totale, 0::numeric) = 0::numeric THEN 'nessun_dato'::text
            WHEN giorni_da_verificare > 0 THEN 'intervento'::text
            WHEN giorni_senza_corrispettivo > 0 THEN 'verificare'::text
            ELSE 'chiuso'::text
        END AS esito_registratore,
        CASE
            WHEN COALESCE(sumup_incassato, 0::numeric) = 0::numeric THEN 'nessun_dato'::text
            WHEN sumup_mancanti > 0 THEN 'intervento'::text
            WHEN sumup_in_attesa > 0 THEN 'verificare'::text
            ELSE 'chiuso'::text
        END AS esito_sumup
   FROM a;
