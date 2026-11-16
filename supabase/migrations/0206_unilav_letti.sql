-- UNILAV e comunicazioni letti dai PDF ricevuti in posta (assunzioni, proroghe, trasformazioni, recessi in PEC).
-- Una riga per documento. data_fine = fine del contratto indicata nel documento (null = indeterminato o non indicata).
create table if not exists public.unilav_letti (
  id bigserial primary key,
  nominativo text not null,
  documento text not null,
  data_inizio date,
  data_fine date,
  tipologia text,
  orario text,
  data_invio date,
  email_id text,
  nota text,
  creato_il timestamptz not null default now()
);

alter table public.unilav_letti enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'unilav_letti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.unilav_letti for select using ((select ammesso()));
  end if;
end $$;

insert into public.unilav_letti (nominativo, documento, data_inizio, data_fine, tipologia, orario, data_invio, email_id, nota) values
  ('ARIANTE MARCELLA', 'proroga', date '2022-07-12', date '2023-03-31', 'tempo determinato', 'part-time 12 h', date '2022-09-22', '18365836249eeadb', 'nessuna proroga oltre il 31/03/2023 trovata; dimissioni 11/10/2023'),
  ('ARIANTE MARCELLA', 'proroga', date '2024-03-21', date '2024-06-30', 'tempo determinato', 'part-time 8 h', date '2024-03-20', '18e5c95ca00a5a57', 'nessuna proroga oltre il 30/06/2024 trovata; cedolini fino al 08/01/2025'),
  ('ARIANTE MARCELLA', 'dimissioni (PEC)', date '2022-07-12', date '2023-10-11', 'tempo indeterminato', null, date '2023-10-10', '18b1f2219fd1d13c', 'decorrenza 11/10/2023'),
  ('CAROTENUTO ANTONELLA', 'proroga', date '2022-07-12', date '2023-03-31', 'tempo determinato', 'part-time 12 h', date '2022-09-22', '18365836249eeadb', 'nessuna proroga oltre il 31/03/2023 trovata; dimissioni 11/10/2023'),
  ('CAROTENUTO ANTONELLA', 'dimissioni (PEC)', date '2022-07-12', date '2023-10-11', 'tempo indeterminato', null, date '2023-10-10', '18b1f1e87df7bbd2', 'decorrenza 11/10/2023'),
  ('CAROTENUTO ANTONELLA', 'proroga', date '2024-03-21', date '2024-06-30', 'tempo determinato', 'part-time 8 h', date '2024-03-20', '18e5c95ca00a5a57', 'nessuna proroga oltre il 30/06/2024 trovata; cedolini fino al 10/2026 senza altro UNILAV'),
  ('CAPEZZUTO ALESSANDRO', 'trasformazione', date '2024-09-18', null, 'tempo indeterminato', 'tempo pieno dal 01/04/2025', date '2025-05-09', '196b4a963d46bbd7', 'trasformazione da part-time a tempo pieno dal 01/04/2025'),
  ('CASCELLA GIORGIO', 'assunzione', date '2024-11-14', date '2025-02-28', 'tempo determinato', 'part-time 18 h', date '2024-11-13', '1932543612b91899', null),
  ('CASCELLA GIORGIO', 'proroga', date '2024-11-14', date '2025-11-13', 'tempo determinato', 'part-time 18 h', date '2025-02-28', '1954c3250d1f7b1c', 'cedolino di cessazione 04/04/2025: da verificare'),
  ('CELIO OTTAVIO', 'proroga', date '2025-01-08', date '2025-06-30', 'tempo determinato', 'part-time 20 h', date '2025-04-03', '195fb3ff87692f43', 'cedolino di cessazione 30/03/2025: da verificare'),
  ('CERALDI VALERIO', 'trasformazione', date '2022-05-01', null, 'tempo indeterminato', 'part-time 24 h', date '2022-04-29', '180757d9d0e07cc7', 'assunzione 24/12/2015 indeterminato, tempo pieno fino al 30/04/2022'),
  ('CERALDI VINCENZO', 'trasformazione', date '2022-05-01', null, 'tempo indeterminato', 'part-time 24 h', date '2022-04-29', '180757d9d0e07cc7', 'assunzione 24/12/2015 indeterminato, tempo pieno fino al 30/04/2022'),
  ('CHAKIR ABDELILAH', 'assunzione', date '2023-11-25', date '2024-05-24', 'tempo determinato', 'tempo pieno', date '2023-11-24', '18c110c1964fa02e', null),
  ('D''ALMA VINCENZO', 'proroga', date '2020-09-04', date '2022-12-31', 'tempo determinato', '36 h', date '2022-07-26', '182403cd4633f331', 'nessun UNILAV trovato per il rapporto dal 15/07/2023'),
  ('DE SIMONE MARIANO', 'assunzione', date '2025-06-18', date '2025-09-30', 'tempo determinato', 'part-time 20 h', date '2025-06-23', '1979c2a386610e88', null),
  ('GUARINO GIULIANO', 'assunzione', date '2023-11-25', date '2024-05-24', 'tempo determinato', 'part-time 24 h', date '2023-11-24', '18c110c1964fa02e', 'cedolini fino al 24/11/2024: nessuna proroga trovata'),
  ('GUARINO GIULIANO', 'assunzione', date '2024-12-13', date '2025-01-30', 'tempo determinato', 'part-time 24 h', date '2024-12-12', '193ba67d2fa1586e', 'cedolini fino al 10/2026: nessuna proroga trovata'),
  ('IAZZETTA FRANCESCO', 'assunzione', date '2026-07-01', date '2029-06-30', 'apprendistato professionalizzante', 'tempo pieno', date '2026-06-30', '19f1819ee5b9064d', 'data fine = fine periodo formativo'),
  ('LESINA ANGELA', 'assunzione', date '2025-05-06', date '2026-05-05', 'tempo determinato', 'part-time 30 h', date '2025-05-05', '196a011cc72aac8f', null),
  ('LESINA ANGELA', 'trasformazione', date '2025-05-06', null, 'tempo indeterminato', 'part-time 30 h', date '2026-05-07', '19e019e929e384e5', 'trasformazione a tempo indeterminato dal 06/05/2026'),
  ('LIUZZA MARINA', 'assunzione', date '2024-12-13', date '2025-06-12', 'tempo determinato', 'part-time 30 h', date '2024-12-12', '193ba67d2fa1586e', 'cedolini fino al 12/12/2025: nessuna proroga trovata'),
  ('LUBRANO DI DIEGO CRISTIAN', 'proroga', date '2021-11-13', date '2022-09-30', 'tempo determinato', 'part-time 30 h', date '2022-08-05', '1826e4c4ea066063', null),
  ('LUBRANO DI DIEGO CRISTIAN', 'proroga', date '2021-11-13', date '2023-01-31', 'tempo determinato', 'part-time 30 h', date '2022-10-03', '1839d52bc7567816', 'cedolino di febbraio 2023 presente: cessazione 28/02/2023 letta sul cedolino'),
  ('MOSCATO EMANUELE', 'dimissioni (PEC)', date '2012-03-13', date '2026-07-01', 'tempo indeterminato', null, date '2026-06-30', '19f17bb07a3191ce', 'decorrenza 01/07/2026'),
  ('MORRA ANTONIO', 'dimissioni (PEC)', date '2025-01-08', date '2025-03-04', 'tempo determinato', null, date '2025-03-03', '1955d29641e22297', 'decorrenza 04/03/2025'),
  ('POCCI SALVATORE', 'assunzione', date '2025-03-25', null, 'tempo determinato, poi indeterminato dal 01/04/2025', 'part-time 30 h', date '2025-04-03', '195fb3ff87692f43', null),
  ('POCCI SALVATORE', 'dimissioni (PEC)', date '2025-03-25', date '2026-08-31', 'tempo indeterminato', null, date '2026-07-30', '19fb36fdee569ffb', 'decorrenza 31/08/2026'),
  ('POSLIGUA OROSCO WILLIAM MANUEL', 'assunzione', date '2024-01-17', date '2024-03-31', 'tempo determinato', 'part-time 12 h', date '2024-01-16', '18d12c90da32b232', 'nel documento il nome è POSLIGUA OROZCO'),
  ('RUSSO CARMINE', 'assunzione', date '2024-10-11', date '2025-10-10', 'tempo determinato', 'part-time 30 h', date '2024-10-10', '19275a2099165211', null),
  ('RUSSO CARMINE', 'assunzione', date '2025-12-13', date '2026-12-12', 'tempo determinato', 'part-time 30 h', date '2025-12-12', '19b121d4c2edebcb', null),
  ('RUSSO CARMINE', 'dimissioni (PEC)', date '2025-12-13', date '2026-11-01', 'tempo determinato', null, date '2026-10-15', '1a13fa5094fc6aea', 'decorrenza 01/11/2026 (ultimo giorno lavorato 31/10/2026)'),
  ('SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA', 'assunzione', date '2025-06-13', date '2026-06-12', 'tempo determinato', 'part-time 30 h', date '2025-12-12', '19b121d4c2edebcb', 'proroga a 12/06/2026; comunicazione inviata con ritardo'),
  ('SEGRETO FABIO', 'assunzione', date '2023-11-25', date '2024-05-24', 'tempo determinato', 'part-time 24 h', date '2023-11-24', '18c110c1964fa02e', 'cedolino di cessazione 22/12/2023: nessuna comunicazione di recesso trovata'),
  ('SOLLA VINCENZO', 'assunzione', date '2022-10-25', date '2023-04-30', 'tempo determinato', 'tempo pieno 40 h', date '2022-10-24', '184096a5eccefd7d', 'cedolini fino al 18/11/2023: nessuna proroga trovata'),
  ('SOLLA VINCENZO', 'assunzione', date '2023-11-25', date '2024-01-10', 'tempo determinato', 'part-time 24 h', date '2023-11-24', '18c110c1964fa02e', 'cedolini fino al 06/06/2024: nessuna proroga trovata');
