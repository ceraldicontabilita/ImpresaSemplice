-- 0260: il prezzo del listino Acquaviva/Vandemoortele è per pezzo (o per kg), non per cartone: il cartone è nella colonna unita_ordine (es. 62 PZ). Corretta la fonte scritta in 0254.
update public.listini_fornitori
   set fonte = 'Listino Acquaviva/Vandemoortele 2026 (pacchetto Lotti 13/11/2026): prezzo per pezzo (o per kg per i prodotti venduti a peso); il cartone è indicato in «unità ordine»; IVA come da listino'
 where fornitore_key = 'acquaviva_vdm_2026';
