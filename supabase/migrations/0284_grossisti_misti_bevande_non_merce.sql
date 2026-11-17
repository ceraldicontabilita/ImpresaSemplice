-- 0284: i 10 grossisti misti di bevande (con qualche prodotto di cibo) segnati «Non è merce» su richiesta del titolare (17/11/2026):
-- Siro, Sud Ingrosso, Di Cosmo, Europa 23, Di Vincenzo Group, Enoteca Dante, Cinoglosso, Eureka, Napoli Horeca, Sunrise.
-- Restano nel magazzino (lavagna e carrello). Le associazioni già fatte (nomi nostri) e i prezzi delle ricette non cambiano: ordini_prezzi_ultimi non dipende da questo flag.
-- Si perdono solo i lotti FIFO e la coda «da associare» di questi fornitori. Non toccati: Big Food, Metro Italia, Langellotti, AP Commerciale (grossisti alimentari con molto cibo vero).
create temp table tmp_misti_sog on commit drop as
select lf.soggetto_id
  from public.lotti_fornitori lf join public.soggetti s on s.id = lf.soggetto_id
 where lf.stato = 'merce'
   and (s.denominazione ilike 'SIRO S.R.L.%' or s.denominazione ilike 'SUD INGROSSO DI VINCENZO%' or s.denominazione ilike 'DI COSMO S.R.L.%'
        or s.denominazione ilike 'Europa 23 S.R.L.%' or s.denominazione ilike 'DI VINCENZO GROUP%' or s.denominazione ilike 'ENOTECA DANTE%'
        or s.denominazione ilike 'INGROSSO E DISTRIBUZIONE BIBITE DI CINOGLOSSO%' or s.denominazione ilike 'EUREKA ONLUS%'
        or s.denominazione ilike 'NAPOLI HORECA%' or s.denominazione ilike 'SUNRISE SRL%');

update public.lotti_fornitori lf
   set stato = 'non_merce', deciso_il = now(), deciso_da = 'grossista misto di bevande 17/11/2026', motivo_esclusione = 'bevande'
  from tmp_misti_sog t where lf.soggetto_id = t.soggetto_id;

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'lotti', true, 'bevande', 'grossista misto di bevande 17/11/2026' from tmp_misti_sog;
