-- 0470: 58 documenti del 19/11/2026 rimasti senza categoria («Non riconosciuto» o «XML non letto» nel censimento), classificati dal CONTENUTO (20/11/2026).
-- Letto il testo di ognuno; nessun titolo usato. Restano 2 da guardare a mano (un fac-simile Agenzia delle Entrate con testo rovinato e un PDF senza testo).
-- Si può rieseguire senza duplicati. Nessun drop, nessuna cancellazione.
with c as (
select d.id, t.testo,
  case
    when t.testo ilike 'LIBRO UNICO DEL LAVORO%' and t.testo ~ '04523831214'
      then 'Personale - prospetti paghe|Libro unico del lavoro della società (partita IVA 04523831214): foglio paga con presenze del mese di un dipendente'
    when t.testo ilike 'AZIENDA%CERALDI GROUP S.R.L.%GIORNO%GIUSTIFICATIVI%TIMBRATURE%'
      then 'Personale - presenze|foglio presenze con le timbrature del mese di un dipendente della società (marzo 2023)'
    when t.testo like '%notifica.acc.campania@pec.agenziariscossione.gov.it%' and t.testo ~ 'CRLNNT75M55F352C'
      then 'File personali - altri intestatari|PEC dell''Agenzia delle Entrate-Riscossione: notifica di una cartella di pagamento intestata a una persona (codice fiscale di Antonietta Ceraldi), non alla società'
    when t.testo like '%notifica.acc.campania@pec.agenziariscossione.gov.it%' and t.testo ~ '(Notifica cartella di pagamento|Invio CPI)' and t.testo ~ '04523831214'
      then 'Riscossione e cartelle|PEC dell''Agenzia delle Entrate-Riscossione: notifica di cartella di pagamento (o invio CPI) alla società'
    when t.testo like '%INPSComunica@postacert.inps.gov.it%'
      then 'INPS - comunicazioni|PEC di INPS Comunica del 29/06/2014: note di rettifica, sede INPS 5100, matricola 5124776507'
    when t.testo like '%f.ferrantini@consulentidellavoropec.it%'
      then 'PEC e comunicazioni|ricevuta PEC del 17/06/2014 dello studio consulenti del lavoro (oggetto «PAGA VESPA»), senza altro contenuto'
  end g
from public.documenti d join public.documenti_testo t on t.documento_id = d.id
where d.esito_lettura = 'conservato' and d.categoria is null and d.tipo = 'da_classificare'
), ins as (
insert into public.categorie_correzioni (documento_id, da, a, motivo)
select c.id, 'senza categoria', split_part(c.g, '|', 1), split_part(c.g, '|', 2) || ' (classificato dal contenuto, 20/11/2026)'
from c
where c.g is not null
  and not exists (select 1 from public.categorie_correzioni x where x.documento_id = c.id and x.a = split_part(c.g, '|', 1) and x.motivo like '%classificato dal contenuto, 20/11/2026%')
returning documento_id
)
update public.documenti d set categoria = split_part(c.g, '|', 1)
from c
where d.id = c.id and c.g is not null and d.categoria is null;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Due PDF da guardare a mano (20/11/2026)',
$t$Su 60 documenti nuovi senza categoria, 58 li ho classificati leggendo il testo (44 fogli del Libro unico del lavoro, 1 foglio presenze, 10 PEC di cartelle della società, 1 PEC di cartella intestata ad Antonietta come persona, 1 PEC INPS, 1 ricevuta PEC dei consulenti del lavoro).
Restano 2 file che non riesco a leggere: 1) un PDF che dice «FAC-SIMILE» dell'Agenzia delle Entrate con il testo rovinato; 2) un PDF senza nessun testo (solo immagine). Vanno guardati a mano e messi in «00 DA LEGGERE» se non si capiscono.
La PEC della cartella di Antonietta (codice fiscale della persona) è in «File personali - altri intestatari», come ha deciso il titolare per i suoi solleciti.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Due PDF da guardare a mano (20/11/2026)%');
