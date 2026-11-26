-- Confronto prezzi multi-fornitore per prodotto canonico e unità normalizzate.
CREATE OR REPLACE VIEW public.confronto_prezzi_fornitori
WITH (security_invoker = true)
AS
WITH base AS (
  SELECT p.soggetto_id,
         s.denominazione AS fornitore,
         p.nome_nostro_id,
         n.nome AS prodotto,
         p.chiave,
         p.descrizione AS articolo_fornitore,
         p.unita AS unita_acquisto,
         p.prezzo_unitario AS prezzo_acquisto,
         p.data_fattura,
         p.fattura,
         p.prezzo_confronto,
         p.unita_confronto,
         af.unita_conversione,
         af.massa_per_unita_g,
         af.volume_per_unita_ml,
         af.pezzi_per_unita,
         af.stato_conversione,
         af.fonte_conversione,
         conv.g_per_pezzo,
         conv.g_per_litro
  FROM public.ordini_prezzi_ultimi p
  JOIN public.soggetti s ON s.id = p.soggetto_id
  JOIN public.nomi_nostri n ON n.id = p.nome_nostro_id
  LEFT JOIN public.articoli_fornitore af
    ON af.soggetto_id = p.soggetto_id AND af.chiave = p.chiave
  LEFT JOIN public.nomi_nostri_conversioni conv
    ON conv.nome_nostro_id = p.nome_nostro_id
  WHERE p.nome_nostro_id IS NOT NULL
    AND coalesce(p.prezzo_unitario, 0) > 0
), factors AS (
  SELECT b.*,
         CASE
           WHEN b.stato_conversione = 'documentata'
            AND b.unita_conversione = b.unita_acquisto
            AND b.massa_per_unita_g > 0
           THEN b.massa_per_unita_g
           ELSE (public.lotto_base(b.articolo_fornitore, b.unita_acquisto, 'massa')->>'base')::numeric
         END AS grammi_acquisto,
         CASE
           WHEN b.stato_conversione = 'documentata'
            AND b.unita_conversione = b.unita_acquisto
            AND b.volume_per_unita_ml > 0
           THEN b.volume_per_unita_ml
           ELSE (public.lotto_base(b.articolo_fornitore, b.unita_acquisto, 'volume')->>'base')::numeric
         END AS ml_acquisto,
         CASE
           WHEN b.stato_conversione = 'documentata'
            AND b.unita_conversione = b.unita_acquisto
            AND b.pezzi_per_unita > 0
           THEN b.pezzi_per_unita
           WHEN public.unita_famiglia(b.unita_acquisto) = 'pezzi'
           THEN public.unita_fattore(b.unita_acquisto)
           ELSE NULL
         END AS pezzi_acquisto
  FROM base b
)
SELECT f.soggetto_id,
       f.fornitore,
       f.nome_nostro_id,
       f.prodotto,
       f.chiave,
       f.articolo_fornitore,
       f.data_fattura,
       f.fattura,
       f.unita_acquisto,
       f.prezzo_acquisto,
       f.unita_conversione,
       f.massa_per_unita_g,
       f.volume_per_unita_ml,
       f.pezzi_per_unita,
       f.stato_conversione,
       f.fonte_conversione,
       CASE WHEN f.grammi_acquisto > 0
            THEN round(f.prezzo_acquisto / f.grammi_acquisto * 1000, 4)
            WHEN f.unita_confronto = '€/kg' THEN f.prezzo_confronto
       END AS prezzo_per_kg,
       CASE WHEN f.ml_acquisto > 0
            THEN round(f.prezzo_acquisto / f.ml_acquisto * 1000, 4)
            WHEN f.unita_confronto = '€/l' THEN f.prezzo_confronto
       END AS prezzo_per_litro,
       CASE WHEN f.pezzi_acquisto > 0
            THEN round(f.prezzo_acquisto / f.pezzi_acquisto, 4)
            WHEN f.unita_confronto = '€/pz' AND public.unita_famiglia(f.unita_acquisto) = 'pezzi'
            THEN f.prezzo_confronto
       END AS prezzo_per_pezzo,
       CASE WHEN upper(coalesce(f.unita_acquisto,'')) IN ('CT','CL','COLLO','COLLI')
            THEN f.prezzo_acquisto END AS prezzo_per_collo,
       CASE WHEN upper(coalesce(f.unita_acquisto,'')) IN ('CRT','KAR','CTN','CARTONE','CARTONI')
            THEN f.prezzo_acquisto END AS prezzo_per_cartone,
       CASE WHEN upper(coalesce(f.unita_acquisto,'')) IN ('CF','CONF','CONFEZIONE','CONFEZIONI')
            THEN f.prezzo_acquisto END AS prezzo_per_confezione,
       f.g_per_pezzo AS grammi_per_pezzo_documentati,
       f.g_per_litro AS grammi_per_litro_documentati
FROM factors f;

GRANT SELECT ON public.confronto_prezzi_fornitori TO authenticated;
