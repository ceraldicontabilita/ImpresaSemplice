-- 0366: «Documenti personali»: i documenti del personale che non appartengono a una persona (19/11/2026).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Nessuna parola di cancellazione.
-- Sono i documenti della categoria «Personale - …» in cui non compare il codice fiscale di nessun collaboratore:
-- prospetti riepilogativi della società, QR code delle presenze, curriculum di candidati, contratti di servizio. Non si cercano nomi nel testo.
create or replace view public.documenti_senza_persona with (security_invoker = true) as
select d.id as documento_id, d.categoria, d.anno_riferimento, d.nome_file, d.creato_il,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = d.id order by x.id limit 1) as drive_id
  from public.documenti d
 where d.categoria like 'Personale - %'
   and not exists (select 1 from public.documenti_persone dp where dp.documento_id = d.id);
