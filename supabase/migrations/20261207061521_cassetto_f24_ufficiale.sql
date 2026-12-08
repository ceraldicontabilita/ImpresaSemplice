insert into public.albero_tabelle (tabella, ramo, ruolo, nota) values
 ('cassetto_f24_versamenti','Fisco e tributi','dati','Versamenti F24 come li elenca il Cassetto fiscale dell''Agenzia delle Entrate (fonte ufficiale), letti il 07/12/2026'),
 ('cassetto_f24_righe','Fisco e tributi','dati','Righe (codice tributo, periodo, importi) di ogni versamento F24 dal dettaglio del Cassetto fiscale');
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota) values
 ('cassetto_f24_righe','protocollo','cassetto_f24_versamenti','protocollo','chiave esterna','riga del versamento');
create table public.cassetto_f24_versamenti (
  protocollo text primary key,
  anno_acquisizione integer not null,
  data_versamento date not null,
  n_modelli integer,
  saldo numeric,
  protocollo_gruppo text,
  pdf_scaricato boolean not null default false,
  letto_il timestamptz not null default now()
);
create table public.cassetto_f24_righe (
  protocollo text not null references public.cassetto_f24_versamenti(protocollo) on delete cascade,
  n integer not null,
  sezione text not null,
  ente text,
  codice text not null,
  rateazione_mese text,
  anno_riferimento text,
  debito numeric not null default 0,
  credito numeric not null default 0,
  primary key (protocollo, n)
);
comment on column public.cassetto_f24_righe.rateazione_mese is 'ERARIO/REGIONI/ENTI: rateazione o mese di riferimento come scritto dal Cassetto. INPS: periodo da (mm/aaaa). INAIL: posizione assicurativa.';
comment on column public.cassetto_f24_righe.anno_riferimento is 'ERARIO/REGIONI/ENTI: anno di riferimento. INPS: periodo a (mm/aaaa). INAIL: numero di riferimento.';
create index on public.cassetto_f24_righe (codice, anno_riferimento);
alter table public.cassetto_f24_versamenti enable row level security;
alter table public.cassetto_f24_righe enable row level security;
create policy lettura_ammessi on public.cassetto_f24_versamenti for select to authenticated using ((select ammesso()));
create policy lettura_ammessi on public.cassetto_f24_righe for select to authenticated using ((select ammesso()));
