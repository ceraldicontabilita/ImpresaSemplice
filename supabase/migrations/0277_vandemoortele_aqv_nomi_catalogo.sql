-- 0277: i codici abbreviati «AQV …» delle fatture Vandemoortele (Dolciaria Acquaviva) vengono collegati ai nomi commerciali leggibili
-- del catalogo/listino 2026 (17/11/2026, richiesta del titolare: «non si capisce nulla»).
-- Si crea un «nome nostro» per prodotto (peso dedotto dal codice stesso e dal listino) e si associano gli articoli in fattura.
-- Non toccati: le due righe a prezzo 0 (omaggi). Nessuna cancellazione.
create temp table tmp_aqv (descr text, nome text) on commit drop;
insert into tmp_aqv (descr, nome) values
  ('AQV CMBLL MAXI SUGARED 100G 3KG', 'Ciambella maxi zuccherata 100 g'),
  ('AQV CMBLL MINI SUGARED 22G 2.64KG', 'Ciambella mini zuccherata 22 g'),
  ('AQV CRNT CALI STRA 95G 3.8KG', 'Cornetto Calise dritto vuoto 95 g'),
  ('AQV BABY CRNT CALI STRA 35G 3.15KG', 'Baby Calise dritto vuoto 35 g'),
  ('AQV CROI STR CIN CRM BTR 95G 4.94KG', 'Croissant dritto crema cannella e mela burro 95 g'),
  ('AQV CRNT VGN POM & OATS 85G 3.825KG', 'Cornetto vegano melagrana e avena 85 g'),
  ('AQV CRNT VGN STR ORANGE 80G 3.6KG', 'Cornetto vegano dritto all''arancia 80 g'),
  ('AQV CRNT VGN CURVED 70G 3.64KG', 'Cornetto vegano curvo vuoto 70 g'),
  ('AQV CRNT CURVED MLTCER BER 80G 4.16KG', 'Cornetto curvo multicereali frutti di bosco 80 g'),
  ('AQV TAPPI GRANDI 57G 6KG', 'Tappi grandi per sfogliatelle 57 g'),
  ('AQV CRNT STR WHML 65G 4.03KG', 'Cornetto dritto integrale vuoto 65 g'),
  ('AQV CRNT STR MLTCER HONEY 80G 4.48KG', 'Cornetto dritto multicereali al miele 80 g'),
  ('AQV CODA D''ARAGOSTA MGN 29G 7KG', 'Coda d''aragosta mignon 29 g'),
  ('AQV SFOGLIATELLA NAPOLETAN 35G 7KG', 'Sfogliatella napoletana mignon 35 g'),
  ('AQV CROI DRMI STR PSTCH 95G 4.94KG', 'Croissant Dorami dritto pistacchio 95 g'),
  ('AQV SFOGLIATELLA FROLLA MI 35G 7KG', 'Sfogliatella frolla mignon 35 g'),
  ('AQV TAPPI MIGNON FOR SFOGL 20G 4KG', 'Tappi mignon per sfogliatelle 20 g'),
  ('AQV CROI STR PSTCH BTR 95G 4.94KG', 'Croissant dritto pistacchio burro 95 g'),
  ('AQV GRAN CRNT CARUSO CRVD 85G 3.825KG', 'Caruso curvo vuoto glassato 85 g'),
  ('AQV CRNT GLUTEN FREE 80G 1.6KG', 'Cornetto senza glutine 80 g'),
  ('AQV CARUSO SICILIAN LMN CR 90G 4.95KG', 'Caruso crema limoni di Sicilia 90 g'),
  ('AQV CODA D''ARAGOSTA 100G 7.5KG', 'Coda d''aragosta 100 g'),
  ('AQV CRNT CALI STRA CREA 105G 4.2KG', 'Cornetto Calise dritto crema e amarena 105 g'),
  ('AQV CRNT CALI PASS 95G 3.8KG', 'Cornetto Calise Passion 95 g'),
  ('AQV CORNETTO VEG BLACK AI FDB 80G 3,84KG', 'Cornetto vegano black ai frutti di bosco 80 g'),
  ('AQV SOFIA 82G 4.592KG', 'Sofia 82 g'),
  ('AQV CORNETTO VEG CURCUMA VUOTO 75G 4,6KG', 'Cornetto vegano curvo alla curcuma 75 g'),
  ('AQV DORAM% CROISSANT ALMONDS 95G%', 'Croissant dritto burro superfarcito mandorle 95 g');

insert into public.nomi_nostri (nome, creato_da)
select distinct m.nome, 'assistente 17/11/2026 (nomi del catalogo Acquaviva/Vandemoortele)'
  from tmp_aqv m where not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(m.nome));

update public.articoli_fornitore a
   set stato = 'associato', nome_nostro_id = n.id, deciso_il = now(), deciso_da = 'associazione 17/11/2026 (catalogo Acquaviva/Vandemoortele)'
  from tmp_aqv m
  join public.nomi_nostri n on lower(btrim(n.nome)) = lower(m.nome)
 where a.soggetto_id in ('85b827e9-c71e-4f71-8de6-6837b609dca9', '75120870-4e82-46f4-8070-861017d2ecc3')
   and a.stato = 'da_associare' and a.descrizione ilike m.descr;
