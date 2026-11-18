-- 0302: correzione (18/11/2026): l'uva fresca (bianca, nera, rosé, pizzutella) era finita in «Uvetta» per la regola 21 del gruppo 1.
-- Ora è «Uva». L'uvetta sultanina e l'uvetta al rum restano «Uvetta». Nessuna parola di cancellazione.

insert into public.nomi_nostri (nome, creato_da)
select 'Uva', 'correzione 18/11/2026'
where not exists (select 1 from public.nomi_nostri where lower(btrim(nome)) = 'uva');

update public.articoli_fornitore a
   set nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'uva' order by creato_il limit 1),
       deciso_il = now(), deciso_da = 'correzione 18/11/2026 (uva fresca, non uvetta)'
 where a.nome_nostro_id = (select id from public.nomi_nostri where lower(btrim(nome)) = 'uvetta' order by creato_il limit 1)
   and a.descrizione ~* '^uva (bianca|nera|rose|pizzutella|italia)';
