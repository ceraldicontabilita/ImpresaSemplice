-- Canone Leasys HB411GV n. 0000202610239916 del 09/02/2026 (titolare, 10/12/2026).
-- L'11/11 l'XML fu scartato come «stessa fattura già presente», ma nel registro la fattura non c'è.
-- Il documento torna da rileggere e il giro delle fatture lo rilegge dall'originale su Drive.
-- Esito: il giro ha avuto Drive 404 (cartella non visibile al servizio); la riga di drive_file è stata
-- riportata allo stato precedente e l'XML, scaricato da Drive con SHA-256 uguale all'originale in Storage
-- (27befa91…2906), è stato riletto con public.carica_fattura_xml: esito «letto», 1 fattura, 2 righe.
update public.documenti
   set esito_lettura = 'errore',
       motivo = 'da rileggere: scartato l''11/11 come doppione, ma la fattura non è nel registro (10/12/2026)'
 where id = '2e4940c8-0636-4610-b6a1-76c80d8b660f' and esito_lettura = 'scartato'
   and not exists (select 1 from public.fatture where numero = '0000202610239916' and data = date '2026-02-09');

update public.drive_file
   set stato = 'da_leggere', esito = null, motivo = null, tentativi = 0
 where drive_id = '115d8rIdI9AxurVMTnhw-NCp-9ne8PSn6' and esito = 'scartato';
