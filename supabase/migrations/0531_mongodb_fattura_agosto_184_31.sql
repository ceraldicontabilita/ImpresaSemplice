-- 0531: fattura estera MongoDB n. 6a6d5e3b0f53ede4ad15ee33 (periodo 01/08–01/09/2026): letta con totale 0,00 per errore.
-- Nel PDF (email MongoDB del 20/08/2026) «Amount Due $0.00» e «Total Usage $0.00» sono a zero perché il progetto era stato cancellato,
-- ma la riga dei pagamenti dice: PAID 20/08/2026, subtotale 184,31 $, IVA 0,00, totale 184,31 $. Fornitore irlandese IE9793087U: inversione contabile.
-- Il pagamento è il PayPal 43D72600H0393712T del 20/08/2026 (−184,31 USD), finanziato con 165,96 € dal conto BPM (movimento banca 4580).
update public.fatture_estere
set totale = 184.31, inversione_contabile = true, paypal_id = '43D72600H0393712T',
    fonte_ricezione = 'data della mail', data_ricezione = date '2026-08-20'
where documento_id = 'd4034bc6-3000-49fd-bacb-c414bba7331d' and totale = 0 and paypal_id is null;
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
select public.aggancia_fatture_estere();
