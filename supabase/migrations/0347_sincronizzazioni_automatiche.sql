-- 0347: sincronizzazioni automatiche accese (19/11/2026, richiesta del titolare: «accendi la posta e le sincronizzazioni automatiche»).
-- Accese solo le sincronizzazioni che scrivono nel database (nessuna sposta file su Drive):
--   sumup-sync (ogni ora), paypal-sync (ogni ora) e i lettori leggi-sumup, leggi-sumup-versamenti, leggi-paypal,
--   leggi-f24 (quietanze), leggi-f24-modelli, drive-fatture-nuovi + giro-fatture (XML nuovi su Drive: fatture e corrispettivi), incassi-pos.
--   Nuovo: collega-paypal ogni 15 minuti (funzione banca_collega_paypal, 0346).
-- Restano SPENTE di proposito: ordina-* (spostano file su Drive), riconosci-documenti (arretrato da 4.000 documenti: si fa a lotti),
--   leggi-cedolini, inventario-pdf, bb-* e gli altri.
-- La posta (funzione posta-leggi) NON è accesa: l'account di servizio di Google non ha spazio per creare file su Drive
--   («Service Accounts do not have storage quota»), quindi non può mettere gli allegati in «00 DA LEGGERE». Da risolvere con il titolare.
-- La chiave temporanea di caricamento (impostazioni.chiave_caricamento) è svuotata: la funzione drive-carica non accetta più nulla.
-- Nessuna parola di cancellazione.
update public.impostazioni set valore = '' where chiave = 'chiave_caricamento';

do $$
declare j text;
begin
  foreach j in array array['sumup-sync','paypal-sync','leggi-sumup','leggi-sumup-versamenti','leggi-paypal','leggi-f24','leggi-f24-modelli','drive-fatture-nuovi','giro-fatture','incassi-pos']
  loop
    perform cron.alter_job((select jobid from cron.job where jobname = j), active := true);
  end loop;
  if not exists (select 1 from cron.job where jobname = 'collega-paypal') then
    perform cron.schedule('collega-paypal', '*/15 * * * *', 'select public.banca_collega_paypal()');
  end if;
end $$;
