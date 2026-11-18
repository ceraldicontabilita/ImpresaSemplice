-- 0341: farina 00 o 0 ricetta per ricetta, proposta confermata dal titolare il 18/11/2026 (promemoria 59).
-- Righe con scritto solo «farina» o «farina di grano tenero» e senza nome nostro:
-- farina 0 per cornetto sfoglia, krapfen, panettone di Milano, pizza parigina, vesuvio; farina 00 per tutte le altre.

update public.ricette_ingredienti i
   set nome_nostro_id = (select n.id from public.nomi_nostri n
                          where lower(btrim(n.nome)) = case
                            when r.nome ilike 'cornetto%sfoglia%' or r.nome ilike 'krapfen%' or r.nome ilike 'panettone di milano%'
                              or r.nome ilike 'pizza parigina%' or r.nome ilike 'vesuvio%' then 'farina 0' else 'farina 00' end
                          order by n.creato_il limit 1)
  from public.ricette r
 where r.id = i.ricetta_id and i.nome_nostro_id is null
   and lower(btrim(i.testo)) in ('farina', 'farina di grano tenero');

update public.promemoria_titolare
   set stato = 'chiuso',
       dettaglio = dettaglio || ' RISPOSTA del 18/11/2026: confermata la proposta. Farina 0 per cornetto sfoglia, krapfen, panettone di Milano, pizza parigina e vesuvio; farina 00 per le altre.'
 where id = 59 and stato = 'aperto';
