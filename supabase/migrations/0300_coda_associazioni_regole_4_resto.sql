-- 0300: associazione dei prodotti rimasti in coda, gruppo 4 (18/11/2026): surgelati Acquaviva (nomi del catalogo già creati con la 0277
-- e famiglie per gli altri), salumi e formaggi (Orizzonti, AP Commerciale, G.I.A.L., Sommella, Superò), pasticceria ME.PA., frutta (Calma, Cofrut),
-- carne (Lubrano), pane (GB Food), caffè (Kimbo), aromi (Distillerie Camel), prodotti senza glutine. Stesso metodo di 0297 e 0299.
-- Righe generiche di fattura («fornitura mese di …», «reparto panetteria», «Sp. di incasso») escluse: non sono prodotti.
-- Restano in coda: merendine e snack da rivendita, salse, piatti pronti e i prodotti dubbi.
-- Nessuna parola di cancellazione.

insert into public.lotti_regole_associazione (gruppo, ord, pattern, nome, azione, fornitore)
select 4, v.ord, v.pattern, v.nome, v.azione, v.fornitore from (values
 -- righe che non sono prodotti
 (1, '^(fattura mese|fornitura|reparto panetteria|rep\.|sp\. di incasso|82 premio|bel sac|ecochem|lucentiere|rotoloni|svelto limone|shop\.bio|cucchiaini|tazze|amaro vecchio|conservatore gte)', null, 'escludi', null),
 -- Acquaviva: nomi del catalogo
 (10, '^baby cornetto calise dritto vuoto', 'Baby Calise dritto vuoto 35 g', 'associa', null),
 (11, '^cornetto calise dritto vuoto', 'Cornetto Calise dritto vuoto 95 g', 'associa', null),
 (12, '^cornetto calise (dritto|curvo) crema e amarena', 'Cornetto Calise dritto crema e amarena 105 g', 'associa', null),
 (13, '^cornetto calise passion', 'Cornetto Calise Passion 95 g', 'associa', null),
 (14, '^cornetto "?vegano"? curvo vuoto', 'Cornetto vegano curvo vuoto 70 g', 'associa', null),
 (15, '^cornetto "?vegano"? dritto all.arancia', 'Cornetto vegano dritto all''arancia 80 g', 'associa', null),
 (16, '^cornetto vegano melagrana e avena', 'Cornetto vegano melagrana e avena 85 g', 'associa', null),
 (17, '^cornetto curvo multicereali frutti di', 'Cornetto curvo multicereali frutti di bosco 80 g', 'associa', null),
 (18, '^cornetto dritto (multic\.|multicereali|int\.) ?(al )?miele', 'Cornetto dritto multicereali al miele 80 g', 'associa', null),
 (19, '^cornetto dritto int\w*grale vuoto', 'Cornetto dritto integrale vuoto 65 g', 'associa', null),
 (20, '^cornetto senza glutine vuoto', 'Cornetto senza glutine 80 g', 'associa', null),
 (21, '^(croissant|cornetto) drit\.? ?burro superf\. mandorle', 'Croissant dritto burro superfarcito mandorle 95 g', 'associa', null),
 (22, '^croissant dritto crema cannella', 'Croissant dritto crema cannella e mela burro 95 g', 'associa', null),
 (23, '^croissant dritto pistacchio', 'Croissant dritto pistacchio burro 95 g', 'associa', null),
 (24, '^(maxi ciambella|ciambella (maxi|zucch\. maxi))', 'Ciambella maxi zuccherata 100 g', 'associa', null),
 (25, '^(mini ciambella|ciambella mini)', 'Ciambella mini zuccherata 22 g', 'associa', null),
 (26, '^coda d.aragosta mig', 'Coda d''aragosta mignon 29 g', 'associa', null),
 (27, '^coda d.aragosta (gr\.100|media)', 'Coda d''aragosta 100 g', 'associa', null),
 (28, '^caruso crema limoni', 'Caruso crema limoni di Sicilia 90 g', 'associa', null),
 (29, '^gran cornetto caruso curvo vuoto', 'Caruso curvo vuoto glassato 85 g', 'associa', null),
 (30, '^sfogl\.nap\.mignon', 'Sfogliatella napoletana mignon 35 g', 'associa', null),
 (31, '^sfogliat\.frolla mignon', 'Sfogliatella frolla mignon 35 g', 'associa', null),
 (32, '^tappi mignon per sfogliat', 'Tappi mignon per sfogliatelle 20 g', 'associa', null),
 (33, '^tappi grandi', 'Tappi grandi per sfogliatelle 57 g', 'associa', null),
 (34, '^sofia burro', 'Sofia 82 g', 'associa', null),
 -- Acquaviva: famiglie per gli altri surgelati
 (40, '^(gran )?(corn|mini regal|cuore mignon|regina|tiffany|treccina|schiocco|girella|fagotto|sfogliatina)', 'Cornetti e dolci da colazione surgelati', 'associa', 'Dolciaria Acquaviva%'),
 (41, '^(mini )?croissant', 'Cornetti e dolci da colazione surgelati', 'associa', 'Dolciaria Acquaviva%'),
 (42, '^(krapfen|donut|muffin|mini muffins|pancake|lemonito|delizia|ciambella|cioconoir|biscottini|boscore|brioche|romanina|rigato|cannolo fritto|baba|batida|caruso|pasticciotto|sfogliatella|misto frolla)', 'Cornetti e dolci da colazione surgelati', 'associa', 'Dolciaria Acquaviva%'),
 (43, '^(torta|biscott)', 'Torte e dolci surgelati', 'associa', 'Dolciaria Acquaviva%'),
 (44, '^(base pizza|pizz|pinsa|focacc|schiacciat|calzone|panino|baguette|toast|pane |hot dog|mini pan|salatini|olive all|mozzarelline|polpettine)', 'Pizze, panini e salati surgelati', 'associa', 'Dolciaria Acquaviva%'),
 -- salumi e formaggi (tutti i fornitori)
 (50, '(salame|salamini) (tipo )?napoli|salame napoli|gennarino', 'Salame napoletano', 'associa', null),
 (51, '(salame|sal\.)', 'Salame', 'associa', null),
 (52, '(prosciutto cotto|prosc\.? ?cotto|cotto (blu|scelto)|rosafino|granrosa)', 'Prosciutto cotto', 'associa', null),
 (53, '(prosciutto crudo|prosc\.? ?crudo|prosciutto gran riserva)', 'Prosciutto crudo', 'associa', null),
 (54, '\mspeck\M', 'Speck', 'associa', null),
 (55, '\mpancetta', 'Pancetta', 'associa', null),
 (56, '(wurstel|wuerstel|würstel)', 'wurstel', 'associa', null),
 (57, '\mporchetta', 'Porchetta', 'associa', null),
 (58, '(sottilette|formaggio fuso|fette formaggio fuso)', 'sottilette', 'associa', null),
 (59, '(grattugiato|grana trentingrana)', 'Formaggio grattugiato', 'associa', null),
 (60, '(edamer|emmental|asiago|provolone|leonessa|fontina|caciotta|edam |scam\.aff|toc?hetti|robiola)', 'Formaggi vari', 'associa', null),
 (61, '(kimbo|chicchi di caffe|crema (al|di) caff)', 'caffè', 'associa', null),
 (62, '(nestle.? ?orzo|orzoro|orzo solubile)', 'Orzo solubile', 'associa', null),
 (63, '(twining|the.?star|the vert)', 'Tè e tisane', 'associa', null),
 (64, '^(dado )', 'Dado', 'associa', null),
 (65, '^nutella', 'nutella', 'associa', null),
 (66, '^zafferano', 'Zafferano', 'associa', null),
 (67, '(olio (di )?(semi|girasole)|de santis olio di semi|dorella olio)', 'Olio di semi', 'associa', null),
 (68, '(ceci)', 'Ceci', 'associa', null),
 (69, '(bonduelle fagioli|fagioli cannellini)', 'Fagioli', 'associa', null),
 (70, '(bonduelle mais|mais in grani)', 'Mais', 'associa', null),
 (71, '(carciofi)', 'Carciofi', 'associa', null),
 (72, '(sale di sic|sale grosso)', 'Sale grosso', 'associa', null),
 (73, '(tonno)', 'tonno', 'associa', null),
 (74, '(pomodori secchi)', 'Pomodori secchi', 'associa', null),
 (75, '(torrente polpa|pomilia pelati|pelati)', 'Pomodori pelati', 'associa', null),
 (76, '(twister maio|maio )', 'Maionese', 'associa', null),
 (77, '(twister ketchup|ketchup)', 'KETCHUP', 'associa', null),
 (78, '(miele millefiori)', 'Miele', 'associa', null),
 (79, '(irca blitz gelatina)', 'Gelatina', 'associa', null),
 (80, '(pancarr)', 'pan carrè', 'associa', null),
 (81, '(arachidi)', 'Arachidi', 'associa', null),
 (82, '^(passata alcenero|alcenero passata)', 'Passata di pomodoro', 'associa', null),
 (83, '^(ama burro|burro)', 'Burro', 'associa', null),
 (84, '^(gran\.latte|latte )', 'Latte intero', 'associa', null),
 (85, '^peperoni', 'Peperoni', 'associa', null),
 (86, '^pasta sfoglia|slx pasta sfoglia', 'Pasta sfoglia', 'associa', null),
 (87, '^sinisi noccio', 'Nocciole', 'associa', null),
 (88, '^santa rosa conf', 'Confettura di albicocche', 'associa', null),
 -- carne
 (90, '(bovin|scottona|vitello|muscolo|bistecca|arrosto|lombatina|cappello prete|fettine|saltimbocca|preparato scottona)', 'Carne bovina', 'associa', null),
 (91, '(maiale|suino|costine|haxen|cotenna)', 'Carne suina', 'associa', null),
 (92, '(pollo|tacchino)', 'Pollo e tacchino', 'associa', null),
 (93, '(salsicce|impasto salsicc)', 'Salsiccia', 'associa', null),
 -- ME.PA. e pasticceria
 (100, '^caputo - farina 0', 'farina 0', 'associa', null),
 (101, '^(di martino farina 00)', 'Farina 00', 'associa', null),
 (102, '^casillo semola', 'Farina di semola', 'associa', null),
 (103, '^colorante', 'Coloranti alimentari', 'associa', null),
 (104, '^ruffini aroma', 'Aromi e essenze', 'associa', null),
 (105, '^white cream ricotta', 'ricotta zuccherata', 'associa', null),
 (106, '^(elenk\w* confettura albicocca)', 'Confettura di albicocche', 'associa', null),
 (107, '^(irca (reno|pepita|scaglietta))', 'Cioccolato', 'associa', null),
 (108, '^(irca (mix|blitz|trial)|pregel (universal cake|mandorlita))', 'Basi e miglioratori per pasticceria', 'associa', null),
 (109, '^(pastafrutta|pregel pastry fillings)', 'Polpe e preparati di frutta', 'associa', null),
 (110, '^pregel pasta classica', 'Creme da farcitura', 'associa', null),
 (111, '^(pregel pannacrema|crema vegetale zuccherata)', 'Panna', 'associa', null),
 (112, '^farina di pistacchio', 'pistacchio', 'associa', null),
 (113, '^joytopping', 'Topping', 'associa', null),
 (114, '^(mezzelune|citrolo cannolo)', 'Decorazioni di pasticceria', 'associa', null),
 (115, '^(cesarin - passata|cesarin passata)', 'Passata di albicocca', 'associa', null),
 (116, '^irca nocciolata', 'Crema alla nocciola', 'associa', null),
 -- frutta
 (120, '^(arance|tarocco)', 'Arance', 'associa', null),
 (121, '^lime', 'Lime', 'associa', null),
 (122, '^limoni', 'Limoni', 'associa', null),
 (123, '^(melagrana|melogran)', 'melograni', 'associa', null),
 (124, '^pompel', 'pompelmi', 'associa', null),
 (125, '^(mandarin|mandarina)', 'Mandarini', 'associa', null),
 (126, '^mango', 'Mango', 'associa', null),
 (127, '^(zespri kiwi|mela pink|nettarine)', 'Frutta fresca', 'associa', null),
 -- Distillerie Camel
 (130, '^(\w{4} aroma piu|ea0\w+ )', 'Aromi e essenze', 'associa', null),
 -- pane e senza glutine
 (140, '^(cazzotti|ciabatta|filone|maggiolini|palatella|pane |panini soffiati|rosett)', 'Pane', 'associa', 'GB FOOD%'),
 (141, '.', 'Prodotti senza glutine da banco', 'associa', 'IL MONDO SENZA GLUTINE%')) v(ord, pattern, nome, azione, fornitore)
