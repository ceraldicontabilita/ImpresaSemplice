-- 0359: più modelli F24 con gli stessi codici tributo nello stesso periodo: vince il più recente, con gli importi maggiori (19/11/2026, regola del titolare).
-- Esempio: F24 da pagare entro il 16/05/2026 non pagato; il 20/05/2026 la dottoressa manda un nuovo F24 con nuova scadenza: vale il nuovo.
-- Se esiste la quietanza di uno dei modelli, vale quello pagato (già così: «pagato = importo del modello»).
-- Due cambiamenti nella vista tributi_dovuto_versato (colonne identiche, nessuna cancellazione):
--  1) le pagine dello stesso PDF con la stessa scadenza si sommano (la pagina 2 di un F24 non è un modello diverso);
--  2) tra modelli di PDF diversi con lo stesso codice e lo stesso mese vale quello con la scadenza più recente; a parità di scadenza, l'importo maggiore.
--     Resta come prima (modelli discordanti) per i codici senza mese (rate 9001/9002, 3805, 1668).
-- La vista viene riscritta partendo dalla definizione in uso, con quattro sostituzioni controllate: se una non trova il testo, la migrazione si ferma.
-- Già applicato sul database il 19/11/2026. Si può rieseguire: se la sostituzione è già fatta non cambia nulla.
do $m$
declare
  def text;
  nuova text;
begin
  def := pg_get_viewdef('public.tributi_dovuto_versato'::regclass);
  if def like '%piu_recente%' then
    raise notice '0359 già applicata';
    return;
  end if;
  nuova := def;
  nuova := replace(nuova, 'SELECT mo.id,', E'SELECT mo.id,\n mo.documento_id,');
  nuova := replace(nuova, 'SELECT g.id,', E'SELECT g.id,\n g.documento_id,');
  nuova := replace(nuova, 'SELECT mperiodi.id,', 'SELECT mperiodi.documento_id AS id,');
  nuova := replace(nuova, 'GROUP BY mperiodi.id, mperiodi.codice, mperiodi.anno, mperiodi.mese',
                          'GROUP BY mperiodi.documento_id, mperiodi.scadenza, mperiodi.codice, mperiodi.anno, mperiodi.mese');
  nuova := replace(nuova, 'sum(mkey.importo) AS somma,',
                          E'(array_agg(mkey.importo ORDER BY mkey.scadenza DESC NULLS LAST, mkey.importo DESC))[1] AS piu_recente,\n sum(mkey.importo) AS somma,');
  nuova := replace(nuova, 'WHEN (mk.minimo = mk.massimo) THEN mk.minimo',
                          E'WHEN (mk.minimo = mk.massimo) THEN mk.minimo\n WHEN ((mk.modelli > 1) AND (k.mese IS NOT NULL)) THEN mk.piu_recente');
  if nuova = def or nuova not like '%mo.documento_id%' or nuova not like '%g.documento_id%' or nuova not like '%piu_recente,%'
     or nuova not like '%mperiodi.documento_id, mperiodi.scadenza%' or nuova not like '%THEN mk.piu_recente%' then
    raise exception '0359: una sostituzione non ha trovato il testo, vista non cambiata';
  end if;
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || rtrim(nuova, E'; \n');
end
$m$;
