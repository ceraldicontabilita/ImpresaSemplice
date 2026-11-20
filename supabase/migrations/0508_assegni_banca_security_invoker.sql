-- 0508: dopo il rifacimento della vista assegni_banca (0507) si rimette l'opzione security_invoker = true (la vista legge con i permessi di chi la usa).
alter view public.assegni_banca set (security_invoker = true);
