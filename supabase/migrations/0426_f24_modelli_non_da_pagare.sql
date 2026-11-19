-- I 2 «modelli F24» del 2004 rimasti in «99 Copie da eliminare/F24 pregressi», letti dal testo (titolare, 19/11/2026)
-- Non sono modelli da pagare: sono F24 pagati allo sportello (copia per chi versa, stampe dal Cassetto del 09/01/2023).
--   0c9ea7a0-…: 04/08/2004, tributo 6032 anno 2004, 1.211,45, banca 01005/03400 = F24 già registrato (doppione): resta tra le copie.
--   c2973533-…: 16/11/2004, tributo 6033 anno 2004, 2.446,24, banca 01005/03402 = non c'era: registrato con
--               select public.carica_f24_sportello('c2973533-a857-4add-b8cb-e12ef279af3e'); e spostato in «F24/Quietanze/2004».
-- Queste copie (e altre 4 del 2006) erano state lette anche come modelli: la pagina Tributi le contava come
-- debito «Da pagare». Colonna nuova f24_modelli.non_da_pagare (motivo): la vista tributi_dovuto_versato le salta.
-- Già applicato sul database (migrazione f24_modelli_non_da_pagare). Dati: 6 righe segnate, 16.839,33 EUR tolti dal dovuto finto.

alter table public.f24_modelli add column if not exists non_da_pagare text;
comment on column public.f24_modelli.non_da_pagare is 'Se scritto, la riga non è un modello da pagare (per esempio è la copia di un F24 già pagato letta per errore come modello): non conta nel dovuto. Contiene il motivo.';

do $do$
declare v_def text; v_new text;
begin
  select pg_get_viewdef('public.tributi_dovuto_versato'::regclass) into v_def;
  if v_def like '%non_da_pagare%' then return; end if;
  v_new := regexp_replace(v_def,
    'FROM azienda\)\) AND \(r\.debito > \(0\)::numeric\)\)(\s+\), mperiodi AS)',
    'FROM azienda)) AND (r.debito > (0)::numeric) AND (mo.non_da_pagare IS NULL))\1');
  if v_new = v_def then raise exception 'tributi_dovuto_versato: punto atteso non trovato'; end if;
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_new;
end
$do$;

update public.f24_modelli m
   set non_da_pagare = 'copia per chi versa di un F24 già pagato allo sportello il ' || to_char(f.data_versamento, 'DD/MM/YYYY') || ' (letta per errore come modello)'
  from public.f24 f
 where f.documento_id = m.documento_id and f.fonte like 'F24 allo sportello%' and m.non_da_pagare is null;

update public.f24_modelli m
   set non_da_pagare = 'copia per chi versa di un F24 già pagato allo sportello il 04/08/2004 (doppione, letta per errore come modello)'
 where m.documento_id = '0c9ea7a0-0bdc-400a-bf4e-c76e38411a08' and m.non_da_pagare is null;
