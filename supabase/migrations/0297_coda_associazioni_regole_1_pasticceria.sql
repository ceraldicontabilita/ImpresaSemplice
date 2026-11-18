-- 0297: associazione dei prodotti rimasti in coda, gruppo 1 (18/11/2026), su richiesta del titolare («associa i prodotti rimasti in coda»).
-- Regole sull'INIZIO o sul contenuto della descrizione in fattura (mai sul nome del file). Solo fornitori «merce».
-- Stati scritti: «associato» (nome nostro) oppure «escluso» (confezionamento, stampi, colori e decorazioni non commestibili).
-- deciso_da = «regole 18/11/2026 …»: tutto si può cambiare dalla coda (lotti_rimetti_in_coda). Prodotti dubbi: restano in coda.
-- Nessuna parola di cancellazione.

create table if not exists public.lotti_regole_associazione (
  gruppo int not null, ord int not null, pattern text not null, nome text, azione text not null check (azione in ('associa', 'escludi')),
  creato_il timestamptz not null default now(), primary key (gruppo, ord)
);
alter table public.lotti_regole_associazione enable row level security;
create policy lettura_ammessi on public.lotti_regole_associazione for select using ((select public.ammesso()));

insert into public.lotti_regole_associazione (gruppo, ord, pattern, nome, azione)
select 1, v.ord, v.pattern, v.nome, v.azione from (values
 -- confezionamento, stampi, colori, attrezzi: esclusi
 (1, '^\*?(pirottini|sottogeli|fogli in acetato|stampi |cliche|piattini|staccante)', null, 'escludi'),
 -- cioccolato e surrogati
 (2, '(surrogato|goccine mignon di surrogato|scaglietta di surrogato)', 'Surrogato di cioccolato', 'associa'),
 (3, '^(gocce cori|\*?goccine)', 'Gocce di cioccolato', 'associa'),
 (4, '^(chunks|cioccolato bianco|cioccolato trinea|barrette di cioccolato|scaglietta di cioccolato|cover pistacchio|sigarelli)', 'Cioccolato', 'associa'),
 (5, '^(pasta glassatura|la glassa|magic fondant|zucchero fondente)', 'Glassa e fondant', 'associa'),
 (6, '^(topping)', 'Topping', 'associa'),
 -- creme e farciture
 (7, '^(crema (nocciola|super nocciola|farcitura alla nocciola|rio|gianduja|golosella)|golosella|milknut|chococrema)', 'Crema alla nocciola', 'associa'),
 (8, '^(crema pistacchio|rio pistacchio|crema rio tradizione pistacchio)', 'Crema di pistacchio', 'associa'),
 (9, '^crema pasticcera', 'Crema pasticcera', 'associa'),
 (10, '^(crema limone)', 'Crema al limone', 'associa'),
 (11, '^(crema al cacao|crema al caramello|crema pan di stelle|variegato)', 'Creme da farcitura', 'associa'),
 -- zuccheri e dolcificanti
 (12, '^(\(pida\))?(sciroppo di glucosio|glucosio)', 'Glucosio', 'associa'),
 (13, '^destrosio', 'Destrosio', 'associa'),
 (14, '^zucchero in granella', 'Zucchero in granella', 'associa'),
 (140, '^zucchero impalpabile', 'Zucchero a velo', 'associa'),
 -- frutta secca, farine
 (15, '^granella (di )?nocciole|^nocciole jolly', 'Nocciole', 'associa'),
 (16, '^granella (di )?pistacch', 'pistacchio', 'associa'),
 (17, '^mandorle', 'Mandorle', 'associa'),
 (18, '^farina di mandorle', 'Farina di mandorle', 'associa'),
 (19, '^farina di cocco', 'Cocco', 'associa'),
 (20, '^farina panettone', 'Farina 00', 'associa'),
 (21, '^(uva |uvetta)', 'Uvetta', 'associa'),
 -- frutta candita e in sciroppo
 (22, '^(arancia a tondelli|cubetti arancio|scorzone a filetti|scorza palermo|assortimento arcobaleno cubetti)', 'Canditi misti', 'associa'),
 (23, '^albicocche intere.* candite', 'Albicocche candite', 'associa'),
 (24, '^albicocche intere', 'Albicocche allo sciroppo', 'associa'),
 (25, '^amarena', 'Amarene sciroppate', 'associa'),
 (26, '^(viscio|passata di viscio|passata viscio)', 'Visciole', 'associa'),
 (27, '^(confettura albicocca|confettura extra albicocca)', 'Confettura di albicocche', 'associa'),
 (28, '^(passata (oro )?albicocca|gartenland passata albicocca)', 'Passata di albicocca', 'associa'),
 (29, '^(pera|mela cannella|pere a cubetti)', 'Frutta semicandita a cubetti', 'associa'),
 -- uova, latte, panna, lievitanti
 (30, '^(eurovo albume|mist.? plus|tuorlo plus)', 'Uova pastorizzate', 'associa'),
 (31, '^(latte intero concentrato)', 'Latte condensato', 'associa'),
 (32, '^(panna (sculpture|spray)|nuova biancalieve)', 'Panna', 'associa'),
 (33, '^gelatina', 'Gelatina', 'associa'),
 (34, '^(grano cotto)', 'Grano cotto', 'associa'),
 (35, '^(aroma cannella)', 'Cannella', 'associa'),
 (36, '^(aroma vanigliato)', 'aroma vaniglia', 'associa'),
 (37, '^(aroma|essenza)', 'Aromi e essenze', 'associa'),
 (38, '^(mix (cake|africano|da kg|glaxa|golden|yogo)|mix yogo|melange|miglioratore|malto|turbo |farcitop|gelecta|parfait|rinforzo zuppa|pasta (tiramis|insaporente)|pasta reale|model paste|wonder paste|piping jelly)', 'Basi e miglioratori per pasticceria', 'associa'),
 (39, '^(tartelle|tartellette|barchetta frolla|cestini sfoglia|vol au vent|cannoli |scrocchiarella|rolle|tappi per ricce|ciabattina|cigarettes russes)', 'Basi pronte per pasticceria', 'associa'),
 (40, '^(cheesecake|tiramisu|mousse al cioccolato|debic cream cheese)', 'Dolci e semilavorati pronti', 'associa'),
 (41, '^(polpa di|preparato di frutta|maracuja|peach|pineapple|strawberry|watermelon|pasta di arancia|fruffi|golosintese)', 'Polpe e preparati di frutta', 'associa'),
 (42, '^(monodose miele)', 'Miele', 'associa'),
 (43, '^(monodose olio)', 'Olio extravergine', 'associa'),
 (44, '^(monodose aceto)', 'Aceto di vino', 'associa'),
 (45, '^cannellini', 'Fagioli', 'associa'),
 (46, '^(succo di limone)', 'Succo di limone', 'associa'),
 (47, '^\*?(kit assortimento macarons|mezzelune di gelatina|gocce di meringa|croccolosi|assortimento (arcobaleno|dischi|sogg|alberi)|charm|sigillo|placchetta|diavolini|onda autunno|quadrati bianchi|foglia verde|cerchio fondente|griglia tonda)', 'Decorazioni di pasticceria', 'associa'),
 (48, '^colore', 'Coloranti alimentari', 'associa')) v(ord, pattern, nome, azione)
