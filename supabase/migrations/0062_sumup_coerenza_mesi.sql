-- Coerenza SumUp (sola lettura): per ogni mese, la somma dei rapporti giornalieri deve tornare sul rapporto mensile.
-- Identità verificate sui dati (agosto 2026):
--   * commissioni, rimborsi e depositato: somma dei giorni = mese;
--   * lordo: somma dei giorni − somma degli «in attesa» dei giorni = lordo mese − «in attesa» del mese
--     (il lordo di ciascun giorno include ciò che è ancora in attesa; il mese lo esclude).
-- Vista di controllo: nessuna scrittura su pagamenti, saldi o stati.

create or replace view public.sumup_coerenza_mesi as
with giorni as (
  select date_trunc('month', periodo_inizio)::date as mese,
    count(*) as giorni,
    sum(lordo) as lordo, sum(in_attesa) as in_attesa,
    sum(commissioni) as commissioni, sum(rimborsi_detrazioni) as rimborsi_detrazioni, sum(depositato) as depositato
  from public.sumup_rendiconti where tipo = 'giorno'
  group by 1
), mesi as (
  select date_trunc('month', periodo_inizio)::date as mese, lordo, in_attesa, commissioni, rimborsi_detrazioni, depositato
  from public.sumup_rendiconti where tipo = 'mese'
)
select m.mese, g.giorni,
  g.lordo - g.in_attesa as lordo_netto_giorni, m.lordo - m.in_attesa as lordo_netto_mese,
  g.commissioni as commissioni_giorni, m.commissioni as commissioni_mese,
  g.depositato as depositato_giorni, m.depositato as depositato_mese,
  (g.lordo - g.in_attesa = m.lordo - m.in_attesa and g.commissioni = m.commissioni
   and g.rimborsi_detrazioni = m.rimborsi_detrazioni and g.depositato = m.depositato) as coerente
from mesi m left join giorni g on g.mese = m.mese;
