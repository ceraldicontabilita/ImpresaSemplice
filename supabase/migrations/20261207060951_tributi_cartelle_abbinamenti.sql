insert into public.albero_tabelle (tabella, ramo, ruolo, nota) values
 ('tributi_cartelle_abbinamenti','Fisco e tributi','legame','Tributo del registro (F24 atteso) chiuso, contestato o sgravato da una riga di cartella esattoriale. Candidato finché il titolare non conferma.');
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota) values
 ('tributi_cartelle_abbinamenti','numero_cartella','riscossione_portale_documenti','numero_documento','chiave esterna','cartella/avviso letto dal portale AdE-Riscossione');

create table public.tributi_cartelle_abbinamenti (
  id bigint generated always as identity primary key,
  sezione text not null,
  codice text not null,
  anno integer not null,
  mese integer,
  fonte_tributo text not null check (fonte_tributo in ('tributi_pagina','iva_liquidazioni_versamenti')),
  stato_tributo_archivio text,
  importo_tributo numeric,
  numero_cartella text not null references public.riscossione_portale_documenti(numero_documento),
  riga integer not null,
  codice_ruolo text not null,
  descrizione_ruolo text,
  importo_ruolo numeric not null,
  criterio text not null,
  esito text not null check (esito in ('pagato_con_cartella','chiuso_con_cartella_pagato_o_sgravato','sgravato_tributo_gia_pagato','iscritto_a_ruolo_ma_pagato_in_archivio')),
  da_confermare boolean not null default true,
  confermato_il timestamptz,
  nota text,
  creato_il timestamptz not null default now(),
  unique (codice, anno, mese, numero_cartella, riga)
);
comment on table public.tributi_cartelle_abbinamenti is 'Tributo atteso (registro tributi o liquidazioni IVA) collegato a una riga di cartella. Mai per solo importo: sempre codice del ruolo della stessa famiglia + stesso anno + mese scritto nel ruolo, oppure importo identico al tributo quando il ruolo non scrive il mese. da_confermare = true finché il titolare non conferma.';
alter table public.tributi_cartelle_abbinamenti enable row level security;
create policy lettura_ammessi on public.tributi_cartelle_abbinamenti for select to authenticated using ((select ammesso()));
