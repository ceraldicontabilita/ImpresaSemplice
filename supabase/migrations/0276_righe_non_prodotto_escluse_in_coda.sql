-- 0276: esclude subito le righe già in coda che non sono prodotti/ingredienti (famiglie di lotti_non_prodotto, vedi 0275).
-- Tracciabile e reversibile: deciso_da = «esclusione automatica 17/11/2026 (famiglia)». Nessuna cancellazione.
update public.articoli_fornitore
   set stato = 'escluso', nome_nostro_id = null, deciso_il = now(),
       deciso_da = 'esclusione automatica 17/11/2026 (' || public.lotti_non_prodotto(descrizione) || ')'
 where stato = 'da_associare' and public.lotti_non_prodotto(descrizione) is not null;
