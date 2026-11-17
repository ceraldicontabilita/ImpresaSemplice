-- 0262: nuovi nomi nostri per gli ingredienti più usati nelle ricette e aggancio degli ingredienti di ricetta (17/11/2026, su richiesta del titolare).
-- 1) Aggancio degli ingredienti di ricetta il cui testo coincide già con un nome nostro esistente.
-- 2) Nuovi nomi nostri (solo se non esistono già, senza distinguere maiuscole).
-- 3) Aggancio degli ingredienti di ricetta alle varianti scritte (es. «tuorli», «tuorli d'uovo» → «Tuorli d'uovo»).
-- Non agganciati di proposito: «farina» e «farina di grano tenero» (00 o 0? da chiedere), «estratto di vaniglia», «scorza di limone», l'acqua (rubinetto),
-- le preparazioni interne («crema pasticcera», «glassa reale»: sono ricette, non prodotti).
-- Nessuna parola di cancellazione.

-- 1) testo uguale a un nome nostro esistente
update public.ricette_ingredienti i
   set nome_nostro_id = n.id
  from public.nomi_nostri n
 where i.nome_nostro_id is null and lower(btrim(i.testo)) = lower(n.nome);

-- 2) nuovi nomi nostri
insert into public.nomi_nostri (nome, creato_da)
select v.nome, 'assistente 17/11/2026 (ingredienti più usati nelle ricette)'
  from (values
    ('Zucchero semolato'), ('Burro'), ('Sale fino'), ('Latte intero'), ('Tuorli d''uovo'), ('Albumi'), ('Parmigiano reggiano'),
    ('Amido di mais'), ('Vaniglia'), ('Vanillina'), ('Gelatina in fogli'), ('Passata di pomodoro'), ('Pomodori pelati'),
    ('Mozzarella'), ('Mozzarella di bufala'), ('Farina di semola'), ('Pangrattato'), ('Maionese'), ('Tonno al naturale'),
    ('Uvetta'), ('Pinoli'), ('Canditi misti'), ('Amarene sciroppate'), ('Biscotti digestive'), ('Bucatini'), ('Olio di semi'),
    ('Aceto di vino bianco'), ('Cannella'), ('Cipolla'), ('Confettura di albicocche'), ('Salame napoletano')
  ) v(nome)
 where not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(v.nome));

-- 3) varianti scritte → nome nostro
with varianti(testo, nome) as (values
  ('zucchero', 'Zucchero semolato'), ('zucchero semolato', 'Zucchero semolato'), ('zucchero per crema', 'Zucchero semolato'),
  ('burro', 'Burro'), ('burro fuso', 'Burro'), ('burro morbido', 'Burro'),
  ('sale', 'Sale fino'), ('sale fino', 'Sale fino'),
  ('latte', 'Latte intero'), ('latte intero', 'Latte intero'),
  ('tuorli', 'Tuorli d''uovo'), ('tuorli d''uovo', 'Tuorli d''uovo'),
  ('albumi', 'Albumi'), ('chiari d''uovo', 'Albumi'),
  ('parmigiano grattugiato', 'Parmigiano reggiano'), ('parmigiano reggiano grattugiato', 'Parmigiano reggiano'), ('parmigiano reggiano', 'Parmigiano reggiano'),
  ('amido di mais', 'Amido di mais'), ('maizena', 'Amido di mais'),
  ('vaniglia', 'Vaniglia'), ('baccello di vaniglia', 'Vaniglia'),
  ('vanillina', 'Vanillina'), ('bustina di vaniglia', 'Vanillina'),
  ('gelatina', 'Gelatina in fogli'),
  ('passata di pomodoro', 'Passata di pomodoro'), ('pomodori pelati', 'Pomodori pelati'),
  ('mozzarella', 'Mozzarella'), ('mozzarella di bufala', 'Mozzarella di bufala'), ('fior di latte a fette', 'fior di latte'),
  ('farina semola', 'Farina di semola'),
  ('farina italiana 00', 'Farina 00'), ('farina di tipo 0', 'farina 0'), ('farina di grano tenero tipo 0', 'farina 0'),
  ('pangrattato', 'Pangrattato'), ('maionese', 'Maionese'), ('tonno al naturale (sgocciolato)', 'Tonno al naturale'),
  ('uvetta', 'Uvetta'), ('pinoli', 'Pinoli'), ('canditi misti', 'Canditi misti'), ('amarene sciroppate', 'Amarene sciroppate'),
  ('biscotti digestive', 'Biscotti digestive'), ('bucatini', 'Bucatini'), ('olio di semi per friggere', 'Olio di semi'),
  ('aceto di vino bianco', 'Aceto di vino bianco'), ('cannella in polvere', 'Cannella'), ('cipolla', 'Cipolla'),
  ('confettura di albicocche', 'Confettura di albicocche'), ('salame napoletano', 'Salame napoletano')
)
update public.ricette_ingredienti i
   set nome_nostro_id = n.id
  from varianti v
  join public.nomi_nostri n on lower(btrim(n.nome)) = lower(v.nome)
 where i.nome_nostro_id is null and lower(btrim(regexp_replace(i.testo, '\s+', ' ', 'g'))) = v.testo;
