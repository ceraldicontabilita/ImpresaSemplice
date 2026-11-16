-- Motivo di esclusione aggiornato: i due bonifici da 4.579,71 € del 23/12/2022 (Valerio) e del 28/12/2022 (Vincenzo) sono distribuzioni di utili, confermato dal titolare.
-- Restano esclusi (nessuna riga cancellata).

update public.partitario_stipendi
set motivo_esclusione = 'distribuzione utili (confermato dal titolare)'
where movimento_id in (8004, 8018);

-- Bonifico del 27/12/2022 (8014, 10.000 €): escluso, copre novembre 2022 (confermato dal titolare).
update public.partitario_stipendi
set motivo_esclusione = 'bonifico di dicembre 2022: copre somme di novembre 2022 (confermato dal titolare)'
where movimento_id = 8014;
