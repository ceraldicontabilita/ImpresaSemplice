-- Lo storico prezzi è chiamato solo dalla funzione storico-prezzi con il ruolo di servizio.
grant execute on function public.storico_prezzi_coda(integer) to service_role;
grant execute on function public.storico_prezzi_leggi_xml(uuid, text) to service_role;
