-- 0360: il fac-simile F24 INAIL (ditta 18506582) è della società (risposta del titolare, 19/11/2026).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Nessuna parola di cancellazione.
update public.documenti set categoria = 'INAIL - comunicazioni'
 where id = '41dd5f7d-03b7-49f4-ac63-ec6f5e04a5bd' and categoria is null;
insert into public.categorie_correzioni (documento_id, da, a, motivo)
select '41dd5f7d-03b7-49f4-ac63-ec6f5e04a5bd'::uuid, 'senza categoria', 'INAIL - comunicazioni', 'Fac-simile F24 INAIL (ditta 18506582): il titolare ha detto che è della società'
where not exists (select 1 from public.categorie_correzioni c where c.documento_id = '41dd5f7d-03b7-49f4-ac63-ec6f5e04a5bd' and c.a = 'INAIL - comunicazioni');
update public.drive_pdf set spostato_il = null, spostato_in = null, tentativi_spostamento = 0, errore_spostamento = null
 where drive_id = '1eQfSv29z4zy8pmxbso1f19PpAVimaUUD' and spostato_il is null;
