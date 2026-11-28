-- Il piano originario inviato al commercialista il 25/02/2026 coincide con il modulo
-- di pagamento e con le sei quietanze inviate il 17/03/2026.
-- L'altro prospetto con lo stesso identificativo rimane consultabile tra le lettere.
insert into public.riscossione_rateizzi
  (protocollo,ente,data_istanza,data_accoglimento,n_rate,importo_rateizzato,di_cui_ruolo,
   di_cui_mora,di_cui_compensi,cartelle,documento_id,note)
select '904285','Agenzia delle entrate-Riscossione',date '2025-10-01',date '2025-10-01',
  6,7529.50,7529.50,0,0,array['37120250002792001','07120250137550929','07120250145650421'],
  d.id,'Piano originario documentato dalle quietanze. Esiste un secondo prospetto con capitale di 3.759,29 euro. Lo stato del rimborso IRAP 2022 resta da verificare sul fascicolo.'
from public.documenti d
where d.sha256='3f369c556298b77b90b8c02cb123e0d44d9f271074b469df4dc14ec8fcf6e1ff'
on conflict (protocollo) do nothing;

with piano(n,scadenza,capitale,interessi,spese,importo,codice_avviso) as (
  values
    (1,date '2025-10-13',1260.90,0.00,11.76,1272.66,'180071115560088852'),
    (2,date '2025-11-13',1253.70,0.09,0.00,1253.79,'180071115560089862'),
    (3,date '2025-12-13',1249.94,10.17,0.00,1260.11,'180071115560090771'),
    (4,date '2026-01-13',1252.45,7.64,0.00,1260.09,'180071115560091983'),
    (5,date '2026-02-13',1254.98,5.11,0.00,1260.09,'180071115560092791'),
    (6,date '2026-03-13',1257.53,2.56,0.00,1260.09,'180071115560093506')
)
insert into public.riscossione_rate
  (protocollo,n,scadenza,quota_capitale,quota_mora,quota_interessi,quota_compensi,spese,importo,
   stato,pagata_il,importo_pagato,via,ricevuta_documento_id,nota,collegata_il)
select z.protocollo,r.n,r.scadenza,r.capitale,0,r.interessi,0,r.spese,r.importo,
  case when p.documento_id is null then 'da_associare' else 'pagata' end,
  p.data_pagamento,p.importo,case when p.documento_id is not null then 'bollettino' end,
  p.documento_id,'Codice avviso del modulo AdER: '||r.codice_avviso,
  case when p.documento_id is not null then now() end
from piano r
join public.riscossione_rateizzi z on z.protocollo='904285'
join public.documenti lettera on lettera.id=z.documento_id
  and lettera.sha256='3f369c556298b77b90b8c02cb123e0d44d9f271074b469df4dc14ec8fcf6e1ff'
left join lateral (
  select (array_agg(q.documento_id))[1] documento_id, min(q.data_pagamento) data_pagamento, min(q.importo) importo
  from public.pagopa_documenti q
  where q.codice_avviso=r.codice_avviso and q.importo=r.importo and q.data_pagamento is not null
    and coalesce(q.attivo,true) and q.esito='Confermata - Eseguita'
    and exists (
      select 1 from public.documenti_posizioni dp where dp.documento_id=q.documento_id and dp.drive_id is not null
    )
  having count(*)=1
) p on true
on conflict (protocollo,n) do nothing;
