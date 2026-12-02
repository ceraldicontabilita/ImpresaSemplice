create or replace function public.dashboard_riepilogo()
returns jsonb
language sql
stable
set search_path to ''
as $function$
  with libri as (
    select 'cassa' as registro, count(*) as righe,
      coalesce(sum(entrata), 0) as entrate, coalesce(sum(uscita), 0) as uscite
    from public.prima_nota_cassa_libro
    where data >= date '2026-01-01' and data < date '2027-01-01'
    union all
    select 'banca', count(*), coalesce(sum(entrata), 0), coalesce(sum(uscita), 0)
    from public.prima_nota_banca_libro
    where data >= date '2026-01-01' and data < date '2027-01-01'
    union all
    select registro, count(*), coalesce(sum(importo) filter (where importo > 0), 0),
      coalesce(-sum(importo) filter (where importo < 0), 0)
    from public.prima_nota
    where registro not in ('cassa', 'banca') and annullato_il is null
      and data >= date '2026-01-01' and data < date '2027-01-01'
    group by registro
  ), pagamenti as (
    select stato, count(*) as fatture
    from public.fatture_pagamento_controllo
    where data >= date '2026-01-01' and data < date '2027-01-01'
    group by stato
  )
  select jsonb_build_object(
    'prima_nota_2026', (select coalesce(jsonb_agg(libri order by registro), '[]'::jsonb) from libri where righe > 0),
    'fatture_stati', (select coalesce(jsonb_object_agg(stato, fatture), '{}'::jsonb) from pagamenti),
    'fatture_ricevute_2026', (select count(*) from public.fatture where verso = 'ricevuta'
      and data >= date '2026-01-01' and data < date '2027-01-01'),
    'corrispettivi_2026', (select count(*) from public.corrispettivi
      where data >= date '2026-01-01' and data < date '2027-01-01'),
    'documenti', jsonb_build_object('totali', (select count(*) from public.documenti),
      'senza_categoria', (select count(*) from public.documenti where categoria is null)),
    'alert', (select count(*) from public.alert_riepilogo())
  );
$function$;
