-- Riconciliazione per estratto (logica di Dolibarr): saldo iniziale + movimenti = saldo finale, e il saldo iniziale deve uguagliare il finale dell'estratto precedente dello stesso conto.
create or replace view public.estratti_quadratura with (security_invoker = true) as
with e as (
  select e.id, e.conto_id, e.data_inizio, e.data_fine, e.saldo_iniziale, e.saldo_finale, coalesce(e.provvisorio, false) as provvisorio,
         (select coalesce(sum(m.importo), 0) from public.movimenti_banca m where m.estratto_id = e.id) as movimenti,
         (select count(*) from public.movimenti_banca m where m.estratto_id = e.id) as n_movimenti,
         lag(e.saldo_finale) over (partition by e.conto_id order by e.data_fine) as saldo_finale_precedente,
         lag(e.data_fine) over (partition by e.conto_id order by e.data_fine) as data_fine_precedente
  from public.estratti e where e.sostituito_il is null
)
select e.id, e.conto_id, c.banca, c.intestazione, right(coalesce(c.iban, ''), 6) as fine_iban,
       e.data_inizio, e.data_fine, e.saldo_iniziale, e.movimenti, e.saldo_finale, e.provvisorio, e.n_movimenti,
       round(e.saldo_iniziale + e.movimenti - e.saldo_finale, 2) as differenza,
       e.data_fine_precedente,
       case when e.saldo_finale_precedente is null then null else round(e.saldo_iniziale - e.saldo_finale_precedente, 2) end as salto_rispetto_precedente
from e left join public.conti c on c.id = e.conto_id;
grant select on public.estratti_quadratura to authenticated;
