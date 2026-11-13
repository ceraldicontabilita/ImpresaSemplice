-- Posta in arrivo (sezione 2): elenco dei mittenti attendibili. Lettura sola per l'interfaccia.
-- I 9 mittenti vengono dal file GestioneCeraldi (campo mittente dei documenti letti).
create table if not exists public.mittenti_attendibili (
  id bigint generated always as identity primary key,
  email text not null unique,
  tipo text not null,
  descrizione text,
  creato_il timestamptz not null default now()
);
alter table public.mittenti_attendibili enable row level security;
drop policy if exists lettura_ammessi on public.mittenti_attendibili;
create policy lettura_ammessi on public.mittenti_attendibili for select to authenticated using (true);
insert into public.mittenti_attendibili (email, tipo, descrizione) values
('rosaria.marotta@email.it','Commercialista','Studio Marotta'),
('grazia.studioferrantini@email.it','Commercialista','Studio Ferrantini'),
('f.ferrantini@email.it','Commercialista','Studio Ferrantini'),
('inpscomunica@postacert.inps.gov.it','Ente','INPS'),
('agenziariscossione.gov.it','Ente','Agenzia delle Entrate-Riscossione'),
('partenopay@ext.comune.napoli.it','Ente','Comune di Napoli'),
('tari.avvisibonari@pec.comune.napoli.it','Ente','Comune di Napoli (TARI)'),
('noreply-checkout@ricevute.pagopa.it','Pagamenti','PagoPA'),
('auto_napoli@massivo.pec.inail.it','Ente','INAIL')
on conflict (email) do nothing;
