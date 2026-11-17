-- 0248: controllo delle quattro categorie grandi («Dichiarazioni fiscali», «PEC e comunicazioni», «Verbali e sanzioni», «Riscossione e cartelle»), 17/11/2026.
-- Metodo: raggruppate per intestazione e per contenuto; letti i gruppi isolati. Decisioni dal testo, mai dal nome del file.
-- Esito: le categorie sono in gran parte giuste (dichiarazioni dell'Agenzia, ricevute PEC, verbali del Comune, schede e cartelle della riscossione).
-- Cambiata la categoria solo ai documenti che stanno meglio altrove (187 su 1.548):
--  - atti legali (memorie, ricorsi, sentenze, studi legali, Giudice di Pace, Commissione tributaria): nuova categoria «Atti legali e contenzioso»;
--  - verbali, istanze TARI, parcelle del commercialista, infiltrazioni dello stabile, utenze, INPS, Camera di Commercio: categorie già esistenti;
--  - regola del titolare: documento senza la partita IVA 04523831214, con il codice fiscale di una persona e senza il nome della società
--    -> «File personali» (102 in «Riscossione e cartelle», 2 in «Verbali e sanzioni»; ricorso del 2014 di Michele Ceraldi dalla PEC).
-- Solo il database: nessun file su Drive viene spostato qui. La nuova categoria non ha una cartella: se verrà spostata finisce in «90 Da classificare/PDF».
-- Solo update e insert ... where not exists. Nessuna parola di cancellazione.

with c as (
  select d.id, d.categoria da, regexp_replace(left(t.testo, 2500), '\s+', ' ', 'g') x, t.testo ft
  from public.documenti d
  join public.documenti_testo t on t.documento_id = d.id
  where d.categoria in ('Dichiarazioni fiscali', 'PEC e comunicazioni', 'Verbali e sanzioni', 'Riscossione e cartelle')
), m as (
  select id, da,
    case
      when da = 'PEC e comunicazioni' and id::text ~ '^(0f65d189|5cad60a5|bd733aa4|ccafa6a3|9de23449|927253ed|69778f2c)'
        then 'Verbali e sanzioni|verbale o contestazione del Comune di Napoli arrivato o inviato per PEC'
      when da = 'PEC e comunicazioni' and id::text ~ '^(17f6b383|24552e34|4dde3d7c|e9cea0d2)'
        then 'TARI|istanza di riesame in autotutela della TARI (modello del Comune)'
      when da = 'PEC e comunicazioni' and id::text ~ '^(0aa52c93|550cfff0|743b9f0e|a40dc775)'
        then 'Fatture - copie di cortesia senza XML|parcella del commercialista (copia di cortesia senza XML), non è una PEC'
      when da = 'PEC e comunicazioni' and id::text ~ '^(0806560c|10df75c5|1479ac3c|5bdd4993|7d5d6c9b|a38cb2ee|c31a67a1|eb6da233|b2ee1d58)'
        then 'Edilizia e lavori|infiltrazioni e messa in sicurezza dello stabile (ex albergo) o fine lavori CIL'
      when da = 'PEC e comunicazioni' and id::text ~ '^(4e24a45a|b2aa3d71|b357bbbe|cb722d3b)'
        then 'Utenze|condizioni economiche luce o cessazione di una utenza'
      when da = 'PEC e comunicazioni' and id::text ~ '^99aa63fb'
        then 'Tributi locali - COSAP|chiarimenti su addebiti di concessioni'
      when da = 'PEC e comunicazioni' and id::text ~ '^dc678c2f'
        then 'Tributi locali - IMU|richiesta di esenzione IMU'
      when da = 'PEC e comunicazioni' and id::text ~ '^1dc205bc'
        then 'Camera di Commercio|avviso di ricevimento telematico di una pratica della Camera di Commercio'
      when da = 'PEC e comunicazioni' and id::text ~ '^(9e3a9c86|af35e79b|b43f7a50)'
        then 'INPS - comunicazioni|comunicazione della sede INPS (rettifica o conguagli CIG)'
      when da = 'PEC e comunicazioni' and id::text ~ '^9ef4cf40'
        then 'Autorizzazioni e permessi|avviso di ispezione degli impianti di climatizzazione'
      when da = 'PEC e comunicazioni' and id::text ~ '^59f41f47'
        then 'Da verificare|testo di legge (decreto legislativo), non è una comunicazione'
      when da = 'PEC e comunicazioni' and id::text ~ '^(a001f97e|819a383d)'
        then 'Atti legali e contenzioso|scambio con il consulente tecnico d''ufficio nella causa del Tribunale di Napoli'
      when da = 'PEC e comunicazioni' and id::text ~ '^18c88310'
        then 'File personali - Michele Ceraldi|ricorso per accertamento tecnico preventivo di Michele Ceraldi contro il Ministero dell''Interno, senza partita IVA della società'
      when da = 'Dichiarazioni fiscali' and id::text ~ '^(2e225976|66b2de62)'
        then 'Atti legali e contenzioso|memoria dell''avvocato o consulenza tecnica del commercialista nella causa del Tribunale di Napoli, non è una dichiarazione'
      when da = 'Verbali e sanzioni'
           and left(x, 350) ~* '^(.{0,60})(tribunale di napoli|ufficio del giudice di pace|commissione tributaria|studio legale|a ?v ?v\. |avv\. |sentenza n|ricorso per accertamento|pratica:[0-9]+ tribunale|n\. ?[0-9]+/[0-9]+ r\.g\.a\.c|memoria ex|patrocinio in cassazione)'
           and left(x, 200) !~* 'servizio (gestione )?sanzioni|dipartimento sicurezza|avviso di pagamento violazione|polizia municipale'
        then 'Atti legali e contenzioso|atto di causa: memoria, ricorso, sentenza, ricerca al Giudice di Pace o alla Commissione tributaria, studio legale'
      when da = 'Riscossione e cartelle' and x ~* 'bilancio abbreviato d.esercizio'
        then 'Camera di Commercio|bilancio abbreviato di esercizio depositato, non è una cartella'
      when da in ('Riscossione e cartelle', 'Verbali e sanzioni')
           and ft !~ '04523831214' and ft ~ '[A-Z]{6}[0-9]{2}[A-Z][0-9]{2}[A-Z][0-9]{3}[A-Z]' and ft !~* 'ceraldi group'
        then 'File personali - altri intestatari|senza la partita IVA della società, con il codice fiscale di una persona e senza il nome della società (regola del titolare)'
    end g
  from c
), ins as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select m.id, m.da, split_part(m.g, '|', 1), split_part(m.g, '|', 2) || ' (controllo categorie grandi, 17/11/2026)'
  from m
  where m.g is not null
    and not exists (select 1 from public.categorie_correzioni x
                    where x.documento_id = m.id and x.a = split_part(m.g, '|', 1) and x.motivo like '%controllo categorie grandi, 17/11/2026%')
  returning documento_id
)
update public.documenti d
set categoria = split_part(m.g, '|', 1)
from m
where d.id = m.id and m.g is not null and d.categoria = m.da;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-23',
  'Categorie grandi: 104 file personali, verbali di Antonietta e nuova categoria legale',
  'Ho ricontrollato le categorie grandi (dichiarazioni, PEC, verbali, riscossione). Quasi tutto era giusto; ho cambiato la categoria di 187 documenti, ma NON ho spostato nessun file su Drive. '
  || 'Da decidere: '
  || '1) 104 documenti (102 cartelle e schede della riscossione, 2 verbali) sono senza la partita IVA della società, senza il nome della società e con il codice fiscale di una persona (soprattutto Vincenzo, poi Valerio, Pane Giuseppina e un''altra persona): per la tua regola sono «File personali». Li sposto in «95 File personali»? '
  || '2) Circa 26 verbali sono intestati ad Antonietta (indirizzo della società, senza codice fiscale): sono dell''azienda o personali? Per ora restano in «Verbali e sanzioni». '
  || '3) 35 atti di causa (memorie, ricorsi, sentenze, studi legali, Giudice di Pace, Commissione tributaria) sono nella nuova categoria «Atti legali e contenzioso». Non ha una cartella: se li sposto vanno in «90 Da classificare/PDF». Vuoi una cartella apposita in «07 Società»? '
  || '4) 13 documenti della riscossione non hanno né partita IVA né codice fiscale: da leggere uno a uno.',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Categorie grandi: 104 file personali%');
