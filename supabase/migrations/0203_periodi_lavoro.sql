-- Periodi di lavoro: un dipendente può avere più rapporti (assunzione -> cessazione, poi nuova assunzione).
-- Letti dai cedolini dal più vecchio al più recente (Nascita ... data assunzione [data cessazione]).
-- Un mese senza cedolino dentro un periodo è "mancante"; fuori dai periodi è "non dovuto".
-- stato: 'letta' = date coerenti con i cedolini; 'da verificare' = date incoerenti o mancanti.
-- Nota: rapporti_lavoro (0202) resta com'è; questa tabella la sostituisce per il calcolo dei mesi.

create table if not exists public.periodi_lavoro (
  id bigserial primary key,
  nominativo text not null,
  assunzione date not null,
  cessazione date,
  primo_cedolino text,
  ultimo_cedolino text,
  stato text not null default 'letta' check (stato in ('letta', 'da verificare')),
  nota text,
  creato_il timestamptz not null default now(),
  unique (nominativo, assunzione)
);

alter table public.periodi_lavoro enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'periodi_lavoro' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.periodi_lavoro for select using ((select ammesso()));
  end if;
end $$;

insert into public.periodi_lavoro (nominativo, assunzione, cessazione, primo_cedolino, ultimo_cedolino, stato, nota) values
  ('ARIANTE MARCELLA', date '2022-07-12', date '2023-10-11', '2023-01', '2023-10', 'letta', null),
  ('ARIANTE MARCELLA', date '2024-03-21', date '2025-01-08', '2024-03', '2025-01', 'letta', null),
  ('CAPEZZUTO ALESSANDRO', date '2017-02-18', date '2023-06-06', '2023-01', '2023-06', 'letta', null),
  ('CAPEZZUTO ALESSANDRO', date '2023-07-15', date '2023-11-13', '2023-07', '2023-11', 'letta', null),
  ('CAPEZZUTO ALESSANDRO', date '2024-09-18', null, '2024-09', '2026-10', 'letta', null),
  ('CAROTENUTO ANTONELLA', date '2022-07-12', date '2023-10-11', '2023-01', '2023-10', 'letta', null),
  ('CAROTENUTO ANTONELLA', date '2024-03-21', null, '2024-03', '2026-10', 'letta', null),
  ('CASCELLA GIORGIO', date '2024-11-14', date '2025-04-04', '2024-11', '2025-04', 'letta', null),
  ('CELIO OTTAVIO', date '2025-01-08', date '2025-03-30', '2025-01', '2025-03', 'letta', null),
  ('CERALDI ANTONIETTA', date '2024-04-20', null, '2024-04', '2026-10', 'letta', null),
  ('CERALDI VALERIO', date '2015-12-24', date '2024-01-04', '2023-01', '2024-01', 'da verificare', 'cessazione letta sul cedolino di gennaio 2024; si sovrappone al rapporto che inizia il 01/01/2024: verificare se è un rinnovo'),
  ('CERALDI VALERIO', date '2024-01-01', null, '2024-02', '2026-10', 'letta', 'inizio letto dai cedolini di febbraio 2024'),
  ('CERALDI VINCENZO', date '2015-12-24', date '2024-01-05', '2023-01', '2024-01', 'da verificare', 'cessazione letta sul cedolino di gennaio 2024; si sovrappone al rapporto che inizia il 01/01/2024: verificare se è un rinnovo'),
  ('CERALDI VINCENZO', date '2024-01-01', null, '2024-02', '2026-10', 'letta', 'inizio letto dai cedolini di febbraio 2024'),
  ('CHAKIR ABDELILAH', date '2023-11-25', date '2024-05-24', '2023-11', '2024-05', 'letta', null),
  ('D''ALMA VINCENZO', date '2020-09-04', date '2022-12-31', '2023-01', '2023-01', 'da verificare', 'cedolino di gennaio 2023 con cessazione 31/12/2022'),
  ('D''ALMA VINCENZO', date '2023-07-15', date '2024-06-13', '2023-07', '2024-06', 'letta', null),
  ('DE SIMONE MARIANO', date '2025-06-18', date '2025-09-30', '2025-06', '2025-09', 'letta', null),
  ('DI STASIO SALVATORE', date '2025-03-25', date '2025-04-02', '2025-03', '2025-04', 'letta', null),
  ('DIAS MAHATHELGE KRIS', date '2021-03-06', date '2024-12-12', '2023-01', '2024-12', 'letta', null),
  ('GUARINO GIULIANO', date '2023-11-25', date '2024-11-24', '2023-11', '2024-11', 'letta', null),
  ('GUARINO GIULIANO', date '2024-12-13', null, '2024-12', '2026-10', 'letta', null),
  ('IACOVELLI EMANUELE', date '2023-07-15', date '2023-11-08', '2023-07', '2023-11', 'letta', null),
  ('IAZZETTA FRANCESCO', date '2026-07-01', null, '2026-07', '2026-10', 'letta', null),
  ('LESINA ANGELA', date '2025-05-06', null, '2025-05', '2026-10', 'letta', null),
  ('LIUZZA MARINA', date '2021-03-06', date '2023-06-08', '2023-01', '2023-06', 'letta', null),
  ('LIUZZA MARINA', date '2024-12-13', date '2025-12-12', '2024-12', '2025-12', 'letta', null),
  ('LUBRANO DI DIEGO CRISTIAN', date '2021-11-13', date '2023-02-28', '2023-01', '2023-02', 'letta', null),
  ('MORRA ANTONIO', date '2025-01-08', date '2025-03-04', '2025-01', '2025-03', 'letta', null),
  ('MOSCATO EMANUELE', date '2012-03-13', date '2026-07-01', '2023-01', '2026-08', 'da verificare', 'cessazione letta sul cedolino di agosto 2026 (01/07/2026); luglio 2026 senza cedolino: verificare'),
  ('MUROLO MARIO', date '2024-11-20', null, '2024-11', '2025-10', 'da verificare', 'nessuna cessazione letta; cedolini fermi a ottobre 2025, nuovo rapporto da novembre 2025'),
  ('MUROLO MARIO', date '2025-11-26', null, '2025-11', '2026-10', 'letta', null),
  ('PARISI ANTONIO', date '2019-09-26', null, '2023-01', '2026-10', 'letta', null),
  ('POCCI SALVATORE', date '2025-03-25', date '2026-08-31', '2025-03', '2026-08', 'letta', null),
  ('POSLIGUA OROSCO WILLIAM MANUEL', date '2024-01-17', date '2024-03-31', '2024-01', '2024-03', 'letta', null),
  ('RUSSO CARMINE', date '2024-10-11', date '2025-10-10', '2024-10', '2025-10', 'letta', null),
  ('RUSSO CARMINE', date '2025-12-13', date '2026-10-31', '2025-12', '2026-10', 'letta', null),
  ('SANKAPALA ARACHCHILAGE JANANIE AYACHANA DISSANAYAKA', date '2025-06-13', date '2026-06-12', '2025-06', '2026-06', 'letta', null),
  ('SEGRETO FABIO', date '2023-11-25', date '2023-12-22', '2023-11', '2023-12', 'letta', null),
  ('SOLLA VINCENZO', date '2022-10-25', date '2023-11-18', '2023-01', '2023-11', 'letta', null),
  ('SOLLA VINCENZO', date '2023-11-25', date '2024-06-06', '2023-12', '2024-06', 'letta', null),
  ('TAIANO LUIGI', date '2020-10-09', null, '2023-01', '2026-10', 'letta', null),
  ('VESPA VINCENZO', date '2015-07-22', null, '2023-01', '2026-10', 'letta', null)
on conflict (nominativo, assunzione) do nothing;
