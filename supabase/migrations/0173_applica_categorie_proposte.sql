-- Applica le categorie proposte (lette dal testo dei PDF) ai documenti ancora senza categoria.
-- «Tributi vari» non ha una cartella nella vista drive_da_spostare: diventa «Da verificare» (finisce in 90 Da classificare/PDF).
-- Ogni cambio è registrato in categorie_correzioni. Le righe di categorie_proposte senza documento si ignorano. Nessuno spostamento su Drive.
with ap as (
  select d.id, case when p.categoria = 'Tributi vari' then 'Da verificare' else p.categoria end nuova, p.motivo
  from public.categorie_proposte p join public.documenti d on d.id = p.documento_id
  where d.categoria is null and d.tipo = 'da_classificare'),
ins as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select id, null, nuova, 'classificazione dal testo 15/11/2026: ' || coalesce(motivo, '') from ap returning documento_id)
update public.documenti d set categoria = ap.nuova from ap where ap.id = d.id and d.categoria is null;
