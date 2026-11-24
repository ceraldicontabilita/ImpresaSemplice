-- 0621: lavoro pianificato «drive-copie-cestina»: ogni minuto cestina fino a 100 copie doppie (la funzione si ferma dopo 40 secondi).
-- Prima prova (22/11/2026): 10 file in sola verifica, poi 40 veri (13 errori 403 perché l'account di servizio può solo leggere:
-- rimessi in coda con update), poi 13 su 13 nel cestino con lo script Apps Script del titolare; controllati su Drive.
-- Il lavoro lavora solo se ci sono copie in coda. Si ferma con cron.alter_job(..., active := false), non si cancella.
update public.drive_copie_da_cestinare set esito = null, controllato_il = null where esito like 'errore: Drive 403%';
select cron.schedule('drive-copie-cestina', '* * * * *',
  $$select public.avvia_funzione('drive-copie', '{"azione":"cestina","limite":100}'::jsonb)
    where exists (select 1 from public.drive_copie_da_cestinare where cestinato_il is null and esito is null)$$);
