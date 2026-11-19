-- 0430: controllo del modello 770, secondo passaggio di ricerca dell'F24 (19/11/2026).
-- Errore trovato: il confronto cercava l'F24 solo con lo stesso periodo (mese/anno) o, per i codici 38xx, sommando TUTTE le righe dello stesso codice
-- in giorni vicini. Restavano «F24 non trovato» due casi veri: (a) un rigo del 770 è la somma di più righe dello stesso codice nello stesso F24
-- (per esempio 3848: 63,08 + 10,50 = 73,58); (b) l'F24 ha stesso codice e importo ma il periodo scritto è diverso (1701: periodo 2023 nel F24, 2024 nel 770).
-- Ora: (a) somma per singolo F24 entro 10 giorni; (b) stesso codice e importo entro 5 giorni, segnato «F24 con periodo diverso» (da controllare, non «pagato»).
-- Nuova colonna in fondo: f24_metodo.
create or replace view public.controllo_770 with (security_invoker = true) as
WITH r AS (
  SELECT d.anno_imposta, d.identificativo, d.data_invio, q.quadro, q.modulo, x.quadro_id, x.n, x.sezione, x.mese, x.anno, x.ritenute, x.crediti, x.versato, x.interessi, x.ravvedimento, x.note, x.tributo, x.regione, x.data_versamento, x.sospeso, x.testo,
         scadenza_ritenuta(x.mese, x.anno, x.tributo) AS scadenza,
         (EXISTS (SELECT 1 FROM d770_righi x2 JOIN d770_quadri q2 ON q2.id = x2.quadro_id JOIN dichiarazioni_770 d2 ON d2.id = q2.dichiarazione_id
                  WHERE d2.anno_modello = d.anno_modello AND d2.data_invio > d.data_invio AND q2.quadro = q.quadro AND x2.tributo = x.tributo AND x2.mese = x.mese AND x2.anno = x.anno)) AS sostituito
  FROM d770_righi x JOIN d770_quadri q ON q.id = x.quadro_id JOIN dichiarazioni_770 d ON d.id = q.dichiarazione_id
), anni_f24 AS (
  SELECT min(f24.data_versamento) AS dal, max(f24.data_versamento) AS al FROM f24
), m AS (
  SELECT r.*, 
         COALESCE(f.data_versamento, g.data_versamento, h.data_versamento, k.data_versamento) AS f24_data,
         COALESCE(f.debito, g.debito, h.debito, k.debito) AS f24_importo,
         COALESCE(f.protocollo, g.protocollo, h.protocollo, k.protocollo) AS f24_protocollo,
         CASE WHEN f.data_versamento IS NOT NULL OR g.data_versamento IS NOT NULL THEN 'stesso periodo e importo'
              WHEN h.data_versamento IS NOT NULL THEN 'somma delle righe dello stesso F24'
              WHEN k.data_versamento IS NOT NULL THEN 'stesso importo, periodo diverso' END AS f24_metodo
  FROM r
  LEFT JOIN LATERAL (
    SELECT fx.data_versamento, rr.debito, fx.protocollo FROM f24_righe rr JOIN f24 fx ON fx.id = rr.f24_id
    WHERE rr.codice = r.tributo AND rr.debito > 0 AND
          CASE WHEN r.tributo ~ '^38' THEN rr.debito = ANY (ARRAY[r.versato, r.ritenute, r.versato + COALESCE(r.interessi, 0::numeric)])
               ELSE rr.mese = r.mese AND rr.anno = r.anno END
    ORDER BY abs(fx.data_versamento - COALESCE(r.data_versamento, r.scadenza)), (rr.debito = r.versato) DESC LIMIT 1) f ON true
  LEFT JOIN LATERAL (
    SELECT fx.data_versamento, sum(rr.debito) AS debito, min(fx.protocollo) AS protocollo FROM f24_righe rr JOIN f24 fx ON fx.id = rr.f24_id
    WHERE f.data_versamento IS NULL AND r.tributo ~ '^38' AND rr.codice = r.tributo AND rr.debito > 0
      AND fx.data_versamento >= COALESCE(r.data_versamento, r.scadenza) - 40 AND fx.data_versamento <= COALESCE(r.data_versamento, r.scadenza) + 40
    GROUP BY fx.data_versamento HAVING sum(rr.debito) = ANY (ARRAY[r.versato, r.ritenute, r.versato + COALESCE(r.interessi, 0::numeric)])
    ORDER BY abs(fx.data_versamento - COALESCE(r.data_versamento, r.scadenza)) LIMIT 1) g ON true
  LEFT JOIN LATERAL (
    SELECT fx.data_versamento, sum(rr.debito) AS debito, fx.protocollo FROM f24_righe rr JOIN f24 fx ON fx.id = rr.f24_id
    WHERE f.data_versamento IS NULL AND g.data_versamento IS NULL AND r.tributo ~ '^38' AND rr.codice = r.tributo AND rr.debito > 0
      AND fx.data_versamento >= COALESCE(r.data_versamento, r.scadenza) - 10 AND fx.data_versamento <= COALESCE(r.data_versamento, r.scadenza) + 10
    GROUP BY fx.id, fx.data_versamento, fx.protocollo HAVING sum(rr.debito) = ANY (ARRAY[r.versato, r.ritenute, r.versato + COALESCE(r.interessi, 0::numeric)])
    ORDER BY abs(fx.data_versamento - COALESCE(r.data_versamento, r.scadenza)) LIMIT 1) h ON true
  LEFT JOIN LATERAL (
    SELECT fx.data_versamento, rr.debito, fx.protocollo FROM f24_righe rr JOIN f24 fx ON fx.id = rr.f24_id
    WHERE f.data_versamento IS NULL AND g.data_versamento IS NULL AND h.data_versamento IS NULL AND r.tributo !~ '^38' AND rr.codice = r.tributo AND rr.debito > 0
      AND rr.debito = ANY (ARRAY[r.versato, r.ritenute, r.versato + COALESCE(r.interessi, 0::numeric)])
      AND fx.data_versamento >= COALESCE(r.data_versamento, r.scadenza) - 5 AND fx.data_versamento <= COALESCE(r.data_versamento, r.scadenza) + 5
    ORDER BY abs(fx.data_versamento - COALESCE(r.data_versamento, r.scadenza)) LIMIT 1) k ON true
)
SELECT anno_imposta, identificativo, data_invio, quadro, modulo, n, sezione, mese, anno, tributo, ritenute, versato, interessi, ravvedimento, data_versamento, scadenza, sostituito, f24_data, f24_importo, f24_protocollo,
       (f24_data IS NOT NULL AND f24_data <> data_versamento) AS data_diversa,
       (f24_importo IS NOT NULL AND f24_importo <> versato AND f24_importo <> (versato + COALESCE(interessi, 0::numeric))) AS importo_diverso,
       CASE
         WHEN COALESCE(versato, 0::numeric) = 0::numeric THEN 'non versato'
         WHEN f24_data IS NULL AND (data_versamento < (SELECT dal FROM anni_f24) OR data_versamento > (SELECT al FROM anni_f24)) THEN 'F24 non ancora scaricato'
         WHEN f24_data IS NULL THEN 'F24 non trovato'
         WHEN f24_metodo = 'stesso importo, periodo diverso' THEN 'F24 con periodo diverso'
         WHEN f24_data > scadenza AND NOT ravvedimento THEN 'in ritardo senza ravvedimento'
         WHEN f24_data > scadenza THEN 'in ritardo, ravveduto'
         ELSE 'pagato'
       END AS esito,
       f24_metodo
FROM m;

-- «da guardare» nell'elenco delle dichiarazioni comprende anche i versamenti con F24 di periodo diverso
create or replace view public.dichiarazioni_770_elenco with (security_invoker = true) as
SELECT id, identificativo, data_invio, anno_modello, anno_imposta,
  (SELECT string_agg((q.quadro || q.modulo), ' ' ORDER BY q.quadro, q.modulo) FROM d770_quadri q WHERE q.dichiarazione_id = d.id) AS quadri,
  (SELECT count(*) FROM controllo_770 c WHERE c.identificativo = d.identificativo) AS righi,
  (SELECT count(*) FROM controllo_770 c WHERE c.identificativo = d.identificativo AND c.esito = 'pagato') AS pagati,
  (SELECT count(*) FROM controllo_770 c WHERE c.identificativo = d.identificativo AND c.esito = ANY (ARRAY['non versato','F24 non trovato','in ritardo senza ravvedimento','F24 con periodo diverso'])) AS da_guardare
FROM dichiarazioni_770 d;
