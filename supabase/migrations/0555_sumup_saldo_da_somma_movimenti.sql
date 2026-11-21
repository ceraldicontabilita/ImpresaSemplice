-- 0555: correzione di 0554. Il saldo del conto SumUp a inizio e fine mese si calcola sommando i movimenti (movimenti_sumup.importo), non leggendo la colonna «saldo»:
-- dentro lo stesso giorno l'ordine delle righe non è sicuro e a fine settembre dava 28.610,77 invece di 25.610,77. Controllo: agosto 12.924,84, settembre 25.610,77,
-- ottobre 16.446,75, 16/11/2026 5.191,99 (uguale all'ultima riga del registro).
create or replace function public.sumup_estratto_documento(p_anno integer, p_mese integer)
returns jsonb language sql stable security invoker set search_path = '' as $f$
with q as (select make_date(p_anno, p_mese, 1) as dal, (make_date(p_anno, p_mese, 1) + interval '1 month')::date as al),
mm as (select m.* from public.movimenti_sumup m, q where m.data >= q.dal and m.data < q.al)
select jsonb_build_object(
  'giorni', (select coalesce(jsonb_agg(jsonb_build_object('data', r.periodo_inizio, 'lordo', r.lordo, 'in_attesa', r.in_attesa, 'commissioni', r.commissioni,
                'rimborsi', r.rimborsi_detrazioni, 'depositato', r.depositato,
                'drive_id', (select p.drive_id from public.documenti_posizioni p where p.documento_id = r.documento_id order by p.id limit 1)) order by r.periodo_inizio), '[]'::jsonb)
             from public.sumup_rendiconti r, q where r.tipo = 'giorno' and r.periodo_inizio >= q.dal and r.periodo_inizio < q.al),
  'mese', (select jsonb_build_object('lordo', r.lordo, 'in_attesa', r.in_attesa, 'commissioni', r.commissioni, 'rimborsi', r.rimborsi_detrazioni, 'depositato', r.depositato,
                'nome_file', d.nome_file, 'drive_id', (select p.drive_id from public.documenti_posizioni p where p.documento_id = r.documento_id order by p.id limit 1))
           from public.sumup_rendiconti r join public.documenti d on d.id = r.documento_id, q where r.tipo = 'mese' and r.periodo_inizio >= q.dal and r.periodo_inizio < q.al limit 1),
  'coerenza', (select to_jsonb(c) from public.sumup_coerenza_mesi c, q where c.mese = q.dal),
  'conto', (select jsonb_build_object(
      'registro_dal', (select min(data) from public.movimenti_sumup), 'registro_al', (select max(data) from public.movimenti_sumup),
      'righe', (select count(*) from mm),
      'saldo_inizio', (select coalesce(sum(m2.importo), 0) from public.movimenti_sumup m2, q where m2.data < q.dal),
      'saldo_fine', (select coalesce(sum(m2.importo), 0) from public.movimenti_sumup m2, q where m2.data < q.al),
      'entrate', (select coalesce(sum(importo), 0) from mm where importo > 0),
      'uscite_giroconti', (select coalesce(sum(importo), 0) from mm where importo < 0 and riferimento ilike 'ceraldi group srl%'),
      'uscite_altre', (select coalesce(sum(importo), 0) from mm where importo < 0 and riferimento not ilike 'ceraldi group srl%'),
      'api_versamenti', (select coalesce(sum(v.importo), 0) from public.sumup_versamenti v, q where v.tipo = 'PAYOUT' and v.data >= q.dal and v.data < q.al))),
  'giroconti', (select coalesce(jsonb_agg(jsonb_build_object('data', m.data, 'importo', -m.importo, 'riferimento', m.riferimento,
                  'banca', (select jsonb_build_object('mov', b.id, 'data', b.data_contabile) from public.movimenti_banca b
                            where b.importo = -m.importo and b.descrizione ilike '%giroconto%' and b.data_contabile between m.data and m.data + 5 order by b.data_contabile limit 1)) order by m.data, m.codice), '[]'::jsonb)
                from mm m where m.importo < 0 and m.riferimento ilike 'ceraldi group srl%'),
  'uscite', (select coalesce(jsonb_agg(jsonb_build_object('data', m.data, 'a_chi', m.riferimento, 'importo', -m.importo,
                  'causale', (select b.causale from public.sumup_bonifici_inviati b where b.data_pagamento = m.data and b.importo = -m.importo order by b.beneficiario limit 1)) order by m.data, m.codice), '[]'::jsonb)
             from mm m where m.importo < 0 and m.riferimento not ilike 'ceraldi group srl%')
);
$f$;
grant execute on function public.sumup_estratto_documento(integer, integer) to authenticated;
