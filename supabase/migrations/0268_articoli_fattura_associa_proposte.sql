-- 0268 (APPLICATA il 17/11/2026 su conferma del titolare: 151 prodotti associati a 22 nomi; gli altri erano già stati associati): associa ai nomi nostri 194 prodotti in fattura (24 nomi, 18 fornitori, 1.596 righe di fattura)
-- scelti con regole prudenti sull'inizio della descrizione e con esclusioni (passata di albicocca, zucchero in bustine, miele monodose, burro in porzioni, panna al salmone...).
-- Prima di applicarla: far confermare l'elenco al titolare (vedi la query di anteprima in fondo). Non toccano i prodotti già associati.
with r(nome, pat, esc) as (values
 ('Uova','^(cat\.? ?a )?uova |eurovo uova|^uova','(?!x)x'),('ricotta zuccherata','^ricotta zuccherat','(?!x)x'),('Ricotta','^ricotta (?!zuccherat)','(?!x)x'),
 ('Strutto','^strutto','(?!x)x'),('Olio di semi','^olio semi','(?!x)x'),('Sale fino','sale (sicilia )?fino|^sale fino','(?!x)x'),('Farina 00','^farina 00','(?!x)x'),
 ('Farina di semola','^semola|^farina .*semola','(?!x)x'),('Panna','^(chef )?panna (ml|da cucina|1000|stand|cucina)','salmone'),('Miele','^miele','monodose|bust'),
 ('Zucchero a velo','zucchero (a )?velo','canna'),('Zucchero semolato','^zucchero (semolato|raf)','bustin'),('Lievito','lievito (di birra|x panific)|lievital','(?!x)x'),
 ('Mascarpone','mascarpone','(?!x)x'),('Passata di pomodoro','^passata .*pomodoro|^passata pomodoro','albicocc'),('Pomodori pelati','^pomodori pelati','(?!x)x'),
 ('Margarina','^marg','(?!x)x'),('Parmigiano reggiano','^parmigiano','(?!x)x'),('Vanillina','^vanillina','(?!x)x'),('Gelatina in fogli','^gelatina.*fogli','(?!x)x'),
 ('Bucatini','bucatini','(?!x)x'),('Pangrattato','pangrattato','(?!x)x'),('Burro','^burro( |$)','porzio'),('fior di latte','^fior di latte','(?!x)x'))
update public.articoli_fornitore a
   set stato = 'associato', nome_nostro_id = n.id, deciso_il = now(), deciso_da = 'proposta assistente 17/11/2026, confermata dal titolare'
  from public.lotti_coda c
  join r on c.descrizione ~* r.pat and c.descrizione !~* r.esc
  join public.nomi_nostri n on lower(n.nome) = lower(r.nome)
 where a.id = c.id and a.stato = 'da_associare';
-- Anteprima (sola lettura): select r.nome, c.fornitore, c.descrizione from public.lotti_coda c join r on c.descrizione ~* r.pat and c.descrizione !~* r.esc order by 1, 2;
