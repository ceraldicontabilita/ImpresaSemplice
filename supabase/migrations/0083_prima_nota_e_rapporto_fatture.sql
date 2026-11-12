-- Prima nota (Cassa, Banca, Mastercard SumUp, Carte) e rapporto «Fatture ricevute 2026» del titolare (12/11/2026).
-- Regole del vecchio gestionale (§3 e «Metodo di pagamento del fornitore»):
--  • Cassa: fornitore pagato in contanti = fattura pagata subito; dichiarazione del titolare, non prova bancaria; data = data
--    del pagamento se il rapporto la dà, altrimenti data della fattura;
--  • Banca: ogni pagamento tracciato (bonifico, SDD, assegno). Con un solo movimento uguale al centesimo (o con numero
--    assegno/riferimento nella causale) la riga è «riconciliata»; altrimenti resta «dichiarata» o «da verificare»;
--  • una data di pagamento mancante non si inventa: la riga resta senza data;
--  • una carta compare due volte nel rapporto (riga carta e addebito Nexi in banca): si registra una volta sola;
--  • nulla si cancella: una riga si annulla con motivo.

create table if not exists public.report_fatture_2026 (
  id             serial        primary key,
  numero         text          not null,
  data           date          not null,
  tipo           text          not null check (tipo in ('F', 'N')),
  totale         numeric(12,2) not null,
  stato          text          not null check (stato in ('P', 'D', 'Q')),
  metodo         text,
  data_pagamento date,
  pagato         numeric(12,2) not null,
  residuo        numeric(12,2) not null,
  movimenti      text,
  fonte          text          not null default 'rapporto Fatture ricevute 2026 del titolare (12/11/2026)'
);

create table if not exists public.prima_nota (
  id               bigserial     primary key,
  registro         text          not null check (registro in ('cassa', 'banca', 'sumup', 'carta')),
  data             date,
  importo          numeric(12,2) not null,
  fattura_id       uuid          not null references public.fatture (id),
  movimento_id     bigint,
  riferimento      text,
  metodo           text,
  esito            text          not null check (esito in ('riconciliato', 'dichiarato', 'da_verificare')),
  nota             text,
  fonte            text          not null,
  creato_il        timestamptz   not null default now(),
  annullato_il     timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null))
);

create unique index if not exists prima_nota_unica
  on public.prima_nota (fattura_id, registro, (coalesce(data, date '0001-01-01')), importo, (coalesce(riferimento, '')), fonte)
  where annullato_il is null;
create index if not exists prima_nota_registro_data on public.prima_nota (registro, data);

create table if not exists public.prima_nota_scarti (
  report_id integer     primary key references public.report_fatture_2026 (id),
  motivo    text        not null,
  dettaglio text,
  creato_il timestamptz not null default now()
);

alter table public.report_fatture_2026 enable row level security;
alter table public.prima_nota enable row level security;
alter table public.prima_nota_scarti enable row level security;
create policy lettura_ammessi on public.report_fatture_2026 for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.prima_nota for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.prima_nota_scarti for select to authenticated using (public.ammesso());
revoke all on public.report_fatture_2026, public.prima_nota, public.prima_nota_scarti from anon;
grant select on public.report_fatture_2026, public.prima_nota, public.prima_nota_scarti to authenticated;
