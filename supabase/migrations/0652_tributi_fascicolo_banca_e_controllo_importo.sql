-- 0652: stati dei tributi (titolare 23/11/2026: «parti dagli stati dei tributi»).
-- 1) «Manca la riga di estratto conto» (517 tributi) contava solo gli addebiti con «DATA INCASSO gg/mm/aaaa» nella descrizione: i versamenti allo sportello
--    (2017-2020, «19 Imposte e Tasse») risultavano sempre senza estratto. Ora l'estratto c'è anche se l'F24 (o la sua copia principale) ha un movimento
--    collegato in f24_movimenti (0648-0649); il vecchio controllo resta come alternativa.
-- 2) Due colonne nuove in fondo a tributi_fascicolo: controllo_importo (dice se la cifra torna, indipendente dalle altre voci dell'esito) e differenza (pagato − dovuto).
--    Valori: «torna», «pagato senza dovuto», «pagato meno del dovuto», «pagato in più (ravvedimento)», «pagato in più: dovuto provvisorio», «pagato in più». Vuoto se non c'è nulla pagato o non è un tributo.
-- L'esito, il suo ordine e gli stati di tributi_dovuto_versato non cambiano.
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
