-- Fatture emesse: di norma sono già nei corrispettivi (scontrino/RT). Il titolare lo dichiara fattura per fattura:
-- nei_corrispettivi = true  → già incluse nei corrispettivi: NON si sommano ai ricavi (default);
-- nei_corrispettivi = false → «aggiunta ai corrispettivi»: il totale (IVA 22 % scorporata) si somma ai ricavi.
alter table public.fatture_emesse add column if not exists nei_corrispettivi boolean not null default true;

create or replace function public.fattura_emessa_corrispettivi(p_id bigint, p_nei boolean)
returns void language plpgsql security definer set search_path = '' as $f$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  update public.fatture_emesse set nei_corrispettivi = p_nei where id = p_id;
  if not found then raise exception 'fattura emessa non trovata'; end if;
end $f$;
grant execute on function public.fattura_emessa_corrispettivi(bigint, boolean) to authenticated;

create or replace view public.conto_economico_mesi with (security_invoker = true) as
with corr as (
  select to_char(data, 'YYYY-MM') mese, sum(venduto) venduto, sum(imposta) imposta
  from public.corrispettivi where data >= date '2026-01-01' group by 1
), em as (
  select to_char(e.data, 'YYYY-MM') mese, sum(e.importo_totale / 1.22) imponibile
  from public.fatture_emesse e where e.data >= date '2026-01-01' and not e.nei_corrispettivi group by 1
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
