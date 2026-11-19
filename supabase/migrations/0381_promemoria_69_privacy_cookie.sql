-- 0381: promemoria 69 per il titolare, «Privacy e Cookie della carta» (19/11/2026).
-- Già inserito sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select '2026-11-26', 'Privacy e Cookie della carta digitale: completa i recapiti e fai controllare i testi (19/11/2026)', $d$Ho scritto le pagine pubbliche «Privacy» (/privacy.html) e «Cookie» (/cookie.html), collegate in fondo alla carta. Dicono solo quello che la carta fa davvero: non raccoglie dati personali, non usa cookie, salva sul telefono solo la scelta griglia/elenco, usa solo il nostro sito e il nostro archivio Supabase. Titolare scritto: Ceraldi Group S.r.l., P. IVA 04523831214 (dal gestionale).
Mancano i recapiti del titolare (indirizzo e email o PEC per le richieste sui dati): non li ho inventati, la pagina dice di rivolgersi al personale del locale. Cosa serve: 1) dimmi indirizzo e email/PEC da scrivere; 2) fai dare un'occhiata ai due testi dal consulente prima di considerarli definitivi.
Se in futuro la carta raccoglie dati (ordini dei clienti dal telefono, statistiche), i due testi vanno rifatti.$d$
where not exists (select 1 from public.promemoria_titolare where argomento like 'Privacy e Cookie della carta digitale%');
