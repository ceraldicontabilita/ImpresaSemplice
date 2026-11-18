-- 0303: correzioni dopo il controllo a campione di 70 associazioni per regole del 18/11/2026 (3 errori su 70, tutti corretti qui).
-- «Lupini sal.» (in salamoia) non è salame; «sp.cot.toast» è spalla cotta, non pan carrè; i cannoli Citrolo sono basi pronte, non decorazioni.
-- Nessuna parola di cancellazione.

insert into public.nomi_nostri (nome, creato_da)
select v.nome, 'correzione 18/11/2026' from (values ('Lupini'), ('Prosciutto cotto'), ('Basi pronte per pasticceria')) v(nome)
where not exists (select 1 from public.nomi_nostri n where lower(btrim(n.nome)) = lower(v.nome));

with c(pattern, nome) as (values
  ('^lupini sal\.', 'Lupini'),
  ('^sp\.cot\.toast', 'Prosciutto cotto'),
  ('^citrolo cannolo', 'Basi pronte per pasticceria'))
update public.articoli_fornitore a
   set nome_nostro_id = (select n.id from public.nomi_nostri n where lower(btrim(n.nome)) = lower(c.nome) order by n.creato_il limit 1),
       deciso_il = now(), deciso_da = 'correzione 18/11/2026 (controllo a campione)'
  from c
 where a.descrizione ~* c.pattern and a.deciso_da like '%regole 18/11/2026%';
