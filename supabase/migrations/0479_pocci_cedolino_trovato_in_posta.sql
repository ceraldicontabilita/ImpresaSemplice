-- 0479: Pocci, cedolino di fine rapporto cercato in posta (20/11/2026).
-- Trovato (Gmail, mail «LUL 2026» di Ferrantini del 13/10/2026, allegato «Libro unico - 2026-09-14T150109.788.pdf»): cedolino di agosto 2026 di POCCI SALVATORE,
-- cessato il 31/08/2026, assunto 25/03/2025, part time 75%, competenze 2.404,11, trattenute 634,35, NETTO 1.769,76 €. È già nel database (documenti con tipo cedolino) e nel partitario (mensile 08/2026 = 1.769,76).
-- Sul cedolino il TFR è solo accantonato (fondo al 31/12 731,25; quota dell'anno 505,15; imponibile TFR 1.198,43): non è pagato. Nessun prospetto di liquidazione TFR nella posta.
-- Nessun drop, nessuna cancellazione.
update public.promemoria_titolare
set stato = 'chiuso', dettaglio = dettaglio || E'\n\nCHIUSO il 20/11/2026: il cedolino di fine rapporto (agosto 2026, cessato il 31/08/2026, netto 1.769,76 €) è stato trovato in posta ed è già nel database. Resta aperta la domanda sul TFR (nuovo promemoria).'
where argomento like 'Pocci: manca il cedolino di fine rapporto%' and stato = 'aperto';

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Pocci: i 1.071,00 € in più del bonifico non sono sul cedolino (20/11/2026)',
$t$Ho cercato in posta il cedolino di fine rapporto di Salvatore Pocci. Trovato: cedolino di agosto 2026 (cessato il 31/08/2026), netto 1.769,76 €, già nel database. Sul cedolino il TFR NON è pagato: è solo accantonato (fondo al 31/12 731,25 €, quota dell'anno 505,15 €, imponibile TFR 1.198,43 €).
Il bonifico del 06/11/2026 è di 4.062,76 € («Saldo Stipendi») e supera di 1.071,00 € quello che dicono i cedolini (2.991,76 €). Nella posta non c'è nessun prospetto di liquidazione del TFR di Pocci.
Domanda: i 1.071,00 € sono il TFR liquidato? Serve il prospetto dello studio Ferrantini per scriverlo come TFR (non come stipendio).$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Pocci: i 1.071,00 € in più del bonifico%');
