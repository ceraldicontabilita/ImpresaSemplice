-- 0545: secondo addebito InfoCert 32,94 € (PayPal 23/07/2026, 49F35089RG087763M, addebito SDD banca 27/07/2026, mov. 4417) pagato per la socia Ceraldi Antonietta.
-- Il titolare (21/11/2026) conferma: prestito personale (anticipo della società, da restituire dalla socia).
insert into public.movimenti_soci (socio, categoria, data, causale, importo, movimento_id, fonte, nota)
select 'CERALDI ANTONIETTA', 'prestito_personale', date '2026-07-27', 'InfoCert (Legalmail) pagato con PayPal il 23/07/2026 per la socia', 32.94, 4417, 'titolare 21/11/2026',
       'Anticipo della società per un servizio InfoCert intestato alla socia. Da restituire. La fattura InfoCert intestata a lei va richiesta a InfoCert.'
where not exists (select 1 from public.movimenti_soci where movimento_id = 4417 and categoria = 'prestito_personale');

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select date '2026-11-28', 'InfoCert 32,94 € per la socia Antonietta',
       'Registrato come prestito personale (movimenti_soci, mov. banca 4417). Da fare: chiedere a InfoCert la fattura intestata alla socia e farsi restituire i 32,94 €.'
where not exists (select 1 from public.promemoria_titolare where argomento = 'InfoCert 32,94 € per la socia Antonietta');
