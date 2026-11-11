-- Passo 1-2 del nuovo gestionale: documenti originali, soggetti, fatture.
-- Regole: un originale una volta sola (SHA-256); importi numeric, mai float;
-- dato mancante = NULL, mai zero; doppioni rifiutati dal database.

create table public.documenti (
  id uuid primary key default gen_random_uuid(),
  sha256 text not null unique check (sha256 ~ '^[0-9a-f]{64}$'),
  tipo text not null check (tipo in ('fattura_xml','corrispettivo_xml','estratto_conto','f24','quietanza_f24','cedolino','cartella','avviso_bonario','verbale','altro','da_classificare')),
  nome_file text not null,
  mime text,
  dimensione bigint check (dimensione >= 0),
  letto_il timestamptz,
  esito_lettura text not null default 'da_leggere' check (esito_lettura in ('da_leggere','letto','scartato','errore')),
  motivo text,
  creato_il timestamptz not null default now()
);
comment on table public.documenti is 'Un originale di Drive, una riga sola per contenuto (impronta SHA-256).';

create table public.documenti_posizioni (
  id bigint generated always as identity primary key,
  documento_id uuid not null references public.documenti(id) on delete restrict,
  drive_id text not null unique,
  percorso text,
  md5 text,
  visto_il timestamptz not null default now()
);
create index documenti_posizioni_documento_idx on public.documenti_posizioni(documento_id);
comment on table public.documenti_posizioni is 'Dove sta su Drive ogni copia dello stesso originale (link apribile).';

create table public.soggetti (
  id uuid primary key default gen_random_uuid(),
  paese text not null default 'IT' check (paese ~ '^[A-Z]{2}$'),
  partita_iva text,
  codice_fiscale text,
  denominazione text not null,
  indirizzo text,
  cap text,
  comune text,
  provincia text,
  creato_il timestamptz not null default now(),
  check (partita_iva is not null or codice_fiscale is not null)
);
create unique index soggetti_piva_uidx on public.soggetti(paese, partita_iva) where partita_iva is not null;
create unique index soggetti_cf_uidx on public.soggetti(codice_fiscale) where partita_iva is null;
comment on table public.soggetti is 'Fornitori e clienti: riconosciuti dalla partita IVA, mai dal nome.';

create table public.fatture (
  id uuid primary key default gen_random_uuid(),
  documento_id uuid not null references public.documenti(id) on delete restrict,
  indice_corpo integer not null default 1 check (indice_corpo >= 1),
  verso text not null check (verso in ('ricevuta','emessa')),
  soggetto_id uuid not null references public.soggetti(id) on delete restrict,
  tipo_documento text not null check (tipo_documento ~ '^TD[0-9]{2}$'),
  nota_credito boolean not null default false,
  numero text not null,
  data date not null,
  divisa text not null default 'EUR' check (divisa ~ '^[A-Z]{3}$'),
  imponibile numeric(14,2),
  imposta numeric(14,2),
  totale numeric(14,2),
  ritenuta numeric(14,2),
  netto_da_pagare numeric(14,2),
  bollo numeric(14,2),
  causale text,
  creato_il timestamptz not null default now(),
  unique (documento_id, indice_corpo),
  unique (verso, soggetto_id, tipo_documento, numero, data)
);
create index fatture_soggetto_idx on public.fatture(soggetto_id);
create index fatture_data_idx on public.fatture(data);
comment on table public.fatture is 'Una fattura = una riga. Stessa controparte, tipo, numero e data: il database rifiuta la seconda.';

create table public.fatture_righe (
  id bigint generated always as identity primary key,
  fattura_id uuid not null references public.fatture(id) on delete cascade,
  numero_linea integer not null,
  descrizione text,
  quantita numeric(16,5),
  unita_misura text,
  prezzo_unitario numeric(18,8),
  prezzo_totale numeric(14,2),
  aliquota_iva numeric(5,2),
  natura text,
  unique (fattura_id, numero_linea)
);

create table public.fatture_iva (
  id bigint generated always as identity primary key,
  fattura_id uuid not null references public.fatture(id) on delete cascade,
  aliquota_iva numeric(5,2) not null,
  natura text,
  imponibile numeric(14,2),
  imposta numeric(14,2),
  esigibilita text
);
create index fatture_iva_fattura_idx on public.fatture_iva(fattura_id);

create table public.fatture_scadenze (
  id bigint generated always as identity primary key,
  fattura_id uuid not null references public.fatture(id) on delete cascade,
  modalita text check (modalita ~ '^MP[0-9]{2}$'),
  scadenza date,
  importo numeric(14,2),
  iban text
);
create index fatture_scadenze_fattura_idx on public.fatture_scadenze(fattura_id);

alter table public.documenti enable row level security;
alter table public.documenti_posizioni enable row level security;
alter table public.soggetti enable row level security;
alter table public.fatture enable row level security;
alter table public.fatture_righe enable row level security;
alter table public.fatture_iva enable row level security;
alter table public.fatture_scadenze enable row level security;
