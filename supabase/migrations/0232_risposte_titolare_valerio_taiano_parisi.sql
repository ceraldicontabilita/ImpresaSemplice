-- 0232: risposte del titolare del 16/11/2026.
-- (1) Il bonifico di 10.000 € a Valerio del 27/12/2022 è un prestito.
-- (2) I bonifici dell'8/8/2023 con importi 1.350 e 1.450 sono di Taiano (1.350) e Parisi (1.450), come scrive la commercialista (sostituisce l'assegnazione a Dias e Moscato della migrazione 0219).
update public.partitario_stipendi
   set motivo_esclusione = 'prestito a Valerio 2022 (confermato dal titolare il 16/11/2026 e scheda della commercialista): registrato nella pagina Prestiti personali',
       nota = coalesce(nota,'') || ' [0232] il titolare conferma: è un prestito'
 where id = 164 and escluso;

select public.applica_riassegnazione(1756, 'TAIANO LUIGI', 'il titolare conferma la scheda della commercialista: 8/8/2023 Taiano 1.350 (prima era assegnato a Dias)');
select public.applica_riassegnazione(1757, 'PARISI ANTONIO', 'il titolare conferma la scheda della commercialista: 8/8/2023 Parisi 1.450 (prima era assegnato a Moscato)');

update public.promemoria_titolare set stato = 'chiuso'
 where argomento like 'Valerio: bonifico di 10.000%' or argomento like 'Commercialista: 8/8/2023 Taiano%' or argomento like 'Excel agosto 2023: Parisi 1.450%';
