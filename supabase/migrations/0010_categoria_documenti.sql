-- Tutti i PDF del Drive entrano nel database (con testo e riferimenti), poi si riconoscono per tipo.
-- categoria null = non ancora riconosciuto: il file NON si sposta finché non lo è,
-- così i PDF non finiscono tutti in un unico mucchio «da classificare».
-- categoria 'altro' = guardato e non riconosciuto: va in «Conservati da classificare/PDF».
alter table public.documenti add column categoria text, add column anno_riferimento integer;

create or replace view public.drive_da_spostare as
with f as (
  select 'xml' as coda, drive_id, nome, esito, tentativi_spostamento from public.drive_file
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf', drive_id, nome, esito, tentativi_spostamento from public.drive_pdf
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
), d as (
  select f.*, doc.id as documento_id, doc.tipo, doc.esito_lettura, doc.categoria, doc.anno_riferimento,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
), dest as (
  select coda, drive_id, nome, documento_id, tentativi_spostamento,
    case
      when esito in ('copia', 'gia_presente') or not originale then 'Copie da eliminare/Copie identiche'
      when esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
      when esito_lettura = 'letto' and tipo = 'fattura_xml' then
        (select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::int
         from public.fatture fa where fa.documento_id = d.documento_id)
      when esito_lettura = 'letto' and tipo = 'corrispettivo_xml' then
        (select 'Corrispettivi/' || extract(year from c.data)::int from public.corrispettivi c where c.documento_id = d.documento_id)
      when esito_lettura = 'letto' and tipo = 'estratto_conto' then
        (select 'Estratti conto/' || min(co.banca) || ' ' || right(min(co.iban), 4)
         from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
      when esito_lettura = 'conservato' and tipo = 'estratto_conto' then 'Conservati da classificare/Estratti che non quadrano'
      when esito_lettura = 'conservato' and tipo = 'corrispettivo_xml' then 'Conservati da classificare/Corrispettivi non letti'
      when esito_lettura = 'conservato' and coda = 'xml' then 'Conservati da classificare/XML'
      -- PDF: si sposta solo quando il tipo e' riconosciuto
      when esito_lettura = 'conservato' and categoria = 'altro' then 'Conservati da classificare/PDF'
      when esito_lettura = 'conservato' and categoria is not null then
        'Documenti/' || categoria || coalesce('/' || anno_riferimento, '/Senza anno')
    end as destinazione
  from d
)
select coda, drive_id, nome, documento_id, destinazione, tentativi_spostamento from dest where destinazione is not null;
revoke all on public.drive_da_spostare from anon, authenticated;

-- Elenco di tutti i PDF del Drive (azione inventario_tutti del lettore), un giro al minuto finché non è completo.
select cron.schedule('inventario-pdf', '* * * * *',
  $$select public.avvia_estratti('inventario_tutti', 1) where not exists (select 1 from public.impostazioni where chiave='drive_pdf_tutti_inventario_completato')$$);