on conflict (gruppo, ord) do nothing;

insert into public.nomi_nostri (nome, creato_da)
select distinct r.nome, 'regole 18/11/2026' from public.lotti_regole_associazione r
where r.gruppo = 4 and r.azione = 'associa'
  and exists (select 1 from public.articoli_fornitore a
              join public.soggetti s on s.id = a.soggetto_id
              join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
              where a.stato = 'da_associare' and a.descrizione ~* r.pattern and (r.fornitore is null or s.denominazione ilike r.fornitore))
  and not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(r.nome));

with m as (
  select distinct on (a.id) a.id, r.nome, r.azione
  from public.articoli_fornitore a
  join public.soggetti s on s.id = a.soggetto_id
  join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
  join public.lotti_regole_associazione r on r.gruppo = 4 and a.descrizione ~* r.pattern and (r.fornitore is null or s.denominazione ilike r.fornitore)
  where a.stato = 'da_associare'
  order by a.id, r.ord
)
update public.articoli_fornitore a
   set stato = case when m.azione = 'escludi' then 'escluso' else 'associato' end,
       nome_nostro_id = case when m.azione = 'escludi' then null else (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = lower(m.nome) order by n.creato_il limit 1) end,
       deciso_il = now(),
       deciso_da = case when m.azione = 'escludi' then 'esclusione per regole 18/11/2026 (gruppo 4: righe che non sono prodotti, detersivi, sacchi)'
                        else 'associazione per regole 18/11/2026 (gruppo 4, resto)' end
  from m
 where a.id = m.id;
