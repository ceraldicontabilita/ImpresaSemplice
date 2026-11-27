create or replace view public.coerenza_pos_giornaliera with (security_invoker=true) as
 WITH parametri AS (
         SELECT ( SELECT max(movimenti_banca.data_contabile) AS max
                   FROM movimenti_banca) AS banca_fino
        ), xml AS (
         SELECT c.data,
            round(sum(c.pagato_elettronico), 2) AS xml_elettronico,
            round(sum(c.venduto), 2) AS venduto
           FROM corrispettivi c
          GROUP BY c.data
        ), pos AS (
         SELECT i.data,
            round(sum(
                CASE
                    WHEN i.circuito = 'NUMIA'::text THEN i.importo
                    ELSE 0::numeric
                END), 2) AS numia,
            round(sum(
                CASE
                    WHEN i.circuito = 'SUMUP'::text THEN i.importo
                    ELSE 0::numeric
                END), 2) AS sumup,
            round(sum(
                CASE
                    WHEN i.circuito = 'NEXI'::text THEN i.importo
                    ELSE 0::numeric
                END), 2) AS nexi,
            round(sum(
                CASE
                    WHEN i.circuito = 'PAGOBANCOMAT'::text THEN i.importo
                    ELSE 0::numeric
                END), 2) AS pagobancomat
           FROM ( SELECT incassi_pos_giornalieri.data,
                    incassi_pos_giornalieri.circuito,
                    incassi_pos_giornalieri.importo
                   FROM public.pos_registri_giorni incassi_pos_giornalieri
                UNION ALL
                 SELECT incassi_pos_storici.data,
                    incassi_pos_storici.circuito,
                    incassi_pos_storici.importo
                   FROM incassi_pos_storici) i
          GROUP BY i.data
        ), giorni AS (
         SELECT xml.data
           FROM xml
        UNION
         SELECT pos.data
           FROM pos
        ), unito AS (
         SELECT g.data,
            COALESCE(x.xml_elettronico, 0::numeric) AS xml_elettronico,
            COALESCE(x.venduto, 0::numeric) AS venduto,
            COALESCE(p.numia, 0::numeric) AS numia,
            COALESCE(p.sumup, 0::numeric) AS sumup,
            COALESCE(p.nexi, 0::numeric) AS nexi,
            COALESCE(p.pagobancomat, 0::numeric) AS pagobancomat,
            round(COALESCE(p.numia, 0::numeric) + COALESCE(p.sumup, 0::numeric) + COALESCE(p.nexi, 0::numeric) + COALESCE(p.pagobancomat, 0::numeric), 2) AS pos_totale,
            g.data <= pa.banca_fino AS banca_letta,
            x.data IS NOT NULL AS corrispettivo_presente,
            ( SELECT y.data
                   FROM ( SELECT x2.data,
                            x2.xml_elettronico
                           FROM xml x2
                          WHERE x2.data > g.data AND x2.data <= (g.data + 2)
                          ORDER BY x2.data
                         LIMIT 1) y
                  WHERE y.xml_elettronico > 0::numeric) AS chiusa_il
           FROM giorni g
             CROSS JOIN parametri pa
             LEFT JOIN xml x ON x.data = g.data
             LEFT JOIN pos p ON p.data = g.data
        ), uniti AS (
         SELECT u1.chiusa_il AS data,
            round(sum(u1.pos_totale), 2) AS pos_uniti
           FROM unito u1
          WHERE u1.xml_elettronico = 0::numeric AND u1.pos_totale > 0::numeric AND u1.chiusa_il IS NOT NULL
          GROUP BY u1.chiusa_il
        ), esiti AS (
         SELECT u.data,
            u.xml_elettronico,
            u.venduto,
            u.numia,
            u.sumup,
            u.nexi,
            u.pagobancomat,
            round(u.pos_totale + COALESCE(w.pos_uniti, 0::numeric), 2) AS pos_totale,
            COALESCE(w.pos_uniti, 0::numeric) AS pos_giorni_uniti,
            u.banca_letta,
            u.chiusa_il,
            u.corrispettivo_presente,
                CASE
                    WHEN NOT (u.corrispettivo_presente OR u.xml_elettronico = 0::numeric AND u.pos_totale > 0::numeric AND u.chiusa_il IS NOT NULL) THEN NULL::numeric
                    ELSE round(u.xml_elettronico - (u.pos_totale + COALESCE(w.pos_uniti, 0::numeric)), 2)
                END AS differenza,
                CASE
                    WHEN u.xml_elettronico = 0::numeric AND u.pos_totale > 0::numeric AND u.chiusa_il IS NOT NULL THEN 'chiusa_col_giorno_dopo'::text
                    WHEN NOT u.corrispettivo_presente THEN 'senza_corrispettivo'::text
                    WHEN NOT u.banca_letta THEN 'fonte_bancaria_mancante'::text
                    WHEN u.xml_elettronico = 0::numeric AND u.pos_totale > 0::numeric THEN 'da_verificare'::text
                    WHEN u.xml_elettronico > 0::numeric AND (u.pos_totale + COALESCE(w.pos_uniti, 0::numeric)) = 0::numeric THEN 'da_verificare'::text
                    WHEN u.xml_elettronico = (u.pos_totale + COALESCE(w.pos_uniti, 0::numeric)) THEN 'quadra'::text
                    ELSE 'da_verificare'::text
                END AS esito
           FROM unito u
             LEFT JOIN uniti w ON w.data = u.data
        )
 SELECT data,
    case when corrispettivo_presente then xml_elettronico end xml_elettronico,
    case when corrispettivo_presente then venduto end venduto,
    numia,
    sumup,
    pos_totale,
    case when corrispettivo_presente then differenza end differenza,
    esito,
        CASE esito
            WHEN 'quadra'::text THEN 'XML e POS quadrano al centesimo'::text
            WHEN 'da_verificare'::text THEN
            CASE
                WHEN xml_elettronico = 0::numeric THEN 'POS presente ma nessun elettronico nell''XML'::text
                WHEN pos_totale = 0::numeric THEN 'Elettronico nell''XML senza accrediti POS'::text
                WHEN xml_elettronico > pos_totale THEN 'XML più alto del POS: importi diversi'::text
                ELSE 'POS più alto dell''XML: importi diversi'::text
            END
            WHEN 'pos_senza_xml'::text THEN 'POS del giorno, XML non ancora arrivato'::text
            WHEN 'senza_corrispettivo'::text THEN 'Nessun corrispettivo per questo giorno: non c''è un XML di riferimento. Il POS è mostrato, non è un errore'::text
            WHEN 'chiusa_col_giorno_dopo'::text THEN 'POS coperto dalla chiusura RT del giorno successivo'::text
            WHEN 'fonte_bancaria_mancante'::text THEN 'Estratto bancario non ancora letto per questo giorno'::text
            ELSE NULL::text
        END AS motivo,
    nexi,
    pagobancomat,
    pos_giorni_uniti,
    case when xml_elettronico=0 and (numia+sumup+nexi+pagobancomat)>0 then (select min(x.data) from xml x where x.data>e.data and x.xml_elettronico>0) end prossima_chiusura_positiva
   FROM esiti e;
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
 max(p.ultima) accreditato_il,sum(p.commissione) commissione,sum(v.importo) filter(where p.completa is distinct from true) lordo_da_riscontrare,count(*) vendite_pos,
 count(*) filter(where p.completa) riscontrate
 from public.sumup_transazioni v left join per_transazione p on p.codice_transazione=v.codice
 where v.metodo='POS' and v.tipo='PAYMENT' and v.stato='SUCCESSFUL' group by 1
)
select data,vendite::numeric(12,2) vendite,data+1 atteso_il,accreditato,accreditato_il,commissione,
 case when riscontrate=vendite_pos then round(commissione*100/nullif(vendite,0),2) end commissione_perc,
 case when riscontrate=vendite_pos then 'accreditato' when accreditato is not null then 'parziale' else 'da_verificare' end stato,
 coalesce(lordo_da_riscontrare,0::numeric) credito_aperto,vendite_pos,riscontrate from giorni;

