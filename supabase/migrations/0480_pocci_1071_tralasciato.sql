-- 0480: Pocci, i 1.071,00 € in più del bonifico del 06/11/2026: il titolare dice «possono essere anche soldi arretrati. Tralasciamo» (20/11/2026).
-- Promemoria chiuso, nessuna scrittura sui dati. Nessun drop, nessuna cancellazione.
update public.promemoria_titolare
set stato = 'chiuso', dettaglio = dettaglio || E'\n\nCHIUSO il 20/11/2026 su indicazione del titolare: «Possono essere anche soldi arretrati. Tralasciamo». Nessuna scrittura: i 1.071,00 € restano come differenza tra pagato e cedolini 2026, senza etichetta (né TFR né stipendio).'
where argomento like 'Pocci: i 1.071,00 € in più del bonifico%' and stato = 'aperto';
