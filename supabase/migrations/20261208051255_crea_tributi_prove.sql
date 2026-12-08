-- Registrazione nell'albero eseguita subito prima della migrazione (08/12/2026).
insert into public.albero_tabelle (tabella,ramo,ruolo,nota) values ('tributi_prove','Fisco e tributi','legame','Prove documentali di ogni tributo (codice, anno, mese): quietanze F24 del Cassetto, deleghe corrette CIVIS, comunicazioni di sgravio, cartelle, dichiarazioni. Collega il motore dei tributi ai PDF in archivio. Candidate finché il titolare non conferma.') on conflict do nothing;
insert into public.albero_relazioni (da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values
('tributi_prove','documento_id','documenti','id','chiave esterna','PDF che prova il pagamento, la correzione o lo sgravio'),
('tributi_prove','pratica_civis','civis_richieste','pratica','chiave esterna','richiesta CIVIS da cui viene la prova'),
('tributi_prove','numero_cartella','riscossione_portale_documenti','numero_documento','chiave esterna','cartella o avviso collegato'),
('tributi_prove','protocollo_f24','cassetto_f24_versamenti','protocollo','chiave esterna','versamento F24 del Cassetto') on conflict do nothing;
create table public.tributi_prove (
 id bigint generated always as identity primary key,
 sezione text, codice text not null, anno int not null, mese int,
 ruolo text not null check (ruolo in ('quietanza F24','delega F24 corretta (CIVIS)','comunicazione di sgravio','cartella / avviso','dichiarazione','liquidazione IVA','altro')),
 esito text, documento_id uuid references public.documenti(id),
 protocollo_f24 text references public.cassetto_f24_versamenti(protocollo),
 numero_cartella text references public.riscossione_portale_documenti(numero_documento),
 pratica_civis text references public.civis_richieste(pratica),
 nota text, da_confermare boolean not null default true, confermato_il timestamptz,
 scritta_il timestamptz not null default now());
create index on public.tributi_prove(codice, anno, mese);
create index on public.tributi_prove(documento_id);
alter table public.tributi_prove enable row level security;
create policy lettura_ammessi on public.tributi_prove for select to authenticated using ((select ammesso()));
