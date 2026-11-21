-- 0549: promemoria per il titolare (21/11/2026). Il programma Apps Script che salva i file su Drive a nome del titolare (impostazioni.drive_script_url)
-- risponde «403» (pagina HTML di Google) dal pomeriggio del 20/11/2026. Conseguenze: la posta non salva più gli allegati (ogni giro dà «Drive (script): 403», 378 messaggi rimasti)
-- e il PDF mensile PayPal (funzione paypal-estratto-pdf, migrazioni 0547 e 0548) si fa ma non si carica su Drive. L'account di servizio non può sostituirlo (403 «Service Accounts do not have storage quota»)
-- e l'autorizzazione OAuth non è pronta (mancano GOOGLE_OAUTH_CLIENT_ID e GOOGLE_OAUTH_CLIENT_SECRET nei segreti delle funzioni).
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select date '2026-11-21', 'Script Drive in errore 403: posta e PDF PayPal fermi',
       'Il programma Google (Apps Script) che salva su Drive risponde 403 dal 20/11. Va riaperto da script.google.com con ceraldicontabilita@gmail.com: Distribuisci › Gestisci distribuzioni › modifica › «Esegui come: Me», «Chi ha accesso: Chiunque» › Distribuisci. Se l''indirizzo (/exec) cambia, mandarlo a Claude. Poi la posta riparte da sola e Claude carica i PDF PayPal dei mesi passati.'
where not exists (select 1 from public.promemoria_titolare where argomento = 'Script Drive in errore 403: posta e PDF PayPal fermi');
