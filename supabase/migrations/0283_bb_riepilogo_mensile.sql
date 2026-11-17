-- 0283 · B&B: riepilogo mensile di incassi e consumi per struttura (sola lettura).
-- Dal vecchio gestionale (bb_tit_stato / fatture da emettere): il titolare vede, mese per mese, quanto è entrato con le ricariche,
-- quanto è stato rimborsato e quanto è stato consumato (QR ospite, asporto, asporto non ritirato).
-- Calcolato dal registro dei movimenti (bb_movimenti_wallet): stessa fonte del saldo. Mese in ora italiana.
-- «security_invoker»: la vista rispetta le regole delle tabelle, la leggono solo gli utenti ammessi.
-- Nessuna parola di cancellazione.

create or replace view public.bb_riepilogo_mensile with (security_invoker = true) as
select
  (date_trunc('month', m.creato_il at time zone 'Europe/Rome'))::date as mese,
  m.struttura_id,
  s.nome,
  coalesce(sum(m.importo) filter (where m.tipo = 'ricarica'), 0)::numeric(12,2) as ricariche,
  (-coalesce(sum(m.importo) filter (where m.tipo = 'rimborso'), 0))::numeric(12,2) as rimborsi,
  (-coalesce(sum(m.importo) filter (where m.tipo = 'consumo' and m.voucher_id is not null), 0))::numeric(12,2) as consumi_qr,
  (-coalesce(sum(m.importo) filter (where m.tipo = 'consumo' and m.asporto_id is not null), 0))::numeric(12,2) as consumi_asporto,
  coalesce(sum(m.importo) filter (where m.tipo = 'storno'), 0)::numeric(12,2) as storni,
  count(*) filter (where m.tipo = 'consumo' and m.voucher_id is not null) as colazioni
from public.bb_movimenti_wallet m
join public.bb_strutture s on s.id = m.struttura_id
group by 1, m.struttura_id, s.nome;
