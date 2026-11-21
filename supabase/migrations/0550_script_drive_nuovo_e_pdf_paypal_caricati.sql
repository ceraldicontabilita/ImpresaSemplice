-- 0550: nuovo programma Apps Script «salva file» (strumenti/drive_salva_file.gs) installato dal titolare il 21/11/2026 in ceraldicontabilita@gmail.com.
-- Il vecchio indirizzo rispondeva 403 e fermava la posta e il PDF PayPal. Cambiati con SQL, fuori da questo file perché contengono la chiave segreta:
--   impostazioni.drive_script_url (nuovo indirizzo /exec) e impostazioni.drive_script_token (chiave nuova, solo nel gestionale e nello script su Google).
-- Prova: indirizzo raggiungibile, chiave sbagliata respinta, PDF PayPal di ottobre 2026 creato su Drive; poi caricati i 14 mesi da settembre 2025 a ottobre 2026
-- (paypal_estratti_generati, funzione paypal-estratto-pdf). Il promemoria sul 403 è chiuso.
update public.promemoria_titolare set stato = 'chiuso' where argomento = 'Script Drive in errore 403: posta e PDF PayPal fermi' and stato = 'aperto';
