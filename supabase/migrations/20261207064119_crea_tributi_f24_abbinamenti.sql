-- Registrazione nell'albero eseguita subito prima della migrazione (07/12/2026).
insert into public.albero_tabelle (tabella,ramo,ruolo,nota) values ('tributi_f24_abbinamenti','Fisco e tributi','legame','Tributo del registro rimasto non pagato nel gestionale, confrontato con le righe F24 del Cassetto fiscale (pagato con altro anno/codice, in ritardo, o non trovato). Candidato finché il titolare non conferma.') on conflict do nothing;
insert into public.albero_relazioni (da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values ('tributi_f24_abbinamenti','protocollo','cassetto_f24_versamenti','protocollo','chiave esterna','versamento F24 candidato a pagare il tributo') on conflict do nothing;
create table public.tributi_f24_abbinamenti (
 id bigint generated always as identity primary key,
 sezione text not null, codice text not null, anno int not null, mese int,
 importo_tributo numeric, stato_tributo_archivio text,
 protocollo text references public.cassetto_f24_versamenti(protocollo),
 data_versamento date, codice_f24 text, periodo_f24 text, importo_f24 numeric,
 esito text not null check (esito in ('pagato_con_altro_anno','pagato_con_altro_codice','pagato_in_ritardo','pagato_parziale_differenza','abbinamento_debole','non_trovato')),
 criterio text, da_confermare boolean not null default true, confermato_il timestamptz, nota text,
 scritta_il timestamptz not null default now());
create index on public.tributi_f24_abbinamenti(protocollo);
create index on public.tributi_f24_abbinamenti(codice,anno,mese);
alter table public.tributi_f24_abbinamenti enable row level security;
create policy lettura_ammessi on public.tributi_f24_abbinamenti for select to authenticated using ((select ammesso()));
