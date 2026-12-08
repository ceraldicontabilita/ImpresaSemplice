update public.riscossione_rate r
set nota = concat_ws(' · ', nullif(r.nota, ''),
  'Piano superato dalla definizione agevolata (adesione «Totale» sulla cartella ' ||
  case r.protocollo when '313922' then '07120130079039185' when '325328' then '07120140090627877' when '396164' then '37120130005952092' end ||
  '), con primo versamento RAV del 30/11/2017; ultimo pagamento del portale 2018. Nessuna quietanza per questa rata. Riscontro dagli estratti analitici del portale del 07/12/2026; da confermare dal titolare, non è una dichiarazione di pagamento.')
where r.protocollo in ('313922','325328','396164')
  and r.stato = 'da_associare'
  and r.scadenza >= date '2017-10-01'
  and jsonb_array_length(coalesce(r.dichiarazioni_pagamento, '[]'::jsonb)) = 0
  and coalesce(r.nota, '') not like '%definizione agevolata%';