-- Coerenza dei versamenti SumUp (sola lettura): per ogni mese, il netto dei versamenti giornalieri deve tornare
-- sul resoconto mensile. Se un giorno manca nel Drive, il mese non torna e la vista lo mostra, con i giorni
-- senza rapporto giornaliero. Nessuna scrittura su pagamenti, saldi o stati.

create or replace view public.sumup_versamenti_coerenza as
with mensile as (
  select date_trunc('month', v.periodo_inizio)::date as mese, v.netto as netto_mese
  from public.sumup_versamenti_resoconti v where v.tipo = 'mese'
), giorni_righe as (
  select r.data, sum(r.netto) as netto_giorno
  from public.sumup_versamenti_righe r join public.sumup_versamenti_resoconti v using (documento_id)
  where v.tipo = 'giorno' group by r.data
), mensile_righe as (
  select r.data, sum(r.netto) as netto_giorno_mese
  from public.sumup_versamenti_righe r join public.sumup_versamenti_resoconti v using (documento_id)
  where v.tipo = 'mese' group by r.data
), mancanti as (
  select date_trunc('month', m.data)::date as mese, count(*) as giorni_senza_rapporto, sum(m.netto_giorno_mese) as netto_senza_rapporto
  from mensile_righe m left join giorni_righe g using (data)
  where g.netto_giorno is null group by 1
)
select m.mese, m.netto_mese,
  coalesce((select sum(g.netto_giorno) from giorni_righe g where date_trunc('month', g.data)::date = m.mese), 0) as netto_giorni,
  coalesce(x.giorni_senza_rapporto, 0) as giorni_senza_rapporto,
  coalesce(x.netto_senza_rapporto, 0) as netto_senza_rapporto,
  (coalesce(x.netto_senza_rapporto, 0) = 0) as giorni_completi
from mensile m left join mancanti x on x.mese = m.mese;
