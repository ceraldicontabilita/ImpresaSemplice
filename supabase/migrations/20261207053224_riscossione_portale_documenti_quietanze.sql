insert into public.albero_tabelle (tabella, ramo, ruolo, nota) values
 ('riscossione_portale_documenti','Fisco e tributi','dati','Cartelle e avvisi come li mostra il portale AdE-Riscossione (Situazione debitoria), con data di lettura'),
 ('riscossione_portale_quietanze','Fisco e tributi','dati','Pagamenti di una cartella/avviso come li mostra il portale AdE-Riscossione (scheda Pagamenti)');
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota) values
 ('riscossione_portale_quietanze','numero_documento','riscossione_portale_documenti','numero_documento','chiave esterna','quietanza del documento letto dal portale');

create table public.riscossione_portale_documenti (
  numero_documento text primary key,
  codice_fiscale text not null,
  tipo_documento text not null,
  ambito text,
  ente_creditore text,
  data_notifica date,
  sezione_portale text not null check (sezione_portale in ('saldati','da_saldare')),
  carico_affidato numeric,
  sgravio numeric,
  gia_pagato numeric,
  stralcio_definizione numeric,
  residuo_carico numeric,
  residuo_al_netto_sospeso numeric,
  adesione_definizione_agevolata text,
  presenza_sgravio text,
  totale_pagato_scheda_pagamenti numeric,
  importi_attualizzati_al date,
  pdf_scaricato boolean not null default false,
  letto_il timestamptz not null default now(),
  nota text
);
comment on table public.riscossione_portale_documenti is 'Cartelle e avvisi letti dal portale AdE-Riscossione (Situazione debitoria). Valori riportati come li mostra il portale, senza interpretazione.';

create table public.riscossione_portale_quietanze (
  numero_documento text not null references public.riscossione_portale_documenti(numero_documento) on delete cascade,
  n_quietanza text not null,
  tipo_pagamento text,
  canale text,
  data_pagamento date not null,
  importo numeric not null,
  letto_il timestamptz not null default now(),
  primary key (numero_documento, n_quietanza, data_pagamento)
);
comment on table public.riscossione_portale_quietanze is 'Pagamenti (quietanze) di cartelle e avvisi come li mostra la scheda Pagamenti del portale AdE-Riscossione.';
create index on public.riscossione_portale_quietanze (data_pagamento);

alter table public.riscossione_portale_documenti enable row level security;
alter table public.riscossione_portale_quietanze enable row level security;
create policy lettura_ammessi on public.riscossione_portale_documenti for select to authenticated using ((select ammesso()));
create policy lettura_ammessi on public.riscossione_portale_quietanze for select to authenticated using ((select ammesso()));
