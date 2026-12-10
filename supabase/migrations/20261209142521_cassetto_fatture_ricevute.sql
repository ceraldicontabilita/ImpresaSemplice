-- Elenco ufficiale delle fatture ricevute dal portale Fatture e Corrispettivi (AdE), 2020-2026 (titolare, 09/12/2026).
-- Serve a vedere quali fatture mancano nel gestionale e ad agganciarle (fattura registrata o originale XML).
-- Non è un secondo registro delle fatture: non crea fatture, pagamenti o scritture.
-- Le righe dell'albero sono state scritte prima della migrazione (vincolo albero_blocca_ddl).
insert into public.albero_tabelle (tabella, ramo, ruolo, nota, scritta_il) values
  ('cassetto_fatture_ricevute','Fatture','dati','Elenco ufficiale delle fatture ricevute dal portale Fatture e Corrispettivi dell''Agenzia delle Entrate (2020-2026, export CSV del 09/12/2026), con aggancio alla fattura registrata e all''XML quando disponibile', now())
on conflict do nothing;
insert into public.albero_relazioni (da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota,scritta_il) values
  ('cassetto_fatture_ricevute','fattura_id','fatture','id','chiave esterna','fattura registrata nel gestionale corrispondente',now()),
  ('cassetto_fatture_ricevute','xml_documento_id','documenti','id','chiave esterna','file XML della fattura quando scaricato',now()),
  ('cassetto_fatture_ricevute','sdi_id',null,null,'id esterno: non è un legame','identificativo SdI del file fattura assegnato dall''Agenzia',now())
on conflict do nothing;

create table if not exists public.cassetto_fatture_ricevute (
  sdi_id text primary key,
  data_emissione date not null,
  data_ricezione date,
  fornitore text not null,
  piva_fornitore text,
  numero text not null,
  tipo_documento text,
  imponibile numeric,
  imposta numeric,
  noleggio boolean not null default false,
  fattura_id uuid references public.fatture(id) on delete set null,
  xml_documento_id uuid references public.documenti(id) on delete set null,
  stato text not null default 'mancante',
  fonte text not null default 'AdE Consultazione CSV',
  importato_il timestamptz not null default now()
);
create index if not exists cassetto_fatture_ricevute_piva_num on public.cassetto_fatture_ricevute (piva_fornitore, numero);
create index if not exists cassetto_fatture_ricevute_data on public.cassetto_fatture_ricevute (data_emissione);
alter table public.cassetto_fatture_ricevute enable row level security;
