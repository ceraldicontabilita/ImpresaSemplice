-- Alert e Dashboard (sezione 1 della guida). Sola lettura: nessuna scrittura.
create or replace function public.alert_riepilogo()
returns table(gravita text, titolo text, quantita bigint, dettaglio text, pannello text)
language sql stable security invoker set search_path = public
as $$
  select 'alta'::text, 'Registrazioni con fattura non ancora letta'::text, count(*)::bigint, 'La fattura non è ancora arrivata alla lettura: la registrazione resta in sospeso'::text, 'primanota'::text from prima_nota_scarti where risolto_il is null having count(*) > 0
  union all select 'media', 'Fatture da collegare a un pagamento', count(*), 'Stati: banca da collegare, cassa dichiarata, misto da decidere', 'dapagare' from fatture_pagamento_controllo where stato in ('banca_da_collegare','misto_da_decidere','cassa_dichiarata') having count(*) > 0
  union all select 'media', 'Avvisi aperti (cartelle, atti, scadenze)', count(*), 'Da chiudere quando pagati o risolti', 'avvisi' from avvisi where chiuso_il is null having count(*) > 0
  union all select 'bassa', 'Documenti letti e non ancora guardati', count(*), 'Senza categoria', 'stato' from documenti where letto_il is not null and guardato_il is null and categoria is null having count(*) > 0
  union all select 'bassa', 'Documenti scartati dalla lettura', count(*), 'Da rivedere con il motivo', 'stato' from documenti where esito_lettura = 'scartato' having count(*) > 0;
$$;

create or replace function public.dashboard_riepilogo()
returns jsonb
language sql stable security invoker set search_path = public
as $$
  select jsonb_build_object(
    'prima_nota_2026', (select coalesce(jsonb_agg(t), '[]'::jsonb) from (
        select registro, count(*) righe, coalesce(sum(importo) filter (where importo > 0), 0) entrate, coalesce(-sum(importo) filter (where importo < 0), 0) uscite
        from prima_nota where annullato_il is null and data >= date '2026-01-01' group by registro order by registro) t),
    'fatture_stati', (select coalesce(jsonb_object_agg(s, n), '{}'::jsonb) from (select stato s, count(*) n from fatture_pagamento_controllo group by stato) t),
    'documenti', jsonb_build_object('totali', (select count(*) from documenti), 'senza_categoria', (select count(*) from documenti where categoria is null)),
    'alert', (select count(*) from alert_riepilogo())
  );
$$;

grant execute on function public.alert_riepilogo() to authenticated;
grant execute on function public.dashboard_riepilogo() to authenticated;
revoke execute on function public.alert_riepilogo() from anon;
revoke execute on function public.dashboard_riepilogo() from anon;
