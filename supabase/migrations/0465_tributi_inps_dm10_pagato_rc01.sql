-- 0465
-- Pagina Tributi: INPS «DM10» pagata in ritardo come «RC01» (titolare, 20/11/2026)
-- Quando i contributi del mese si pagano dopo la scadenza, sulla quietanza la causale
-- non è più DM10 ma RC01 (regolarizzazione), con qualche euro di interessi in più.
-- La vista tributi_dovuto_versato teneva le due causali separate: il DM10 del modello
-- restava «Scaduto da verificare» e l'RC01 pagato restava senza dovuto.
-- Regola: una riga INPS RC01 a debito di una quietanza conta come DM10 dello stesso mese se
--   1) c'è un modello F24 (non «non_da_pagare») con DM10 per quel mese,
--   2) nessun modello chiede RC01 per quel mese,
--   3) nessuna quietanza ha già pagato DM10 per quel mese.
-- La vista si cambia sul testo esistente (niente drop): si aggiunge la CTE inps_mod
-- e si sostituisce r.codice nella CTE righe.

do $do$
declare v_def text; v_new text;
begin
  v_def := pg_get_viewdef('public.tributi_dovuto_versato'::regclass, true);
  if v_def like '%inps_mod AS%' then return; end if;
  if (select count(*) from regexp_matches(v_def, '\), righe AS \(', 'g')) <> 1
     or (select count(*) from regexp_matches(v_def, 'r\.sezione,\s+r\.codice,\s+r\.debito,\s+r\.credito,', 'g')) <> 1 then
    raise exception 'tributi_dovuto_versato: testo atteso non trovato';
  end if;
  v_new := regexp_replace(v_def, '\), righe AS \(',
    $r$), inps_mod AS (
         SELECT DISTINCT mr.codice, mr.anno, mr.mese
           FROM f24_modelli mo
             JOIN f24_modelli_righe mr ON mr.modello_id = mo.id
          WHERE mo.codice_fiscale = (( SELECT azienda.cf FROM azienda)) AND mo.non_da_pagare IS NULL
            AND mr.sezione = 'INPS' AND mr.codice IN ('DM10', 'RC01') AND mr.debito > 0
        ), inps_dm10_pagati AS (
         SELECT DISTINCT r2.anno, r2.mese
           FROM uniche u2
             JOIN f24_righe r2 ON r2.f24_id = u2.id
          WHERE r2.sezione = 'INPS' AND r2.codice = 'DM10' AND r2.debito > 0
        ), righe AS ($r$);
  v_new := regexp_replace(v_new, 'r\.sezione,\s+r\.codice,\s+r\.debito,\s+r\.credito,',
    $r$r.sezione,
            CASE
                WHEN r.sezione = 'INPS' AND r.codice = 'RC01' AND r.debito > 0
                 AND EXISTS ( SELECT 1 FROM inps_mod i WHERE i.codice = 'DM10' AND i.anno = r.anno AND i.mese = r.mese)
                 AND NOT EXISTS ( SELECT 1 FROM inps_mod i WHERE i.codice = 'RC01' AND i.anno = r.anno AND i.mese = r.mese)
                 AND NOT EXISTS ( SELECT 1 FROM inps_dm10_pagati p WHERE p.anno = r.anno AND p.mese = r.mese)
                THEN 'DM10'
                ELSE r.codice
            END AS codice,
            r.debito,
            r.credito,$r$);
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_new;
end
$do$;
