-- 0505: promemoria «Fornitori … «misto» da decidere»: Siro, il titolare aspetta l'estratto conto (20/11/2026). Solo testo.
update public.promemoria_titolare
set dettaglio = dettaglio || E'\n\nAGGIORNAMENTO del 20/11/2026 (Siro): fatture 2/3293 del 04/11 (672,00 €) e 2/3362 del 11/11 (610,00 €): risposta del titolare «attendi estratto conto». Restano «misto da decidere» finché arriva l''estratto conto.'
where argomento like 'Fornitori: 24 fatture con pagamento «misto» da decidere%' and dettaglio not like '%AGGIORNAMENTO del 20/11/2026 (Siro)%';
