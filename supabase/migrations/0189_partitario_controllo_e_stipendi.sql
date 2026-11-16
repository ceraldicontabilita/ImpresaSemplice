-- 1) Cedolino di gennaio 2024 di Valerio: il documento è una "Elaborazione di controllo" (competenze = trattenute, netto 0), non una busta pagata. Escluso.
-- 2) Bonifici da verificare: il titolare conferma che sono stipendi di Valerio e Vincenzo. Restano acconti sul dovuto, con nota aggiornata.
-- Nessuna riga cancellata.

update public.partitario_stipendi
set escluso = true,
    motivo_esclusione = 'elaborazione di controllo, netto zero: non e una busta pagata'
where cedolino_id = 'bd8e3955-1901-473e-bbd5-40062a257522';

update public.partitario_stipendi
set nota = 'stipendio (confermato dal titolare)'
where tipo = 'acconto' and not escluso
  and (nota like '%verificare%' or nota like '%alto%');
