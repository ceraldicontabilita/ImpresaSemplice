-- 0443: fatture da collegare alla banca, 63 → 57 (19/11/2026).
-- 1) ARVAL: l'addebito SDD del 02/11/2026 (995,81 €) è la somma esatta di due fatture del 12/10/2026 (832,25 + 163,56): collegate.
-- 2) Stato nuovo «pagata_differenza_minima»: residuo fino a 0,10 € (12.000,00 su 12.000,01, ecc.). Non nasconde nulla: è uno stato a parte.
-- 3) Vista fatture_da_collegare_dettaglio: per ogni fattura ancora aperta dice perché non c'è il movimento (non ancora scaduta, contanti in fattura, assegno, carta, bonifico non trovato...).
-- Nessun dato cancellato. Ogni collegamento si ritira con banca_scollega().

insert into public.banca_collegamenti (fonte, movimento_id, fattura_id, importo, esito, motivo)
select 'banca', 13413, f.id, coalesce(f.netto_da_pagare, f.totale), 'automatico',
       'Somma esatta: addebito SDD ARVAL del 02/11/2026 di 995,81 € = fatture FC0014687225 (832,25) + FT0014774085 (163,56) del 12/10/2026, stessa scadenza 01/11/2026 (19/11/2026)'
from public.fatture f
where f.numero in ('FC0014687225', 'FT0014774085') and f.verso = 'ricevuta'
  and exists (select 1 from public.movimenti_banca m where m.id = 13413 and m.importo = -995.81)
  and not exists (select 1 from public.banca_collegamenti c where c.fattura_id = f.id and c.annullato_il is null);

create or replace view public.fatture_pagamento_controllo with (security_invoker = true) as
 WITH m AS (
         SELECT fornitori_anagrafica.partita_iva,
            chiave_nome(fornitori_anagrafica.nome) AS nome_chiave,
            fornitori_anagrafica.metodo,
            1 AS priorita
           FROM fornitori_anagrafica
          WHERE (fornitori_anagrafica.metodo IS NOT NULL)
        UNION ALL
         SELECT fornitori_metodi_pagamento.partita_iva,
            chiave_nome(fornitori_metodi_pagamento.nome) AS chiave_nome,
            fornitori_metodi_pagamento.metodo,
            2
           FROM fornitori_metodi_pagamento
        ), f AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            s.denominazione,
            s.partita_iva,
            f.totale,
            COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
            COALESCE(( SELECT sum(b.importo) AS sum
                   FROM banca_collegamenti b
                  WHERE ((b.fattura_id = f.id) AND (b.annullato_il IS NULL))), (0)::numeric) AS collegato,
            COALESCE(( SELECT sum((- p.importo)) AS sum
                   FROM prima_nota p
                  WHERE ((p.fattura_id = f.id) AND (p.annullato_il IS NULL) AND (p.esito = 'dichiarato'::text))), (0)::numeric) AS dichiarato
           FROM (fatture f
             JOIN soggetti s ON ((s.id = f.soggetto_id)))
          WHERE ((f.verso = 'ricevuta'::text) AND (f.data >= '2026-01-01'::date) AND (NOT COALESCE(f.nota_credito, false)))
        ), x AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            f.denominazione,
            f.partita_iva,
            f.totale,
            f.dovuto,
            f.collegato,
            f.dichiarato,
            COALESCE(mp.metodo, mn.metodo) AS metodo
           FROM ((f
             LEFT JOIN LATERAL ( SELECT m.metodo
                   FROM m
                  WHERE (m.partita_iva = f.partita_iva)
                  ORDER BY m.priorita
                 LIMIT 1) mp ON (true))
             LEFT JOIN LATERAL ( SELECT m.metodo
                   FROM m
                  WHERE ((m.partita_iva IS NULL) AND (m.nome_chiave = chiave_nome(f.denominazione)))
                  ORDER BY m.priorita
                 LIMIT 1) mn ON (true))
        )
 SELECT id,
    numero,
    data,
    soggetto_id,
    denominazione,
    partita_iva,
    totale,
    dovuto,
    collegato,
    metodo,
        CASE
            WHEN (collegato >= (dovuto - 0.005)) THEN 'pagata_in_banca'::text
            WHEN (((collegato + dichiarato) >= (dovuto - 0.005)) AND (dichiarato > (0)::numeric)) THEN 'pagata_dichiarata'::text
            WHEN ((collegato + dichiarato) >= (dovuto - 0.105)) AND ((collegato + dichiarato) > (0)::numeric) THEN 'pagata_differenza_minima'::text
            WHEN ((collegato + dichiarato) > (0)::numeric) THEN 'pagata_in_parte'::text
            WHEN (metodo = 'non si paga'::text) THEN 'non_da_pagare'::text
            WHEN (metodo = 'cassa'::text) THEN 'cassa_dichiarata'::text
            WHEN (metodo IS NULL) THEN 'senza_metodo'::text
            WHEN (metodo = 'misto'::text) THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato
   FROM x;

