-- «Da caricare»: se in archivio non c'è nessun movimento bancario l'avviso dell'estratto compare
-- (prima un archivio vuoto non dava avvisi). Il testo cita anche la lista movimenti, che vale come estratto.
create or replace function privato.da_caricare_interna() returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare
  v jsonb := '[]'::jsonb;
  gt integer; rec boolean;
  ult date; prec date := (date_trunc('month', current_date) - interval '1 month')::date;
  fine_prec date := (date_trunc('month', current_date) - interval '1 day')::date;
  n integer; elenco text;
begin
  -- 1. Estratto conto bancario (conto principale: quello con i movimenti più recenti)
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

  -- 2. Corrispettivi XML: giorni senza chiusura negli ultimi 60 giorni, in una sola voce con i periodi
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

  -- 3. Buste paga del mese scorso mancanti per chi ha avuto buste di recente
  select count(*), string_agg(initcap(nominativo), ', ' order by nominativo) into n, elenco from (
    select nominativo from public.cedolini
     where coalesce(tipo,'') not in ('13','14') and anno*12+mese >= extract(year from prec)*12+extract(month from prec) - 2
     group by nominativo
    having max(anno*12+mese) < extract(year from prec)*12+extract(month from prec)) q;
  if n > 0 then
    v := v || jsonb_build_object('chiave','cedolini_mancanti','gravita','giallo',
      'titolo','Mancano le buste paga di ' || to_char(prec,'MM/YYYY') || ' (' || n || ')',
      'dettaglio', elenco || '. La posta è letta ogni pochi minuti: se arrivano dallo studio si caricano da sole, altrimenti caricale in Paghe.',
      'pagina','s12/cedolini');
  end if;

  -- 4. Fatture estere del 2026 senza pagamento collegato
  select count(*) into n from public.fatture_estere
   where data >= date '2026-01-01' and storica is null and movimento_id is null and paypal_id is null and estratto_carta_id is null
     and movimento_sumup_codice is null and estratto_sumup_id is null and resoconto_commissioni_id is null;
  if n > 0 then
    v := v || jsonb_build_object('chiave','estere_senza_pagamento','gravita','giallo',
      'titolo', n || ' fatture estere senza pagamento collegato',
      'dettaglio','Carica l''estratto della carta o di PayPal/SumUp del mese della fattura: il gestionale le collega da solo.',
      'pagina','s3/estratti-tutti');
  end if;

  -- 5. Lettura della posta ferma da più di un giorno
  select max(d.start_time)::date into ult from cron.job j join cron.job_run_details d on d.jobid = j.jobid
   where j.jobname = 'posta-leggi' and d.status = 'succeeded';
  if ult is null or ult < current_date - 1 then
    v := v || jsonb_build_object('chiave','posta_ferma','gravita','rosso','titolo','La lettura della posta è ferma',
      'dettaglio','Nessuna lettura riuscita dal ' || coalesce(to_char(ult,'DD/MM/YYYY'),'—') || ': fatture estere e buste paga non arrivano.','pagina','s1/importa');
  end if;
  return v;
end $$;
revoke all on function privato.da_caricare_interna() from public, anon, authenticated;
