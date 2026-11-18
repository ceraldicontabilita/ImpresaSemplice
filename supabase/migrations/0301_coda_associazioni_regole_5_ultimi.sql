-- 0301: associazione degli ultimi prodotti in coda, gruppo 5 (18/11/2026): piatti pronti e surgelati, prodotti confezionati da rivendita
-- (San Carlo, Kinder, Rocher, yogurt), salse, caffè, olive di Miraglia, frutta di Varriale, basi per gelato (Gelinova) ecc.
-- Stesso metodo di 0297: regole sul testo della descrizione in fattura (tabella lotti_regole_associazione, gruppo 5), reversibile dalla coda.
-- Restano in coda pochi prodotti che il testo non chiarisce (sigle, additivi da pasticceria con nome di marca): li decide il titolare.
-- Nessuna parola di cancellazione.

insert into public.lotti_regole_associazione (gruppo, ord, pattern, nome, azione, fornitore)
select 5, v.ord, v.pattern, v.nome, v.azione, v.fornitore from (values
 (1, '^(plastica alcas|carta$|clische|moio falerno)', null, 'escludi', null),
 (2, '.', 'Prodotti confezionati da rivendita', 'associa', 'San Carlo%'),
 (3, '^(k\.|kinder|rocher|pan di stel|fitness|slx crackers|lien ying|activia|acti\.fibre)', 'Prodotti confezionati da rivendita', 'associa', null),
 (4, '(yog\.|yogurt|yogoloso)', 'Yogurt', 'associa', null),
 (5, '(wudy|wur\.p\.fiore|beretta wurst|golosino)', 'wurstel', 'associa', null),
 (6, '(cordon bleu|cotoletta|cotol\.|birbe|polpettine|hamburg|impasto sals|frittelle di mare|bastoncini|pizzette|minipiadina|piadina|panuozzo|pancakes|lasagne|midel\.rav|tagliolini|buitoni|tram\.|amadori)', 'Piatti pronti e surgelati', 'associa', null),
 (7, '(american sandwich|sp\.cot\.toast)', 'pan carrè', 'associa', null),
 (8, '(pan del giorno|pandelgiorno|pane farcito|panini pub|pane baguet|panealba|crostini|panini napoletani|panino napoletano|croste di)', 'Pane', 'associa', null),
 (9, '(cuore di formaggio|berghofkaese|biraghini|gustosa arr|exquisa|s\.pio cac|auricchio salamini|preal\w* foglie|^latticini)', 'Formaggi vari', 'associa', null),
 (10, '(porch\.montagna)', 'Porchetta', 'associa', null),
 (11, '^conf\. (albic|cilie|frago|pesca)', 'Confetture monodose', 'associa', null),
 (12, '(kikkoman|ponti glassa|tabasco|wasabi|pesto|rana sugo|alghe sushi|nori)', 'Salse e condimenti', 'associa', null),
 (13, '(lupini)', 'Lupini', 'associa', null),
 (14, '(fil\.alici)', 'Acciughe', 'associa', null),
 (15, '(aglione|bio aglio|alcenero bio aglio)', 'Aglio', 'associa', null),
 (16, '^radicchio', 'Radicchio', 'associa', null),
 (17, '^star 10 dadi', 'Dado', 'associa', null),
 (18, '(merluzzo|salmone|salmore)', 'Pesce surgelato', 'associa', null),
 (19, '^slx vsk', 'Frutti di bosco', 'associa', null),
 (20, '^slx misto funghi', 'funghi', 'associa', null),
 (21, '(cervellatin)', 'Carne suina', 'associa', null),
 (22, '^sals\.', 'Salsiccia', 'associa', null),
 (23, '.', 'Cornetti e dolci da colazione surgelati', 'associa', 'SUAVIMAR%'),
 (24, '^(pizza|panini|pizz)', 'Pizze, panini e salati surgelati', 'associa', 'PROGETTO ALPHA%'),
 (25, '.', 'Cornetti e dolci da colazione surgelati', 'associa', 'PROGETTO ALPHA%'),
 (26, '.', 'Prodotti senza glutine da banco', 'associa', 'FI.GE%'),
 (27, '.', 'Basi per gelato', 'associa', 'GELINOVA%'),
 (28, '(ciocc\.crema|cioccolato crema|pastry cioccolato)', 'Creme da farcitura', 'associa', null),
 (29, '^tappi mignon|^(tappi celesti|tappi s\. rosa)', 'Basi pronte per pasticceria', 'associa', null),
 (30, '(zuppa inglese|pani di mandorla|torroni|cassatina|babà|babà|biancamela|guappa)', 'Dolci e semilavorati pronti', 'associa', null),
 (31, '^pannacrema caffe', 'Panna', 'associa', null),
 (32, '^nocciola laurus', 'Nocciole', 'associa', null),
 (33, '^pasta per pizza', 'Pasta per pizza', 'associa', null),
 (34, '^prosciutto granbiscotto', 'Prosciutto cotto', 'associa', null),
 (35, '(olive|denocciolate)', 'Olive', 'associa', 'Miraglia%'),
 (36, '(capperi)', 'Capperi al sale', 'associa', 'Miraglia%'),
 (37, '^(zucchero)', 'Zucchero semolato', 'associa', 'GRANZUCCHERI%'),
 (38, '^dolcificante', 'Dolcificante', 'associa', 'GRANZUCCHERI%'),
 (39, '(cantalupo|melone)', 'Melone', 'associa', 'VARRIALE%'),
 (40, '^cetrioli', 'Cetrioli', 'associa', 'VARRIALE%'),
 (41, '^ciliegie', 'ciliegia', 'associa', 'VARRIALE%'),
 (42, '^kiwi', 'Kiwi', 'associa', 'VARRIALE%'),
 (43, '^pomodori', 'Pomodori', 'associa', 'VARRIALE%'),
 (44, '^uva', 'Uva', 'associa', 'VARRIALE%'),
 (45, '^salt/panuozzo|^476 - panuozzo', 'Pane', 'associa', null),
 (46, '^anicini', 'Biscotti', 'associa', null),
 (47, '^lievitas', 'Lievito chimico', 'associa', null),
 (48, '^arata crema di ricotta', 'ricotta zuccherata', 'associa', null),
 (49, '^cacao extra', 'cacao', 'associa', null),
 (50, '^confettura arance', 'Confettura di arance', 'associa', null),
 (51, '^passata oro (amarena|frutti)', 'Passata di frutta', 'associa', null),
 (52, '(caffe. al ginseng|caffe. ginseng|kamo k2|miscela morbido|crema caffe)', 'caffè', 'associa', null),
 (53, '(chai vanilla|golden latte|matcha latte)', 'Tè e tisane', 'associa', null),
 (54, '^orzo bio', 'Orzo solubile', 'associa', null),
 (55, '(code d.aragosta mignon da kg|frolle mignon|ricce mignon|tappi mignon)', 'Basi pronte per pasticceria', 'associa', null),
 (56, '(ricotta)', 'Ricotta', 'associa', null),
 (57, '^albume', 'Albumi', 'associa', null),
 (58, '^pelatone', 'Pomodori pelati', 'associa', null),
 (59, '^fragoline', 'Fragole', 'associa', null)) v(ord, pattern, nome, azione, fornitore)
on conflict (gruppo, ord) do nothing;

insert into public.nomi_nostri (nome, creato_da)
select distinct r.nome, 'regole 18/11/2026' from public.lotti_regole_associazione r
where r.gruppo = 5 and r.azione = 'associa'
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
  join public.lotti_regole_associazione r on r.gruppo = 5 and a.descrizione ~* r.pattern and (r.fornitore is null or s.denominazione ilike r.fornitore)
  where a.stato = 'da_associare'
  order by a.id, r.ord
)
update public.articoli_fornitore a
   set stato = case when m.azione = 'escludi' then 'escluso' else 'associato' end,
       nome_nostro_id = case when m.azione = 'escludi' then null else (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = lower(m.nome) order by n.creato_il limit 1) end,
       deciso_il = now(),
       deciso_da = case when m.azione = 'escludi' then 'esclusione per regole 18/11/2026 (gruppo 5: carta, cliché, vino)'
                        else 'associazione per regole 18/11/2026 (gruppo 5, ultimi)' end
  from m
 where a.id = m.id;
