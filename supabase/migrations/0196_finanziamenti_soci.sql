-- Sezione separata dal partitario stipendi: finanziamenti dei soci e loro rimborsi.
-- Non sono stipendi e non sono acconti. Direzione:
--   finanziamento_da_socio : denaro dato dal socio alla societa' (bonifico in entrata);
--   rimborso_a_socio      : denaro restituito dalla societa' al socio (bonifico in uscita, es. Valerio, Vincenzo).
-- Nessuna riga cancellata. Le righe di rimborso gia' presenti nel partitario stipendi vengono escluse li' con motivo.

create table if not exists public.finanziamenti_soci (
  id bigserial primary key,
  socio text not null,
  direzione text not null check (direzione in ('finanziamento_da_socio', 'rimborso_a_socio')),
  data date not null,
  importo numeric(12,2) not null check (importo > 0),
  riferimento text,
  movimento_id bigint unique references public.movimenti_banca(id),
  fonte text not null,
  nota text,
  creato_il timestamptz not null default now()
);

alter table public.finanziamenti_soci enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'finanziamenti_soci' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.finanziamenti_soci for select using ((select ammesso()));
  end if;
end $$;

-- A) Finanziamenti dai soci alla societa' (entrate)
insert into public.finanziamenti_soci (socio, direzione, data, importo, riferimento, movimento_id, fonte, nota) values
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_da_socio', date '2026-03-02', 20000.00, 'finanziamento infruttifero 02/03/2026', 1477, 'estratto banca', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_da_socio', date '2026-03-13', 10000.00, 'finanziamento infruttifero 13/03/2026', 1541, 'estratto banca', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_da_socio', date '2026-03-23', 14000.00, 'finanziamento infruttifero 23/03/2026', 1638, 'estratto banca', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_da_socio', date '2026-08-07', 15000.00, 'finanziamento infruttifero 07/08/2026', 4521, 'estratto banca', null),
  ('CERALDI MICHELE / PANE GIUSEPPINA', 'finanziamento_da_socio', date '2026-08-14', 6000.00, 'finanziamento soci infruttiferi 14/08/2026', 4566, 'estratto banca', null),
  ('CERALDI MICHELE', 'finanziamento_da_socio', date '2020-03-10', 3000.00, 'bonifico da Michele Ceraldi 10/03/2020', 5256, 'estratto banca', 'finanziamento soci'),
  ('DA VERIFICARE', 'finanziamento_da_socio', date '2020-02-11', 3000.00, 'finanziamento amministratore 11/02/2020', 5163, 'estratto banca', 'socio da identificare'),
  ('DA VERIFICARE', 'finanziamento_da_socio', date '2020-02-13', 5000.00, 'pagamento stipendi finanziamento 13/02/2020', 5189, 'estratto banca', 'socio da identificare; causale indica pagamento stipendi');

-- B) Rimborsi ai soci (uscite): dai bonifici gia' nei movimenti
insert into public.finanziamenti_soci (socio, direzione, data, importo, riferimento, movimento_id, fonte, nota) values
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2022-10-12', 11934.00, 'rimborso finanziamento 12/10/2022', 7771, 'estratto banca + ricevuta', 'prima del perimetro salari'),
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2022-11-14', 18434.07, 'rimborso finanziamento 14/11/2022', 7887, 'estratto banca + ricevuta', 'prima del perimetro salari'),
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2022-12-29', 686.25, 'rimborso finanziamento 29/12/2022', 8026, 'estratto banca + ricevuta', null),
  ('CERALDI VALERIO', 'rimborso_a_socio', date '2025-01-15', 5000.00, 'rimborso finanziamento 15/01/2025', 376, 'estratto banca + ricevuta', null),
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2025-01-15', 5000.00, 'rimborso finanziamento 15/01/2025', 377, 'estratto banca + ricevuta', null),
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2025-02-18', 3000.00, 'rimborso finanziamento 18/02/2025', 595, 'estratto banca', null);

-- C) Rimborsi ai soci dalle sole ricevute (nessun movimento nel database)
insert into public.finanziamenti_soci (socio, direzione, data, importo, riferimento, movimento_id, fonte, nota) values
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2026-09-02', 1500.00, 'ricevuta 02/09/2026 rimborso finanziamento', null, 'ricevuta Drive', 'non negli estratti del database'),
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2026-10-01', 1500.00, 'ricevuta 01/10/2026 rimborso finanziamento', null, 'ricevuta Drive', 'non negli estratti del database'),
  ('CERALDI VINCENZO', 'rimborso_a_socio', date '2026-10-26', 1500.00, 'ricevuta 26/10/2026 rimborso finanziamento infruttifero', null, 'ricevuta caricata dal titolare', 'non negli estratti del database');

-- Escludo dal partitario stipendi i rimborsi che vi erano finiti come acconti (non sono stipendi)
update public.partitario_stipendi
set escluso = true, motivo_esclusione = 'rimborso finanziamento soci: registrato nella sezione finanziamenti_soci'
where movimento_id in (8026, 376, 377, 595);
