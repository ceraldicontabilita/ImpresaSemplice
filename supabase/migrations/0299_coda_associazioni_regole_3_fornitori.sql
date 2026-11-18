-- 0299: associazione dei prodotti rimasti in coda, gruppo 3 (18/11/2026): Fiorentino (dispensa), Fazzari (pasticceria),
-- I Cozzolino (frutta e verdura: la descrizione comincia con il nome del prodotto, poi il lotto) e Domori (tè e tisane).
-- La tabella delle regole ha ora un filtro facoltativo sul fornitore (colonna fornitore). Stesso metodo di 0297.
-- Nessuna parola di cancellazione.

alter table public.lotti_regole_associazione add column if not exists fornitore text;

insert into public.lotti_regole_associazione (gruppo, ord, pattern, nome, azione, fornitore)
select 3, v.ord, v.pattern, v.nome, v.azione, v.fornitore from (values
 -- Fazzari: imballi e stampi
 (1, '^(alcas vaschetta|cartonplastica|coperchio mini medoro|mini medoro|piatti |piattino|pirottni|zuccotti|cresco form stac)', null, 'escludi', 'FAZZARI%'),
 (2, '^(ddt n)', null, 'escludi', 'I COZZOLINO%'),
 (3, '^teiera', null, 'escludi', 'DOMORI%'),
 -- Domori
 (4, '.', 'Tè e tisane', 'associa', 'DOMORI%'),
 -- Fiorentino
 (10, '^amido', 'Amido in polvere', 'associa', null),
 (11, '^carciofi', 'Carciofi', 'associa', null),
 (12, '^crema cucina', 'Panna', 'associa', null),
 (13, '^(dececco|divella|pasta (de ?cecco|divella|f/spec))', 'Pasta secca', 'associa', null),
 (14, '^(fag\.|fagioli)', 'Fagioli', 'associa', null),
 (15, '^farina 0/m', 'farina 0', 'associa', null),
 (16, '^farina sinfonie', 'Farina manitoba', 'associa', null),
 (17, '^(fil di alici|filetti acciughe)', 'Acciughe', 'associa', null),
 (18, '^funghi', 'funghi', 'associa', null),
 (19, '^mais', 'Mais', 'associa', null),
 (20, '^mayonese', 'Maionese', 'associa', null),
 (21, '^olio di girasole', 'Olio di semi', 'associa', null),
 (22, '^olio di oliva', 'Olio di oliva', 'associa', null),
 (23, '^(pass\.pomodori|passata di pomodori|passata pomodori)', 'Passata di pomodoro', 'associa', null),
 (24, '^pomodorini', 'Pomodorini', 'associa', null),
 (25, '^pepe nero', 'Pepe', 'associa', null),
 (26, '^riso', 'Riso', 'associa', null),
 (27, '^sale ', 'Sale grosso', 'associa', null),
 (28, '^tonno', 'tonno', 'associa', null),
 (29, '^zucchero (extraf|superfine|zefiro|semolato)', 'Zucchero semolato', 'associa', null),
 (30, '^zucchero granella', 'Zucchero in granella', 'associa', null),
 -- Fazzari
 (40, '^(ambrosio cubetti|ambrosio frutta mista)', 'Canditi misti', 'associa', null),
 (41, '^(amarene candite|cesarin amarena|tuttamarena)', 'Amarene sciroppate', 'associa', null),
 (42, '^(ambrosio viscio|farcitura viscio)', 'Visciole', 'associa', null),
 (43, '^apicoltura vangelisti miele', 'Miele', 'associa', null),
 (44, '^(cacao amaro|pernigotti cacao|perugina cacao)', 'cacao', 'associa', null),
 (45, '^cannella in bustine', 'Cannella', 'associa', null),
 (46, '^cavallaro ricotta', 'Ricotta', 'associa', null),
 (47, '^chiarolla mandorle', 'Mandorle', 'associa', null),
 (48, '^(covercream|nobel avorio|glassa cioccolato|pregel covermax)', 'Glassa e fondant', 'associa', null),
 (49, '^(crema farcitura nocciola|nocciolata|premier nocciola|master martini caravella gran nocciola)', 'Crema alla nocciola', 'associa', null),
 (50, '^master martini caravella gran pistacchio', 'Crema di pistacchio', 'associa', null),
 (51, '^dia colorante', 'Coloranti alimentari', 'associa', null),
 (52, '^(dia aroma|dia specialita|pisto aromatico|pregel pastaroma)', 'Aromi e essenze', 'associa', null),
 (53, '^fazzari granella di nocciole', 'Nocciole', 'associa', null),
 (54, '^fazzari granella di pistacchi', 'pistacchio', 'associa', null),
 (55, '^irca scaglietta surro', 'Surrogato di cioccolato', 'associa', null),
 (56, '^perugina asso fondente', 'Cioccolato', 'associa', null),
 (57, '^molino scoppettuolo semola', 'Farina di semola', 'associa', null),
 (58, '^(pregel semfreddo|salgar pronto gel)', 'Basi e miglioratori per pasticceria', 'associa', null),
 (59, '^salgar passata', 'Passata di albicocca', 'associa', null),
 (60, '^sicao pepite', 'Gocce di cioccolato', 'associa', null),
 (61, '^(siculo sugno cannoli|la palermitana cannoli|vannoli mignon|citrolo sigarette)', 'Basi pronte per pasticceria', 'associa', null),
 -- Cozzolino (frutta e verdura)
 (70, '^ananas', 'Ananas', 'associa', 'I COZZOLINO%'),
 (71, '^anguria', 'Anguria', 'associa', 'I COZZOLINO%'),
 (72, '^arance', 'Arance', 'associa', 'I COZZOLINO%'),
 (73, '^banane', 'Banane', 'associa', 'I COZZOLINO%'),
 (74, '^basilico', 'Basilico', 'associa', 'I COZZOLINO%'),
 (75, '^(cavoli|verza)', 'Cavoli', 'associa', 'I COZZOLINO%'),
 (76, '^cetrioli', 'Cetrioli', 'associa', 'I COZZOLINO%'),
 (77, '^(clementine|mandarini)', 'Mandarini', 'associa', 'I COZZOLINO%'),
 (78, '^fragol', 'Fragole', 'associa', 'I COZZOLINO%'),
 (79, '^(frutti di bosco|lamponi)', 'Frutti di bosco', 'associa', 'I COZZOLINO%'),
 (80, '^(ins\.iceberg|insalatona|lattuga|misticanza)', 'Insalata', 'associa', 'I COZZOLINO%'),
 (81, '^kiwi', 'Kiwi', 'associa', 'I COZZOLINO%'),
 (82, '^limoni', 'Limoni', 'associa', 'I COZZOLINO%'),
 (83, '^mele ', 'Mele', 'associa', 'I COZZOLINO%'),
 (84, '^melone', 'Melone', 'associa', 'I COZZOLINO%'),
 (85, '^menta', 'Menta', 'associa', 'I COZZOLINO%'),
 (86, '^pere ', 'Pere', 'associa', 'I COZZOLINO%'),
 (87, '^pomodori', 'Pomodori', 'associa', 'I COZZOLINO%'),
 (88, '^prugne', 'Prugne', 'associa', 'I COZZOLINO%'),
 (89, '^radicchio', 'Radicchio', 'associa', 'I COZZOLINO%'),
 (90, '^rucola', 'rucola', 'associa', 'I COZZOLINO%'),
 (91, '^scarola', 'Scarola', 'associa', 'I COZZOLINO%'),
 (92, '^zenzero', 'Zenzero', 'associa', 'I COZZOLINO%')) v(ord, pattern, nome, azione, fornitore)
on conflict (gruppo, ord) do nothing;

insert into public.nomi_nostri (nome, creato_da)
select distinct r.nome, 'regole 18/11/2026' from public.lotti_regole_associazione r
where r.gruppo = 3 and r.azione = 'associa'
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
  join public.lotti_regole_associazione r on r.gruppo = 3 and a.descrizione ~* r.pattern and (r.fornitore is null or s.denominazione ilike r.fornitore)
  where a.stato = 'da_associare'
  order by a.id, r.ord
)
update public.articoli_fornitore a
   set stato = case when m.azione = 'escludi' then 'escluso' else 'associato' end,
       nome_nostro_id = case when m.azione = 'escludi' then null else (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = lower(m.nome) order by n.creato_il limit 1) end,
       deciso_il = now(),
       deciso_da = case when m.azione = 'escludi' then 'esclusione per regole 18/11/2026 (gruppo 3: imballi, stampi, DDT, teiera)'
                        else 'associazione per regole 18/11/2026 (gruppo 3, fornitori)' end
  from m
 where a.id = m.id;
