-- 0572: risposta del titolare (21/11/2026): «ok allora tienile»: il testo delle mail resta nel database del gestionale (visibile solo agli utenti ammessi).
-- Chiude il promemoria sulla posta a parole chiave.
update public.promemoria_titolare set stato = 'chiuso' where argomento = 'Posta: parole chiave da cercare, leggere e salvare' and stato = 'aperto';