on conflict (gruppo, ord) do nothing;

-- nomi nostri nuovi
insert into public.nomi_nostri (nome, creato_da)
select distinct r.nome, 'regole 18/11/2026' from public.lotti_regole_associazione r
where r.gruppo = 1 and r.azione = 'associa'
  and exists (select 1 from public.articoli_fornitore a join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
              where a.stato = 'da_associare' and a.descrizione ~* r.pattern)
  and not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(r.nome));

with m as (
  select distinct on (a.id) a.id, r.nome, r.azione
  from public.articoli_fornitore a
  join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
  join public.lotti_regole_associazione r on r.gruppo = 1 and a.descrizione ~* r.pattern
  where a.stato = 'da_associare'
  order by a.id, r.ord
)
update public.articoli_fornitore a
   set stato = case when m.azione = 'escludi' then 'escluso' else 'associato' end,
       nome_nostro_id = case when m.azione = 'escludi' then null else (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = lower(m.nome) order by n.creato_il limit 1) end,
       deciso_il = now(),
       deciso_da = case when m.azione = 'escludi' then 'esclusione per regole 18/11/2026 (confezionamento, stampi, colori, decorazioni non commestibili)'
                        else 'associazione per regole 18/11/2026 (gruppo 1, pasticceria)' end
  from m
 where a.id = m.id;
