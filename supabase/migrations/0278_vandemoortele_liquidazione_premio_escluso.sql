-- 0278: la riga «LIQUIDAZ EX DA PFA 3% OBJ 2025» (Vandemoortele) è un premio/liquidazione, non un prodotto: esclusa dalla coda.
update public.articoli_fornitore
   set stato = 'escluso', nome_nostro_id = null, deciso_il = now(), deciso_da = 'esclusione automatica 17/11/2026 (premio/liquidazione)'
 where stato = 'da_associare' and descrizione ilike 'LIQUIDAZ%';
