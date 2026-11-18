-- 0298: associazione dei prodotti rimasti in coda, gruppo 2 (18/11/2026): pasticceria di Rondinella e alimentari comuni
-- (burro, latte, formaggi, salumi, pasta, uova, verdure) di AP Commerciale e G.I.A.L. Stesso metodo di 0297 (tabella lotti_regole_associazione).
-- Esclusi i non alimentari (borse, stampi, carta, prodotti per la persona). Restano in coda i prodotti dubbi e i prodotti da rivendita
-- (merendine, snack, yogurt singoli, carni a taglio): decide il titolare.
-- Nessuna parola di cancellazione.

insert into public.lotti_regole_associazione (gruppo, ord, pattern, nome, azione)
select 2, v.ord, v.pattern, v.nome, v.azione from (values
 (1, '^\*?(borsa |busta 22x50|slx borsa|proraso|ob spazzolino|series gel|splendeo|aristea cucchiaini|bocchetta|carta (camoscina|velina)|merletti|piatti (oro|ricci)|pergamin|rocchetta|ruoti per pastiera|stampo|zuccotto|zuccottini|palettine|monoporzion|form stac|pirottin|succo 3x200)', null, 'escludi'),
 (2, '^(amido in polvere)', 'Amido in polvere', 'associa'),
 (3, '^(bagna|est\.zuppa|pisto extra)', 'Aromi e essenze', 'associa'),
 (4, '^(danik|olva|plaia|florida pasta cacao|lilly neutro|joybase|glob sfoglia|gran diamante sfoglia|pasta viennese|monte bianco)', 'Basi e miglioratori per pasticceria', 'associa'),
 (5, '^(caravella gran nocciola|crema spalmabile (a |alla )?nocciola|gran tradizione nocciola|nuppy (piu. )?(crema a )?nocciola|ifs-rio)', 'Crema alla nocciola', 'associa'),
 (6, '^(crema al pistacchio|farcitella al pistacchio|nuppy pistacchio|pannacrema pistacchio)', 'Crema di pistacchio', 'associa'),
 (7, '^(cubetti misti|frutta mista|mandarini interi canditi)', 'Canditi misti', 'associa'),
 (8, '^(preparato cubetti pera|fruttifine pera|pannacrema pera)', 'Polpe e preparati di frutta', 'associa'),
 (9, '^(gocce di (pura )?cioccolata)', 'Gocce di cioccolato', 'associa'),
 (10, '^(scaglietta fondente)', 'Cioccolato', 'associa'),
 (11, '^(mirror|superfondente)', 'Glassa e fondant', 'associa'),
 (12, '^passata di albicocca', 'Passata di albicocca', 'associa'),
 (13, '^pasta di mandorla', 'Pasta di mandorla', 'associa'),
 (14, '^pasta nocciola', 'Pasta di nocciola', 'associa'),
 (15, '^lievito chimico', 'Lievito chimico', 'associa'),
 (16, '^zucca a fette', 'zucca', 'associa'),
 (17, '^zucchero di canna', 'Zucchero di canna', 'associa'),
 (18, '^(sigarette russe|tartallett|barchette mignon)', 'Basi pronte per pasticceria', 'associa'),
 (19, '^spicchi gelatina', 'Decorazioni di pasticceria', 'associa'),
 (20, '^(beppino occelli burro|parmareggio burro|burro g\. ?8)', 'Burro', 'associa'),
 (21, '^(accadi. latte|berna latte fresco|latte (aq|fr|ap)\.|dipiu ap|delait|y\.lat)', 'Latte intero', 'associa'),
 (22, '^(avena drink|avenabarista|mandor\.drink|soia (bevanda|morbido)|soya classic)', 'Bevande vegetali', 'associa'),
 (23, '^(granapadano|gratt\.granb)', 'Grana padano', 'associa'),
 (24, '^(par\.regg|parmareggio fette|formagg\.p\.r)', 'Parmigiano reggiano', 'associa'),
 (25, '^gratt\.pecor', 'Pecorino grattugiato', 'associa'),
 (26, '^(grattug|gratt\.)', 'Formaggio grattugiato', 'associa'),
 (27, '^(hopla|prep\.(spray|vegeta))', 'Panna', 'associa'),
 (28, '^(p\.cotto|prosc\.cotto|golosino prosc)', 'Prosciutto cotto', 'associa'),
 (29, '^(p\.crudo|prosc\.crudo)', 'Prosciutto crudo', 'associa'),
 (30, '^(bresaola|aff\.bresaola)', 'Bresaola', 'associa'),
 (31, '^(pancetta|aff\.pancetta)', 'Pancetta', 'associa'),
 (32, '^(sal\.napoli|salame napoli)', 'Salame napoletano', 'associa'),
 (33, '^(sal\.|salame)', 'Salame', 'associa'),
 (34, '^speck', 'Speck', 'associa'),
 (35, '^guanciale', 'Guanciale', 'associa'),
 (36, '^sottil', 'sottilette', 'associa'),
 (37, '^(yogurt|yma latte e frutta)', 'Yogurt', 'associa'),
 (38, '^(mayonn|heinz maionese)', 'Maionese', 'associa'),
 (39, '^(de cecco|molisana|rummo|russo \d)', 'Pasta secca', 'associa'),
 (40, '^(curti riso|gallo arborio)', 'Riso', 'associa'),
 (41, '^(gallinovo|fontanavec)', 'Uova', 'associa'),
 (42, '^guida fior di latte', 'fior di latte', 'associa'),
 (43, '^cascone provola', 'Provola', 'associa'),
 (44, '^\$?friarielli', 'Friarielli', 'associa'),
 (45, '^aglio fresco', 'Aglio', 'associa'),
 (46, '^limes', 'limes', 'associa'),
 (47, '^zucchine', 'Zucchine', 'associa'),
 (48, '^melanzane', 'Melanzane', 'associa'),
 (49, '^(cirio cannellini)', 'Fagioli', 'associa'),
 (50, '^findus pisell', 'Piselli', 'associa'),
 (51, '^montella ricotta pecora', 'Ricotta di pecora', 'associa'),
 (52, '^pomodoro fiaschetto', 'Pomodorini', 'associa'),
 (53, '^(macinato|mae\.macin|tritato misto)', 'macinato', 'associa'),
 (54, '^salsiccia', 'Salsiccia', 'associa'),
 (55, '^sesamo', 'Semi di sesamo', 'associa'),
 (56, '^(ponti aceto|denigris aceto)', 'Aceto', 'associa'),
 (57, '^olive gigan', 'Olive', 'associa'),
 (58, '^mccain patate', 'Patate', 'associa'),
 (59, '^(iceberg|mista busta|mix allegro)', 'Insalata', 'associa'),
 (60, '^m\.b\.pancarre', 'pan carrè', 'associa')) v(ord, pattern, nome, azione)
on conflict (gruppo, ord) do nothing;

insert into public.nomi_nostri (nome, creato_da)
select distinct r.nome, 'regole 18/11/2026' from public.lotti_regole_associazione r
where r.gruppo = 2 and r.azione = 'associa'
  and exists (select 1 from public.articoli_fornitore a join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
              where a.stato = 'da_associare' and a.descrizione ~* r.pattern)
  and not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(r.nome));

with m as (
  select distinct on (a.id) a.id, r.nome, r.azione
  from public.articoli_fornitore a
  join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
  join public.lotti_regole_associazione r on r.gruppo = 2 and a.descrizione ~* r.pattern
  where a.stato = 'da_associare'
  order by a.id, r.ord
)
update public.articoli_fornitore a
   set stato = case when m.azione = 'escludi' then 'escluso' else 'associato' end,
       nome_nostro_id = case when m.azione = 'escludi' then null else (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = lower(m.nome) order by n.creato_il limit 1) end,
       deciso_il = now(),
       deciso_da = case when m.azione = 'escludi' then 'esclusione per regole 18/11/2026 (non alimentare, imballi, stampi)'
                        else 'associazione per regole 18/11/2026 (gruppo 2, alimentari)' end
  from m
 where a.id = m.id;
