-- 0375: viste per le pagine IVA, INPS, Verbali dei noleggi, PayPal, Soci (19/11/2026, richiesta del titolare: portare nel sito le pagine dello scheletro con il database nuovo).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- Sono solo letture: i dati vengono dai PDF già letti (LIPE, F24, comunicazioni INPS, verbali, estratti PayPal, movimenti dei soci). Nessun dato nuovo, nessuna scrittura.
--  - lipe_periodi aveva la protezione righe ma nessuna regola di lettura: si aggiunge «lettura_ammessi» come per le altre tabelle.
--  - Le viste portano anche il file su Drive (drive_id) per aprire sempre l'originale.
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.lipe_periodi'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.lipe_periodi for select using ((select public.ammesso()));
  end if;
end $p$;

create or replace view public.inps_comunicazioni_elenco with (security_invoker = true) as
select c.*, (select x.drive_id from public.documenti_posizioni x where x.documento_id = c.documento_id order by x.id limit 1) as drive_id
  from public.inps_comunicazioni_lette c;

create or replace view public.inps_f24_documenti_elenco with (security_invoker = true) as
select d.*, (select x.drive_id from public.documenti_posizioni x where x.documento_id = d.documento_id order by x.id limit 1) as drive_id
  from public.inps_f24_documenti d;

create or replace view public.verbali_elenco with (security_invoker = true) as
select e.*, v.ente, v.articolo, v.intestatario, v.importo_dovuto, v.data_scadenza,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = e.documento_id order by x.id limit 1) as drive_id
  from public.verbali_esito e
  left join lateral (select l.ente, l.articolo, l.intestatario, l.importo_dovuto, l.data_scadenza from public.verbali_letti l
                      where l.numero_verbale = e.numero and l.sottotipo = 'verbale di accertamento' order by l.letto_il desc limit 1) v on true;

create or replace view public.paypal_elenco with (security_invoker = true) as
select p.transaction_id, p.data, p.tipo, p.controparte, p.email, p.valuta, p.lordo, p.tariffa, p.netto, p.fonte, p.documento_id, p.movimento_banca_id,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = p.documento_id order by x.id limit 1) as drive_id
  from public.paypal_movimenti p;
