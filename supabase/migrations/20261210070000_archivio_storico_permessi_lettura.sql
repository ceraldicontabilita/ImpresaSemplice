-- Le viste dell'archivio storico sono security_invoker: serve il permesso di lettura sulle tabelle (la riga resta protetta da ammesso()).
grant select on public.cassetto_fatture_ricevute, public.prezzi_acquisto_storico, public.prezzi_storico_letture to authenticated;
