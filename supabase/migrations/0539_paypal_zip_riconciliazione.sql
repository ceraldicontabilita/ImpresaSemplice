-- 0539: zip «paypal.zip» del titolare (17 estratti ufficiali PayPal, febbraio 2025 – ottobre 2026) letto e riconciliato il 20/11/2026.
-- Confronto movimento per movimento (id, data, importo, valuta) con paypal_movimenti: i 140 movimenti dei PDF di 2025–aprile 2026 sono tutti presenti, nessuno in più, conteggi uguali per mese.
-- Novità: estratto di APRILE 2026 (c'erano solo i dati da API) letto e caricato; copia di SETTEMBRE 2025 (altro file dello stesso mese, con le date al 17/09) tenuta come doppia.
-- Correzioni dalla riconciliazione:
--  a) data dei due movimenti Aruba 60,76 € (6FW86081KU956623X e 71B17604F31614923): 17/09/2025 e non 18/09, come nel nuovo estratto e nella carta Nexi del 17/09/2025;
--  b) 3 caricamenti PayPal non agganciati alla banca: 77,49 € del 30/03/2025 con l'addebito SDD BPM 11954 del 01/04/2025; due da 36,40 € del 29/05/2025 con gli addebiti SDD BPM 12495 e 12497 del 03/06/2025 (in ordine di orario).
update public.paypal_movimenti set data = date '2025-09-17' where transaction_id in ('6FW86081KU956623X', '71B17604F31614923') and data = date '2025-09-18';
update public.paypal_movimenti set movimento_banca_id = 11954 where transaction_id = '2VB01451DH822491R' and movimento_banca_id is null;
update public.paypal_movimenti set movimento_banca_id = 12495 where transaction_id = '34D891703H383480A' and movimento_banca_id is null;
update public.paypal_movimenti set movimento_banca_id = 12497 where transaction_id = '0L609394YM614751A' and movimento_banca_id is null;