create or replace view public.fatture_da_collegare_dettaglio with (security_invoker = true) as
with u as (select max(data_contabile) as ultimo from public.movimenti_banca),
d as (
  select c.id as fattura_id, c.numero, c.data, c.soggetto_id, c.denominazione, c.stato, c.metodo, c.dovuto, c.collegato, c.dichiarato,
         round(c.dovuto - c.collegato - c.dichiarato, 2) as resta,
         sc.scadenza, sc.modalita
  from public.fatture_pagamento_controllo c
  left join lateral (select min(x.scadenza) as scadenza, string_agg(distinct x.modalita, ', ') as modalita
                       from public.fatture_scadenze x where x.fattura_id = c.id) sc on true
  where c.stato in ('banca_da_collegare', 'misto_da_decidere', 'pagata_in_parte', 'senza_metodo')
)
select d.fattura_id, d.numero, d.data, d.soggetto_id, d.denominazione, d.stato, d.metodo, d.dovuto, d.collegato, d.dichiarato, d.resta,
       d.scadenza, d.modalita,
       case d.modalita when 'MP01' then 'contanti' when 'MP02' then 'assegno' when 'MP05' then 'bonifico' when 'MP08' then 'carta di pagamento'
            when 'MP12' then 'Ri.Ba.' when 'MP18' then 'bollettino bancario' when 'MP19' then 'addebito SEPA' when 'MP20' then 'addebito SEPA' else d.modalita end as modalita_nome,
       u.ultimo as ultimo_movimento_banca,
       case
         when d.stato = 'pagata_in_parte' then 'parziale'
         when d.scadenza > u.ultimo or (d.scadenza is null and d.data >= u.ultimo) then 'non_ancora_scaduta'
         when d.modalita = 'MP01' then 'contanti_in_fattura'
         when d.modalita = 'MP02' then 'assegno_non_trovato'
         when d.modalita = 'MP08' then 'carta'
         when d.modalita = 'MP05' then 'bonifico_non_trovato'
         when d.modalita in ('MP12', 'MP18', 'MP19', 'MP20') then 'addebito_non_trovato'
         else 'senza_modalita'
       end as classe,
       case
         when d.stato = 'pagata_in_parte' then 'Pagata solo in parte: restano ' || replace(d.resta::text, '.', ',') || ' €. Può mancare un pagamento, o esserci un reso, uno sconto o una nota di credito.'
         when d.scadenza > u.ultimo or (d.scadenza is null and d.data >= u.ultimo) then 'Non ancora scaduta (l''ultimo movimento in banca è del ' || to_char(u.ultimo, 'DD/MM/YYYY') || '): nessun problema per ora.'
         when d.modalita = 'MP01' then 'La fattura indica contanti. Se è stata pagata in cassa va dichiarata in Prima nota; il fornitore è «misto» o «banca» nelle regole.'
         when d.modalita = 'MP02' then 'La fattura indica assegno: nel registro non c''è un assegno di questo importo.'
         when d.modalita = 'MP08' then 'La fattura indica carta di pagamento: guarda gli estratti della carta, non il conto.'
         when d.modalita = 'MP05' then 'La fattura indica bonifico: in banca non c''è un bonifico con questo importo né una somma di fatture dello stesso fornitore.'
         when d.modalita in ('MP12', 'MP18', 'MP19', 'MP20') then 'La fattura indica addebito in conto: in banca non c''è l''addebito con questo importo.'
         else 'La fattura non dice come si paga e in banca non c''è un movimento con questo importo.'
       end as perche
from d cross join u;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Fatture da collegare alla banca: 57 aperte, 6 chiuse oggi (19/11/2026)',
$t$Ho riguardato le 63 fatture 2026 senza collegamento in banca. Chiuse oggi 6:
- ARVAL: l'addebito del 02/11/2026 (995,81 €) è la somma esatta di due fatture del 12/10 (832,25 + 163,56). Collegate tutte e due.
- 4 fatture pagate con una differenza di pochi centesimi (Di Massa 0,01 €, Graziuso 0,01 €, Fiorentino 0,06 €, Ricambi Manzo 0,01 €): ora hanno lo stato «pagata, differenza minima».
Restano 57. Per ognuna la pagina «Collegare» dice il perché (estratto conto arriva all'11/11/2026):
- non ancora scadute: Carpino ×2 (15/12), Camel (30/11), Fastweb, Leasys 156,60 (30/11), Timas e altre di novembre;
- contanti indicati in fattura (Kimbo, Siro, Sud Ingrosso, Top Spina, Rondinella, Cilatte, ME.PA, Big Food): fornitori «misto», vanno decisi;
- bonifico scaduto senza movimento: Vandemoortele (9 fatture, nessun movimento 2026 con quel nome), Scaramuzza, Saima, Ciervo FPR 8/26 (2.369 €: il bonifico di quell'importo è già collegato a FPR 11/26), Marotta FPR 41/26, Divise & Divise 901/B, Venchi (assegno), Monals (pagati 2.900 su 5.800), Gelinova (2.000 su 2.864,32), ecc.;
- carta di pagamento (Cromo, Mantovani, Pratiche.it): da cercare negli estratti della carta;
- pagate in parte con differenze piccole (Europa 23: 4,92 e 23,94 €; Siro 14,09; Big Food 16,88; Scaramuzza 122,12 e 25,38; Vandemoortele 58,71; Leroy Merlin 42,75; Rondinella 58,00).
Domande: (1) i fornitori «misto» pagati in contanti: confermi la cassa? (2) Vandemoortele, Scaramuzza, Saima, Ciervo FPR 8/26, Marotta, Divise & Divise, Monals, Gelinova: come sono stati pagati? Non ho collegato nulla a caso.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Fatture da collegare alla banca: 57 aperte%');
