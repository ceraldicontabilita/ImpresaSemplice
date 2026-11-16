-- Anche i documenti Word (.docx) e i file di testo (.txt) entrano nella lettura di drive-leggi-altri.
create or replace view public.altri_da_leggere with (security_invoker = true) as
select i.drive_id, i.nome, i.dimensione,
  case when lower(i.nome) like '%.eml' then 'eml' when lower(i.nome) like '%.csv' then 'csv'
       when lower(i.nome) like '%.docx' then 'docx' when lower(i.nome) like '%.txt' then 'txt' else 'excel' end tipo
from public.drive_inventario i
where not i.e_cartella and lower(i.nome) ~ '\.(eml|xlsx|xls|xlsm|csv|docx|txt)$' and i.dimensione <= 5000000
  and not exists (select 1 from public.drive_pdf x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_file x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_altri x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.drive_immagini x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.documenti_posizioni x where x.drive_id = i.drive_id)
  and not exists (select 1 from public.altri_errori e where e.drive_id = i.drive_id and e.tentativi >= 3);
