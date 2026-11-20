-- 0541: nel documento «Genera estratto conto PayPal» i pagamenti a Intesa Sanpaolo, Mooney e Nexi (PSP di PagoPA) sono riconosciuti come PAGAMENTI DI VERBALI / PagoPA
-- grazie alle ricevute già registrate in pagopa_documenti (122 documenti), invece di risultare «senza fattura».
-- (Titolare 20/11/2026: «Intesa Sanpaolo 58,55 € ×5 possono essere verbali auto, ma perché non ricordi se hai registrato i documenti?»)
-- Abbinamento: stessa data (±1 giorno) e totale della ricevuta = importo del pagamento PayPal (importo + 1,50 € di commissione). Se per la stessa data e lo stesso importo
-- ci sono due verbali (es. 19/06/2025: A25111100610 e A25111105244) si elencano entrambi. Per ogni verbale si dice targa, ente e conducente (verbali_conducente).
create or replace function public.paypal_estratto_documento(p_anno integer, p_mese integer)
returns jsonb language sql stable security invoker set search_path = '' as $f$
with righe as (
  select r.*, row_number() over () as ord from public.paypal_estratto_mese(p_anno, p_mese) r
), arr as (
  select coalesce(jsonb_agg((to_jsonb(r) - 'ord') || jsonb_build_object('email', pm.email, 'tariffa', pm.tariffa, 'banca_descr', mb.descrizione,
      'pagopa', (select coalesce(jsonb_agg(distinct jsonb_build_object('verbale', g.verbale, 'targa', g.targa, 'ente', g.ente, 'oggetto', left(g.oggetto, 60),
                   'importo', g.importo, 'commissione', g.commissione, 'totale', g.totale, 'psp', g.psp, 'data', g.data_pagamento,
                   'conducente', (select vc.conducente from public.verbali_conducente vc where vc.numero = g.verbale limit 1))), '[]'::jsonb)
                 from public.pagopa_documenti g
                 where r.tipo ilike 'Pagamento%' and g.attivo and g.data_pagamento between r.data - 1 and r.data + 1 and g.totale = -r.importo)
    ) order by r.ord), '[]'::jsonb) as righe
  from righe r join public.paypal_movimenti pm on pm.transaction_id = r.transaction_id left join public.movimenti_banca mb on mb.id = r.banca_mov
), uff as (
  select e.dal, e.al, e.saldo_iniziale, e.saldo_finale, e.movimenti, d.nome_file,
         (select p.drive_id from public.documenti_posizioni p where p.documento_id = e.documento_id order by p.id limit 1) as drive_id
  from public.paypal_estratti e join public.documenti d on d.id = e.documento_id
  where e.saldo_iniziale is not null and e.dal = make_date(p_anno, p_mese, 1) and coalesce(d.categoria, '') not like 'Da eliminare%'
  order by e.documento_id limit 1
)
select jsonb_build_object(
  'conto', (select to_jsonb(c) from public.paypal_conto c limit 1),
  'ufficiale', (select to_jsonb(u) from uff u),
  'righe', (select righe from arr),
  'mandato_sdd', (select substring(x->>'banca_descr' from 'SDD CORE: ([A-Za-z0-9]+)') from jsonb_array_elements((select righe from arr)) x where x->>'banca_descr' ilike '%SDD CORE%' limit 1)
);
$f$;
