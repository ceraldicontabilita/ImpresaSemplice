-- 0470 - Pagina Tributi: quietanze contate due volte, mese RC01 letto male, RC01 del mese = stesso debito del DM10
-- (titolare, 20/11/2026: «guarda le due rateazioni del 2015 e del 2022»)
-- 1) f24_righe: nelle righe «RC01 ... 11 202211 2022» (manca uno spazio) il mese restava vuoto.
--    Si riempie solo quando «da» e «a» sono lo stesso mese.
-- 2) uniche: la stessa quietanza salvata da due PDF con le righe in ordine diverso contava due volte
--    (es. DM10 giugno 2022: 14.344,00 invece di 7.172,00). La firma ora non dipende dall'ordine delle righe.
-- 3) Un RC01 del solo mese è la regolarizzazione dello stesso DM10: il pagamento conta sul DM10 anche
--    se c'è un modello RC01; il modello RC01 non è un secondo dovuto; se i modelli DM10 sono più d'uno
--    vale quello che il pagamento copre (pagato tra il 100% e il 105% dell'importo).

update public.f24_righe r
   set mese = (regexp_match(r.riferimento, 'RC01 \d+ (\d{1,2}) (\d{4})(\d{1,2}) (\d{4})$'))[1]::integer
 where r.sezione = 'INPS' and r.codice = 'RC01' and r.mese is null
   and r.riferimento ~ 'RC01 \d+ (\d{1,2}) (\d{4})(\d{1,2}) (\d{4})$'
   and (regexp_match(r.riferimento, 'RC01 \d+ (\d{1,2}) (\d{4})(\d{1,2}) (\d{4})$'))[1] = (regexp_match(r.riferimento, 'RC01 \d+ (\d{1,2}) (\d{4})(\d{1,2}) (\d{4})$'))[3]
   and (regexp_match(r.riferimento, 'RC01 \d+ (\d{1,2}) (\d{4})(\d{1,2}) (\d{4})$'))[2] = (regexp_match(r.riferimento, 'RC01 \d+ (\d{1,2}) (\d{4})(\d{1,2}) (\d{4})$'))[4];

do $do$
declare v_def text; a text;
begin
  v_def := pg_get_viewdef('public.tributi_dovuto_versato'::regclass, true);
  a := (regexp_match(v_def, 'r\.credito::text\), '';''::text ORDER BY r\.riga\), ''''::text\) AS firma'))[1];
  if a is null then
    if v_def like '%ORDER BY (concat_ws(%AS firma%' then return; end if;
    raise exception 'tributi_dovuto_versato: testo atteso non trovato';
  end if;
  if (length(v_def) - length(replace(v_def, a, ''))) / length(a) <> 1 then
    raise exception 'tributi_dovuto_versato: testo atteso trovato più volte';
  end if;
  v_def := replace(v_def, a, replace(a, 'ORDER BY r.riga)',
    'ORDER BY (concat_ws(''|''::text, r.sezione, r.ente, r.codice, r.riferimento, r.debito::text, r.credito::text)))'));
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_def;
end
$do$;

do $do$
declare v_def text; a1 text; a2 text; a3 text;
begin
  v_def := pg_get_viewdef('public.tributi_dovuto_versato'::regclass, true);
  if v_def like '%inps_mod i9%' then return; end if;
  a1 := (regexp_match(v_def, ' AND NOT \(EXISTS \( SELECT 1\s+FROM inps_mod i\s+WHERE i\.codice = ''RC01''::text AND i\.anno = r\.anno AND i\.mese = r\.mese\)\)'))[1];
  a2 := (regexp_match(v_def, 'mo\.non_da_pagare IS NULL AND NOT \(r\.sezione = ''INPS''::text AND r\.codice = ''RC01''::text AND \(EXISTS \( SELECT 1\s+FROM inps_rate_valide v0'))[1];
  a3 := 'WHEN mk.modelli = 1 THEN mk.somma';
  if a1 is null or a2 is null
     or (length(v_def) - length(replace(v_def, a1, ''))) / length(a1) <> 1
     or (length(v_def) - length(replace(v_def, a2, ''))) / length(a2) <> 1
     or (length(v_def) - length(replace(v_def, a3, ''))) / length(a3) <> 1 then
    raise exception 'tributi_dovuto_versato: testo atteso non trovato';
  end if;
  v_def := replace(v_def, a1, '');
  v_def := replace(v_def, a2, $r$mo.non_da_pagare IS NULL AND NOT (r.sezione = 'INPS' AND r.codice = 'RC01' AND r.testo ~ 'RC01 \d+ (\d{2}) ?(\d{4}) \1 ?\2 ' AND EXISTS ( SELECT 1
                   FROM inps_mod i9
                  WHERE i9.codice = 'DM10' AND i9.anno = r.anno AND i9.mese = r.mese) AND NOT EXISTS ( SELECT 1
                   FROM inps_dm10_pagati p9
                  WHERE p9.anno = r.anno AND p9.mese = r.mese)) AND $r$ || substr(a2, length('mo.non_da_pagare IS NULL AND ') + 1));
  v_def := replace(v_def, a3, $r$WHEN k.codice = 'DM10' AND EXISTS ( SELECT 1
                       FROM unnest(mk.importi) vicino(x)
                      WHERE v.pagato >= vicino.x AND v.pagato <= vicino.x * 1.05) THEN ( SELECT max(vicino.x)
                       FROM unnest(mk.importi) vicino(x)
                      WHERE v.pagato >= vicino.x AND v.pagato <= vicino.x * 1.05)
                    $r$ || a3);
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_def;
end
$do$;
