update public.fornitori_anagrafica a
set email = 'info@big-food.it',
    aggiornato_il = now(),
    aggiornato_da = 'contatto generale del fornitore: https://www.big-food.it/chi-siamo/'
from public.soggetti s
where a.soggetto_id = s.id and s.paese = 'IT' and s.partita_iva = '06356400637'
  and a.partita_iva = s.partita_iva and nullif(btrim(a.email), '') is null
  and not ('email' = any(coalesce(a.non_applicabile, '{}')));
