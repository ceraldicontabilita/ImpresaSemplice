-- Le autofatture (TD16-TD19) integrano l'IVA di un acquisto già pagato: non si pagano a nessuno.
create or replace view public.fatture_da_pagare as
 SELECT id, numero, data, denominazione AS fornitore, soggetto_id,
    round(dovuto - collegato - dichiarato - compensato - carte_personali, 2)::numeric(14,2) AS importo,
    CURRENT_DATE - data AS giorni, stato, metodo, origine_pagamento_storico
   FROM fatture_pagamento_controllo c
  WHERE (stato = ANY (ARRAY['saldo_cumulativo_documentato','storico_pagata_da_verificare','banca_da_collegare','misto_da_decidere','pagata_in_parte','senza_metodo','cassa_da_verificare']))
    AND metodo IS DISTINCT FROM 'non si paga'
    AND dovuto > (collegato + dichiarato + compensato + carte_personali)
    AND NOT EXISTS (SELECT 1 FROM public.fatture t WHERE t.id = c.id AND t.tipo_documento IN ('TD16','TD17','TD18','TD19'));
