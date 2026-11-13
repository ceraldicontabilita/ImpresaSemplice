-- Elenco dei canali di posta del titolare (14 attivi). Aggiunge canale, destinazione e stato.
-- I due mittenti vecchi non presenti nell'elenco del titolare restano nel database come non attivi.
alter table public.mittenti_attendibili add column if not exists canale text, add column if not exists destinazione text, add column if not exists attivo boolean not null default true;
insert into public.mittenti_attendibili (email, tipo, descrizione, canale, destinazione, attivo) values
('grazia.studioferrantini@email.it','cedolino / f24','Studio Ferrantini - buste paga','gmail','cedolini',true),
('rosaria.marotta@email.it','f24','Fiscalista','gmail','cedolini',true),
('f.ferrantini@','cedolino / f24','Studio Ferrantini - buste paga (indirizzo da completare)','gmail','contabilita',true),
('ricevuta.pagaonline@agenziariscossione.gov.it','cartella_esattoriale','Ricevute pagamento cartelle','gmail','documenti_non_associati',true),
('notifica.acc.campania@pec.agenziariscossione.gov.it','cartella_esattoriale','Notifiche cartelle Campania','gmail','documenti_non_associati',true),
('no_reply@agenziariscossione.gov.it','cartella_esattoriale','Agenzia Riscossione','gmail','documenti_non_associati',true),
('inpscomunica@postacert.inps.gov.it','inps','INPS comunicazioni','gmail','documenti_non_associati',true),
('auto_napoli@massivo.pec.inail.it','inail','INAIL Napoli','gmail','documenti_non_associati',true),
('partenopay@ext.comune.napoli.it','pagopa','PagoPA Comune Napoli','gmail','verbali',true),
('noreply-checkout@ricevute.pagopa.it','pagopa','Ricevute PagoPA','gmail','documenti_non_associati',true),
('tari.avvisibonari@pec.comune.napoli.it','pagopa_tari','TARI Comune Napoli','gmail','documenti_non_associati',true),
('entrate.tari-tares-tarsu@pec.comune.napoli.it','pagopa_tari','TARI/TARES Comune','gmail','documenti_non_associati',true),
('assistenza@paypal.it','paypal','PayPal ricevute','gmail','documenti_non_associati',true),
('@pec.fatturapa.it','fattura_xml','SDI - tutte le fatture PEC','pec','invoices',true)
on conflict (email) do update set tipo = excluded.tipo, descrizione = excluded.descrizione, canale = excluded.canale, destinazione = excluded.destinazione, attivo = true;
update public.mittenti_attendibili set attivo = false, descrizione = coalesce(descrizione,'') || ' (non nell''elenco del titolare)' where email in ('f.ferrantini@email.it','agenziariscossione.gov.it');
update public.mittenti_attendibili set tipo = 'f24', descrizione = 'Fiscalista', destinazione = 'cedolini', canale = 'gmail' where email = 'rosaria.marotta@email.it';
