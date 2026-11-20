-- 0538: i 9 PDF «riepilogo da API con fatture» (0533) sono superati dal documento che il gestionale genera da solo (pulsante «Genera estratto conto PayPal»),
-- che ha in più i riferimenti dell'estratto ufficiale (codice conto commerciante, ID PayPal, gestore, mandato SDD), le email dei beneficiari e il controllo con l'estratto ufficiale.
-- Spostati su Drive in «99 Copie da eliminare/Estratti PayPal doppi» e segnati «Da eliminare» (non cancellati); la sezione Estratti non li mostra più.
update public.documenti set categoria = 'Da eliminare - Estratti PayPal doppi', motivo = 'superato dal documento generato dal gestionale con i riferimenti (20/11/2026)'
where nome_file like 'ESTRATTO PAYPAL - riepilogo da API con fatture - %';
update public.documenti_posizioni set percorso = '1w3oqZom-0QQYslzhS2Vw9mxAt8sZ6dyj'
where documento_id in (select id from public.documenti where nome_file like 'ESTRATTO PAYPAL - riepilogo da API con fatture - %');
