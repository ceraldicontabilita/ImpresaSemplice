create view public.documenti_alert_lettura
with (security_invoker = true) as
select d.id, d.nome_file, d.tipo, d.motivo, d.letto_il,
       case when d.esito_lettura = 'scartato' then 'scarti_documenti' else 'letti_documenti' end as coda
from public.documenti d
where d.guardato_il is null
  and (
    (d.esito_lettura = 'scartato'
      and lower(coalesce(d.motivo, '')) !~ '^stess[oaie] .+ già (presente|presenti)( |,|$)'
      and lower(coalesce(d.motivo, '')) not in (
        'xml che non è una fattura elettronica (tipo: metadatifattura)',
        'xml che non è una fattura elettronica (tipo: postacert)'
      ))
    or (d.esito_lettura <> 'scartato' and d.letto_il is not null and d.categoria is null)
  );

grant select on public.documenti_alert_lettura to authenticated;

create or replace function public.alert_riepilogo()
returns table(gravita text, titolo text, quantita bigint, dettaglio text, pannello text)
language sql
stable
set search_path to ''
as $function$
  select 'alta'::text, 'Registrazioni con fattura non ancora letta'::text, count(*)::bigint,
    'La fattura non è ancora arrivata alla lettura: la registrazione resta in sospeso'::text, 'primanota'::text
    from public.prima_nota_scarti where risolto_il is null having count(*) > 0
  union all select 'media', 'Fatture da collegare a un pagamento', count(*),
    'Stati: banca da collegare, cassa da verificare, misto da decidere', 'dapagare'
    from public.fatture_pagamento_controllo
    where stato in ('banca_da_collegare','misto_da_decidere','cassa_da_verificare') having count(*) > 0
  union all select 'media', 'Avvisi aperti (cartelle, atti, scadenze)', count(*),
    'Da chiudere quando pagati o risolti', 'avvisi'
    from public.avvisi where chiuso_il is null having count(*) > 0
  union all select 'bassa', 'Documenti letti e non ancora guardati', count(*), 'Senza categoria', 'letti_documenti'
    from public.documenti_alert_lettura where coda = 'letti_documenti' having count(*) > 0
  union all select 'bassa', 'Documenti da verificare dopo la lettura', count(*),
    'Apri l’elenco per vedere il motivo e la scheda del documento', 'scarti_documenti'
    from public.documenti_alert_lettura where coda = 'scarti_documenti' having count(*) > 0;
$function$;
