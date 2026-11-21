-- 0569: risposta del titolare (21/11/2026) sulla lista dei mittenti scartati: «le ricevute PEC sono utili, la posta inviata per adesso sì, studio Ferrantini, SumUp,
-- PartenoPay e avvisi di scadenza dei dipendenti rientrano tra i mittenti attendibili quindi vanno letti; scarta newsletter, spam, spazzatura varia».
-- 1) Ricevute PEC (accettazione e consegna): di nuovo lette (scarto spento, non cancellato).
update public.posta_mittenti_scartati set attivo = false where mittente in ('PEC: ricevute di accettazione', 'PEC: ricevute di consegna');
-- 2) Mittenti attendibili: i quattro nominati dal titolare che nell'elenco mancavano o erano spenti.
update public.mittenti_attendibili set attivo = true, descrizione = 'Studio Ferrantini (commercialista, tirocini, buste paga; attivato dal titolare 21/11/2026)', destinazione = coalesce(destinazione, 'cedolini'), canale = coalesce(canale, 'gmail')
where email = 'f.ferrantini@email.it';
insert into public.mittenti_attendibili (email, tipo, descrizione, canale, destinazione, attivo)
select v.email, v.tipo, v.descrizione, 'gmail', v.destinazione, true
from (values
  ('no-reply@notification.sumup.com', 'sumup', 'SumUp: resoconti e avvisi (indicato dal titolare 21/11/2026)', 'estratti'),
  ('partenopay@comune.napoli.it', 'pagopa', 'PartenoPay, Comune di Napoli: avvisi di pagamento (indicato dal titolare 21/11/2026)', 'verbali'),
  ('no-reply@dipendentincloud.it', 'personale', 'Avvisi di scadenza dei contratti dei dipendenti (indicato dal titolare 21/11/2026)', 'personale')
) v(email, tipo, descrizione, destinazione)
where not exists (select 1 from public.mittenti_attendibili m where m.email = v.email);
-- 3) Scarti nuovi: newsletter, marketing, avvisi password e simili (riattivabili dalla pagina «Posta da leggere»).
insert into public.posta_mittenti_scartati (mittente, motivo, criterio) values
 ('Newsletter (mittente con «newsletter» nel nome)', 'Newsletter di ogni sito.', 'from:newsletter'),
 ('Marketing (mittente con «marketing» nel nome)', 'Messaggi promozionali.', 'from:marketing'),
 ('noreply.it@generali.com', 'Proposte commerciali di Generali (non i documenti di polizza, che arrivano da noreply.generali.it).', null),
 ('comunicazioni@staff.aruba.it', 'Promozioni e avvisi commerciali di Aruba.', null),
 ('identity@email.teamsystem.com', 'Avvisi automatici di password in scadenza.', null),
 ('nexi_informa@nexi.it', 'Avvisi automatici di Nexi (cambio password e simili).', null),
 ('noreply@ordersender.biz', 'Schede prodotto automatiche (Mepa).', null),
 ('support@fatture-in-cloud.customerly.io', 'Messaggi di assistenza e promozione di Fatture in Cloud.', null)
on conflict (mittente) do nothing;
