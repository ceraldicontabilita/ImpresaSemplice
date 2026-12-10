-- Fatture ricevute presenti nel Cassetto (elenco AdE) ma senza XML nel gestionale (titolare, 10/12/2026).
-- 1. Avviso in «Da caricare» per le fatture dal 2026 con stato «mancante», raggruppate per fornitore.
-- 2. Giro orario di cassetto_ricevute_collega(): l'avviso si chiude da solo quando l'XML viene caricato.
create or replace function privato.da_caricare_interna()
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to 'public'
as $function$
declare
  v jsonb := '[]'::jsonb;
  gt integer; rec boolean;
  ult date; prec date := (date_trunc('month', current_date) - interval '1 month')::date;
  fine_prec date := (date_trunc('month', current_date) - interval '1 day')::date;
  n integer; elenco text; tot numeric;
begin
  select max(data_contabile) into ult from public.movimenti_banca
   where conto_id = (select conto_id from public.movimenti_banca group by 1 order by max(data_contabile) desc limit 1);
  if ult is null then
    v := v || jsonb_build_object('chiave','estratto_banca','gravita','rosso',
      'titolo','Carica l''estratto conto bancario',
      'dettaglio','Non c''è nessun movimento bancario in archivio: serve l''estratto fino al ' || to_char(fine_prec,'DD/MM/YYYY') || ' (Saldo e movimenti C/C, PDF, o lista movimenti dell''home banking).',
      'pagina','s3/estratti-tutti');
  elsif ult < fine_prec - 2 then
    v := v || jsonb_build_object('chiave','estratto_banca','gravita','rosso',
      'titolo','Carica l''estratto conto bancario',
      'dettaglio','L''ultimo movimento in archivio è del ' || to_char(ult,'DD/MM/YYYY') || ': serve l''estratto fino al ' || to_char(fine_prec,'DD/MM/YYYY') || ' (Saldo e movimenti C/C, PDF, o lista movimenti dell''home banking).',
      'pagina','s3/estratti-tutti');
  end if;

  select count(*), string_agg(case when dal = al then to_char(dal,'DD/MM') else 'dal ' || to_char(dal,'DD/MM') || ' al ' || to_char(al,'DD/MM') end, ', ' order by dal),
         coalesce(sum(giorni),0), bool_or(al >= current_date - 7)
    into n, elenco, gt, rec from (
    with g as (select d::date d from generate_series(current_date - 60, current_date - 1, '1 day') d),
         m as (select g.d from g where not exists (select 1 from public.corrispettivi c where c.data = g.d) and g.d >= date '2026-01-01'),
         x as (select d, d - (row_number() over (order by d))::int grp from m)
    select min(d) dal, max(d) al, count(*) giorni from x group by grp) q;
  if n > 0 then
    v := v || jsonb_build_object('chiave','corrispettivi','gravita', case when rec then 'rosso' else 'giallo' end,
      'titolo','Scarica i corrispettivi XML: ' || gt || ' giorni senza chiusura',
      'dettaglio', elenco || '. Scaricali dal portale Fatture e Corrispettivi (Agenzia delle Entrate) e caricali qui. Se il locale era chiuso, ignora.',
      'pagina','s2/corrispettivi');
  end if;

  select count(*), string_agg(initcap(nominativo), ', ' order by nominativo) into n, elenco from (
    select nominativo from public.cedolini
     where coalesce(tipo,'') not in ('13','14','tredicesima','quattordicesima') and anno*12+mese >= extract(year from prec)*12+extract(month from prec) - 2
     group by nominativo
    having max(anno*12+mese) < extract(year from prec)*12+extract(month from prec)) q
   where not exists (select 1 from public.cedolini_non_dovuti nd join public.dipendenti dd on dd.id = nd.dipendente_id
                      where upper(dd.nominativo) = upper(q.nominativo) and nd.revocato_il is null
                        and nd.anno = extract(year from prec) and nd.mese = extract(month from prec));
  if n > 0 then
    v := v || jsonb_build_object('chiave','cedolini_mancanti','gravita','giallo',
      'titolo','Mancano le buste paga di ' || to_char(prec,'MM/YYYY') || ' (' || n || ')',
      'dettaglio', elenco || '. La posta è letta ogni pochi minuti: se arrivano dallo studio si caricano da sole, altrimenti caricale in Paghe.',
      'pagina','s12/cedolini');
  end if;

  select count(*) into n from public.fatture_estere
   where data >= date '2026-01-01' and storica is null and movimento_id is null and paypal_id is null and estratto_carta_id is null
     and movimento_sumup_codice is null and estratto_sumup_id is null and resoconto_commissioni_id is null;
  if n > 0 then
    v := v || jsonb_build_object('chiave','estere_senza_pagamento','gravita','giallo',
      'titolo', n || ' fatture estere senza pagamento collegato',
      'dettaglio','Carica l''estratto della carta o di PayPal/SumUp del mese della fattura: il gestionale le collega da solo.',
      'pagina','s3/estratti-tutti');
  end if;

  select sum(q.n), string_agg(q.fornitore || ' (' || q.n || ')', ', ' order by q.n desc, q.fornitore), sum(q.tot)
    into n, elenco, tot
    from (select fornitore, count(*) n, sum(coalesce(imponibile,0) + coalesce(imposta,0)) tot
            from public.cassetto_fatture_ricevute
           where stato = 'mancante' and data_emissione >= date '2026-01-01'
           group by fornitore) q;
  if coalesce(n,0) > 0 then
    v := v || jsonb_build_object('chiave','fatture_cassetto_mancanti','gravita','giallo',
      'titolo', n || ' fatture ricevute nel Cassetto ma non nel gestionale',
      'dettaglio', elenco || ', totale ' || to_char(tot,'FM999G999G990D00') || ' €. Scarica gli XML dal Cassetto fiscale (Fatture e Corrispettivi) e caricali qui.',
      'pagina','s1/importa');
  end if;

  select max(d.start_time)::date into ult from cron.job j join cron.job_run_details d on d.jobid = j.jobid
   where j.jobname = 'posta-leggi' and d.status = 'succeeded';
  if ult is null or ult < current_date - 1 then
    v := v || jsonb_build_object('chiave','posta_ferma','gravita','rosso','titolo','La lettura della posta è ferma',
      'dettaglio','Nessuna lettura riuscita dal ' || coalesce(to_char(ult,'DD/MM/YYYY'),'—') || ': fatture estere e buste paga non arrivano.','pagina','s1/importa');
  end if;
  return v;
end $function$;

select cron.schedule('cassetto-ricevute-collega', '23 * * * *', $$select public.cassetto_ricevute_collega()$$);
select public.cassetto_ricevute_collega();
