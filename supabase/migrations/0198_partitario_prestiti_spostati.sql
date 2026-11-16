-- Bonifici che il prospetto della società chiama prestiti (non stipendi), confermato dal titolare:
-- Valerio 16/03/2023 6.000 € (movimento 6442) e 10.000 € (6443) "acc tfr" / "acc stipendi";
-- Valerio 04/10/2023 2.000 € (6753) "acc tfr";
-- Vincenzo 09/02/2023 3.000 € (3863) "prestito infruttifero in busta paga".
-- Registrati nella pagina "Prestiti personali". Nessuna riga cancellata.

update public.partitario_stipendi
set escluso = true,
    motivo_esclusione = 'prestito (prospetto della società): registrato nella pagina Prestiti personali'
where movimento_id in (6442, 6443, 6753, 3863);
