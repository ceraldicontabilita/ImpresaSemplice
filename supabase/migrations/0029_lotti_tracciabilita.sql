-- Tracciabilità dei lotti: ogni lotto ricevuto ha fornitore, prodotto, numero lotto, date e temperatura di ricezione
-- (da inserire, nessun valore inventato). Ogni uso (produzione, vendita, scarto) scala la quantità.
create table public.lotti (
  id bigint generated always as identity primary key,
  soggetto_id uuid references public.soggetti(id) on delete restrict,
  fattura_id uuid references public.fatture(id) on delete restrict,
  prodotto text not null check (btrim(prodotto) <> ''),
  numero_lotto text,
  data_ricezione date not null,
  data_scadenza date,
  quantita numeric(14,3) check (quantita >= 0),
  unita text,
  temperatura_ricezione numeric(5,1),
  creato_il timestamptz not null default now()
);
create table public.lotti_usi (
  id bigint generated always as identity primary key,
  lotto_id bigint not null references public.lotti(id) on delete restrict,
  data_uso date not null,
  quantita numeric(14,3) not null check (quantita > 0),
  destinazione text not null check (destinazione in ('produzione', 'vendita', 'scarto')),
  nota text,
  creato_il timestamptz not null default now()
);
create index lotti_usi_lotto_idx on public.lotti_usi(lotto_id);
create view public.lotti_residui with (security_invoker = true) as
select l.id, l.prodotto, l.numero_lotto, l.data_ricezione, l.data_scadenza, l.quantita, l.unita, l.temperatura_ricezione,
       coalesce(l.quantita, 0) - coalesce((select sum(u.quantita) from public.lotti_usi u where u.lotto_id = l.id), 0) as residuo
from public.lotti l;
alter table public.lotti enable row level security;
alter table public.lotti_usi enable row level security;
create policy lettura_ammessi on public.lotti for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.lotti_usi for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.lotti, public.lotti_usi from anon, authenticated;
