-- Decisione del titolare del 10/12/2026: la contabilità del personale parte da dicembre 2022 solo per
-- Ceraldi Vincenzo e Ceraldi Valerio (mensile e tredicesima); per tutti gli altri dal 01/01/2023.
-- La 0486 aveva messo nel perimetro i cedolini di dicembre 2022 di tutti: i 24 degli altri 12 dipendenti
-- tornano storici. I bonifici del 2023 che li pagavano restano come sono, nel perimetro.
update public.partitario_stipendi p
   set storico = true,
       nota = concat_ws(' · ', nullif(p.nota, ''), 'Fuori perimetro (titolare 10/12/2026): dicembre 2022 vale solo per Ceraldi Vincenzo e Valerio')
 where p.tipo = 'cedolino'
   and not p.storico
   and p.riferimento ~ '12/2022$'
   and not exists (
     select 1 from public.dipendenti d
      where d.id = p.dipendente_id
        and d.codice_fiscale = any (string_to_array((select valore from public.impostazioni where chiave = 'cedolini_da_12_2022'), ','))
   );
