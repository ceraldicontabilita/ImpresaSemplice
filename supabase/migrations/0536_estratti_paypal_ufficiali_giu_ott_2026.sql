-- 0536: i 5 estratti conto PayPal UFFICIALI di giugno–ottobre 2026 caricati dal titolare il 20/11/2026 (file «84B9EHMDDE6B4-MSR-…»), letti con carica_paypal_estratto.
-- Il confronto con i dati delle API: tutti i 54 movimenti coincidono (stessi id e importi); in più due «Trasferimento avviato dall'utente» di agosto
-- (05/08 −7,80 € e 11/08 −15,30 €: prelievo dei rimborsi Barbetta) che le API non avevano dato.
-- Il controllo «doppio» ora considera solo gli estratti ufficiali (con i saldi), non i riepiloghi fatti dal gestionale.
create or replace function public.carica_paypal_estratto(p_documento uuid)
 returns text
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare a jsonb; t text; somma numeric; n int; x jsonb; y jsonb; i int; fin text;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_paypal(t);
  n := jsonb_array_length(a->'righe');
  select sum((r->>'netto')::numeric) into somma from jsonb_array_elements(a->'righe') r where r->>'valuta' = 'EUR';
  if n = 0 or a->>'saldo_iniziale' is null or a->>'saldo_finale' is null
     or coalesce(somma, 0) <> (a->>'saldo_finale')::numeric - (a->>'saldo_iniziale')::numeric
     or n <> (select count(*) from regexp_matches(t, '\mID: [0-9A-Z]{17}', 'g')) then
    update public.documenti set categoria = 'PayPal - estratti', motivo = 'estratto PayPal non quadra: movimenti '
      || coalesce(somma::text, 'nessuno') || ' contro saldo ' || coalesce((a->>'saldo_finale')::numeric - (a->>'saldo_iniziale')::numeric, 0)::text
    where id = p_documento;
    return 'non quadra';
  end if;
  -- doppio solo se lo stesso periodo è già letto da un altro ESTRATTO UFFICIALE (con i saldi); i riepiloghi fatti dal gestionale (senza saldi) non contano
  if exists (select 1 from public.paypal_estratti e where e.dal = (a->>'dal')::date and e.al = (a->>'al')::date and e.documento_id <> p_documento and e.saldo_iniziale is not null) then
    update public.documenti set categoria = 'Da eliminare - Estratti PayPal doppi', motivo = 'estratto PayPal dello stesso periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  for i in 0 .. n - 1 loop
    x := a->'righe'->i; y := a->'righe'->(i + 1);
    fin := null;
    -- il finanziamento è la riga subito dopo: stesso giorno, stessa valuta, importo opposto
    if (x->>'netto')::numeric < 0 and y is not null and y->>'data' = x->>'data' and y->>'valuta' = x->>'valuta'
       and (y->>'netto')::numeric = -(x->>'netto')::numeric then
      fin := case y->>'tipo' when 'Versamento generico con carta' then 'carta' when 'Bonifico bancario sul conto PayPal' then 'conto'
        when 'Conversione di valuta generica' then 'conversione' when 'Accredito di trasferimento' then 'conto' else null end;
    end if;
    insert into public.paypal_movimenti (transaction_id, data, tipo, controparte, email, valuta, lordo, tariffa, netto, fonte, documento_id, finanziamento, finanziamento_id)
    values (x->>'id', (x->>'data')::date, x->>'tipo', x->>'controparte', x->>'email', x->>'valuta', (x->>'lordo')::numeric,
      (x->>'tariffa')::numeric, (x->>'netto')::numeric, 'estratto', p_documento, fin, case when fin is not null then y->>'id' end)
    on conflict (transaction_id) do update set
      finanziamento = coalesce(public.paypal_movimenti.finanziamento, excluded.finanziamento),
      finanziamento_id = coalesce(public.paypal_movimenti.finanziamento_id, excluded.finanziamento_id),
      controparte = coalesce(public.paypal_movimenti.controparte, excluded.controparte),
      email = coalesce(public.paypal_movimenti.email, excluded.email),
      documento_id = coalesce(public.paypal_movimenti.documento_id, excluded.documento_id);
  end loop;
  insert into public.paypal_estratti (documento_id, dal, al, saldo_iniziale, saldo_finale, movimenti)
  values (p_documento, (a->>'dal')::date, (a->>'al')::date, (a->>'saldo_iniziale')::numeric, (a->>'saldo_finale')::numeric, n)
  on conflict (documento_id) do nothing;
  update public.documenti set categoria = 'PayPal - estratti', anno_riferimento = extract(year from (a->>'al')::date)::int,
    motivo = 'estratto PayPal letto: ' || n || ' movimenti' where id = p_documento;
  return 'letto';
