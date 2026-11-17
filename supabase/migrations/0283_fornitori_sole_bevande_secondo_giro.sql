-- 0283: con il riconoscimento di 0282, altri fornitori risultano di sole bevande (al massimo 1 prodotto non bevanda): Drink Up, Nasti Group. Segnati «Non è merce» (motivo «bevande»).
-- Le bevande restano ordinabili da lavagna e carrello (magazzino non escluso). Reversibile dalla scheda Fornitore.
create temp table tmp_bev_sog on commit drop as
with a as (
  select af.soggetto_id,
         count(*) filter (where public.lotti_non_prodotto(af.descrizione) = 'bibite e liquori') bev,
         count(*) filter (where public.lotti_non_prodotto(af.descrizione) is null) cibo
    from public.articoli_fornitore af group by 1)
select lf.soggetto_id from public.lotti_fornitori lf join a on a.soggetto_id = lf.soggetto_id
 where lf.stato = 'merce' and a.bev > 0 and a.cibo <= 1;

update public.lotti_fornitori lf
   set stato = 'non_merce', deciso_il = now(), deciso_da = 'fornitore di sole bevande 17/11/2026', motivo_esclusione = 'bevande'
  from tmp_bev_sog t where lf.soggetto_id = t.soggetto_id;

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'lotti', true, 'bevande', 'fornitore di sole bevande 17/11/2026' from tmp_bev_sog;
