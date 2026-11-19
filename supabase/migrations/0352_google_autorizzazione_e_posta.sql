-- 0352: autorizzazione di Google Drive con l'account del titolare e posta automatica (19/11/2026).
-- Perché: l'account di servizio non ha spazio su Drive («Service Accounts do not have storage quota»), la posta non poteva salvare gli allegati.
-- Funzioni: google-autorizza (una volta sola, link con chiave una tantum) e posta-leggi versione 3 (usa il token del titolare).
-- Impostazioni: google_account_atteso = account che possiede le cartelle su Drive (se il titolare accetta con un altro account, non si salva nulla).
--   La chiave una tantum del link (google_auth_inizio) NON è in questo file: è un segreto generato a mano, svuotato dopo l'uso.
-- Cron posta-leggi ogni 30 minuti: finché manca l'autorizzazione la funzione risponde «non_configurato» e non fa nulla.
-- Nessuna parola di cancellazione.
insert into public.impostazioni (chiave, valore) values ('google_account_atteso', 'ceraldicontabilita@gmail.com')
on conflict (chiave) do update set valore = excluded.valore;

do $$
begin
  if not exists (select 1 from cron.job where jobname = 'posta-leggi') then
    perform cron.schedule('posta-leggi', '*/30 * * * *', 'select public.avvia_funzione(''posta-leggi'')');
  end if;
end $$;

-- Promemoria 64 per il titolare: i passaggi per collegare Google Drive (già inserito sul database il 19/11/2026).
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select '2026-11-20', 'Collegare Google Drive al gestionale con il tuo account (19/11/2026)', $d$Serve per far funzionare la posta: l'account di servizio di Google non può creare file su Drive, il tuo sì. Si fa una volta sola, meglio dal computer.
1) Apri console.cloud.google.com con l'account ceraldicontabilita@gmail.com e scegli il progetto dell'account di servizio (gestionale). Vai su «API e servizi › Schermata consenso OAuth»: tipo «Esterno», nome «ImpresaSemplice», la tua email come assistenza, salva. Poi tocca «Pubblica l'app» (In produzione): se resta in prova il permesso scade dopo 7 giorni.
2) «API e servizi › Libreria»: controlla che «Google Drive API» sia abilitata.
3) «Credenziali › Crea credenziali › ID client OAuth › Applicazione web», nome «ImpresaSemplice posta». In «URI di reindirizzamento autorizzati» scrivi esattamente: https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/google-autorizza  — poi Crea e copia «ID client» e «Segreto client».
4) In Supabase (progetto qswbzkfyphpzivjogthe) › Edge Functions › Secrets aggiungi GOOGLE_OAUTH_CLIENT_ID e GOOGLE_OAUTH_CLIENT_SECRET con quei due valori. Non scriverli in chat.
5) Apri il link con la chiave una tantum (data in chat), scegli l'account ceraldicontabilita@gmail.com e accetta. Se Google dice «app non verificata»: Avanzate › Vai a ImpresaSemplice (è tua). Deve comparire «Fatto».
Dopo il passo 5 la posta parte da sola ogni 30 minuti e carica i documenti in «00 DA LEGGERE». Per un nuovo link: impostare impostazioni.google_auth_inizio a un valore casuale.$d$
where not exists (select 1 from public.promemoria_titolare where argomento like 'Collegare Google Drive al gestionale%');
