-- 0472
-- Avvisi di addebito INPS collegati ai tributi (titolare, 20/11/2026)
-- Giugno e luglio 2024 (DM10 2.485,00 e 1.476,00) non hanno quietanza F24: sono nell'avviso di addebito
-- INPS n. 371 2024 00066922 53 000 (notificato il 29/10/2024, 4.072,31), rateizzato con l'Agenzia della
-- riscossione il 05/12/2024 (istanza 812706, 18 rate) e pagato per intero (residuo zero sul portale).
-- 1) cartelle_righe: righe «8050-Modello DM 10 CONTRIBUTI DA mm/aaaa A mm/aaaa» lette dal testo degli avvisi.
-- 2) cartelle_stato: anche gli avvisi di addebito INPS contano come cartelle.
-- 3) cartelle_righe_tributi: il codice 8050 corrisponde alla causale DM10.
-- La pagina Tributi abbina già per anno, codice e importo: non serve cambiare il JavaScript.

insert into public.cartelle_righe (documento_id, riga, numero_cartella, anno, codice, descrizione, importo, valida)
select l.documento_id, m[1]::integer, l.numero_atto, m[3]::integer, '8050',
       'Modello DM 10 - contributi da ' || m[2] || '/' || m[3] || ' a ' || m[4] || '/' || m[5],
       public.importo_it(m[6]), true
  from public.letture_riscossione l
  join public.documenti_testo t on t.documento_id = l.documento_id
  cross join lateral regexp_matches(regexp_replace(t.testo, '\s+', ' ', 'g'),
       '(\d{3}) 8050-Modello DM ?10 CONTRIBUTI DA (\d{2})/(\d{4}) A (\d{2})/(\d{4}) ([\d.]+,\d{2}) ([\d.]+,\d{2}) ([\d.]+,\d{2})', 'g') m
 where l.sottotipo = 'avviso_addebito_inps' and l.numero_atto is not null
on conflict (documento_id, riga) do nothing;

do $do$
declare v_def text;
begin
  v_def := pg_get_viewdef('public.cartelle_stato'::regclass, true);
  if v_def like '%avviso_addebito_inps%' then return; end if;
  if v_def not like '%l.sottotipo = ''cartella_pagamento''::text%' then
    raise exception 'cartelle_stato: testo atteso non trovato';
  end if;
  v_def := replace(v_def, 'l.sottotipo = ''cartella_pagamento''::text',
    '(l.sottotipo = ANY (ARRAY[''cartella_pagamento''::text, ''avviso_addebito_inps''::text]))');
  execute 'create or replace view public.cartelle_stato with (security_invoker = true) as ' || v_def;

  v_def := pg_get_viewdef('public.cartelle_righe_tributi'::regclass, true);
  if v_def like '%8050%' then return; end if;
  if v_def not like '%WHEN ''1012''::text THEN ARRAY[''1012''::text]%' then
    raise exception 'cartelle_righe_tributi: testo atteso non trovato';
  end if;
  v_def := replace(v_def, 'WHEN ''1012''::text THEN ARRAY[''1012''::text]',
    'WHEN ''1012''::text THEN ARRAY[''1012''::text] WHEN ''8050''::text THEN ARRAY[''DM10''::text]');
  execute 'create or replace view public.cartelle_righe_tributi with (security_invoker = true) as ' || v_def;
end
$do$;
