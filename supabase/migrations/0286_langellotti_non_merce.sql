-- 0286: Langellotti Group segnato «Non è merce» su richiesta del titolare (17/11/2026). Resta nel magazzino (lavagna e carrello). Reversibile dalla scheda Fornitore.
create temp table tmp_lg_sog on commit drop as
select lf.soggetto_id
  from public.lotti_fornitori lf join public.soggetti s on s.id = lf.soggetto_id
 where lf.stato = 'merce' and s.denominazione ilike 'LANGELLOTTI GROUP%';

update public.lotti_fornitori lf
   set stato = 'non_merce', deciso_il = now(), deciso_da = 'Langellotti su richiesta del titolare 17/11/2026', motivo_esclusione = 'altro'
  from tmp_lg_sog t where lf.soggetto_id = t.soggetto_id;

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'lotti', true, 'altro', 'Langellotti su richiesta del titolare 17/11/2026' from tmp_lg_sog;
