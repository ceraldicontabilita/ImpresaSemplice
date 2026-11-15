-- Le copie restano nel database: si segnano soltanto (nessuna cancellazione, nessuno spostamento).
-- ruolo = originale | copia identica | stesso documento, file diverso | scansione senza testo | copia di cortesia
alter table public.drive_pdf add column if not exists ruolo text;
alter table public.drive_file add column if not exists ruolo text;
update public.drive_pdf set ruolo = case
  when spostato_in like '99 Copie da eliminare/Copie identiche%' or esito in ('copia', 'gia_presente') then 'copia identica'
  when spostato_in like '99 Copie da eliminare/Stesso documento%' then 'stesso documento, file diverso'
  when spostato_in like '99 Copie da eliminare/Scansioni senza testo%' then 'scansione senza testo'
  when spostato_in like '99 Copie da eliminare/Fatture di cortesia%' then 'copia di cortesia'
  when spostato_in like '99 Copie da eliminare%' then 'copia (altro)'
  else 'originale' end
where ruolo is null;
update public.drive_file set ruolo = case
  when esito in ('copia', 'gia_presente') or spostato_in like '99 Copie da eliminare/Copie identiche%' then 'copia identica'
  when spostato_in like '99 Copie da eliminare%' then 'copia (altro)'
  else 'originale' end
where ruolo is null;
create or replace view public.censimento_drive with (security_invoker = true) as
select 'pdf' tipo, ruolo, count(*) file, count(distinct md5) impronte_diverse from public.drive_pdf group by ruolo
union all
select 'altri file', ruolo, count(*), count(distinct md5) from public.drive_file group by ruolo;
