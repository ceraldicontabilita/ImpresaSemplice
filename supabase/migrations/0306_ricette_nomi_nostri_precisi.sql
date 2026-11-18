-- 0306: nomi nostri PRECISI per gli ingredienti più usati delle ricette (18/11/2026), su richiesta del titolare.
-- Regole sul testo dell'ingrediente (tabella ricette_regole_nome_nostro, per tenere traccia); si guardano solo gli ingredienti senza nome nostro.
-- Non toccati di proposito: «farina» e «farina di grano tenero» (00 o 0? da chiedere), preparazioni interne (crema pasticcera, glassa reale,
-- ragù, meringa, pan di spagna, besciamella), liquori e rum, caffè espresso, lievito madre, e i testi che sono frasi di ricetta.
-- Divisi anche i gruppi generici di fattura che servono alle ricette: cioccolato (fondente, bianco, al latte), provolone, scamorza, cream cheese.
-- Nessuna parola di cancellazione.

create table if not exists public.ricette_regole_nome_nostro (
  ord int primary key, pattern text not null, nome text not null, creato_il timestamptz not null default now()
);
alter table public.ricette_regole_nome_nostro enable row level security;
create policy lettura_ammessi on public.ricette_regole_nome_nostro for select using ((select public.ammesso()));

insert into public.ricette_regole_nome_nostro (ord, pattern, nome) values
 (1, '^acqua( (tiepida|fredda|calda|ghiacciata|bollente|sul fuoco|per bagna|per glassa|fredda \(pastella\)))?$', 'Acqua'),
 (2, 'manitoba', 'Farina manitoba'),
 (3, '(farina|di farina).*(00)|^pasta frolla - farina', 'Farina 00'),
 (4, '^farina ("0"|“0”|tipo 0)', 'farina 0'),
 (5, '^farina di riso', 'Farina di riso'),
 (6, '^(semola di grano duro|semolino rimacinato)', 'Farina di semola'),
 (7, '^cioccolato bianco', 'Cioccolato bianco'),
 (8, '^(cioccolato (fondente|per (la )?glassa|7\d|6\d|5\d)|fondente$)', 'Cioccolato fondente'),
 (9, '^cioccolato al latte', 'Cioccolato al latte'),
 (10, '^(fior di latte|mozzarella fior di latte)', 'fior di latte'),
 (11, '^(burro|pasta frolla - burro)', 'Burro'),
 (12, '^pasta frolla - sale', 'Sale fino'),
 (13, '^pasta frolla - tuorlo', 'Tuorli d''uovo'),
 (14, '^pasta frolla - zucchero', 'Zucchero semolato'),
 (15, '^latte condensato', 'Latte condensato'),
 (16, '^yogurt', 'Yogurt'),
 (17, '(philadelphia)', 'Philadelphia'),
 (18, '^cream cheese$', 'Cream cheese'),
 (19, '^provolone', 'Provolone'),
 (20, '^scamorza', 'Scamorza'),
 (21, '^formaggio \(tipo provola', 'Provola'),
 (22, '^pecorino romano', 'Pecorino romano'),
 (23, '^emmental o fontina', 'Formaggi vari'),
 (24, '^panna liquida', 'Panna'),
 (25, '^prosciutto cotto', 'Prosciutto cotto'),
 (26, '^prosciutto (crudo|di parma)', 'Prosciutto crudo'),
 (27, '^guanciale', 'Guanciale'),
 (28, '^pancetta', 'Pancetta'),
 (29, '^speck$', 'Speck'),
 (30, '^soppressata', 'Soppressata'),
 (31, '^ciccioli', 'Ciccioli di maiale'),
 (32, '^(carne macinata|macinato)', 'macinato'),
 (33, '^pomodoro (rosso|fresco|a fette)', 'Pomodori'),
 (34, '^pomodori pelati', 'Pomodori pelati'),
 (35, '^(cubetti di mela|mele )', 'Mele'),
 (36, '^zucca$', 'zucca'),
 (37, '^salvia', 'Salvia'),
 (38, '^scalogno', 'Scalogno'),
 (39, '^cavolfiore', 'Cavolfiore'),
 (40, '^(canditi|frutta candita)', 'Canditi misti'),
 (41, '^capperi', 'Capperi al sale'),
 (42, '^(mandorle dolci in polvere|polvere di mandorl|mandorle toste in granella)', 'Farina di mandorle'),
 (43, '^mandorle', 'Mandorle'),
 (44, '^pistacchio', 'pistacchio'),
 (45, '^granella (di )?nocc', 'Nocciole'),
 (46, '^(pignoli|pinoli)', 'Pinoli'),
 (47, '^uvetta', 'Uvetta'),
 (48, '^marmellata', 'Confettura di albicocche'),
 (49, '^(purea di lampon|polpa di lampone)', 'Polpa di lampone'),
 (50, '^sale grosso', 'Sale grosso'),
 (51, '^sale fino', 'Sale fino'),
 (52, '^noce moscata', 'Noce moscata'),
 (53, '^olio d.oliva', 'Olio di oliva'),
 (54, '^pasta sfoglia', 'Pasta sfoglia'),
 (55, '^pane (tramezzino|in cassetta|toast)', 'pan carrè'),
 (56, '^(pane raffermo|rosetta|pane toscano)', 'Pane'),
 (57, '^gelatina neutra', 'Gelatina'),
 (58, '^glucosio', 'Glucosio'),
 (59, '^amido di mais', 'Amido di mais'),
 (60, '^amido$', 'Amido in polvere'),
 (61, '^cannella$', 'Cannella'),
 (62, '^biscotti savoiardi', 'Savoiardi'),
 (63, '^biscotti secchi', 'Biscotti digestive'),
 (64, '^findus pisell', 'Piselli'),
 (65, '^pangrattato', 'Pangrattato'),
 (66, '^pasta reale', 'Pasta di mandorla'),
 (67, '^concentrato di pomodoro', 'Concentrato di pomodoro'),
 (68, '^marg ', 'Margarina'),
 (69, '^semi di sesamo', 'Semi di sesamo'),
 (70, '^rigatoni o paccheri', 'Pasta secca'),
 (71, '^pisto', 'Aromi e essenze'),
 (72, '^(code di aragosta)', 'Coda d''aragosta 100 g'),
 (73, '^(albume|albumi|chiari|chiare|chiari d)', 'Albumi'),
 (74, '^albumi in polvere', 'Albumi in polvere'),
 (75, '^(pomodoro a fette|pomodoro rosso)', 'Pomodori')
