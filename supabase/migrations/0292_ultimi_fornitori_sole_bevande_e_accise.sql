-- 0292: ultimi fornitori di sole bevande segnati «Non è merce» (richiesta del titolare, 17/11/2026): Villa Sandi, Top Spina (fusti di birra, CO2, cauzioni), Zanin 1895, Distilleria Caffo.
-- Restano nel magazzino (lavagna e carrello). Inoltre accise, cauzioni, contrassegni, omaggi e storni sono righe «spese e sconti», non prodotti (funzione lotti_non_prodotto).
-- Il riconoscimento delle righe è stato aggiornato con replace sulla definizione della funzione (0275-0282): vedere la versione attuale con \sf public.lotti_non_prodotto.
do $do$
declare d text;
begin
  d := pg_get_functiondef('public.lotti_non_prodotto(text)'::regprocedure);
  d := replace(d, '|canone|ecotass)''', '|canone|ecotass|accis[ae]|cauzion|contrassegn|omaggi|storno)''');
  execute d;
end $do$;

update public.articoli_fornitore
   set stato = 'escluso', nome_nostro_id = null, deciso_il = now(),
       deciso_da = 'esclusione automatica 17/11/2026 (' || public.lotti_non_prodotto(descrizione) || ')'
 where stato = 'da_associare' and public.lotti_non_prodotto(descrizione) is not null;

create temp table tmp_bev4 on commit drop as
select lf.soggetto_id from public.lotti_fornitori lf join public.soggetti s on s.id = lf.soggetto_id
 where lf.stato = 'merce' and (s.denominazione ilike 'Villa Sandi%' or s.denominazione ilike 'TOP SPINA%' or s.denominazione ilike 'ZANIN 1895%' or s.denominazione ilike 'DISTILLERIA F.LLI CAFFO%');

update public.lotti_fornitori lf
   set stato = 'non_merce', deciso_il = now(), deciso_da = 'fornitore di sole bevande 17/11/2026', motivo_esclusione = 'bevande'
  from tmp_bev4 t where lf.soggetto_id = t.soggetto_id;

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'lotti', true, 'bevande', 'fornitore di sole bevande 17/11/2026' from tmp_bev4;
