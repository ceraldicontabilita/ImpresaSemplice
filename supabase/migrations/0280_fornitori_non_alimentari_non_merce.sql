-- 0280: fornitori NON alimentari segnati «Non è merce» (17/11/2026, richiesta del titolare), motivo «non_alimentare». Letti i prodotti reali in fattura.
--  * Restano nel magazzino (si ordinano da lavagna e carrello, ma non entrano in ricette e FIFO): monouso, carta, detersivi:
--    Mautoneone, Carpino, Orizzonte, Officine Grafiche, Artecarta Italia, Sanson Cart, GTM Detersivi.
--  * Esclusi anche dal magazzino (acquisti occasionali di impianti, edilizia, ferramenta): Barbetta Ricambi Bagno, Stabium, Freddo & Caldo,
--    Mantovani, Marco Gargiulo, Savese, Metro Markets GmbH.
-- Non toccati: fornitori misti (Big Food, Metro Italia, Langellotti, AP Commerciale, Siro, Sud Ingrosso…) e quelli di sole bibite/vini. Nessuna cancellazione: scelte reversibili dalla scheda Fornitore.

create temp table tmp_nonalim (pattern text, magazzino_escluso boolean) on commit drop;
insert into tmp_nonalim values
  ('MAUTONEONE%', false), ('CARPINO S.R.L.%', false), ('ORIZZONTE S.R.L%', false), ('OFFICINE GRAFICHE SRL%', false),
  ('ARTECARTA ITALIA%', false), ('Sanson Cart%', false), ('GTM DETERSIVI%', false),
  ('BARBETTA RICAMBI BAGNO%', true), ('STABIUM SRL%', true), ('FREDDO & CALDO%', true), ('MANTOVANI S.P.A.%', true),
  ('MARCO GARGIULO%', true), ('SAVESE SRL%', true), ('METRO Markets GmbH%', true);

create temp table tmp_nonalim_sog on commit drop as
  select s.id as soggetto_id, t.magazzino_escluso
    from tmp_nonalim t join public.soggetti s on s.denominazione ilike t.pattern;

insert into public.lotti_fornitori (soggetto_id) select soggetto_id from tmp_nonalim_sog on conflict do nothing;

insert into public.fornitori_anagrafica (soggetto_id) select soggetto_id from tmp_nonalim_sog
 where not exists (select 1 from public.fornitori_anagrafica fa where fa.soggetto_id = tmp_nonalim_sog.soggetto_id);

update public.lotti_fornitori lf
   set stato = 'non_merce', deciso_il = now(), deciso_da = 'fornitore non alimentare 17/11/2026', motivo_esclusione = 'non_alimentare'
  from tmp_nonalim_sog t where lf.soggetto_id = t.soggetto_id and lf.stato is distinct from 'non_merce';

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'lotti', true, 'non_alimentare', 'fornitore non alimentare 17/11/2026' from tmp_nonalim_sog;

update public.fornitori_anagrafica fa
   set escluso_magazzino = true, aggiornato_il = now(), aggiornato_da = 'fornitore non alimentare 17/11/2026'
  from tmp_nonalim_sog t where fa.soggetto_id = t.soggetto_id and t.magazzino_escluso and not coalesce(fa.escluso_magazzino, false);

update public.lotti_fornitori lf
   set magazzino_deciso_il = now(), magazzino_deciso_da = 'fornitore non alimentare 17/11/2026', motivo_magazzino = 'non_alimentare'
  from tmp_nonalim_sog t where lf.soggetto_id = t.soggetto_id and t.magazzino_escluso;

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'magazzino', true, 'non_alimentare', 'fornitore non alimentare 17/11/2026' from tmp_nonalim_sog where magazzino_escluso;