on conflict (ord) do nothing;

insert into public.nomi_nostri (nome, creato_da)
select distinct r.nome, 'ricette 18/11/2026' from public.ricette_regole_nome_nostro r
where exists (select 1 from public.ricette_ingredienti i where i.nome_nostro_id is null and lower(btrim(i.testo)) ~ r.pattern)
  and not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(r.nome));

with m as (
  select distinct on (i.id) i.id, r.nome
  from public.ricette_ingredienti i
  join public.ricette_regole_nome_nostro r on lower(btrim(i.testo)) ~ r.pattern
  where i.nome_nostro_id is null
  order by i.id, case when r.ord = 74 then 0 else r.ord end
)
update public.ricette_ingredienti i
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = lower(m.nome) order by n.creato_il limit 1)
  from m
 where i.id = m.id;

-- gruppi generici di fattura divisi in nomi precisi
insert into public.nomi_nostri (nome, creato_da)
select v.nome, 'ricette 18/11/2026' from (values ('Cioccolato fondente'), ('Cioccolato bianco'), ('Cioccolato al latte'), ('Provolone'), ('Scamorza'), ('Cream cheese')) v(nome)
where not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(v.nome));

update public.articoli_fornitore a
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = 'cioccolato bianco' order by n.creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (cioccolato bianco)'
 where a.nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'cioccolato' order by creato_il limit 1)
   and a.descrizione ~* '(bianco|white)';

update public.articoli_fornitore a
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = 'cioccolato al latte' order by n.creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (cioccolato al latte)'
 where a.nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'cioccolato' order by creato_il limit 1)
   and a.descrizione ~* 'al latte';

update public.articoli_fornitore a
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = 'cioccolato fondente' order by n.creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (cioccolato fondente)'
 where a.nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'cioccolato' order by creato_il limit 1)
   and a.descrizione ~* '(fondente|trinea|barrette)';

update public.articoli_fornitore a
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = 'provolone' order by n.creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (provolone)'
 where a.descrizione ~* 'provolone' and a.deciso_da like '%regole 18/11/2026%';

update public.articoli_fornitore a
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = 'scamorza' order by n.creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (scamorza)'
 where a.descrizione ~* '^scam\.' and a.deciso_da like '%regole 18/11/2026%';

update public.articoli_fornitore a
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = 'cream cheese' order by n.creato_il limit 1),
       deciso_il = now(), deciso_da = 'precisazione 18/11/2026 (cream cheese)'
 where a.descrizione ~* 'cream cheese' and a.deciso_da like '%regole 18/11/2026%';
