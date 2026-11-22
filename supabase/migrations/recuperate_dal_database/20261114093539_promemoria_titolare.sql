-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114093539): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists promemoria_titolare (
  id serial primary key,
  da_riproporre_il date not null,
  argomento text not null,
  dettaglio text not null,
  stato text not null default 'aperto' check (stato in ('aperto','chiuso')),
  creato_il timestamptz not null default now()
);
alter table promemoria_titolare enable row level security;
insert into promemoria_titolare(da_riproporre_il, argomento, dettaglio) values
('2026-11-16','Connettore Supabase: conferme manuali','Su aggiornamenti di tutte le righe senza where il connettore chiede conferma manuale e va in timeout se il titolare non risponde. Oggi risolto con un where; se ricapita, riproporre lunedì.'),
('2026-11-16','Fatture estere: data Facebook e SumUp/Amazon','Facebook FBADS-103-100598362: data fattura non letta (il PDF riporta il pagamento del 01/05/2019). SumUp 1000466343: IVA applicata dal fornitore, chiedere al commercialista. Due note di credito Amazon del 08/02/2024 da -327,42 €: verificare che siano distinte.'),
('2026-11-16','PDF con testo scarso nelle cartelle mappate','36 PDF letti male: 21 in 05 Personale/Presenze, 13 in 03 Banca/PagoPA, 2 negli estratti Banco BPM. Da rileggere o guardare prima di fidarsi della classificazione; nessuna riclassificazione automatica finché non sono letti bene.'),
('2026-11-16','Cartelle F24 quietanze','La cartella madre 04 Tributi e contributi/F24/Quietanze non ha id nel registro delle cartelle; il gestionale usa le sottocartelle per anno.');