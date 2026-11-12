-- Giro delle immagini, correzione (12/11/2026): al primo giro la ricerca su tutto il Drive ha consumato il tempo
-- e nessuna delle 43 immagini trovate è stata spostata. Ora la funzione sposta prima quelle già trovate, con un
-- tempo suo, e il giro parte anche quando ce ne sono ancora da spostare.
select cron.schedule('ordina-immagini', '*/2 * * * *', $$select public.avvia_ordina('immagini', 1)
  where exists (select 1 from public.drive_immagini where spostato_in is null and errore is null)
     or exists (select 1 from public.impostazioni where chiave = 'drive_immagini_token')
     or not exists (select 1 from public.impostazioni where chiave = 'drive_immagini_ultimo_giro' and valore::timestamptz > now() - interval '1 hour')$$);