with n(sha, nome, dim, drive, cartella, testo) as (values
  ('c961ed3def86b354d1b0738c533b88580054e32462611d817833b1f3da222d57', 'ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-04 - dal 01-04-2026 al 30-04-2026.pdf', 95180, '1GI4Fi3WxhLRwlz0936YqoSQJG6AZuI4g', '1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR', $q$Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/04/26 - 30/04/26
Estratto conto bancario per aprile 2026
ceraldi group srl
piazza Carità 14
80134 Napoli
Riepilogo saldo (01/04/26 - 30/04/26)
Inizio disponibilità Fine disponibilità Inizio blocco Fine blocco
EUR 0,00 0,00 0,00 0,00
USD 0,00 0,00 0,00 0,00
Pagina 1
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/04/26 - 30/04/26
Riepilogo attività (01/04/26 - 30/04/26)
EUR USD
Saldo disponibile iniziale 0,00 0,00
Pagamenti ricevuti 0,00 0,00
Pagamenti inviati -91,31 -73,24
Trasferimenti e addebiti 0,00 0,00
Depositi e accrediti 157,40 0,00
Tariffe 0,00 0,00
Trasferimenti -66,09 73,24
Saldo disponibile finale 0,00 0,00
Pagina 2
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/04/26 - 30/04/26
Pagamenti inviati
Descrizione EUR USD
Express Checkout -27,70 0,00
Pagamento utenza -63,61 -73,24
Totale -91,31 -73,24
Depositi e accrediti
Descrizione EUR USD
Accredito di trasferimento 157,40 0,00
Totale 157,40 0,00
Trasferimenti
Descrizione EUR USD
Conversione di valuta -66,09 73,24
Totale -66,09 73,24
Pagina 3
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/04/26 - 30/04/26
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento Express Checkout Mooney Spa
01/04/26 -27,70 0,00 -27,70
ID: 2T908789MX805012A paytipper_pp2@paytipper.com
Bonifico bancario sul conto PayPal
01/04/26 27,70 0,00 27,70
ID: 8X5075579W3880452
Bonifico bancario sul conto PayPal
02/04/26 66,09 0,00 66,09
ID: 7PG10966702299010
Conversione di valuta generica
02/04/26 -66,09 0,00 -66,09
ID: 7GP19660AL256550C
Pagamento preautorizzato utenza Spotify AB
12/04/26 -20,99 0,00 -20,99
ID: 5F775988UD535521X paypal-se@spotify.com
Bonifico bancario sul conto PayPal
12/04/26 20,99 0,00 20,99
ID: 0WH088867R224732G
Pagamento preautorizzato utenza OpenAI Ireland Limited
15/04/26 -42,62 0,00 -42,62
ID: 3P845240VK1466327 bhill@openai.com
Bonifico bancario sul conto PayPal
15/04/26 42,62 0,00 42,62
ID: 5X731614JP641135V
Cronologia transazioni - USD
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento preautorizzato utenza MongoDB Limited
02/04/26 -73,24 0,00 -73,24
ID: 4X910801FW507700X brian.delapena@mongodb.com
Conversione di valuta generica
02/04/26 73,24 0,00 73,24
ID: 50M14936MR141294N
PayPal (Europe) S.à r.l et Cie, S.C.A., 22-24 Boulevard Royal, L-2449 Lussemburgo. R.C.S. Luxembourg B 118 349.
Pagina 4$q$),
  ('1a58e2acba35c0e874a08e83617ddecb03d999c6f8752156b7913d8c61d1eef2', 'ESTRATTO PAYPAL UFFICIALE (copia, date al 17-09-2025) - conto 84B9EHMDDE6B4 - 2025-09 - dal 01-09-2025 al 30-09-2025.pdf', 95290, '1leJ9mHmwdIZnFCJ9t2BfJuTao6W1n6H2', '1w3oqZom-0QQYslzhS2Vw9mxAt8sZ6dyj', $q$Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/25 - 30/09/25
Estratto conto bancario per settembre 2025
ceraldi group srl
via Piazza Carità 14
80134 Napoli
Riepilogo saldo (01/09/25 - 30/09/25)
Inizio disponibilità Fine disponibilità Inizio blocco Fine blocco
EUR 0,00 0,00 0,00 0,00
Pagina 1
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/25 - 30/09/25
Riepilogo attività (01/09/25 - 30/09/25)
EUR
Saldo disponibile iniziale 0,00
Pagamenti ricevuti 0,00
Pagamenti inviati -855,87
Trasferimenti e addebiti 0,00
Depositi e accrediti 855,87
Tariffe 0,00
Saldo disponibile finale 0,00
Pagina 2
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/25 - 30/09/25
Pagamenti inviati
Descrizione EUR
Express Checkout -774,12
Pagamento utenza -81,75
Totale -855,87
Depositi e accrediti
Descrizione EUR
Accredito carta di credito generico 630,37
Accredito di trasferimento 225,50
Totale 855,87
Pagina 3
Codice conto commerciante: 84B9EHMDDE6B4 ID PayPal: acquisticeraldi@gmail.com 01/09/25 - 30/09/25
Cronologia transazioni - EUR
Data Descrizione Nome \ Email Lordo Tariffa Netto
Pagamento Express Checkout Mooney Spa
04/09/25 -70,40 0,00 -70,40
ID: 80R20995855417518 paytipper_pp2@paytipper.com
Bonifico bancario sul conto PayPal
04/09/25 70,40 0,00 70,40
ID: 2VH094215E156571B
Pagamento Express Checkout ICOMMERCE S.r.l.
04/09/25 -379,04 0,00 -379,04
ID: 9H4151486S0766804 ordini@prezzoforte.it
Versamento generico con carta
04/09/25 379,04 0,00 379,04
ID: 2U002887G5708805J
Pagamento Express Checkout Tnx srl
08/09/25 -169,58 0,00 -169,58
ID: 3MP08991XT574074L info@tnx.it
Versamento generico con carta
08/09/25 169,58 0,00 169,58
ID: 1LY15673JU612051H
Pagamento Express Checkout Mooney Spa
10/09/25 -70,40 0,00 -70,40
ID: 1NB30628PF622120S paytipper_pp2@paytipper.com
Bonifico bancario sul conto PayPal
10/09/25 70,40 0,00 70,40
ID: 90S07101CH048940Y
Pagamento preautorizzato utenza Spotify AB
12/09/25 -20,99 0,00 -20,99
ID: 8R1284463Y477454H paypal-se@spotify.com
Versamento generico con carta
12/09/25 20,99 0,00 20,99
ID: 14U71232UH759635D
Pagamento Express Checkout Gruppo Adam s.r.l.
12/09/25 -84,70 0,00 -84,70
ID: 6TE49269X41363546 pagamenti@gruppoadam.com
Bonifico bancario sul conto PayPal
12/09/25 84,70 0,00 84,70
ID: 0H415413A4288331G
Pagamento preautorizzato utenza Aruba Spa
17/09/25 -60,76 0,00 -60,76
ID: 6FW86081KU956623X paypal@staff.aruba.it
Versamento generico con carta
17/09/25 60,76 0,00 60,76
ID: 71B17604F31614923
PayPal (Europe) S.à r.l et Cie, S.C.A., 22-24 Boulevard Royal, L-2449 Lussemburgo. R.C.S. Luxembourg B 118 349.
Pagina 4$q$)
), d as (
  insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria)
  select sha, 'da_classificare', nome, 'application/pdf', dim, now(), 'letto', 'estratto ufficiale PayPal dal file paypal.zip del titolare, 20/11/2026', 'PayPal - estratti' from n
  where not exists (select 1 from public.documenti x where x.sha256 = n.sha)
  returning id, sha256
), t as (
  insert into public.documenti_testo (documento_id, testo, pagine)
  select d.id, n.testo, 4 from d join n on n.sha = d.sha256
  returning documento_id
), p as (
  insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
  select d.id, n.drive, n.cartella, now() from d join n on n.sha = d.sha256
  returning documento_id
)
select set_config('request.jwt.claims', '{"role":"service_role"}', true), public.carica_paypal_estratto(documento_id) from t;
