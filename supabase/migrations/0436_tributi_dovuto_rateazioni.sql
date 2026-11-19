-- Pagina Tributi: il dovuto delle rateazioni (titolare, 19/11/2026)
-- Quando un tributo senza 770 ha più modelli con lo stesso importo, la vista prendeva come dovuto UNA rata sola,
-- anche se le rate pagate erano 20. Regola nuova, messa per prima nel calcolo di dovuto_modello:
--   se gli F24 che pagano quel tributo e quel periodo sono almeno 3 e l'importo medio per F24 è uguale (entro l'1%)
--   all'importo di un modello, è una rateazione: il dovuto è il totale delle rate pagate.
-- Non tocca i tributi con il dovuto preso dal 770. Con 2 soli pagamenti uguali non scatta (potrebbe essere un doppione).
-- Già applicato sul database (migrazione tributi_dovuto_rateazioni).

do $do$
declare v_def text; v_new text;
begin
  select pg_get_viewdef('public.tributi_dovuto_versato'::regclass) into v_def;
  if v_def like '%rate_uguali%' then return; end if;
  v_new := regexp_replace(v_def,
    'CASE(\s+)WHEN \(mk\.modelli = 1\) THEN mk\.somma',
    'CASE\1WHEN ((v.quietanze >= 3) AND (v.pagato > (0)::numeric) AND (EXISTS ( SELECT 1 FROM unnest(mk.importi) rate_uguali(x) WHERE (abs(((v.pagato / (v.quietanze)::numeric) - rate_uguali.x)) <= (rate_uguali.x * 0.01))))) THEN v.pagato\1WHEN (mk.modelli = 1) THEN mk.somma');
  if v_new = v_def then raise exception 'tributi_dovuto_versato: punto atteso non trovato'; end if;
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_new;
end
$do$;
