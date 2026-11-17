-- 0285: Big Food e Metro Italia segnati «Non è merce» su richiesta del titolare (17/11/2026). Restano nel magazzino (lavagna e carrello).
-- Attenzione: vendono anche molto cibo vero (Big Food 520 articoli, Metro Italia 365): quel cibo non entra più in Lotti (FIFO, coda).
-- Associazioni e prezzi delle ricette invariati. Reversibile dalla scheda Fornitore («Escludi da Lotti» = No).
create temp table tmp_bf_sog on commit drop as
select lf.soggetto_id
  from public.lotti_fornitori lf join public.soggetti s on s.id = lf.soggetto_id
 where lf.stato = 'merce' and (s.denominazione ilike 'BIG FOOD SRL%' or s.denominazione ilike 'METRO Italia S.p.A.%');

update public.lotti_fornitori lf
   set stato = 'non_merce', deciso_il = now(), deciso_da = 'Big Food e Metro Italia su richiesta del titolare 17/11/2026', motivo_esclusione = 'altro'
  from tmp_bf_sog t where lf.soggetto_id = t.soggetto_id;

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'lotti', true, 'altro', 'Big Food e Metro Italia su richiesta del titolare 17/11/2026' from tmp_bf_sog;
