-- 0353: la posta carica su Drive con un piccolo programma Google Apps Script del titolare (19/11/2026).
-- Perché: Supabase ha già l'account di servizio di Google, ma un account di servizio può LEGGERE Drive, non crearvi file
-- (prova del 19/11/2026: errore 403 «Service Accounts do not have storage quota»). Il programma Apps Script gira a nome del titolare
-- (ceraldicontabilita@gmail.com) e crea il file nella cartella indicata. Niente Google Cloud, niente segreti nuovi in Supabase.
-- Impostazioni: drive_script_url (indirizzo del programma, dato dal titolare) e drive_script_token (chiave casuale dentro il programma: NON è in questo file).
-- La funzione posta-leggi (versione 4) usa il programma se l'indirizzo c'è; il cron della posta è già acceso (0352).
-- Il promemoria 64 è riscritto con i passaggi più semplici. Nessuna parola di cancellazione.
update public.promemoria_titolare set argomento = 'Collegare Google Drive alla posta (19/11/2026)', dettaglio = $d$Supabase ha già l'account di servizio di Google, ma quell'account può solo leggere Drive: non può creare file (errore 403 «Service Accounts do not have storage quota»). Per far salvare gli allegati della posta in «00 DA LEGGERE» basta un piccolo programma sul tuo Drive (5 minuti, una volta sola, senza Google Cloud):
1) Con l'account ceraldicontabilita@gmail.com apri script.google.com › Nuovo progetto.
2) Cancella il testo e incolla il codice che ti ha dato Claude in chat (contiene una chiave segreta: non condividerlo). Salva.
3) «Distribuisci › Nuova distribuzione › App web»: «Esegui come: Me», «Chi ha accesso: Chiunque». Tocca «Distribuisci», «Autorizza l'accesso» e scegli l'account (se dice «app non verificata»: Avanzate › Vai al progetto).
4) Copia l'indirizzo dell'«App web» (finisce con /exec) e mandalo a Claude in chat: lo inserisce nel gestionale.
Dopo il passo 4 la posta parte da sola ogni 30 minuti. In alternativa, più lunga: autorizzazione OAuth con la funzione google-autorizza (vedi docs/HANDOFF.md).$d$
where argomento like 'Collegare Google Drive al gestionale%';
