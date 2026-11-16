-- 0231: (1) prestiti a Valerio ottobre-novembre 2022 secondo la scheda contabile della commercialista (conto «Personale c/retribuzioni» 2022; giroconto «prestito a Valerio anno 2022» 35.000 € del 02/01/2023);
--       (2) data corretta di un pagamento (Taiano 110 €) con la data della scheda della commercialista.
update public.partitario_stipendi
   set escluso = true,
       motivo_esclusione = 'prestito a Valerio 2022 (scheda contabile della commercialista, causale «prestito»): registrato nella pagina Prestiti personali. Il totale dei prestiti 2022 (35.000 €) è il giroconto del 02/01/2023'
 where id in (2222, 2269, 2334, 2337, 2338) and tipo = 'acconto';

update public.partitario_stipendi
   set nota = coalesce(nota,'') || ' [0231] La commercialista registra anche questo bonifico (10.000 € del 27/12/2022) come «pagam. Ceraldi Valerio prestito»: il titolare lo aveva confermato come copertura di somme di novembre. Da chiarire (promemoria).'
 where id = 164 and nota not like '%[0231]%';

update public.partitario_stipendi
   set data = date '2023-04-13',
       nota = coalesce(nota,'') || ' [0231] Data corretta dal 31/05/2023 al 13/04/2023 (scheda contabile della commercialista: «pag Tajani» 110 €).'
 where id = 2343 and data = date '2023-05-31';
update public.pagamenti_riferimenti
   set data = date '2023-04-13', nota = coalesce(nota,'') || ' [0231] data dalla scheda della commercialista'
 where partitario_id = 2343;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato) values
 (date '2026-11-23', 'Valerio: bonifico di 10.000 € del 27/12/2022 è un prestito?',
  'La commercialista registra come prestiti a Valerio 2.000 (12/10/2022), 5.000 (20/10), 10.000 (18/11), 8.000 (25/11) e 10.000 (27/12/2022): totale 35.000 €. Io ho segnato prestito i primi quattro. Il bonifico del 27/12/2022 lo avevi confermato come copertura di somme di novembre. Resta così o lo segno prestito?', 'aperto'),
 (date '2026-11-23', 'Commercialista: 8/8/2023 Taiano 1.350 e Parisi 1.450',
  'La scheda della commercialista registra l''8/8/2023 «pag dip Tajano» 1.350 e «pag parisi» 1.450. Tu hai detto che i bonifici dell''8/8/2023 sono di Dias (1.350) e Moscato (1.450). Confermi la tua versione? La scheda ha i nomi sbagliati?', 'aperto');
