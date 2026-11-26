do $$
declare d text;
begin
  d := pg_get_viewdef('public.tributi_fascicolo'::regclass);
  if d !~ 'controllo_importo' then
    d := regexp_replace(d, ';\s*$', '');
    d := regexp_replace(d, 'bool_and\(\(EXISTS \( SELECT 1\s+FROM movimenti_banca m',
      'bool_and(((EXISTS ( SELECT 1 FROM f24_movimenti fm WHERE fm.attivo AND (fm.f24_id = f.id OR fm.f24_id IN (SELECT cc.principale_id FROM f24_copie cc WHERE cc.f24_id = f.id)))) OR EXISTS ( SELECT 1 FROM movimenti_banca m');
    d := regexp_replace(d, 'AS fonte_non_ancora_dovuta\s+FROM',
      E'AS fonte_non_ancora_dovuta,\n CASE WHEN v.natura <> ''tributo'' OR v.pagato IS NULL THEN NULL WHEN v.dovuto IS NULL THEN ''pagato senza dovuto'' WHEN v.pagato < v.dovuto - 0.005 THEN ''pagato meno del dovuto'' WHEN v.pagato > v.dovuto + 0.005 THEN CASE WHEN v.ravvedimento OR COALESCE(fa.ravvedimento, false) THEN ''pagato in più (ravvedimento)'' WHEN v.dovuto_provvisorio THEN ''pagato in più: dovuto provvisorio'' ELSE ''pagato in più'' END ELSE ''torna'' END AS controllo_importo,\n (v.pagato - v.dovuto) AS differenza\n FROM');
    if d !~ 'f24_movimenti fm' or d !~ 'controllo_importo' then raise exception 'tributi_fascicolo non modificata'; end if;
    execute 'create or replace view public.tributi_fascicolo with (security_invoker = true) as ' || d;
  end if;
end $$;
