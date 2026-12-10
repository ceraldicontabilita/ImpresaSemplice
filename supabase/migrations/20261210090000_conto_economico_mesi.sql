-- Controllo di gestione: ricavi, costi e margine per mese (solo dati dal 2026, quelli che entrano in contabilità).
-- Ricavi = corrispettivi al netto IVA + fatture emesse; costi = fatture ricevute (imponibile, note di credito in meno),
-- divisi in merce (alimenta Lotti) e altri costi, secondo la scheda del fornitore.
create or replace view public.conto_economico_mesi with (security_invoker = true) as
with corr as (
  select to_char(data, 'YYYY-MM') mese, sum(venduto) venduto, sum(imposta) imposta
  from public.corrispettivi where data >= date '2026-01-01' group by 1
), em as (
  select to_char(f.data, 'YYYY-MM') mese, sum(case when coalesce(f.nota_credito,false) then -abs(f.imponibile) else f.imponibile end) imponibile
  from public.fatture f where f.verso = 'emessa' and f.data >= date '2026-01-01' group by 1
), co as (
  select to_char(f.data, 'YYYY-MM') mese,
    sum(case when coalesce(fs.lotti_stato, 'da_decidere') = 'merce' then (case when coalesce(f.nota_credito,false) then -abs(f.imponibile) else f.imponibile end) else 0 end) merce,
    sum(case when coalesce(fs.lotti_stato, 'da_decidere') = 'merce' then 0 else (case when coalesce(f.nota_credito,false) then -abs(f.imponibile) else f.imponibile end) end) altri
  from public.fatture f left join public.fornitori_scheda fs on fs.soggetto_id = f.soggetto_id
  where f.verso = 'ricevuta' and f.data >= date '2026-01-01' and f.imponibile is not null group by 1
), mesi as (select mese from corr union select mese from em union select mese from co)
select m.mese,
  round(coalesce(corr.venduto,0) - coalesce(corr.imposta,0), 2) ricavi_corrispettivi,
  round(coalesce(em.imponibile,0), 2) ricavi_fatture,
  round(coalesce(co.merce,0), 2) costi_merce,
  round(coalesce(co.altri,0), 2) costi_altri
from mesi m left join corr using (mese) left join em using (mese) left join co using (mese);
grant select on public.conto_economico_mesi to authenticated;
