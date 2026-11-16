-- Movimenti dei soci: prestiti personali (società -> soci), rimborsi, finanziamenti dei soci alla società,
-- distribuzioni di utili. Valori dalle tre pagine (Prestiti personali, Prestiti alla società, Distribuzione utili 2023).
-- Le pagine tengono gli importi modificabili nel loro database; questa tabella è la copia per il partitario.

create table if not exists public.movimenti_soci (
  id bigserial primary key,
  socio text not null,
  categoria text not null check (categoria in ('prestito_personale', 'rimborso_prestito', 'finanziamento_socio', 'rimborso_finanziamento', 'distribuzione_utili')),
  data date,
  periodo text,
  causale text,
  importo numeric(12,2) not null check (importo >= 0),
  movimento_id bigint references public.movimenti_banca(id),
  fonte text,
  nota text,
  creato_il timestamptz not null default now()
);

alter table public.movimenti_soci enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'movimenti_soci' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.movimenti_soci for select using ((select ammesso()));
  end if;
end $$;

insert into public.movimenti_soci (socio, categoria, data, periodo, causale, importo, movimento_id, fonte, nota) values
  -- Prestiti personali di Valerio (prospetto della società, senza il 12.950 di luglio 2023 spostato in distribuzione)
  ('CERALDI VALERIO', 'prestito_personale', date '2022-10-20', 'ottobre 2022', 'acc tfr', 5000, 7796, 'prospetto società', null),
  ('CERALDI VALERIO', 'prestito_personale', date '2022-11-18', 'novembre 2022', 'acc stipendi', 10000, 7902, 'prospetto società', null),
  ('CERALDI VALERIO', 'prestito_personale', date '2022-11-25', 'novembre 2022', 'acc stipendi', 8000, 7923, 'prospetto società', null),
  ('CERALDI VALERIO', 'prestito_personale', date '2022-12-27', 'dicembre 2022', 'acc stipendi', 10000, 8014, 'prospetto società', null),
  ('CERALDI VALERIO', 'prestito_personale', date '2023-03-16', 'marzo 2023', 'acc tfr', 6000, 6442, 'prospetto società', null),
  ('CERALDI VALERIO', 'prestito_personale', date '2023-03-16', 'marzo 2023', 'acc stipendi', 10000, 6443, 'prospetto società', null),
  ('CERALDI VALERIO', 'prestito_personale', date '2023-10-04', 'ottobre 2023', 'acc tfr', 2000, 6753, 'prospetto società', null),
  -- Prestito personale di Vincenzo (busta paga)
  ('CERALDI VINCENZO', 'prestito_personale', date '2023-02-09', 'febbraio 2023', 'prestito infruttifero in busta paga', 3000, 3863, 'bonifico 09/02/2023', null),
  -- Rimborsi dei prestiti personali di Valerio (prospetto della società)
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'novembre 2023', 'bonifico alla società', 4500, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'novembre 2023', 'bonifico alla società', 3000, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'dicembre 2023', 'compensazione TFR', 7950.84, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'dicembre 2023', 'trattenute mensili per prestito', 3083.86, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'dicembre 2023', 'rimborso su saldo transazione', 8000, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'dicembre 2023', 'contanti', 4950, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'gennaio 2024', 'contanti', 4950, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'febbraio 2024', 'contanti', 4500, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'marzo 2024', 'contanti', 4500, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'aprile 2024', 'contanti', 4500, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'maggio 2024', 'contanti', 4900, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'giugno 2024', 'contanti', 4500, null, 'prospetto società', null),
  ('CERALDI VALERIO', 'rimborso_prestito', null, 'luglio 2024', 'contanti', 3661.01, null, 'prospetto società', null),
  -- Finanziamenti dei soci alla società
  ('CERALDI VINCENZO', 'finanziamento_socio', null, '2014/2015', 'finanziamento in c/infruttifero (bilancio)', 30000, null, 'bilancio 2014/2015', null),
  ('CERALDI MICHELE', 'finanziamento_socio', date '2020-03-10', 'marzo 2020', 'finanziamento da Michele Ceraldi', 3000, 5256, 'estratto BNL', null),
  ('DA VERIFICARE', 'finanziamento_socio', date '2020-02-11', 'febbraio 2020', 'finanziamento amministratore', 3000, 5163, 'estratto BNL', 'socio da identificare'),
  ('DA VERIFICARE', 'finanziamento_socio', date '2020-02-13', 'febbraio 2020', 'pagamento stipendi con finanziamento', 5000, 5189, 'estratto BNL', 'socio da identificare'),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_socio', date '2026-03-02', 'marzo 2026', 'finanziamento infruttifero', 20000, 1477, 'estratto BPM', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_socio', date '2026-03-13', 'marzo 2026', 'finanziamento infruttifero', 10000, 1541, 'estratto BPM', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_socio', date '2026-03-23', 'marzo 2026', 'finanziamento infruttifero', 14000, 1638, 'estratto BPM', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_socio', date '2026-08-07', 'agosto 2026', 'finanziamento infruttifero', 15000, 4521, 'estratto BPM', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_socio', date '2026-08-14', 'agosto 2026', 'finanziamento soci infruttiferi', 6000, 4566, 'estratto BPM', null),
  -- Rimborsi di finanziamenti soci
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2022-10-12', 'ottobre 2022', 'rimborso finanziamento infruttifero', 11934, 7771, 'estratto BNL', 'prima del perimetro salari'),
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2022-11-14', 'novembre 2022', 'rimborso finanziamento infruttifero', 18434.07, 7887, 'estratto BNL', 'prima del perimetro salari'),
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2022-12-29', 'dicembre 2022', 'rimborso finanziamento infruttifero', 686.25, 8026, 'estratto BNL', null),
  ('CERALDI ANTONIETTA', 'rimborso_finanziamento', date '2022-12-29', 'dicembre 2022', 'rimborso infruttifero finanziamento', 16500, null, 'estratto conto 2022', null),
  ('CERALDI VALERIO', 'rimborso_finanziamento', date '2025-01-15', 'gennaio 2025', 'rimborso finanziamento', 5000, 376, 'estratto BNL', null),
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2025-01-15', 'gennaio 2025', 'rimborso finanziamento', 5000, 377, 'estratto BNL', null),
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2025-02-18', 'febbraio 2025', 'rimborso finanziamento', 3000, 595, 'estratto BNL', null),
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2026-09-02', 'settembre 2026', 'rimborso finanziamento', 1500, null, 'ricevuta Drive', null),
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2026-10-01', 'ottobre 2026', 'rimborso finanziamento', 1500, null, 'ricevuta Drive', null),
  ('CERALDI VINCENZO', 'rimborso_finanziamento', date '2026-10-26', 'ottobre 2026', 'rimborso finanziamento infruttifero', 1500, null, 'ricevuta caricata dal titolare', null),
  -- Distribuzione di utili 2023 (bonifici ai soci)
  ('CERALDI VALERIO', 'distribuzione_utili', date '2023-07-25', 'luglio 2023', 'distribuzione utili (prospetto: prestito)', 12950, 53, 'bonifico', null),
  ('CERALDI ANTONIETTA', 'distribuzione_utili', date '2023-08-04', 'agosto 2023', 'per Pagamento', 12950, 4982, 'bonifico', null),
  ('PANE GIUSEPPINA', 'distribuzione_utili', date '2023-08-07', 'agosto 2023', 'bonifico', 12950, 4988, 'bonifico', null),
  ('CERALDI VINCENZO', 'distribuzione_utili', date '2023-08-07', 'agosto 2023', 'per Distribuzione', 12950, 4989, 'bonifico', null),
  ('CERALDI VALERIO', 'distribuzione_utili', date '2023-08-07', 'agosto 2023', 'per Distribuzione', 12950, 4990, 'bonifico', null);