end $function$;

with n(sha, nome, dim, testo) as (values
  ('aaa1ba8e59d9400ea2c83b6e8b40e4cfc2c4afceacaac113f53ba13135635c16', 'ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-06 - dal 01-06-2026 al 30-06-2026.pdf', 95590, $q$Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/06/26 - 30/06/26
Estratto conto bancario per giugno 2026
ceraldi group srl
piazza Carità 14
80134 Napoli
Riepilogo saldo (01/06/26 - 30/06/26)
Inizio disponibilità Fine disponibilità Inizio blocco Fine blocco
EUR 0,00 0,00 0,00 0,00
USD 0,00 0,00 0,00 0,00
Pagina 1
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/06/26 - 30/06/26
Riepilogo attività (01/06/26 - 30/06/26)
EUR USD
Saldo disponibile iniziale 0,00 0,00
Pagamenti ricevuti 0,00 0,00
Pagamenti inviati -1.284,57 -181,12
Trasferimenti e addebiti 0,00 0,00
Depositi e accrediti 1.447,13 0,00
Tariffe 0,00 0,00
Trasferimenti -162,56 181,12
Saldo disponibile finale 0,00 0,00
Pagina 2
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/06/26 - 30/06/26
Pagamenti inviati
Descrizione EUR USD
Express Checkout -55,07 0,00
Pagamento utenza -1.229,50 -181,12
Totale -1.284,57 -181,12
Depositi e accrediti
Descrizione EUR USD
Accredito carta di credito generico 1.165,89 0,00
Accredito di trasferimento 281,24 0,00
Totale 1.447,13 0,00
Trasferimenti
Descrizione EUR USD
Conversione di valuta -162,56 181,12
Totale -162,56 181,12
Pagina 3
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/06/26 - 30/06/26
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Bonifico bancario sul conto PayPal
02/06/26 162,56 0,00 162,56
ID: 83S86759H3389161T
Conversione di valuta generica
02/06/26 -162,56 0,00 -162,56
ID: 7KC844482J178822W
Pagamento preautorizzato utenza Spotify AB
12/06/26 -20,99 0,00 -20,99
ID: 43W53374JL683204T paypal-se@spotify.com
Bonifico bancario sul conto PayPal
12/06/26 20,99 0,00 20,99
ID: 6VB07455CM473764N
Pagamento preautorizzato utenza OpenAI Ireland Limited
15/06/26 -42,62 0,00 -42,62
ID: 2HA73487RS401883V bhill@openai.com
Bonifico bancario sul conto PayPal
15/06/26 42,62 0,00 42,62
ID: 6SB134430D2676056
Pagamento preautorizzato utenza Prima Assicurazioni S.p.A.
18/06/26 -1.165,89 0,00 -1.165,89
ID: 2GJ19685YH1747915 amministrazione@prima.it
Versamento generico con carta
18/06/26 1.165,89 0,00 1.165,89
ID: 07Y19702CU189244V
Pagamento Express Checkout RTA SRL
22/06/26 -55,07 0,00 -55,07
ID: 51U71963XG195134A info@rtatec.com
Bonifico bancario sul conto PayPal
22/06/26 55,07 0,00 55,07
ID: 7NG435491J2161837
Cronologia transazioni - USD
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento preautorizzato utenza MongoDB Limited
02/06/26 -181,12 0,00 -181,12
ID: 1HB05023KP782142C brian.delapena@mongodb.com
Conversione di valuta generica
02/06/26 181,12 0,00 181,12
ID: 106353789C6653709
PayPal (Europe) S.à r.l et Cie, S.C.A., 22-24 Boulevard Royal, L-2449 Lussemburgo. R.C.S. Luxembourg B 118 349.
Pagina 4$q$),
  ('ebdbd762b4dcb76de0f9f577a5f5dd49249fd40cc7872d1f34d8e6b4a48633bf', 'ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-07 - dal 01-07-2026 al 31-07-2026.pdf', 95651, $q$Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/07/26 - 31/07/26
Estratto conto bancario per luglio 2026
ceraldi group srl
piazza Carità 14
80134 Napoli
Riepilogo saldo (01/07/26 - 31/07/26)
Inizio disponibilità Fine disponibilità Inizio blocco Fine blocco
EUR 0,00 0,00 0,00 0,00
USD 0,00 0,00 0,00 0,00
Pagina 1
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/07/26 - 31/07/26
Riepilogo attività (01/07/26 - 31/07/26)
EUR USD
Saldo disponibile iniziale 0,00 0,00
Pagamenti ricevuti 0,00 0,00
Pagamenti inviati -247,16 -175,36
Trasferimenti e addebiti 0,00 0,00
Depositi e accrediti 407,94 0,00
Tariffe 0,00 0,00
Trasferimenti -160,78 175,36
Saldo disponibile finale 0,00 0,00
Pagina 2
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/07/26 - 31/07/26
Pagamenti inviati
Descrizione EUR USD
Express Checkout -164,70 0,00
Pagamento utenza -82,46 -175,36
Totale -247,16 -175,36
Depositi e accrediti
Descrizione EUR USD
Accredito di trasferimento 407,94 0,00
Totale 407,94 0,00
Trasferimenti
Descrizione EUR USD
Conversione di valuta -160,78 175,36
Totale -160,78 175,36
Pagina 3
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/07/26 - 31/07/26
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Bonifico bancario sul conto PayPal
02/07/26 160,78 0,00 160,78
ID: 5YP62839EG023792W
Conversione di valuta generica
02/07/26 -160,78 0,00 -160,78
ID: 1GN95997SA002671M
Pagamento preautorizzato utenza Spotify AB
12/07/26 -20,99 0,00 -20,99
ID: 5BX54306V8803724Y paypal-se@spotify.com
Bonifico bancario sul conto PayPal
12/07/26 20,99 0,00 20,99
ID: 8E694970P0085823U
Pagamento preautorizzato utenza OpenAI Ireland Limited
15/07/26 -42,62 0,00 -42,62
ID: 1PX20192YY9984929 bhill@openai.com
Bonifico bancario sul conto PayPal
15/07/26 42,62 0,00 42,62
ID: 65J09005ML5625537
Pagamento preautorizzato utenza OpenAI Ireland Limited
20/07/26 -18,85 0,00 -18,85
ID: 2D040723B33129150 bhill@openai.com
Bonifico bancario sul conto PayPal
20/07/26 18,85 0,00 18,85
ID: 7T767663JR023920H
Pagamento Express Checkout InfoCert Spa
22/07/26 -98,82 0,00 -98,82
ID: 3A567376TS9318914 amministrazione.clienti@infocert.it
Bonifico bancario sul conto PayPal
22/07/26 98,82 0,00 98,82
ID: 1RE50273VB004284E
Pagamento Express Checkout InfoCert Spa
23/07/26 -32,94 0,00 -32,94
ID: 5G125496ES2956728 amministrazione.clienti@infocert.it
Bonifico bancario sul conto PayPal
23/07/26 32,94 0,00 32,94
ID: 47P61776AN2647146
Pagamento Express Checkout InfoCert Spa
23/07/26 -32,94 0,00 -32,94
ID: 5RT9253673368615X amministrazione.clienti@infocert.it
Bonifico bancario sul conto PayPal
23/07/26 32,94 0,00 32,94
ID: 49F35089RG087763M
Cronologia transazioni - USD
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento preautorizzato utenza MongoDB Limited
02/07/26 -175,36 0,00 -175,36
ID: 5CS69769FE856542L brian.delapena@mongodb.com
Conversione di valuta generica
02/07/26 175,36 0,00 175,36
ID: 75L066942V375393F
PayPal (Europe) S.à r.l et Cie, S.C.A., 22-24 Boulevard Royal, L-2449 Lussemburgo. R.C.S. Luxembourg B 118 349.
Pagina 4$q$),
  ('c0036b4e71c604abe0e32ea6cc6054a2cc6604eb9c585a4d7d8cefe4280c039b', 'ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-08 - dal 01-08-2026 al 31-08-2026.pdf', 98144, $q$Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/08/26 - 31/08/26
Estratto conto bancario per agosto 2026
ceraldi group srl
piazza Carità 14
80134 Napoli
Riepilogo saldo (01/08/26 - 31/08/26)
Inizio disponibilità Fine disponibilità Inizio blocco Fine blocco
EUR 0,00 0,00 0,00 0,00
USD 0,00 0,00 0,00 0,00
Pagina 1
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/08/26 - 31/08/26
Riepilogo attività (01/08/26 - 31/08/26)
EUR USD
Saldo disponibile iniziale 0,00 0,00
Pagamenti ricevuti 0,00 0,00
Pagamenti inviati -228,08 -275,43
Trasferimenti e addebiti -32,48 0,00
Depositi e accrediti 509,39 0,00
Tariffe 0,00 0,00
Trasferimenti -248,83 275,43
Saldo disponibile finale 0,00 0,00
Pagina 2
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/08/26 - 31/08/26
Pagamenti inviati
Descrizione EUR USD
Express Checkout -207,09 0,00
Pagamento utenza -20,99 -275,43
Totale -228,08 -275,43
Trasferimenti e addebiti
Descrizione EUR USD
Trasferimento di bonifico -32,48 0,00
Totale -32,48 0,00
Depositi e accrediti
Descrizione EUR USD
Rimborso di pagamento 32,48 0,00
Accredito di trasferimento 476,91 0,00
Totale 509,39 0,00
Trasferimenti
Descrizione EUR USD
Conversione di valuta -248,83 275,43
Totale -248,83 275,43
Pagina 3
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/08/26 - 31/08/26
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Bonifico bancario sul conto PayPal
02/08/26 82,87 0,00 82,87
ID: 3CW30799UT6727342
Conversione di valuta generica
02/08/26 -82,87 0,00 -82,87
ID: 6JT642212D078602S
Rimborso di pagamento OpenAI Ireland Limited
04/08/26 9,38 0,00 9,38
ID: 8NY05790S4426645H bhill@openai.com
Trasferimento avviato dall'utente
04/08/26 -9,38 0,00 -9,38
ID: 0GG801991P054342B
Pagamento Express Checkout Barbetta Roberto
05/08/26 -23,10 0,00 -23,10
ID: 83222369N4817044P pagamenti@ricambibagno.it
Bonifico bancario sul conto PayPal
05/08/26 23,10 0,00 23,10
ID: 7VL81596E5227470P
Rimborso di pagamento Barbetta Roberto
05/08/26 7,80 0,00 7,80
ID: 3M102645M5990660M pagamenti@ricambibagno.it
Trasferimento avviato dall'utente
05/08/26 -7,80 0,00 -7,80
ID: 5AH46734R5321670F
Pagamento Express Checkout EL-GA SRL UNIPERSONALE
07/08/26 -51,90 0,00 -51,90
ID: 2EM42644PB821144Y info@el-ga.it
Bonifico bancario sul conto PayPal
07/08/26 51,90 0,00 51,90
ID: 8JD247869Y5909251
Rimborso di pagamento Barbetta Roberto
11/08/26 15,30 0,00 15,30
ID: 0TP600664M012283C pagamenti@ricambibagno.it
Trasferimento avviato dall'utente
11/08/26 -15,30 0,00 -15,30
ID: 50C72640GA725160M
Pagamento preautorizzato utenza Spotify AB
12/08/26 -20,99 0,00 -20,99
ID: 3BU21247Y6910623P paypal-se@spotify.com
Bonifico bancario sul conto PayPal
12/08/26 20,99 0,00 20,99
ID: 90455710TV178031G
Bonifico bancario sul conto PayPal
20/08/26 165,96 0,00 165,96
ID: 5KJ34944SD9755315
Conversione di valuta generica
20/08/26 -165,96 0,00 -165,96
ID: 7S9851506P569225K
Pagamento Express Checkout Mooney Spa
23/08/26 -124,60 0,00 -124,60
ID: 88B61997D87586537 paytipper_pp2@paytipper.com
Bonifico bancario sul conto PayPal
23/08/26 124,60 0,00 124,60
ID: 9L4145789L515032U
Pagamento Express Checkout Nexi Payments S.p.a.
31/08/26 -7,49 0,00 -7,49
ID: 00R31650VB0027702 nexi.paypal.pagopa@nexigroup.com
Pagina 4
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/08/26 - 31/08/26
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Bonifico bancario sul conto PayPal
31/08/26 7,49 0,00 7,49
ID: 06D202749D574144F
Cronologia transazioni - USD
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento preautorizzato utenza MongoDB Limited
02/08/26 -91,12 0,00 -91,12
ID: 96B390088E176825N brian.delapena@mongodb.com
Conversione di valuta generica
02/08/26 91,12 0,00 91,12
ID: 39J48659YX028801H
Pagamento preautorizzato utenza MongoDB Limited
20/08/26 -184,31 0,00 -184,31
ID: 43D72600H0393712T brian.delapena@mongodb.com
Conversione di valuta generica
20/08/26 184,31 0,00 184,31
ID: 43A26215EN8187416
PayPal (Europe) S.à r.l et Cie, S.C.A., 22-24 Boulevard Royal, L-2449 Lussemburgo. R.C.S. Luxembourg B 118 349.
Pagina 5$q$),
  ('cf88816e45ec021de9f2200ebe2dadad9482e87e28cba18e20ecaf6b044095e5', 'ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-09 - dal 01-09-2026 al 30-09-2026.pdf', 93383, $q$Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/26 - 30/09/26
Estratto conto bancario per settembre 2026
ceraldi group srl
piazza Carità 14
80134 Napoli
Riepilogo saldo (01/09/26 - 30/09/26)
Inizio disponibilità Fine disponibilità Inizio blocco Fine blocco
EUR 0,00 0,00 0,00 0,00
Pagina 1
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/26 - 30/09/26
Riepilogo attività (01/09/26 - 30/09/26)
EUR
Saldo disponibile iniziale 0,00
Pagamenti ricevuti 0,00
Pagamenti inviati -57,47
Trasferimenti e addebiti 0,00
Depositi e accrediti 57,47
Tariffe 0,00
Saldo disponibile finale 0,00
Pagina 2
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/26 - 30/09/26
Pagamenti inviati
Descrizione EUR
Express Checkout -36,48
Pagamento utenza -20,99
Totale -57,47
Depositi e accrediti
Descrizione EUR
Accredito di trasferimento 57,47
Totale 57,47
Pagina 3
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/26 - 30/09/26
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento preautorizzato utenza Spotify AB
12/09/26 -20,99 0,00 -20,99
ID: 36R74262BH438080C paypal-se@spotify.com
Bonifico bancario sul conto PayPal
12/09/26 20,99 0,00 20,99
ID: 10X61839TW423894D
Pagamento Express Checkout Aruba Spa
26/09/26 -36,48 0,00 -36,48
ID: 4WX410717W657493B paypal@staff.aruba.it
Bonifico bancario sul conto PayPal
26/09/26 36,48 0,00 36,48
ID: 51F669215R667083V
PayPal (Europe) S.à r.l et Cie, S.C.A., 22-24 Boulevard Royal, L-2449 Lussemburgo. R.C.S. Luxembourg B 118 349.
Pagina 4$q$),
  ('07c403c4b3e1605388050b81af5d67fc6e25c2c6eb4073ff9fd51a0ab42a4e29', 'ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-10 - dal 01-10-2026 al 31-10-2026.pdf', 93286, $q$Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/10/26 - 31/10/26
Estratto conto bancario per ottobre 2026
ceraldi group srl
piazza Carità 14
80134 Napoli
Riepilogo saldo (01/10/26 - 31/10/26)
Inizio disponibilità Fine disponibilità Inizio blocco Fine blocco
EUR 0,00 0,00 0,00 0,00
Pagina 1
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/10/26 - 31/10/26
Riepilogo attività (01/10/26 - 31/10/26)
EUR
Saldo disponibile iniziale 0,00
Pagamenti ricevuti 0,00
Pagamenti inviati -45,15
Trasferimenti e addebiti 0,00
Depositi e accrediti 45,15
Tariffe 0,00
Saldo disponibile finale 0,00
Pagina 2
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/10/26 - 31/10/26
Pagamenti inviati
Descrizione EUR
Express Checkout -24,16
Pagamento utenza -20,99
Totale -45,15
Depositi e accrediti
Descrizione EUR
Accredito di trasferimento 45,15
Totale 45,15
Pagina 3
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/10/26 - 31/10/26
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento Express Checkout Pratiche.it S.r.l.
06/10/26 -24,16 0,00 -24,16
ID: 2RE00693RS8834541 info@pratiche.it
Bonifico bancario sul conto PayPal
06/10/26 24,16 0,00 24,16
ID: 3R7323866W573170T
Pagamento preautorizzato utenza Spotify AB
12/10/26 -20,99 0,00 -20,99
ID: 4LD967822F060821V paypal-se@spotify.com
Bonifico bancario sul conto PayPal
12/10/26 20,99 0,00 20,99
ID: 2JH06609JT7257430
PayPal (Europe) S.à r.l et Cie, S.C.A., 22-24 Boulevard Royal, L-2449 Lussemburgo. R.C.S. Luxembourg B 118 349.
Pagina 4$q$)
), d as (
  insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria)
  select sha, 'da_classificare', nome, 'application/pdf', dim, now(), 'letto', 'estratto ufficiale PayPal caricato dal titolare 20/11/2026', 'PayPal - estratti' from n
  where not exists (select 1 from public.documenti x where x.sha256 = n.sha)
  returning id, sha256
), t as (
  insert into public.documenti_testo (documento_id, testo, pagine)
  select d.id, n.testo, 4 from d join n on n.sha = d.sha256
  returning documento_id
)
select set_config('request.jwt.claims', '{"role":"service_role"}', true), public.carica_paypal_estratto(documento_id) from t;
