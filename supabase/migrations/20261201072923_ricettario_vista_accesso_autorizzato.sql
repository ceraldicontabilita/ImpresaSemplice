-- Le policy delle tabelle ricette e ingredienti valgono anche sulla vista.
alter view public.ricette_elenco set (security_invoker = true);
