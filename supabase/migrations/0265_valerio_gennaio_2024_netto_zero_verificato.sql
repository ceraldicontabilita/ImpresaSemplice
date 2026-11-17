-- 0265: cedolino di Valerio di gennaio 2024: il netto zero è vero, 17/11/2026.
-- Nel passaggio di consegne era «cedolino mancante» (netto 0,00 con stampa di controllo). Verificato sul testo della stampa DEFINITIVA del
-- 25/07/2024 (non «di controllo»): busta di fine rapporto (cessato il 04/01/2024), totale competenze 15.561,09 = totale trattenute 15.561,09,
-- «netto del mese» vuoto. Tra le trattenute c'è la voce 000250 «Prestito» di 7.950,84 €: il prestito è stato recuperato in busta.
-- Quindi non c'è nessun bonifico da aspettarsi e nessun cedolino da cercare. La riga resta esclusa dal partitario (non è una busta pagata),
-- con motivo e nota aggiornati. Solo update. Nessuna parola di cancellazione.

update public.partitario_stipendi
set motivo_esclusione = 'busta di fine rapporto (cessato il 04/01/2024): competenze e trattenute uguali, netto zero; non è una busta pagata',
    nota = coalesce(nota, '') || ' [0265] verificato anche sulla stampa definitiva del 25/07/2024: totale competenze = totale trattenute = 15.561,09, netto del mese vuoto; tra le trattenute c''è il Prestito di 7.950,84 € recuperato in busta.'
where id = 57 and dipendente = 'CERALDI VALERIO' and data = date '2024-01-31' and tipo = 'cedolino' and nota not like '%[0265]%';

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-23',
  'Valerio: il prestito di 7.950,84 € trattenuto in busta a gennaio 2024',
  'Nella busta di fine rapporto di Valerio (cessato il 04/01/2024) le competenze (liquidazione, TFR) e le trattenute sono uguali: il netto è zero perché la voce «Prestito» di 7.950,84 € è stata recuperata in busta. '
  || 'Non c''è quindi nessun bonifico da cercare per gennaio 2024. Ti chiedo solo di confermare che questa somma va contata come restituzione del prestito a Valerio nel prospetto dei prestiti (e nelle domande per la commercialista).',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Valerio: il prestito di 7.950,84%');
