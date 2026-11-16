-- Guarino Giuliano, secondo periodo: scadenza 12/12/2025 sul cedolino di novembre 2025; dal dicembre 2025 nessuna scadenza.
-- Cedolino di gennaio 2026: data di cessazione vuota (verificato sull'immagine). Indeterminato dal 13/12/2025.
update public.periodi_lavoro set stato = 'letta', nota = 'determinato con scadenza 12/12/2025 (cedolino di novembre 2025). Dal cedolino di dicembre 2025 non c''è più scadenza e a gennaio 2026 la data di cessazione è vuota: indeterminato dal 13/12/2025.' where nominativo = 'GUARINO GIULIANO' and assunzione = date '2024-12-13';
