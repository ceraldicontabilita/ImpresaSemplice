-- 0566: risposta del titolare (21/11/2026) al promemoria 53 «B&B: servizio al tavolo per camera»:
-- «servizio al tavolo per camera 1,5 €, altrimenti la colazione è al banco».
-- Registrato solo il dato (impostazione bb_tavolo_supplemento = 1.50 €). NON è ancora applicato a buoni, QR o credito: manca la risposta su
-- chi paga (credito dell'hotel o ospite al banco) e su quando si applica (per ogni colazione o per camera al giorno). Il promemoria resta aperto con questa domanda.
insert into public.impostazioni (chiave, valore) values ('bb_tavolo_supplemento', '1.50')
on conflict (chiave) do update set valore = excluded.valore;
update public.promemoria_titolare
set dettaglio = 'Risposta del titolare (21/11/2026): servizio al tavolo per camera = 1,50 €; senza servizio al tavolo la colazione è al banco. Registrato come impostazione bb_tavolo_supplemento = 1.50 (non ancora applicato a buoni e credito). Da chiarire: 1) chi paga i 1,50 € (credito dell''hotel, aggiunto al buono, oppure l''ospite al banco)? 2) si applica a ogni colazione o una sola volta per camera al giorno? 3) la scelta «tavolo» o «banco» la fa l''albergatore quando crea il QR, per camera?'
where argomento = 'B&B: servizio al tavolo per camera' and stato = 'aperto';
