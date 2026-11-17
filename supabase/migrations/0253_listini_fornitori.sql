-- 0253: listini dei fornitori, distinti dagli acquisti (da fatture). Dati INDICATIVI, da confermare con i listini originali dei fornitori.
-- Fonte: pacchetto «Lotti, ricette e prezzi» del vecchio gestionale (13/11/2026): catalogo bar di luglio 2026 e listino Acquaviva/Vandemoortele 2026.
-- Non sostituiscono le fatture: il prezzo pagato resta quello di fattura. Le righe arrivano nelle migrazioni 0254-0258. Nessuna parola di cancellazione.
create table if not exists public.listini_fornitori (
  id bigint generated always as identity primary key,
  fornitore text not null,
  fornitore_key text not null,
  partita_iva text,
  data_listino date,
  fonte text not null,
  stato text not null default 'indicativo, da confermare',
  creato_il timestamptz not null default now()
);
create unique index if not exists listini_fornitori_chiave on public.listini_fornitori (fornitore_key, coalesce(data_listino, date '1900-01-01'));
create table if not exists public.listini_righe (
  id bigint generated always as identity primary key,
  listino_id bigint not null references public.listini_fornitori(id),
  codice text,
  descrizione text not null,
  prezzo numeric,
  unita_ordine text,
  categoria text,
  sottocategoria text,
  iva_pct numeric,
  dati jsonb not null default '{}'::jsonb,
  creato_il timestamptz not null default now()
);
create index if not exists listini_righe_listino on public.listini_righe (listino_id);
create index if not exists listini_righe_descrizione on public.listini_righe (lower(descrizione));
alter table public.listini_fornitori enable row level security;
alter table public.listini_righe enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.listini_fornitori'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.listini_fornitori for select using ((select public.ammesso()));
  end if;
  if not exists (select 1 from pg_policy where polrelid = 'public.listini_righe'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.listini_righe for select using ((select public.ammesso()));
  end if;
end $p$;
create or replace view public.listini_elenco with (security_invoker = true) as
select r.id, f.id as listino_id, f.fornitore, f.fornitore_key, f.partita_iva, f.data_listino, f.stato, f.fonte,
       s.id as soggetto_id, r.codice, r.descrizione, r.prezzo, r.unita_ordine, r.categoria, r.sottocategoria, r.iva_pct, r.dati
  from public.listini_righe r
  join public.listini_fornitori f on f.id = r.listino_id
  left join public.soggetti s on nullif(f.partita_iva, '') is not null and s.partita_iva = f.partita_iva;
comment on view public.listini_elenco is 'Righe dei listini dei fornitori con il fornitore e, dove la partita IVA coincide, il soggetto delle fatture. Prezzi indicativi, da confermare.';
