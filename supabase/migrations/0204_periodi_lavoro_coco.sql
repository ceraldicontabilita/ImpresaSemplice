-- Valerio e Vincenzo: letti dai cedolini di gennaio e febbraio 2024.
-- Gennaio 2024: fine del rapporto da dipendente (04/01 per Valerio, 05/01 per Vincenzo).
-- Da febbraio 2024: cedolino Co.Co.Co. con inizio 01/01/2024. Stesso dipendente, altro tipo di rapporto.

update public.periodi_lavoro set stato = 'letta', nota = 'cedolino di gennaio 2024: fine del rapporto da dipendente il 04/01/2024 (tipo RESP.AMM. / assunzione 24/12/2015). Da febbraio 2024 il cedolino riporta Co.Co.Co. con inizio 01/01/2024: stesso dipendente, altro tipo di rapporto. Non è un errore di lettura.' where nominativo = 'CERALDI VALERIO' and assunzione = date '2015-12-24';
update public.periodi_lavoro set stato = 'letta', nota = 'cedolino di gennaio 2024: fine del rapporto da dipendente il 05/01/2024 (tipo RESP.AMM. / assunzione 24/12/2015). Da febbraio 2024 il cedolino riporta Co.Co.Co. con inizio 01/01/2024: stesso dipendente, altro tipo di rapporto. Non è un errore di lettura.' where nominativo = 'CERALDI VINCENZO' and assunzione = date '2015-12-24';
update public.periodi_lavoro set nota = 'Co.Co.Co. dal 01/01/2024 (cedolini da febbraio 2024): tipo di rapporto diverso dal dipendente.' where nominativo in ('CERALDI VALERIO','CERALDI VINCENZO') and assunzione = date '2024-01-01';
