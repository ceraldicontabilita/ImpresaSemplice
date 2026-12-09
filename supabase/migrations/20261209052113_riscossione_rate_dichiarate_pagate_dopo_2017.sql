update public.riscossione_rate
set stato = 'da_associare',
    dichiarazioni_pagamento = coalesce(dichiarazioni_pagamento, '[]'::jsonb) || jsonb_build_array(jsonb_build_object(
      'esito', 'pagata', 'autore', null, 'origine', 'dichiarato dal titolare',
      'nota', 'Rata dal 02/10/2017 in poi: nessuna quietanza con lo stesso importo sul portale. Pagamento dichiarato dal titolare il 09/12/2026, senza documento. Le tre cartelle del piano risultano saldate sul portale con adesione totale alla definizione agevolata.',
      'registrato_il', clock_timestamp()))
where stato = 'superata'
  and protocollo in ('313922','325328','396164')
  and scadenza >= date '2017-10-01'
  and jsonb_array_length(coalesce(dichiarazioni_pagamento, '[]'::jsonb)) = 0;

do $$
declare d text; n text;
begin
  d := rtrim(pg_get_viewdef('public.calendario_scadenze'::regclass), '; ' || chr(10));
  n := replace(d,
    'WHERE ((r.stato = ''da_associare''::text) AND (r.pagata_il IS NULL) AND (r.scadenza IS NOT NULL))',
    'WHERE ((r.stato = ''da_associare''::text) AND (r.pagata_il IS NULL) AND (r.scadenza IS NOT NULL) AND (COALESCE(r.esito_manuale, ''''::text) <> ''pagata''::text))');
  if n = d then raise exception 'calendario_scadenze: filtro rate non trovato'; end if;
  execute 'create or replace view public.calendario_scadenze as ' || n;
end $$;